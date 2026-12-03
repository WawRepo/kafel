// Kafel's self-test for GNOME 42 (Ubuntu 22.04). Test only: gnome/selftest/run.sh installs it, next
// to Kafel, in a separate headless GNOME Shell (its own D-Bus session, settings and screens) inside an
// Ubuntu 22.04 folder. It never runs in a person's desktop, and the release zip does not contain it.
// The same checks as the GNOME 50 self-test (gnome/selftest/kafel-selftest@wawrepo), in GNOME 42's
// module style.
//
// It opens a real GTK 4 window, drags it by its title bar with a virtual mouse to every part of all 3
// layouts on every screen, and reads the window back. It also clicks the top bar menu. Each check
// prints a "selftest: PASS ..." or "selftest: FAIL ..." line to $KAFEL_OUT/selftest.txt, and the
// screenshots go to $KAFEL_OUT. At the end it writes $KAFEL_OUT/done.
'use strict';

const {Clutter, Gio, GLib, Shell, St} = imports.gi;
const Main = imports.ui.main;
const {ExtensionState} = imports.misc.extensionUtils;

Gio._promisify(Shell.Screenshot.prototype, 'screenshot', 'screenshot_finish');
Gio._promisify(Shell.Screenshot.prototype, 'screenshot_area', 'screenshot_area_finish');

const KAFEL = 'kafel@wawrepo';
const OUT = GLib.getenv('KAFEL_OUT') ?? GLib.get_tmp_dir();
const MODE = GLib.getenv('KAFEL_MODE') ?? 'user';
// wayland: 2 virtual screens. x11: GNOME on an X server with 1 screen (the 22.04 session for some
// graphics drivers).
const SESSION = GLib.getenv('KAFEL_SESSION') ?? 'wayland';
const SCREENS = SESSION === 'x11' ? 1 : 2;
const TITLE = 'Kafel test window';

let failures = 0;
// GNOME turns off, and on again, every extension enabled after one that is turned off. The test
// turns Kafel off and on, so this extension gets enable() a second time: it must not start again.
let started = false;

function write(path, text, append = true) {
    const file = Gio.File.new_for_path(path);
    const stream = append
        ? file.append_to(Gio.FileCreateFlags.NONE, null)
        : file.replace(null, false, Gio.FileCreateFlags.NONE, null);
    stream.write_all(new TextEncoder().encode(text), null);
    stream.close(null);
}

function line(text) {
    log(`selftest: ${text}`);
    write(`${OUT}/selftest.txt`, `selftest: ${text}\n`);
}

function check(ok, what, detail = '') {
    if (ok) {
        line(`PASS ${what}`);
    } else {
        failures++;
        line(`FAIL ${what}${detail ? `: ${detail}` : ''}`);
    }
    return ok;
}

const sleep = ms => new Promise(resolve => {
    GLib.timeout_add(GLib.PRIORITY_DEFAULT, ms, () => {
        resolve();
        return GLib.SOURCE_REMOVE;
    });
});

async function waitFor(what, test, ms = 10000) {
    const end = GLib.get_monotonic_time() + ms * 1000;
    for (;;) {
        const value = test();
        if (value)
            return value;
        if (GLib.get_monotonic_time() > end)
            throw new Error(`timed out waiting for ${what}`);
        await sleep(50);
    }
}

const plain = r => ({x: r.x, y: r.y, width: r.width, height: r.height});
const text = r => (r ? `${r.x},${r.y} ${r.width}x${r.height}` : 'none');
const center = f => ({x: f.x + Math.floor(f.width / 2), y: f.y + Math.floor(f.height / 2)});
const hex = c => `#${[c.red, c.green, c.blue].map(v => v.toString(16).padStart(2, '0')).join('')}`;

class Pointer {
    constructor() {
        const seat = Clutter.get_default_backend().get_default_seat();
        this._device = seat.create_virtual_device(Clutter.InputDeviceType.POINTER_DEVICE);
    }

    move(x, y) {
        this._device.notify_absolute_motion(GLib.get_monotonic_time(), x, y);
    }

    button(pressed) {
        this._device.notify_button(GLib.get_monotonic_time(), Clutter.BUTTON_PRIMARY,
            pressed ? Clutter.ButtonState.PRESSED : Clutter.ButtonState.RELEASED);
    }

    async click(x, y) {
        this.move(x, y);
        await sleep(120);
        this.button(true);
        await sleep(60);
        this.button(false);
        await sleep(300);
    }

    async clickActor(actor) {
        const [x, y] = actor.get_transformed_position();
        const [width, height] = actor.get_transformed_size();
        await this.click(Math.round(x + width / 2), Math.round(y + height / 2));
    }
}

async function screenshot(name, area = null) {
    const stream = Gio.File.new_for_path(`${OUT}/${name}`).replace(null, false, Gio.FileCreateFlags.NONE, null);
    const shooter = new Shell.Screenshot();
    if (area)
        await shooter.screenshot_area(area.x, area.y, area.width, area.height, stream);
    else
        await shooter.screenshot(false, stream);
    stream.close(null);
}

// Kafel's own settings, read and written as Kafel reads them: the schema from Kafel's folder.
function kafelSettings(ext) {
    const source = Gio.SettingsSchemaSource.new_from_directory(`${ext.path}/schemas`,
        Gio.SettingsSchemaSource.get_default(), false);
    return new Gio.Settings({settings_schema: source.lookup('org.gnome.shell.extensions.kafel', true)});
}

const maximized = win => win.get_maximized() !== 0;

class KafelSelfTest {
    enable() {
        if (started)
            return;
        started = true;
        this._run()
            .catch(e => check(false, 'the self-test ran to the end', `${e.message}\n${e.stack}`))
            .finally(() => {
                this._child?.force_exit();
                write(`${OUT}/done`, `${failures}\n`, false);
            });
    }

    disable() {
        // The run ends by itself and closes its window; see `started`.
    }

    async _run() {
        if (Main.layoutManager._startingUp) {
            await new Promise(resolve => {
                const id = Main.layoutManager.connect('startup-complete', () => {
                    Main.layoutManager.disconnect(id);
                    resolve();
                });
            });
        }
        await sleep(500);
        Main.overview.hide();
        await waitFor('the overview to close', () => !Main.overview.visible && !Main.overview.animationInProgress);

        const ext = Main.extensionManager.lookup(KAFEL);
        if (!check(ext?.state === ExtensionState.ENABLED, 'Kafel is on',
            `state ${ext?.state}, error ${ext?.error}`))
            return;
        line(`info GNOME Shell ${imports.misc.config.PACKAGE_VERSION}, session ${SESSION}, Kafel ${ext.metadata['version-name']}`);
        this._kafel = ext.stateObj;
        this._tiles = ext.imports.tiles;
        this._gsettings = kafelSettings(ext);
        this._pointer = new Pointer();

        // The screens come over D-Bus, and Ubuntu's dock grows its part of the screen for a moment
        // after the start: read the screens until 2 reads a second apart agree.
        const screens = await this._steadyScreens();
        line(`info mode ${MODE}; ${screens.length} screens: ${screens.map(s =>
            `#${s.index} ${s.name} ${s.detail} (id "${s.id}") at ${text(s.geometry)}, usable ${text(s.workArea)}`).join('; ')}`);
        check(screens.length === SCREENS, `the test shell has ${SCREENS} screen${SCREENS > 1 ? 's' : ''}`);
        check(screens.every(s => !s.id.startsWith('screen-')), 'every screen has its id from mutter',
            screens.map(s => s.id).join(', '));
        this._screens = screens;

        this._win = await this._openWindow();
        await this._everyPart();
        await this._noMoveNoSnap();
        await this._screenOff();
        await this._edges();
        await this._movedAway();
        await this._newDragStopsChecks();
        await this._menu();
        await this._offAndOn();
        const on = Main.extensionManager.getUuids()
            .filter(uuid => Main.extensionManager.lookup(uuid)?.state === ExtensionState.ENABLED).sort();
        line(`info extensions on at the end: ${on.join(', ')}`);
    }

    async _steadyScreens() {
        const key = list => JSON.stringify(list.map(s => [s.id, s.geometry, s.workArea]));
        let last = this._kafel.screens.list();
        for (let i = 0; i < 15; i++) {
            await sleep(1000);
            const now = this._kafel.screens.list();
            if (key(now) === key(last) && now.every(s => !s.id.startsWith('screen-')))
                return now;
            last = now;
        }
        line('info the screens did not settle in 15 seconds');
        return last;
    }

    async _openWindow() {
        const launcher = new Gio.SubprocessLauncher({flags: Gio.SubprocessFlags.NONE});
        if (SESSION === 'x11') {
            launcher.setenv('GDK_BACKEND', 'x11', true);
        } else {
            launcher.setenv('GDK_BACKEND', 'wayland', true);
            launcher.setenv('WAYLAND_DISPLAY', 'kafel-test', true);
        }
        this._child = launcher.spawnv(['gjs', '-m', GLib.getenv('KAFEL_TESTWIN')]);
        const win = await waitFor('the test window', () => global.get_window_actors()
            .map(actor => actor.meta_window).find(w => w.get_title() === TITLE));
        await sleep(800);
        win.activate(global.get_current_time());
        // The pointer comes into the window before the first press, as a person's mouse does.
        const f = win.get_frame_rect();
        this._pointer.move(f.x + f.width / 2, f.y + f.height / 2);
        await sleep(500);
        check(true, 'the GTK test window is open', text(win.get_frame_rect()));
        return win;
    }

    // The screen's usable area now, read from mutter. Ubuntu's dock can change it while the test runs,
    // and Kafel splits the area of the moment of the drop.
    _area(screen) {
        const area = plain(global.workspace_manager.get_active_workspace().get_work_area_for_monitor(screen.index));
        if (!this._tiles.sameRect(area, screen.workArea) && !this._areaNoted?.has(screen.index)) {
            (this._areaNoted ??= new Set()).add(screen.index);
            line(`info screen #${screen.index}: the usable area changed from ${text(screen.workArea)} to ${text(area)}`);
        }
        return area;
    }

    _setLayouts(layouts) {
        this._gsettings.set_value('screen-layouts', new GLib.Variant('a{ss}', layouts));
    }

    // Drags the test window by its title bar to `to`, with the mouse button held all the way.
    async _drag(to, {hold = null, settle = 1300} = {}) {
        const win = this._win;
        const f = win.get_frame_rect();
        const from = {x: f.x + 40, y: f.y + 16};
        let began = false;
        const id = global.display.connect('grab-op-begin', (display, window) => {
            if (window === win)
                began = true;
        });
        if (Main.overview.visible) {
            line('info the overview was open; closing it');
            Main.overview.hide();
            await waitFor('the overview to close', () => !Main.overview.visible && !Main.overview.animationInProgress);
        }
        const p = this._pointer;
        p.move(from.x, from.y);
        await sleep(120);
        p.button(true);
        await sleep(120);
        const steps = 24;
        for (let i = 1; i <= steps; i++) {
            p.move(Math.round(from.x + (to.x - from.x) * i / steps), Math.round(from.y + (to.y - from.y) * i / steps));
            await sleep(16);
        }
        await sleep(200);
        const overlay = this._kafel.overlay;
        const lit = overlay.actor.get_children().find(part => part.has_style_class_name('kafel-tile-lit'));
        const seen = {
            litColor: lit ? lit.get_theme_node().get_border_color(St.Side.TOP) : null,
            began,
            target: overlay.target ? {...overlay.target} : null,
            visible: overlay.actor.visible,
            parts: overlay.actor.get_n_children(),
            belowWindow: overlay.actor.get_parent() === global.window_group &&
                global.window_group.get_children().indexOf(overlay.actor) ===
                global.window_group.get_children().indexOf(win.get_compositor_private()) - 1,
        };
        if (hold)
            await hold();
        p.button(false);
        global.display.disconnect(id);
        await sleep(settle);
        return seen;
    }

    async _everyPart() {
        const {LAYOUTS, tilesOf, tileName, frameOf, sameRect, pixelText} = this._tiles;
        for (const screen of this._screens) {
            for (const layout of LAYOUTS) {
                this._setLayouts(layout === 'quarters' ? {} : {[screen.id]: layout});
                await sleep(100);
                for (const tile of tilesOf(layout)) {
                    const want = frameOf(this._area(screen), tile);
                    const name = `screen #${screen.index} ${layout} ${tileName(tile)}`;
                    const shot = tile === tilesOf(layout).at(-1) ? `drag-${MODE}-${screen.index}-${layout}.png` : null;
                    const seen = await this._drag(center(want), {hold: shot ? () => screenshot(shot) : null});
                    check(seen.began, `drag ${name}: GNOME started a window move`);
                    if (tile === tilesOf(layout)[0] && layout === LAYOUTS[0]) {
                        const c = seen.litColor;
                        check(c && c.alpha > 0 && !(c.red > 200 && c.green > 200 && c.blue > 200),
                            `the lit part on screen #${screen.index} has a colour: ${c ? hex(c) : 'none'}`);
                    }
                    check(seen.visible && seen.target?.layout === layout && seen.target?.tile === tile &&
                        seen.parts === tilesOf(layout).length && seen.belowWindow,
                    `overlay ${name}: ${seen.parts} parts, lit ${seen.target ? tileName(seen.target.tile) : 'none'}, ${seen.target ? pixelText(seen.target.pixels) : ''}`,
                    `visible ${seen.visible}, layout ${seen.target?.layout}, under the window ${seen.belowWindow}`);
                    const got = plain(this._win.get_frame_rect());
                    const now = frameOf(this._area(screen), tile);
                    check(sameRect(got, now), `snap ${name}: ${text(got)}`, `want ${text(now)}`);
                }
            }
        }
        this._setLayouts({});
    }

    async _noMoveNoSnap() {
        const win = this._win;
        const [screen] = this._screens;
        win.move_resize_frame(true, screen.workArea.x + 301, screen.workArea.y + 203, 480, 320);
        await sleep(400);
        const before = plain(win.get_frame_rect());
        const lastSnap = this._kafel.drag.lastSnap;
        await this._pointer.click(before.x + 40, before.y + 16);
        await sleep(1300);
        const after = plain(win.get_frame_rect());
        check(this._tiles.sameRect(before, after) && this._kafel.drag.lastSnap === lastSnap,
            'a click on the title bar without a move does not snap', `before ${text(before)}, after ${text(after)}`);
    }

    async _screenOff() {
        const {frameOf, sameRect} = this._tiles;
        const [screen, other] = this._screens;
        this._gsettings.set_strv('screens-off', [screen.id]);
        await sleep(100);
        const want = frameOf(this._area(screen), 'bottomLeft');
        const seen = await this._drag(center(want));
        const got = plain(this._win.get_frame_rect());
        check(!seen.visible && !seen.target && !sameRect(got, want),
            `a screen that is off: no overlay, no snap (${text(got)})`, `overlay ${seen.visible}`);
        if (other) {
            const wantOther = frameOf(this._area(other), 'topRight');
            await this._drag(center(wantOther));
            check(sameRect(plain(this._win.get_frame_rect()), wantOther), 'the other screen still snaps',
                text(this._win.get_frame_rect()));
        }
        this._gsettings.set_strv('screens-off', []);
        await sleep(100);
        if (!other) {
            const again = frameOf(this._area(screen), 'topRight');
            await this._drag(center(again));
            check(sameRect(plain(this._win.get_frame_rect()), again), 'the screen snaps again when it is on',
                text(this._win.get_frame_rect()));
        }
    }

    // GNOME's own edge tiling also acts on drops at a screen edge: maximize at the top edge, a half at
    // the left and right edge. Kafel must win.
    async _edges() {
        const {frameOf, sameRect} = this._tiles;
        const [screen] = this._screens;
        const g = screen.geometry;
        const cases = [
            {name: 'top edge', to: {x: g.x + Math.floor(g.width / 4), y: g.y}, tile: 'topLeft'},
            {name: 'left edge', to: {x: g.x, y: g.y + Math.floor(g.height * 3 / 4)}, tile: 'bottomLeft'},
            {name: 'right edge', to: {x: g.x + g.width - 1, y: g.y + Math.floor(g.height / 3)}, tile: 'topRight'},
        ];
        for (const c of cases) {
            const want = frameOf(this._area(screen), c.tile);
            await this._drag(c.to, {settle: 1800});
            const got = plain(this._win.get_frame_rect());
            check(sameRect(got, want) && !maximized(this._win),
                `a drop at the ${c.name} ends in the ${c.tile} part: ${text(got)}`,
                `want ${text(want)}, maximized ${this._win.get_maximized()}`);
        }
    }

    async _movedAway() {
        const {frameOf, sameRect} = this._tiles;
        const [screen] = this._screens;
        const want = frameOf(this._area(screen), 'bottomRight');
        await this._drag({x: want.x + 100, y: want.y + 100}, {settle: 100});
        this._win.move_frame(true, want.x + 37, want.y + 23);
        await sleep(1300);
        const got = plain(this._win.get_frame_rect());
        check(sameRect(got, want), 'a window moved away right after the drop goes back', `got ${text(got)}, want ${text(want)}`);
    }

    async _newDragStopsChecks() {
        const {frameOf, sameRect} = this._tiles;
        const [screen, other = screen] = this._screens;
        const first = frameOf(this._area(screen), 'topRight');
        const second = frameOf(this._area(other), 'bottomLeft');
        await this._drag({x: first.x + 50, y: first.y + 50}, {settle: 80});
        await this._drag({x: second.x + 50, y: second.y + 50}, {settle: 2000});
        const got = plain(this._win.get_frame_rect());
        check(sameRect(got, second), 'a new drag right after a drop wins over the checks of that drop',
            `got ${text(got)}, want ${text(second)}`);
    }

    async _menu() {
        const indicator = Main.panel.statusArea[KAFEL];
        if (!check(!!indicator, 'the top bar has the Kafel button'))
            return;
        const p = this._pointer;
        await p.clickActor(indicator);
        await waitFor('the menu to open', () => indicator.menu.isOpen, 3000).catch(() => null);
        if (!check(indicator.menu.isOpen, 'a click on the Kafel button opens its menu'))
            return;
        await sleep(400);
        check(indicator.rows.length === this._screens.length &&
            indicator.rows.every((row, i) => row.label.text.includes(this._screens[i].detail) && row.isOn && row.layout === 'quarters'),
        `the menu has one row per screen: ${indicator.rows.map(r => `"${r.label.text}"`).join(', ')}`);

        const row = indicator.rows[indicator.rows.length - 1];
        await p.clickActor(row.buttons.get('halves'));
        const layouts = () => this._gsettings.get_value('screen-layouts').deepUnpack();
        check(layouts()[row.screenId] === 'halves' && row.layout === 'halves' && row.isOn && indicator.menu.isOpen,
            'a click on the 2-halves icon sets 2 halves; the switch stays on; the menu stays open',
            `saved ${JSON.stringify(layouts())}, on ${row.isOn}, open ${indicator.menu.isOpen}`);
        check(row.buttons.size === 3, 'the picker has 3 icons', `${row.buttons.size}`);
        await p.clickActor(row.buttons.get('columns'));
        check(layouts()[row.screenId] === 'columns' && row.layout === 'columns' && !row.buttons.get('halves').checked &&
            row.buttons.get('columns').checked && row.isOn && indicator.menu.isOpen,
        'a click on the left-and-right icon sets 2 halves side by side; the menu stays open',
        `saved ${JSON.stringify(layouts())}, on ${row.isOn}, open ${indicator.menu.isOpen}`);
        const box = indicator.menu.actor;
        const [x, y] = box.get_transformed_position();
        const [width, height] = box.get_transformed_size();
        await screenshot(`menu-${MODE}.png`, {x: Math.floor(x), y: Math.floor(y), width: Math.ceil(width), height: Math.ceil(height)});

        await p.clickActor(row.label);
        const off = () => this._gsettings.get_strv('screens-off');
        check(!row.isOn && off().includes(row.screenId) && indicator.menu.isOpen &&
            !row.buttons.get('quarters').reactive && row.picker.opacity < 255,
        'a click on the row name turns the screen off, dims its picker; the menu stays open',
        `on ${row.isOn}, saved ${JSON.stringify(off())}, open ${indicator.menu.isOpen}`);

        await p.clickActor(row.switch);
        check(row.isOn && !off().includes(row.screenId) && indicator.menu.isOpen && row.buttons.get('quarters').reactive,
            'a click on the switch turns it back on; the menu stays open', `on ${row.isOn}, saved ${JSON.stringify(off())}`);

        await p.clickActor(row.buttons.get('quarters'));
        check(row.layout === 'quarters' && JSON.stringify(layouts()) === '{}' && row.isOn,
            'a click on the 4-quarters icon sets 4 quarters, and Kafel saves nothing for the default',
            `saved ${JSON.stringify(layouts())}, on ${row.isOn}`);

        // A click outside closes the menu.
        const [screen] = this._screens;
        await p.click(screen.workArea.x + screen.workArea.width - 20, screen.workArea.y + screen.workArea.height - 20);
        check(!indicator.menu.isOpen, 'a click outside closes the menu');
    }

    async _offAndOn() {
        const manager = Main.extensionManager;
        manager.disableExtension(KAFEL);
        await sleep(300);
        const leftovers = global.window_group.get_children().filter(a => a.name === 'kafel-overlay').length;
        check(!Main.panel.statusArea[KAFEL] && leftovers === 0, 'turning Kafel off removes its button and overlay',
            `button ${!!Main.panel.statusArea[KAFEL]}, overlays ${leftovers}`);
        manager.enableExtension(KAFEL);
        await sleep(500);
        const ext = manager.lookup(KAFEL);
        this._kafel = ext.stateObj;
        const {frameOf, sameRect} = this._tiles;
        const [screen] = this._screens;
        const want = frameOf(this._area(screen), 'topLeft');
        await this._drag({x: want.x + 60, y: want.y + 60});
        check(ext.state === ExtensionState.ENABLED && sameRect(plain(this._win.get_frame_rect()), want),
            'after Kafel is turned on again, a drag snaps', text(this._win.get_frame_rect()));
    }
}

function init() {
    return new KafelSelfTest();
}

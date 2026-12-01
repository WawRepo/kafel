'use strict';

const {Gio, Meta} = imports.gi;
const Main = imports.ui.main;
const Me = imports.misc.extensionUtils.getCurrentExtension();
const {pixelRatio, pixelText, screenId} = Me.imports.tiles;

const DISPLAY_CONFIG = 'org.gnome.Mutter.DisplayConfig';

/**
 * The attached screens: id, name, place on the desktop, usable area (below the top bar, beside the
 * dock) and real pixels. GNOME 42 gives a screen's maker, model, serial number and modes only on
 * mutter's D-Bus service (org.gnome.Mutter.DisplayConfig, in this same process), so Kafel reads them
 * when the service comes and each time the screens change. At login GNOME 42 turns Kafel on before
 * mutter has its service name, so Kafel waits for the name.
 */
var Screens = class Screens {
    constructor() {
        /** The monitors from D-Bus: {connector, vendor, product, serial, name, mode}. */
        this._monitors = [];
        this._cancellable = null;
        Main.layoutManager.connectObject('monitors-changed', () => this._read(), this);
        this._watch = Gio.bus_watch_name(Gio.BusType.SESSION, DISPLAY_CONFIG, Gio.BusNameWatcherFlags.NONE,
            () => this._read(), null);
    }

    destroy() {
        Gio.bus_unwatch_name(this._watch);
        Main.layoutManager.disconnectObject(this);
        this._cancellable?.cancel();
        this._cancellable = null;
    }

    _read() {
        this._cancellable?.cancel();
        const cancellable = new Gio.Cancellable();
        this._cancellable = cancellable;
        Gio.DBus.session.call(DISPLAY_CONFIG, '/org/gnome/Mutter/DisplayConfig',
            'org.gnome.Mutter.DisplayConfig', 'GetCurrentState', null, null, Gio.DBusCallFlags.NONE, 5000,
            cancellable, (bus, result) => {
                try {
                    const [, monitors] = bus.call_finish(result).deepUnpack();
                    this._monitors = monitors.map(([[connector, vendor, product, serial], modes, props]) => {
                        const current = modes.find(mode => mode[6]['is-current']?.unpack());
                        return {
                            connector,
                            vendor,
                            product,
                            serial,
                            name: props['display-name']?.unpack() ?? '',
                            mode: current ? {width: current[1], height: current[2]} : null,
                        };
                    });
                } catch (e) {
                    if (!e.matches?.(Gio.IOErrorEnum, Gio.IOErrorEnum.CANCELLED))
                        log(`Kafel: could not read the screens: ${e.message}`);
                }
            });
    }

    /** The screens, the primary screen first. */
    list() {
        const manager = Meta.MonitorManager.get();
        const workspace = global.workspace_manager.get_active_workspace();
        const primary = global.display.get_primary_monitor();
        // Mirrored screens share one monitor number; the first one names it.
        const byIndex = new Map();
        for (const monitor of this._monitors) {
            const index = manager.get_monitor_for_connector(monitor.connector);
            if (index >= 0 && !byIndex.has(index))
                byIndex.set(index, monitor);
        }
        const screens = [];
        for (let index = 0; index < global.display.get_n_monitors(); index++) {
            const geometry = plain(global.display.get_monitor_geometry(index));
            // A screen that came a moment ago, before its D-Bus answer, gets a stand-in name.
            const monitor = byIndex.get(index) ??
                {connector: `screen-${index + 1}`, vendor: '', product: '', serial: '', name: '', mode: null};
            const ratio = pixelRatio(monitor.mode, geometry);
            screens.push({
                index,
                id: screenId(monitor),
                name: monitor.name || monitor.connector,
                detail: pixelText(monitor.mode ?? {
                    width: Math.round(geometry.width * ratio),
                    height: Math.round(geometry.height * ratio),
                }),
                geometry,
                workArea: plain(workspace.get_work_area_for_monitor(index)),
                pixelRatio: ratio,
            });
        }
        return screens.sort((a, b) => (b.index === primary) - (a.index === primary) || a.index - b.index);
    }
};

function plain(rect) {
    return {x: rect.x, y: rect.y, width: rect.width, height: rect.height};
}

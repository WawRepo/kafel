import Gio from 'gi://Gio';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';

import {pixelRatio, pixelText, screenId} from './tiles.js';

const DISPLAY_CONFIG = 'org.gnome.Mutter.DisplayConfig';

/**
 * The attached screens: id, name, place on the desktop, usable area (below the top bar, beside the
 * dock) and real pixels.
 *
 * Mutter gives the current modes (real pixels) only on its D-Bus service (org.gnome.Mutter.DisplayConfig,
 * in this same process). GNOME 49 and newer also give each screen's maker, model and serial number
 * directly; GNOME 46 to 48 give them only on D-Bus too. Kafel reads D-Bus when the service comes
 * (it can come after Kafel at login) and each time the screens change.
 */
export class Screens {
    constructor() {
        /** Connector name to {vendor, product, serial, name, mode}, from D-Bus. */
        this._monitors = new Map();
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
                    const read = new Map();
                    for (const [[connector, vendor, product, serial], modes, props] of monitors) {
                        const current = modes.find(mode => mode[6]['is-current']?.unpack());
                        read.set(connector, {
                            vendor,
                            product,
                            serial,
                            name: props['display-name']?.unpack() ?? '',
                            mode: current ? {width: current[1], height: current[2]} : null,
                        });
                    }
                    this._monitors = read;
                } catch (e) {
                    if (!e.matches?.(Gio.IOErrorEnum, Gio.IOErrorEnum.CANCELLED))
                        console.warn(`Kafel: could not read the screens: ${e.message}`);
                }
            });
    }

    /** The screens, the primary screen first. */
    list() {
        const workspace = global.workspace_manager.get_active_workspace();
        const primary = global.display.get_primary_monitor();
        const screens = [];
        for (const {index, connector, vendor, product, serial, name} of this._numbered()) {
            const geometry = plain(global.display.get_monitor_geometry(index));
            const mode = this._monitors.get(connector)?.mode;
            const ratio = pixelRatio(mode, geometry);
            screens.push({
                index,
                id: screenId({connector, vendor, product, serial}),
                name: name || connector,
                detail: pixelText(mode ?? {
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

    // Each screen's number and the monitor that names it. Mirrored screens share one number; the
    // first monitor names it.
    _numbered() {
        const manager = global.backend.get_monitor_manager();
        if (manager.get_logical_monitors) { // GNOME 49 and newer
            return manager.get_logical_monitors().map(logical => {
                const monitor = logical.get_monitors()[0];
                return monitor && {
                    index: logical.get_number(),
                    connector: monitor.get_connector(),
                    vendor: monitor.get_vendor(),
                    product: monitor.get_product(),
                    serial: monitor.get_serial(),
                    name: monitor.get_display_name(),
                };
            }).filter(Boolean);
        }
        const byIndex = new Map();
        for (const [connector, monitor] of this._monitors) {
            const index = manager.get_monitor_for_connector(connector);
            if (index >= 0 && !byIndex.has(index))
                byIndex.set(index, {index, connector, ...monitor});
        }
        const numbered = [];
        for (let index = 0; index < global.display.get_n_monitors(); index++) {
            // A screen that came a moment ago, before its D-Bus answer, gets a stand-in name.
            numbered.push(byIndex.get(index) ??
                {index, connector: `screen-${index + 1}`, vendor: '', product: '', serial: '', name: ''});
        }
        return numbered;
    }
}

function plain(rect) {
    return {x: rect.x, y: rect.y, width: rect.width, height: rect.height};
}

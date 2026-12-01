import Gio from 'gi://Gio';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';

import {pixelRatio, pixelText, screenId} from './tiles.js';

/**
 * The attached screens, read from mutter: id, name, place on the desktop, usable area (below the top
 * bar, beside the dock) and real pixels.
 */
export class Screens {
    constructor() {
        // Connector name to the current mode's size in real pixels. Mutter gives the modes only on its
        // D-Bus service (org.gnome.Mutter.DisplayConfig, in this same process).
        this._modes = new Map();
        this._cancellable = null;
        Main.layoutManager.connectObject('monitors-changed', () => this._readModes(), this);
        this._readModes();
    }

    destroy() {
        Main.layoutManager.disconnectObject(this);
        this._cancellable?.cancel();
        this._cancellable = null;
    }

    _readModes() {
        this._cancellable?.cancel();
        const cancellable = new Gio.Cancellable();
        this._cancellable = cancellable;
        Gio.DBus.session.call('org.gnome.Mutter.DisplayConfig', '/org/gnome/Mutter/DisplayConfig',
            'org.gnome.Mutter.DisplayConfig', 'GetCurrentState', null, null, Gio.DBusCallFlags.NONE, 5000,
            cancellable, (bus, result) => {
                try {
                    const [, monitors] = bus.call_finish(result).deepUnpack();
                    const modes = new Map();
                    for (const [[connector], monitorModes] of monitors) {
                        const current = monitorModes.find(mode => mode[6]['is-current']?.unpack());
                        if (current)
                            modes.set(connector, {width: current[1], height: current[2]});
                    }
                    this._modes = modes;
                } catch (e) {
                    if (!e.matches?.(Gio.IOErrorEnum, Gio.IOErrorEnum.CANCELLED))
                        console.warn(`Kafel: could not read the screen modes: ${e.message}`);
                }
            });
    }

    /** The screens, the primary screen first. */
    list() {
        const manager = global.backend.get_monitor_manager();
        const workspace = global.workspace_manager.get_active_workspace();
        const primary = global.display.get_primary_monitor();
        const screens = [];
        for (const logical of manager.get_logical_monitors()) {
            // Mirrored screens share one logical monitor; the first one names it.
            const monitor = logical.get_monitors()[0];
            if (!monitor)
                continue;
            const index = logical.get_number();
            const geometry = plain(global.display.get_monitor_geometry(index));
            const connector = monitor.get_connector();
            const mode = this._modes.get(connector);
            const ratio = pixelRatio(mode, geometry);
            screens.push({
                index,
                id: screenId({
                    connector,
                    vendor: monitor.get_vendor(),
                    product: monitor.get_product(),
                    serial: monitor.get_serial(),
                }),
                name: monitor.get_display_name() || connector,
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
}

function plain(rect) {
    return {x: rect.x, y: rect.y, width: rect.width, height: rect.height};
}

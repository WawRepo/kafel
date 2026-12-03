// Kafel for GNOME: each screen splits into 4 quarters or 2 halves (top and bottom, or left and right).
// Drag a window and Kafel draws the parts of the screen under the pointer; drop it and the window
// fills the lit part.
//
// No network, no telemetry. Kafel writes only its own 2 settings (org.gnome.shell.extensions.kafel):
// the screens that are off, and the screens set to 2 halves (top and bottom, or left and right).

import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

import {DragController} from './drag.js';
import {Indicator} from './menu.js';
import {Overlay} from './overlay.js';
import {Screens} from './screens.js';
import {Layout, ScreenSettings} from './tiles.js';

export default class KafelExtension extends Extension {
    enable() {
        this._gsettings = this.getSettings();
        this.settings = new ScreenSettings();
        this._load();
        this._gsettings.connectObject('changed', () => this._load(), this);

        const icon = name => Gio.FileIcon.new(this.dir.get_child('icons').get_child(`${name}-symbolic.svg`));
        this.screens = new Screens();
        this.overlay = new Overlay();
        this.drag = new DragController({screens: this.screens, settings: this.settings, overlay: this.overlay});
        this.indicator = new Indicator({
            screens: this.screens,
            settings: this.settings,
            icons: {
                kafel: icon('kafel'),
                [Layout.QUARTERS]: icon('kafel-quarters'),
                [Layout.HALVES]: icon('kafel-halves'),
                [Layout.COLUMNS]: icon('kafel-columns'),
            },
            onChange: () => this._save(),
        });
        Main.panel.addToStatusArea(this.uuid, this.indicator);
    }

    disable() {
        this.indicator?.destroy();
        this.drag?.destroy();
        this.overlay?.destroy();
        this.screens?.destroy();
        this._gsettings?.disconnectObject(this);
        this.indicator = this.drag = this.overlay = this.screens = this.settings = this._gsettings = null;
    }

    _load() {
        const fresh = new ScreenSettings({
            off: this._gsettings.get_strv('screens-off'),
            layouts: this._gsettings.get_value('screen-layouts').deepUnpack(),
        });
        // Keep the same object: the drag controller and the menu hold it.
        Object.assign(this.settings, fresh);
    }

    _save() {
        this._gsettings.set_strv('screens-off', this.settings.savedOff);
        this._gsettings.set_value('screen-layouts', new GLib.Variant('a{ss}', this.settings.savedLayouts));
    }
}

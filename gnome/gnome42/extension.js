// Kafel for GNOME 42 (Ubuntu 22.04): each screen splits into 4 quarters or 2 halves (top and bottom,
// or left and right). Drag a window and Kafel draws the parts of the screen under the pointer; drop it
// and the window fills the lit part. The same behaviour as the GNOME 50 extension
// (gnome/kafel@wawrepo), written in the module style GNOME 42 loads (imports, init). gnome/pack.sh
// adds the shared tiles.js.
//
// No network, no telemetry. Kafel writes only its own 2 settings (org.gnome.shell.extensions.kafel):
// the screens that are off, and the screens set to 2 halves (top and bottom, or left and right).
'use strict';

const {Gio, GLib} = imports.gi;
const Main = imports.ui.main;
const ExtensionUtils = imports.misc.extensionUtils;
const Me = ExtensionUtils.getCurrentExtension();

const {DragController} = Me.imports.drag;
const {Indicator} = Me.imports.menu;
const {Overlay} = Me.imports.overlay;
const {Screens} = Me.imports.screens;
const {Layout, ScreenSettings} = Me.imports.tiles;

class KafelExtension {
    constructor(uuid) {
        this.uuid = uuid;
    }

    enable() {
        this._gsettings = ExtensionUtils.getSettings();
        this.settings = new ScreenSettings();
        this._load();
        this._gsettings.connectObject('changed', () => this._load(), this);

        const icon = name => Gio.FileIcon.new(Me.dir.get_child('icons').get_child(`${name}-symbolic.svg`));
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

function init(meta) {
    return new KafelExtension(meta.uuid);
}

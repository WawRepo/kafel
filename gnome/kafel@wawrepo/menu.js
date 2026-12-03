import Clutter from 'gi://Clutter';
import GLib from 'gi://GLib';
import GObject from 'gi://GObject';
import St from 'gi://St';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import * as PopupMenu from 'resource:///org/gnome/shell/ui/popupMenu.js';
import {PACKAGE_VERSION} from 'resource:///org/gnome/shell/misc/config.js';

import {LAYOUTS, Layout} from './tiles.js';

// Before GNOME 47 (no -st-accent-color), the picked layout is GNOME's blue.
const PICKED_STYLE = parseInt(PACKAGE_VERSION, 10) < 47 ? 'background-color: #3584e4; color: #ffffff;' : null;

const LAYOUT_NAMES = {
    [Layout.QUARTERS]: '4 quarters',
    [Layout.HALVES]: '2 halves: top and bottom',
    [Layout.COLUMNS]: '2 halves: left and right',
};

/**
 * A menu row for one screen: its name, its pixels in grey, a layout picker (4 quarters, 2 halves top
 * and bottom, or 2 halves left and right)
 * and an on/off switch. A click on the switch or anywhere on the row outside the picker flips the
 * switch, and the menu stays open. While the screen is off, its picker is dimmed.
 */
export const ScreenRow = GObject.registerClass(
class KafelScreenRow extends PopupMenu.PopupBaseMenuItem {
    _init(screen, {isOn, layout, icons, onSwitch, onLayout}) {
        super._init({style_class: 'kafel-row'});
        this.screenId = screen.id;
        this._layout = layout;
        this._onSwitch = onSwitch;
        this._onLayout = onLayout;

        this.label = new St.Label({y_align: Clutter.ActorAlign.CENTER, x_expand: true});
        this.label.clutter_text.set_markup(
            `${GLib.markup_escape_text(screen.name, -1)}  <span alpha="55%">${GLib.markup_escape_text(screen.detail, -1)}</span>`);
        this.add_child(this.label);
        this.label_actor = this.label;

        this.picker = new St.BoxLayout({style_class: 'kafel-picker', y_align: Clutter.ActorAlign.CENTER});
        this.buttons = new Map();
        for (const choice of LAYOUTS) {
            const button = new St.Button({
                style_class: 'kafel-picker-button',
                can_focus: true,
                accessible_name: `${LAYOUT_NAMES[choice]} for ${screen.name}`,
                child: new St.Icon({gicon: icons[choice], icon_size: 16}),
            });
            button.connect('clicked', () => this.pick(choice));
            this.picker.add_child(button);
            this.buttons.set(choice, button);
        }
        this.add_child(this.picker);

        this.switch = new PopupMenu.Switch(isOn);
        this.switch.accessible_name = screen.name;
        this.switch.connect('notify::state', () => this._switched());
        this.add_child(this.switch);
        this._sync();
    }

    // A click or Enter on the row. The menu stays open (no 'activate' signal), so the person can flip
    // several switches.
    activate(_event) {
        this.flip();
    }

    flip() {
        this.switch.toggle();
    }

    /** Picks a layout, as a click on its icon does. */
    pick(layout) {
        if (!this.switch.state || layout === this._layout)
            return;
        this._layout = layout;
        this._sync();
        this._onLayout(layout);
    }

    get layout() {
        return this._layout;
    }

    get isOn() {
        return this.switch.state;
    }

    _switched() {
        this._sync();
        this._onSwitch(this.switch.state);
    }

    _sync() {
        const on = this.switch.state;
        for (const [choice, button] of this.buttons) {
            button.checked = choice === this._layout;
            button.style = button.checked ? PICKED_STYLE : null;
            button.reactive = on;
            button.can_focus = on;
        }
        this.picker.opacity = on ? 255 : 100;
    }
});

/** The top bar button (four tiles) and its menu: one row per attached screen. */
export const Indicator = GObject.registerClass(
class KafelIndicator extends PanelMenu.Button {
    _init({screens, settings, icons, onChange}) {
        super._init(0.5, 'Kafel');
        this._screens = screens;
        this._settings = settings;
        this._icons = icons;
        this._onChange = onChange;
        this.rows = [];
        this.add_child(new St.Icon({gicon: icons.kafel, style_class: 'system-status-icon'}));
        // The menu is built each time it opens, so it lists the screens attached now.
        this.menu.connect('open-state-changed', (menu, open) => {
            if (open)
                this.rebuild();
        });
        this.rebuild();
    }

    rebuild() {
        this.menu.removeAll();
        this.rows = [];
        const header = new PopupMenu.PopupMenuItem('Kafel is on for', {reactive: false, can_focus: false});
        header.label.add_style_class_name('kafel-header');
        this.menu.addMenuItem(header);
        for (const screen of this._screens.list()) {
            const row = new ScreenRow(screen, {
                isOn: this._settings.isOn(screen.id),
                layout: this._settings.layoutOf(screen.id),
                icons: this._icons,
                onSwitch: on => {
                    this._settings.setOn(screen.id, on);
                    this._onChange();
                },
                onLayout: layout => {
                    this._settings.setLayout(screen.id, layout);
                    this._onChange();
                },
            });
            this.menu.addMenuItem(row);
            this.rows.push(row);
        }
    }
});

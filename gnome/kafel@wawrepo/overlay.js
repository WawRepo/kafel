import Clutter from 'gi://Clutter';
import St from 'gi://St';
import {PACKAGE_VERSION} from 'resource:///org/gnome/shell/misc/config.js';

import {framesOf, insetRect, pixelText} from './tiles.js';

const INSET = 8;
// The person's accent colour came to GNOME's style sheets in GNOME 47 (-st-accent-color). Before
// it, the lit part is GNOME's blue.
const LIT_STYLE = parseInt(PACKAGE_VERSION, 10) < 47
    ? 'border-color: #3584e4; background-color: rgba(53, 132, 228, 0.3);' : null;

/**
 * The parts of one screen's usable area, drawn while a window is dragged: the part the window will
 * fill is lit and shows its size in pixels. It sits right under the dragged window and never takes a
 * click.
 */
export class Overlay {
    constructor() {
        this._actor = new St.Widget({name: 'kafel-overlay', reactive: false, visible: false});
        global.window_group.add_child(this._actor);
        /** The target drawn now, or null. The self-test reads it. */
        this.target = null;
    }

    get actor() {
        return this._actor;
    }

    show(target, windowActor) {
        if (windowActor?.get_parent() === global.window_group)
            global.window_group.set_child_below_sibling(this._actor, windowActor);
        else
            global.window_group.set_child_above_sibling(this._actor, null);

        if (!sameTarget(this.target, target)) {
            this.target = target;
            this._draw(target);
        }
        this._actor.show();
    }

    hide() {
        this.target = null;
        this._actor.hide();
        this._actor.destroy_all_children();
    }

    destroy() {
        this._actor.destroy();
        this._actor = null;
    }

    _draw(target) {
        const {area} = target;
        this._actor.destroy_all_children();
        this._actor.set_position(area.x, area.y);
        this._actor.set_size(area.width, area.height);
        for (const {tile, frame} of framesOf(area, target.layout)) {
            const lit = tile === target.tile;
            const box = insetRect({x: frame.x - area.x, y: frame.y - area.y, width: frame.width, height: frame.height}, INSET);
            const part = new St.Widget({
                style_class: lit ? 'kafel-tile kafel-tile-lit' : 'kafel-tile',
                style: lit ? LIT_STYLE : null,
                x: box.x,
                y: box.y,
                width: Math.max(0, box.width),
                height: Math.max(0, box.height),
                layout_manager: new Clutter.BinLayout(),
            });
            if (lit) {
                part.add_child(new St.Label({
                    text: pixelText(target.pixels),
                    style_class: 'kafel-size',
                    style: `font-size: ${Math.round(Math.min(56, frame.height / 10))}px;`,
                    x_align: Clutter.ActorAlign.CENTER,
                    y_align: Clutter.ActorAlign.CENTER,
                    x_expand: true,
                    y_expand: true,
                }));
            }
            this._actor.add_child(part);
        }
    }
}

function sameTarget(a, b) {
    return a && b && a.screenId === b.screenId && a.layout === b.layout && a.tile === b.tile &&
        a.area.x === b.area.x && a.area.y === b.area.y && a.area.width === b.area.width &&
        a.area.height === b.area.height && a.pixels.width === b.pixels.width && a.pixels.height === b.pixels.height;
}

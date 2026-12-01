import GLib from 'gi://GLib';
import Meta from 'gi://Meta';
import {PACKAGE_VERSION} from 'resource:///org/gnome/shell/misc/config.js';

import {planSnap, sameRect} from './tiles.js';

const SHELL_MAJOR = parseInt(PACKAGE_VERSION, 10);

// Mutter adds this flag to a move with the window-move modifier held (META_GRAB_OP_WINDOW_FLAG_UNCONSTRAINED).
const UNCONSTRAINED = 1024;
// After a drop, Kafel looks again at these times. When the app, GNOME's edge tiling or another
// extension moved the window away, Kafel puts it back.
const RECHECK_MS = [250, 600, 1000];
const POLL_MS = 16;

/**
 * Watches window moves with the mouse. While one lasts, it draws the parts of the screen under the
 * pointer; on drop, the window fills the lit part. A press that does not move the window is not a
 * drag. Keyboard moves, dialogs, full-screen windows and windows that cannot move are left alone.
 */
export class DragController {
    constructor({screens, settings, overlay}) {
        this._screens = screens;
        this._settings = settings;
        this._overlay = overlay;
        this._drag = null;
        this._snaps = 0;
        this._timers = new Set();
        /** The last drop that snapped: {window, frame}. The self-test reads it. */
        this.lastSnap = null;
        global.display.connectObject(
            'grab-op-begin', (display, window, op) => this._begin(window, op),
            'grab-op-end', (display, window) => this._end(window),
            this);
    }

    destroy() {
        global.display.disconnectObject(this);
        this._stop();
        for (const id of this._timers)
            GLib.Source.remove(id);
        this._timers.clear();
    }

    _begin(window, op) {
        this._stop();
        if (!window || (op & ~UNCONSTRAINED) !== Meta.GrabOp.MOVING || !snappable(window))
            return;
        const start = window.get_frame_rect();
        const drag = {window, start: {x: start.x, y: start.y}, moved: false, target: null, poll: 0};
        this._drag = drag;
        this._snaps++; // a new drag stops the checks of the last drop
        window.connectObject('position-changed', () => this._update(), this);
        drag.poll = GLib.timeout_add(GLib.PRIORITY_DEFAULT, POLL_MS, () => {
            this._update();
            return GLib.SOURCE_CONTINUE;
        });
    }

    _update() {
        const drag = this._drag;
        if (!drag)
            return;
        if (!drag.moved) {
            const now = drag.window.get_frame_rect();
            drag.moved = now.x !== drag.start.x || now.y !== drag.start.y;
            if (!drag.moved)
                return;
        }
        drag.target = this._plan();
        if (drag.target)
            this._overlay.show(drag.target, drag.window.get_compositor_private());
        else
            this._overlay.hide();
    }

    _plan() {
        const [x, y] = global.get_pointer();
        return planSnap({
            pointer: {x, y},
            screens: this._screens.list(),
            isOn: id => this._settings.isOn(id),
            layoutOf: id => this._settings.layoutOf(id),
        });
    }

    _end(window) {
        const drag = this._drag;
        if (!drag || drag.window !== window)
            return;
        this._update();
        this._stop();
        if (drag.moved && drag.target)
            this._snap(window, drag.target.frame);
    }

    _stop() {
        const drag = this._drag;
        if (!drag)
            return;
        this._drag = null;
        if (drag.poll)
            GLib.Source.remove(drag.poll);
        drag.window.disconnectObject(this);
        this._overlay.hide();
    }

    _snap(window, frame) {
        const snap = ++this._snaps;
        this.lastSnap = {window, frame};
        place(window, frame);
        for (const ms of RECHECK_MS) {
            const id = GLib.timeout_add(GLib.PRIORITY_DEFAULT, ms, () => {
                this._timers.delete(id);
                if (snap === this._snaps && window.get_compositor_private() && !sameRect(window.get_frame_rect(), frame))
                    place(window, frame);
                return GLib.SOURCE_REMOVE;
            });
            this._timers.add(id);
        }
    }
}

function snappable(window) {
    return window.get_window_type() === Meta.WindowType.NORMAL && !window.is_fullscreen() &&
        !window.minimized && window.allows_move();
}

// Fills the frame. A maximized or edge-tiled window is first set free (GNOME 48 and older name the
// directions to free). Some apps (terminals) move only when the move comes before the resize.
function place(window, frame) {
    if (window.maximizedHorizontally || window.maximizedVertically) {
        if (SHELL_MAJOR >= 49)
            window.unmaximize();
        else
            window.unmaximize(Meta.MaximizeFlags.BOTH);
    }
    window.move_frame(true, frame.x, frame.y);
    window.move_resize_frame(true, frame.x, frame.y, frame.width, frame.height);
}

// Kafel's layout math and settings, in plain JavaScript with no GNOME imports, so the unit tests run
// it with gjs alone (gnome/tests/tiles-test.js). The same rules as KafelCore on macOS.
//
// Coordinates are GNOME Shell's stage coordinates: logical pixels, origin at the top left of the
// whole desktop, y grows down. A rectangle is {x, y, width, height}.

/** How a screen splits. The person picks it per screen in the menu. */
export const Layout = Object.freeze({
    /** 4 equal quarters: 2 columns and 2 rows. The default. */
    QUARTERS: 'quarters',
    /** 2 halves, one above the other: top and bottom, each the full width. */
    HALVES: 'halves',
    /** 2 halves side by side: left and right, each the full height. */
    COLUMNS: 'columns',
});

/** The layouts in the menu's picker order. */
export const LAYOUTS = Object.freeze([Layout.QUARTERS, Layout.HALVES, Layout.COLUMNS]);

/** One part of a screen. */
export const Tile = Object.freeze({
    TOP_LEFT: 'topLeft',
    TOP_RIGHT: 'topRight',
    BOTTOM_LEFT: 'bottomLeft',
    BOTTOM_RIGHT: 'bottomRight',
    TOP: 'top',
    BOTTOM: 'bottom',
    LEFT: 'left',
    RIGHT: 'right',
});

const TILE_NAMES = Object.freeze({
    topLeft: 'top left',
    topRight: 'top right',
    bottomLeft: 'bottom left',
    bottomRight: 'bottom right',
    top: 'top half',
    bottom: 'bottom half',
    left: 'left half',
    right: 'right half',
});

export function tileName(tile) {
    return TILE_NAMES[tile] ?? String(tile);
}

export function isLayout(name) {
    return LAYOUTS.includes(name);
}

/** The parts of a layout, in reading order. */
export function tilesOf(layout) {
    switch (layout) {
    case Layout.HALVES: return [Tile.TOP, Tile.BOTTOM];
    case Layout.COLUMNS: return [Tile.LEFT, Tile.RIGHT];
    default: return [Tile.TOP_LEFT, Tile.TOP_RIGHT, Tile.BOTTOM_LEFT, Tile.BOTTOM_RIGHT];
    }
}

// Whole pixels. When a side has an odd length, the right column and the top row get the extra pixel.
// All layouts use the same split lines, so the top half is as high as a top quarter and the left half
// is as wide as a left quarter.
function splits(area) {
    const leftWidth = Math.floor(area.width / 2);
    const bottomHeight = Math.floor(area.height / 2);
    return {
        splitX: area.x + leftWidth,
        splitY: area.y + area.height - bottomHeight,
        leftWidth,
        rightWidth: area.width - leftWidth,
        topHeight: area.height - bottomHeight,
        bottomHeight,
    };
}

/** The frame of a part. A part of another layout gets its frame too (the self-test uses this). */
export function frameOf(area, tile) {
    const s = splits(area);
    switch (tile) {
    case Tile.TOP_LEFT: return {x: area.x, y: area.y, width: s.leftWidth, height: s.topHeight};
    case Tile.TOP_RIGHT: return {x: s.splitX, y: area.y, width: s.rightWidth, height: s.topHeight};
    case Tile.BOTTOM_LEFT: return {x: area.x, y: s.splitY, width: s.leftWidth, height: s.bottomHeight};
    case Tile.BOTTOM_RIGHT: return {x: s.splitX, y: s.splitY, width: s.rightWidth, height: s.bottomHeight};
    case Tile.TOP: return {x: area.x, y: area.y, width: area.width, height: s.topHeight};
    case Tile.BOTTOM: return {x: area.x, y: s.splitY, width: area.width, height: s.bottomHeight};
    case Tile.LEFT: return {x: area.x, y: area.y, width: s.leftWidth, height: area.height};
    case Tile.RIGHT: return {x: s.splitX, y: area.y, width: s.rightWidth, height: area.height};
    default: throw new Error(`unknown tile ${tile}`);
    }
}

/** The parts of a layout with their frames, in `tilesOf(layout)` order. */
export function framesOf(area, layout) {
    return tilesOf(layout).map(tile => ({tile, frame: frameOf(area, tile)}));
}

/**
 * The part of the layout under a point. A point belongs to the part whose pixels it is on, so a point
 * on a split line belongs to the part that starts there. A point outside the area (for example on the
 * top bar) gets the nearest part.
 */
export function tileAt(area, layout, point) {
    const {splitX, splitY} = splits(area);
    const left = point.x < splitX;
    const top = point.y < splitY;
    if (layout === Layout.HALVES)
        return top ? Tile.TOP : Tile.BOTTOM;
    if (layout === Layout.COLUMNS)
        return left ? Tile.LEFT : Tile.RIGHT;
    if (top)
        return left ? Tile.TOP_LEFT : Tile.TOP_RIGHT;
    return left ? Tile.BOTTOM_LEFT : Tile.BOTTOM_RIGHT;
}

export function contains(rect, point) {
    return point.x >= rect.x && point.x < rect.x + rect.width &&
        point.y >= rect.y && point.y < rect.y + rect.height;
}

function distance(rect, point) {
    const dx = Math.max(rect.x - point.x, 0, point.x - (rect.x + rect.width - 1));
    const dy = Math.max(rect.y - point.y, 0, point.y - (rect.y + rect.height - 1));
    return Math.hypot(dx, dy);
}

/**
 * The index of the screen under a point, or of the nearest screen when the point is on none (a
 * desktop of screens with different sizes has gaps). -1 when there is no screen.
 */
export function screenAt(point, geometries) {
    let best = -1;
    let bestDistance = Infinity;
    geometries.forEach((geometry, index) => {
        const d = contains(geometry, point) ? 0 : distance(geometry, point);
        if (d < bestDistance) {
            best = index;
            bestDistance = d;
        }
    });
    return best;
}

/**
 * Where a window dropped at `pointer` goes, or null when Kafel is off for the screen under the pointer.
 *
 * `screens` items: {id, geometry, workArea, pixelRatio}. `workArea` is the split area: the screen below
 * the top bar and beside the dock. `pixelRatio` turns stage pixels into the screen's real pixels.
 */
export function planSnap({pointer, screens, isOn, layoutOf}) {
    const index = screenAt(pointer, screens.map(s => s.geometry));
    if (index < 0)
        return null;
    const screen = screens[index];
    if (!isOn(screen.id))
        return null;
    const layout = layoutOf(screen.id);
    const tile = tileAt(screen.workArea, layout, pointer);
    const frame = frameOf(screen.workArea, tile);
    const ratio = screen.pixelRatio ?? 1;
    return {
        index,
        screenId: screen.id,
        layout,
        tile,
        area: {...screen.workArea},
        frame,
        pixels: {width: Math.round(frame.width * ratio), height: Math.round(frame.height * ratio)},
    };
}

/** For example "1920 × 1068". */
export function pixelText({width, height}) {
    return `${width} × ${height}`;
}

export function insetRect(rect, by) {
    return {x: rect.x + by, y: rect.y + by, width: rect.width - 2 * by, height: rect.height - 2 * by};
}

export function sameRect(a, b) {
    return a.x === b.x && a.y === b.y && a.width === b.width && a.height === b.height;
}

/**
 * A screen's id for the saved settings: its maker, model and serial number, so the settings follow the
 * screen to another port. A screen with none of them gets its port (connector) name.
 */
export function screenId({connector, vendor, product, serial}) {
    const parts = [vendor, product, serial].map(p => (p ?? '').trim()).filter(p => p && p !== 'unknown');
    return parts.length ? parts.join(' ') : connector ?? '';
}

/**
 * Stage pixels to real pixels: the current mode's width over the screen's width on the stage. A
 * screen turned a quarter turn swaps the mode's sides. 1 when the mode is not known.
 */
export function pixelRatio(mode, geometry) {
    if (!mode || !mode.width || !mode.height || !geometry.width)
        return 1;
    const modePortrait = mode.height > mode.width;
    const stagePortrait = geometry.height > geometry.width;
    const width = modePortrait === stagePortrait ? mode.width : mode.height;
    return width / geometry.width;
}

/**
 * The switch and the layout per screen. Kafel saves only what differs from the default: the screens
 * that are off, and the screens set to one of the 2-halves layouts. So a new screen starts on, with 4 quarters.
 */
export class ScreenSettings {
    constructor({off = [], layouts = {}} = {}) {
        this._off = new Set(off);
        this._layouts = new Map(Object.entries(layouts)
            .filter(([, layout]) => isLayout(layout) && layout !== Layout.QUARTERS));
    }

    isOn(id) {
        return !this._off.has(id);
    }

    setOn(id, on) {
        if (on)
            this._off.delete(id);
        else
            this._off.add(id);
    }

    layoutOf(id) {
        return this._layouts.get(id) ?? Layout.QUARTERS;
    }

    setLayout(id, layout) {
        if (!isLayout(layout))
            throw new Error(`unknown layout ${layout}`);
        if (layout === Layout.QUARTERS)
            this._layouts.delete(id);
        else
            this._layouts.set(id, layout);
    }

    /** The value to save for `screens-off`, in a fixed order. */
    get savedOff() {
        return [...this._off].sort();
    }

    /** The value to save for `screen-layouts`: screen id to layout name. */
    get savedLayouts() {
        return Object.fromEntries([...this._layouts].sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0)));
    }
}

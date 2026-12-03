// Unit tests for Kafel's layout math (tiles.js).
//   gjs -m gnome/tests/tiles-test.js                 the ES module gnome/kafel@wawrepo/tiles.js (GNOME 45+)
//   gjs -m gnome/tests/tiles-test.js <dir>/tiles.js  a tiles.js in GNOME 42's old module style, as
//                                                    gnome/pack.sh writes it into the GNOME 42 zip
// Prints one line per test and exits with 1 when one fails.

import System from 'system';

const [legacyPath] = System.programArgs;

// GNOME 42's module style: the file's top-level var, function and class names are the module.
function loadLegacy(path) {
    const slash = path.lastIndexOf('/');
    imports.searchPath.unshift(slash < 0 ? '.' : path.slice(0, slash) || '/');
    return imports[path.slice(slash + 1).replace(/\.js$/, '')];
}

const tiles = legacyPath ? Promise.resolve(loadLegacy(legacyPath)) : import('../kafel@wawrepo/tiles.js');
tiles.then(run).catch(e => {
    print(`FAIL - could not load tiles.js: ${e.message}`);
    System.exit(1);
});

function run({
    Layout, LAYOUTS, Tile, tilesOf, tileName, frameOf, framesOf, tileAt, screenAt, planSnap, pixelText,
    insetRect, sameRect, screenId, pixelRatio, ScreenSettings,
}) {
    const tests = [];
    const test = (name, body) => tests.push({name, body});

    function equal(actual, expected, what = '') {
        const a = JSON.stringify(actual);
        const e = JSON.stringify(expected);
        if (a !== e)
            throw new Error(`${what ? `${what}: ` : ''}got ${a}, want ${e}`);
    }

    const rect = (x, y, width, height) => ({x, y, width, height});

    // Every pixel of the area is in exactly one part.
    function coversOnce(area, layout) {
        const frames = framesOf(area, layout).map(f => f.frame);
        let total = 0;
        for (const f of frames) {
            total += f.width * f.height;
            if (f.x < area.x || f.y < area.y || f.x + f.width > area.x + area.width || f.y + f.height > area.y + area.height)
                throw new Error(`${layout}: ${JSON.stringify(f)} is outside ${JSON.stringify(area)}`);
        }
        equal(total, area.width * area.height, `${layout} area`);
        for (let i = 0; i < frames.length; i++) {
            for (let j = i + 1; j < frames.length; j++) {
                const a = frames[i], b = frames[j];
                const overlap = Math.max(0, Math.min(a.x + a.width, b.x + b.width) - Math.max(a.x, b.x)) *
                    Math.max(0, Math.min(a.y + a.height, b.y + b.height) - Math.max(a.y, b.y));
                equal(overlap, 0, `${layout} overlap ${i} ${j}`);
            }
        }
    }

    test('quarters of a 4K screen below a 32 px top bar', () => {
        const area = rect(0, 32, 3840, 2128);
        equal(framesOf(area, Layout.QUARTERS), [
            {tile: Tile.TOP_LEFT, frame: rect(0, 32, 1920, 1064)},
            {tile: Tile.TOP_RIGHT, frame: rect(1920, 32, 1920, 1064)},
            {tile: Tile.BOTTOM_LEFT, frame: rect(0, 1096, 1920, 1064)},
            {tile: Tile.BOTTOM_RIGHT, frame: rect(1920, 1096, 1920, 1064)},
        ]);
    });

    test('halves are full width, and the top half is as high as a top quarter', () => {
        const area = rect(100, 32, 1820, 1047);
        equal(framesOf(area, Layout.HALVES), [
            {tile: Tile.TOP, frame: rect(100, 32, 1820, 524)},
            {tile: Tile.BOTTOM, frame: rect(100, 556, 1820, 523)},
        ]);
        equal(frameOf(area, Tile.TOP).height, frameOf(area, Tile.TOP_LEFT).height);
        equal(frameOf(area, Tile.BOTTOM).y, frameOf(area, Tile.BOTTOM_RIGHT).y);
    });

    test('left and right halves are full height, and the left half is as wide as a left quarter', () => {
        const area = rect(64, 32, 1855, 1047); // a dock on the left
        equal(framesOf(area, Layout.COLUMNS), [
            {tile: Tile.LEFT, frame: rect(64, 32, 927, 1047)},
            {tile: Tile.RIGHT, frame: rect(991, 32, 928, 1047)},
        ]);
        equal(frameOf(area, Tile.LEFT).width, frameOf(area, Tile.TOP_LEFT).width);
        equal(frameOf(area, Tile.RIGHT).x, frameOf(area, Tile.BOTTOM_RIGHT).x);
    });

    test('odd sides: the right column and the top row get the extra pixel', () => {
        const area = rect(10, 20, 101, 51);
        equal(frameOf(area, Tile.TOP_LEFT), rect(10, 20, 50, 26));
        equal(frameOf(area, Tile.TOP_RIGHT), rect(60, 20, 51, 26));
        equal(frameOf(area, Tile.BOTTOM_LEFT), rect(10, 46, 50, 25));
        equal(frameOf(area, Tile.BOTTOM_RIGHT), rect(60, 46, 51, 25));
    });

    test('all layouts cover the area once, on even and odd sides', () => {
        for (const area of [rect(0, 0, 1920, 1080), rect(-1280, 7, 1279, 769), rect(0, 32, 3, 3), rect(5, 5, 1, 1)]) {
            for (const layout of LAYOUTS)
                coversOnce(area, layout);
        }
    });

    test('the part under a point, with points on the split lines', () => {
        const area = rect(0, 32, 1920, 1048); // split at x 960 and y 32 + 524 = 556
        equal(tileAt(area, Layout.QUARTERS, {x: 959, y: 555}), Tile.TOP_LEFT);
        equal(tileAt(area, Layout.QUARTERS, {x: 960, y: 555}), Tile.TOP_RIGHT);
        equal(tileAt(area, Layout.QUARTERS, {x: 959, y: 556}), Tile.BOTTOM_LEFT);
        equal(tileAt(area, Layout.QUARTERS, {x: 960, y: 556}), Tile.BOTTOM_RIGHT);
        equal(tileAt(area, Layout.HALVES, {x: 0, y: 555}), Tile.TOP);
        equal(tileAt(area, Layout.HALVES, {x: 1919, y: 556}), Tile.BOTTOM);
        equal(tileAt(area, Layout.COLUMNS, {x: 959, y: 1079}), Tile.LEFT);
        equal(tileAt(area, Layout.COLUMNS, {x: 960, y: 32}), Tile.RIGHT);
    });

    test('a point outside the area gets the nearest part', () => {
        const area = rect(0, 32, 1920, 1048);
        equal(tileAt(area, Layout.QUARTERS, {x: 10, y: 5}), Tile.TOP_LEFT, 'top bar');
        equal(tileAt(area, Layout.QUARTERS, {x: 5000, y: 5000}), Tile.BOTTOM_RIGHT);
        equal(tileAt(area, Layout.HALVES, {x: -50, y: 0}), Tile.TOP);
        equal(tileAt(area, Layout.COLUMNS, {x: 1900, y: 5}), Tile.RIGHT, 'top bar');
        equal(tileAt(area, Layout.COLUMNS, {x: -50, y: 5000}), Tile.LEFT);
    });

    test('every point of a part maps back to that part', () => {
        const area = rect(-1280, 0, 1279, 801);
        for (const layout of LAYOUTS) {
            for (const {tile, frame} of framesOf(area, layout)) {
                const corners = [
                    {x: frame.x, y: frame.y}, {x: frame.x + frame.width - 1, y: frame.y},
                    {x: frame.x, y: frame.y + frame.height - 1}, {x: frame.x + frame.width - 1, y: frame.y + frame.height - 1},
                ];
                for (const p of corners)
                    equal(tileAt(area, layout, p), tile, `${layout} ${JSON.stringify(p)}`);
            }
        }
    });

    test('layouts list their parts in reading order, with names', () => {
        equal(tilesOf(Layout.QUARTERS), ['topLeft', 'topRight', 'bottomLeft', 'bottomRight']);
        equal(tilesOf(Layout.HALVES), ['top', 'bottom']);
        equal(tilesOf(Layout.HALVES).map(tileName), ['top half', 'bottom half']);
        equal(tilesOf(Layout.COLUMNS), ['left', 'right']);
        equal(tilesOf(Layout.COLUMNS).map(tileName), ['left half', 'right half']);
        // The saved names: 'halves' stays top and bottom (saved since 1.1.0).
        equal(LAYOUTS, ['quarters', 'halves', 'columns']);
    });

    test('the screen under a point, or the nearest screen', () => {
        const screens = [rect(0, 0, 1920, 1080), rect(1920, 0, 1280, 800)];
        equal(screenAt({x: 100, y: 100}, screens), 0);
        equal(screenAt({x: 1920, y: 0}, screens), 1);
        equal(screenAt({x: 3000, y: 1000}, screens), 1, 'below the small screen');
        equal(screenAt({x: -5, y: 500}, screens), 0);
        equal(screenAt({x: 0, y: 0}, []), -1);
    });

    const twoScreens = [
        {id: 'A', geometry: rect(0, 0, 1920, 1080), workArea: rect(0, 32, 1920, 1048), pixelRatio: 2},
        {id: 'B', geometry: rect(1920, 0, 1280, 800), workArea: rect(1920, 32, 1280, 768), pixelRatio: 1},
    ];

    test('a drop plans the part of the screen under the pointer, in that screen layout', () => {
        const layouts = {B: Layout.HALVES};
        const plan = pointer => planSnap({pointer, screens: twoScreens, isOn: () => true,
            layoutOf: id => layouts[id] ?? Layout.QUARTERS});
        const a = plan({x: 1500, y: 900});
        equal([a.index, a.screenId, a.layout, a.tile], [0, 'A', 'quarters', 'bottomRight']);
        equal(a.frame, rect(960, 556, 960, 524));
        equal(a.area, rect(0, 32, 1920, 1048));
        equal(a.pixels, {width: 1920, height: 1048});
        const b = plan({x: 2000, y: 700});
        equal([b.index, b.layout, b.tile], [1, 'halves', 'bottom']);
        equal(b.frame, rect(1920, 416, 1280, 384));
        equal(b.pixels, {width: 1280, height: 384});
        layouts.A = Layout.COLUMNS;
        const c = plan({x: 100, y: 1000});
        equal([c.index, c.layout, c.tile], [0, 'columns', 'left']);
        equal(c.frame, rect(0, 32, 960, 1048));
        equal(c.pixels, {width: 1920, height: 2096});
    });

    test('a screen that is off plans nothing, the other screen still works', () => {
        const isOn = id => id !== 'B';
        const layoutOf = () => Layout.QUARTERS;
        equal(planSnap({pointer: {x: 2000, y: 700}, screens: twoScreens, isOn, layoutOf}), null);
        equal(planSnap({pointer: {x: 10, y: 40}, screens: twoScreens, isOn, layoutOf}).tile, Tile.TOP_LEFT);
        equal(planSnap({pointer: {x: 0, y: 0}, screens: [], isOn, layoutOf}), null);
    });

    test('settings: a new screen is on with 4 quarters, and only changes are saved', () => {
        const s = new ScreenSettings();
        equal([s.isOn('X'), s.layoutOf('X')], [true, 'quarters']);
        s.setOn('X', false);
        s.setLayout('Y', Layout.HALVES);
        s.setLayout('Z', Layout.HALVES);
        s.setLayout('Z', Layout.QUARTERS);
        s.setLayout('W', Layout.COLUMNS);
        equal([s.isOn('X'), s.layoutOf('Y'), s.layoutOf('Z'), s.layoutOf('W')],
            [false, 'halves', 'quarters', 'columns']);
        equal(s.savedOff, ['X']);
        equal(s.savedLayouts, {W: 'columns', Y: 'halves'});
        s.setOn('X', true);
        equal(s.savedOff, []);
    });

    test('settings: saved values come back, unknown and default layouts are dropped', () => {
        const s = new ScreenSettings({off: ['B', 'A'],
            layouts: {A: 'halves', B: 'thirds', C: 'quarters', D: 'columns'}});
        equal(s.savedOff, ['A', 'B']);
        equal(s.savedLayouts, {A: 'halves', D: 'columns'});
        equal(s.layoutOf('B'), 'quarters');
        let threw = false;
        try {
            s.setLayout('A', 'thirds');
        } catch {
            threw = true;
        }
        equal(threw, true, 'unknown layout');
    });

    test('screen ids: maker, model and serial, else the port', () => {
        equal(screenId({connector: 'DP-1', vendor: 'ACM', product: 'ACME 4K 32', serial: '1234'}), 'ACM ACME 4K 32 1234');
        equal(screenId({connector: 'Virtual-1', vendor: 'unknown', product: 'unknown', serial: ''}), 'Virtual-1');
    });

    test('pixel ratio: real pixels per stage pixel, also for a turned screen', () => {
        equal(pixelRatio({width: 3840, height: 2160}, rect(0, 0, 1920, 1080)), 2);
        equal(pixelRatio({width: 3840, height: 2160}, rect(0, 0, 3840, 2160)), 1);
        equal(pixelRatio({width: 2560, height: 1600}, rect(0, 0, 1600, 2560)), 1, 'portrait');
        equal(pixelRatio({width: 2880, height: 1800}, rect(0, 0, 1152, 720)), 2.5);
        equal(pixelRatio(null, rect(0, 0, 10, 10)), 1);
    });

    test('small helpers', () => {
        equal(pixelText({width: 1920, height: 1068}), '1920 × 1068');
        equal(insetRect(rect(0, 0, 100, 50), 8), rect(8, 8, 84, 34));
        equal(sameRect(rect(1, 2, 3, 4), rect(1, 2, 3, 4)), true);
        equal(sameRect(rect(1, 2, 3, 4), rect(1, 2, 3, 5)), false);
    });

    let failed = 0;
    for (const {name, body} of tests) {
        try {
            body();
            print(`ok - ${name}`);
        } catch (e) {
            failed++;
            print(`FAIL - ${name}: ${e.message}`);
        }
    }
    print(`${tests.length - failed} passed, ${failed} failed${legacyPath ? ` (${legacyPath})` : ''}`);
    if (failed)
        System.exit(1);
}

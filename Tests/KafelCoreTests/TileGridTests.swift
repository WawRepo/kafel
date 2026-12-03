import CoreGraphics
import XCTest
@testable import KafelCore

final class TileGridTests: XCTestCase {
    func testFull4KScreenGivesFourHDQuarters() {
        let grid = TileGrid(area: CGRect(x: 0, y: 0, width: 3840, height: 2160))
        XCTAssertEqual(grid.frame(of: .topLeft), CGRect(x: 0, y: 1080, width: 1920, height: 1080))
        XCTAssertEqual(grid.frame(of: .topRight), CGRect(x: 1920, y: 1080, width: 1920, height: 1080))
        XCTAssertEqual(grid.frame(of: .bottomLeft), CGRect(x: 0, y: 0, width: 1920, height: 1080))
        XCTAssertEqual(grid.frame(of: .bottomRight), CGRect(x: 1920, y: 0, width: 1920, height: 1080))
    }

    func testCommonScreenSizes() {
        // (area, expected size of the bottom-left quarter)
        let cases: [(CGRect, CGSize)] = [
            (CGRect(x: 0, y: 0, width: 1920, height: 1080), CGSize(width: 960, height: 540)),   // 1080p, or 4K at 2x
            (CGRect(x: 0, y: 0, width: 2560, height: 1440), CGSize(width: 1280, height: 720)),  // 1440p
            (CGRect(x: 0, y: 0, width: 3008, height: 1692), CGSize(width: 1504, height: 846)),  // 6K at 2x
            (CGRect(x: 0, y: 0, width: 1512, height: 945), CGSize(width: 756, height: 472)),    // laptop, notch menu bar
        ]
        for (area, size) in cases {
            XCTAssertEqual(TileGrid(area: area).frame(of: .bottomLeft).size, size, "\(area)")
        }
    }

    func testOddSidesGiveTheExtraPointToTheRightAndTop() {
        let grid = TileGrid(area: CGRect(x: 0, y: 0, width: 1365, height: 767))
        XCTAssertEqual(grid.frame(of: .bottomLeft), CGRect(x: 0, y: 0, width: 682, height: 383))
        XCTAssertEqual(grid.frame(of: .bottomRight), CGRect(x: 682, y: 0, width: 683, height: 383))
        XCTAssertEqual(grid.frame(of: .topLeft), CGRect(x: 0, y: 383, width: 682, height: 384))
        XCTAssertEqual(grid.frame(of: .topRight), CGRect(x: 682, y: 383, width: 683, height: 384))
    }

    func testPartsCoverTheAreaWithNoGapAndNoOverlap() {
        let areas = [
            CGRect(x: 0, y: 0, width: 3840, height: 2135),       // 4K at 1x, menu bar 25 pt
            CGRect(x: 0, y: 70, width: 3840, height: 2065),      // 4K at 1x, Dock at the bottom
            CGRect(x: -2560, y: 0, width: 2560, height: 1415),   // screen left of the main screen
            CGRect(x: 1512, y: 982, width: 1920, height: 1055),  // screen above another
            CGRect(x: 0, y: -1440, width: 1365, height: 767),    // odd sides, below the main screen
            CGRect(x: 0.5, y: 0, width: 1001, height: 999),      // half-point origin
        ]
        for area in areas {
            for layout in Layout.allCases {
                let grid = TileGrid(area: area, layout: layout)
                let frames = grid.frames
                XCTAssertEqual(frames.count, layout.tiles.count)
                let union = frames.dropFirst().reduce(frames[0]) { $0.union($1) }
                XCTAssertEqual(union, area, "\(area) \(layout)")
                let total = frames.reduce(0) { $0 + $1.width * $1.height }
                XCTAssertEqual(total, area.width * area.height, accuracy: 0.001, "\(area) \(layout)")
                for i in frames.indices {
                    for j in frames.indices where j > i {
                        let overlap = frames[i].intersection(frames[j])
                        XCTAssertTrue(overlap.isNull || overlap.width * overlap.height == 0, "\(area) \(layout) \(i) \(j)")
                    }
                }
            }
        }
    }

    func testQuarterAtPoint() {
        let grid = TileGrid(area: CGRect(x: 0, y: 0, width: 3840, height: 2135))
        for tile in Layout.quarters.tiles {
            let frame = grid.frame(of: tile)
            XCTAssertEqual(grid.tile(at: CGPoint(x: frame.midX, y: frame.midY)), tile)
        }
        // On the split lines: right and top win.
        XCTAssertEqual(grid.tile(at: CGPoint(x: 1920, y: 1067)), .topRight)
        XCTAssertEqual(grid.tile(at: CGPoint(x: 1919.9, y: 1066.9)), .bottomLeft)
        // In the menu bar, above the area: the top row.
        XCTAssertEqual(grid.tile(at: CGPoint(x: 10, y: 2150)), .topLeft)
        XCTAssertEqual(grid.tile(at: CGPoint(x: 3839, y: 2160)), .topRight)
    }

    func testHalvesOfA4KScreen() {
        // 4K at 1x, menu bar 25 pt: the same split line as the quarters.
        let grid = TileGrid(area: CGRect(x: 0, y: 0, width: 3840, height: 2135), layout: .halves)
        XCTAssertEqual(grid.frames, [CGRect(x: 0, y: 1067, width: 3840, height: 1068),
                                     CGRect(x: 0, y: 0, width: 3840, height: 1067)])
        XCTAssertEqual(grid.frame(of: .top).height, TileGrid(area: grid.area).frame(of: .topLeft).height)
    }

    func testHalvesWithOddSidesAndAnOffsetArea() {
        // Below the main screen, odd sides: the top half gets the extra point, both are full width.
        let grid = TileGrid(area: CGRect(x: -1365, y: -767, width: 1365, height: 767), layout: .halves)
        XCTAssertEqual(grid.frame(of: .bottom), CGRect(x: -1365, y: -767, width: 1365, height: 383))
        XCTAssertEqual(grid.frame(of: .top), CGRect(x: -1365, y: -384, width: 1365, height: 384))
    }

    func testHalfAtPoint() {
        let grid = TileGrid(area: CGRect(x: 0, y: 0, width: 3840, height: 2135), layout: .halves)
        // Left and right do not matter.
        XCTAssertEqual(grid.tile(at: CGPoint(x: 10, y: 1500)), .top)
        XCTAssertEqual(grid.tile(at: CGPoint(x: 3830, y: 1500)), .top)
        XCTAssertEqual(grid.tile(at: CGPoint(x: 10, y: 500)), .bottom)
        XCTAssertEqual(grid.tile(at: CGPoint(x: 3830, y: 500)), .bottom)
        // On the split line: top wins.
        XCTAssertEqual(grid.tile(at: CGPoint(x: 1920, y: 1067)), .top)
        XCTAssertEqual(grid.tile(at: CGPoint(x: 1920, y: 1066.9)), .bottom)
        // In the menu bar, and below the area: the nearest half.
        XCTAssertEqual(grid.tile(at: CGPoint(x: 100, y: 2150)), .top)
        XCTAssertEqual(grid.tile(at: CGPoint(x: 100, y: -5)), .bottom)
    }

    func testSideBySideHalvesOfA4KScreen() {
        // 4K at 1x, menu bar 25 pt, Dock on the left (70 pt): the same split line as the quarters,
        // each half the full height of the area.
        let area = CGRect(x: 70, y: 0, width: 3770, height: 2135)
        let grid = TileGrid(area: area, layout: .columns)
        XCTAssertEqual(grid.frames, [CGRect(x: 70, y: 0, width: 1885, height: 2135),
                                     CGRect(x: 1955, y: 0, width: 1885, height: 2135)])
        XCTAssertEqual(grid.frame(of: .left).width, TileGrid(area: area).frame(of: .topLeft).width)
    }

    func testSideBySideHalvesWithOddSidesAndAnOffsetArea() {
        // Left of the main screen, odd sides: the right half gets the extra point, both are full height.
        let grid = TileGrid(area: CGRect(x: -1365, y: 0, width: 1365, height: 767), layout: .columns)
        XCTAssertEqual(grid.frame(of: .left), CGRect(x: -1365, y: 0, width: 682, height: 767))
        XCTAssertEqual(grid.frame(of: .right), CGRect(x: -683, y: 0, width: 683, height: 767))
    }

    func testSideBySideHalfAtPoint() {
        let grid = TileGrid(area: CGRect(x: 0, y: 0, width: 3840, height: 2135), layout: .columns)
        // Top and bottom do not matter.
        XCTAssertEqual(grid.tile(at: CGPoint(x: 500, y: 2000)), .left)
        XCTAssertEqual(grid.tile(at: CGPoint(x: 500, y: 10)), .left)
        XCTAssertEqual(grid.tile(at: CGPoint(x: 3000, y: 2000)), .right)
        XCTAssertEqual(grid.tile(at: CGPoint(x: 3000, y: 10)), .right)
        // On the split line: right wins.
        XCTAssertEqual(grid.tile(at: CGPoint(x: 1920, y: 1000)), .right)
        XCTAssertEqual(grid.tile(at: CGPoint(x: 1919.9, y: 1000)), .left)
        // In the menu bar, and left of the area: the nearest half.
        XCTAssertEqual(grid.tile(at: CGPoint(x: 3830, y: 2150)), .right)
        XCTAssertEqual(grid.tile(at: CGPoint(x: -5, y: 100)), .left)
    }

    func testLayoutTiles() {
        XCTAssertEqual(Layout.quarters.tiles, [.topLeft, .topRight, .bottomLeft, .bottomRight])
        XCTAssertEqual(Layout.halves.tiles, [.top, .bottom])
        XCTAssertEqual(Layout.columns.tiles, [.left, .right])
        // The saved names: "halves" stays top and bottom (saved since 1.1.0).
        XCTAssertEqual(Layout.allCases.map(\.rawValue), ["quarters", "halves", "columns"])
        XCTAssertEqual(TileGrid(area: CGRect(x: 0, y: 0, width: 10, height: 10)).layout, .quarters)
    }
}

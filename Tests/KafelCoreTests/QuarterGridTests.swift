import CoreGraphics
import XCTest
@testable import KafelCore

final class QuarterGridTests: XCTestCase {
    func testFull4KScreenGivesFourHDQuarters() {
        let grid = QuarterGrid(area: CGRect(x: 0, y: 0, width: 3840, height: 2160))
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
            XCTAssertEqual(QuarterGrid(area: area).frame(of: .bottomLeft).size, size, "\(area)")
        }
    }

    func testOddSidesGiveTheExtraPointToTheRightAndTop() {
        let grid = QuarterGrid(area: CGRect(x: 0, y: 0, width: 1365, height: 767))
        XCTAssertEqual(grid.frame(of: .bottomLeft), CGRect(x: 0, y: 0, width: 682, height: 383))
        XCTAssertEqual(grid.frame(of: .bottomRight), CGRect(x: 682, y: 0, width: 683, height: 383))
        XCTAssertEqual(grid.frame(of: .topLeft), CGRect(x: 0, y: 383, width: 682, height: 384))
        XCTAssertEqual(grid.frame(of: .topRight), CGRect(x: 682, y: 383, width: 683, height: 384))
    }

    func testQuartersCoverTheAreaWithNoGapAndNoOverlap() {
        let areas = [
            CGRect(x: 0, y: 0, width: 3840, height: 2135),       // 4K at 1x, menu bar 25 pt
            CGRect(x: 0, y: 70, width: 3840, height: 2065),      // 4K at 1x, Dock at the bottom
            CGRect(x: -2560, y: 0, width: 2560, height: 1415),   // screen left of the main screen
            CGRect(x: 1512, y: 982, width: 1920, height: 1055),  // screen above another
            CGRect(x: 0, y: -1440, width: 1365, height: 767),    // odd sides, below the main screen
            CGRect(x: 0.5, y: 0, width: 1001, height: 999),      // half-point origin
        ]
        for area in areas {
            let grid = QuarterGrid(area: area)
            let frames = Quarter.allCases.map(grid.frame(of:))
            let union = frames.dropFirst().reduce(frames[0]) { $0.union($1) }
            XCTAssertEqual(union, area, "\(area)")
            let total = frames.reduce(0) { $0 + $1.width * $1.height }
            XCTAssertEqual(total, area.width * area.height, accuracy: 0.001, "\(area)")
            for i in frames.indices {
                for j in frames.indices where j > i {
                    let overlap = frames[i].intersection(frames[j])
                    XCTAssertTrue(overlap.isNull || overlap.width * overlap.height == 0, "\(area) \(i) \(j)")
                }
            }
        }
    }

    func testQuarterAtPoint() {
        let grid = QuarterGrid(area: CGRect(x: 0, y: 0, width: 3840, height: 2135))
        for quarter in Quarter.allCases {
            let frame = grid.frame(of: quarter)
            XCTAssertEqual(grid.quarter(at: CGPoint(x: frame.midX, y: frame.midY)), quarter)
        }
        // On the split lines: right and top win.
        XCTAssertEqual(grid.quarter(at: CGPoint(x: 1920, y: 1067)), .topRight)
        XCTAssertEqual(grid.quarter(at: CGPoint(x: 1919.9, y: 1066.9)), .bottomLeft)
        // In the menu bar, above the area: the top row.
        XCTAssertEqual(grid.quarter(at: CGPoint(x: 10, y: 2150)), .topLeft)
        XCTAssertEqual(grid.quarter(at: CGPoint(x: 3839, y: 2160)), .topRight)
    }
}

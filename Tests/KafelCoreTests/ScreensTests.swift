import CoreGraphics
import XCTest
@testable import KafelCore

final class ScreensTests: XCTestCase {
    func testOneScreen() {
        let frames = [CGRect(x: 0, y: 0, width: 1920, height: 1080)]
        XCTAssertEqual(ScreenFinder.index(of: CGPoint(x: 960, y: 540), in: frames), 0)
        // The pointer at the very top and right edge.
        XCTAssertEqual(ScreenFinder.index(of: CGPoint(x: 1920, y: 1080), in: frames), 0)
        XCTAssertEqual(ScreenFinder.index(of: CGPoint(x: 5000, y: -10), in: frames), 0)
        XCTAssertNil(ScreenFinder.index(of: .zero, in: []))
    }

    func testTwoScreensSideBySide() {
        let frames = [
            CGRect(x: 0, y: 0, width: 1920, height: 1080),     // main: 4K at 2x
            CGRect(x: 1920, y: 0, width: 2560, height: 1440),  // 1440p on the right
        ]
        XCTAssertEqual(ScreenFinder.index(of: CGPoint(x: 1919.5, y: 500), in: frames), 0)
        XCTAssertEqual(ScreenFinder.index(of: CGPoint(x: 1920, y: 500), in: frames), 1)
        XCTAssertEqual(ScreenFinder.index(of: CGPoint(x: 3000, y: 1300), in: frames), 1)
    }

    func testThreeScreensLeftAndAbove() {
        let frames = [
            CGRect(x: 0, y: 0, width: 3840, height: 2160),        // main: 4K at 1x
            CGRect(x: -2560, y: 0, width: 2560, height: 1440),    // left of the main screen
            CGRect(x: 0, y: 2160, width: 1920, height: 1080),     // above the main screen
        ]
        XCTAssertEqual(ScreenFinder.index(of: CGPoint(x: -1, y: 100), in: frames), 1)
        XCTAssertEqual(ScreenFinder.index(of: CGPoint(x: 0, y: 100), in: frames), 0)
        XCTAssertEqual(ScreenFinder.index(of: CGPoint(x: 100, y: 2160), in: frames), 2)
        XCTAssertEqual(ScreenFinder.index(of: CGPoint(x: 3000, y: 2160), in: frames), 0)
        XCTAssertEqual(ScreenFinder.index(of: CGPoint(x: -1000, y: 2000), in: frames), 1)
    }

    func testFlipBetweenAppKitAndAccessibility() {
        let h: CGFloat = 1080
        // The bottom-left quarter of the main screen.
        XCTAssertEqual(Coordinates.flip(CGRect(x: 0, y: 0, width: 960, height: 540), mainScreenHeight: h),
                       CGRect(x: 0, y: 540, width: 960, height: 540))
        // A screen above the main screen has a negative Accessibility y.
        XCTAssertEqual(Coordinates.flip(CGRect(x: 0, y: 1080, width: 1920, height: 1080), mainScreenHeight: h),
                       CGRect(x: 0, y: -1080, width: 1920, height: 1080))
        // A screen below the main screen.
        XCTAssertEqual(Coordinates.flip(CGRect(x: 0, y: -1440, width: 2560, height: 1440), mainScreenHeight: h),
                       CGRect(x: 0, y: 1080, width: 2560, height: 1440))
        // There and back.
        let rect = CGRect(x: -2560, y: 37, width: 1280, height: 703)
        XCTAssertEqual(Coordinates.flip(Coordinates.flip(rect, mainScreenHeight: h), mainScreenHeight: h), rect)
        XCTAssertEqual(Coordinates.flip(CGPoint(x: 5, y: 0), mainScreenHeight: h), CGPoint(x: 5, y: 1080))
    }

    func testScreenSwitches() {
        var switches = ScreenSwitches()
        XCTAssertTrue(switches.isOn("A"))
        switches.toggle("B")
        switches.toggle("A")
        XCTAssertFalse(switches.isOn("A"))
        XCTAssertEqual(switches.saved, ["A", "B"])
        switches.toggle("A")
        XCTAssertTrue(switches.isOn("A"))
        XCTAssertEqual(ScreenSwitches(off: switches.saved), switches)
    }

    func testSetScreenOnAndOff() {
        var switches = ScreenSwitches(off: ["B"])
        switches.set("A", on: false)
        switches.set("A", on: false)
        XCTAssertEqual(switches.saved, ["A", "B"])
        switches.set("B", on: true)
        switches.set("C", on: true)
        XCTAssertEqual(switches.saved, ["A"])
        XCTAssertTrue(switches.isOn("B"))
        XCTAssertFalse(switches.isOn("A"))
    }
}

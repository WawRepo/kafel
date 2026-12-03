import CoreGraphics
import XCTest
@testable import KafelCore

final class SnapPlannerTests: XCTestCase {
    private let allOn: (String) -> Bool = { _ in true }

    func testOne4KScreenAt1x() throws {
        // Menu bar 25 pt, Dock hidden.
        let screen = Screen(id: "4K", frame: CGRect(x: 0, y: 0, width: 3840, height: 2160),
                            visibleFrame: CGRect(x: 0, y: 0, width: 3840, height: 2135), scale: 1)
        let target = try XCTUnwrap(SnapPlanner.target(pointer: CGPoint(x: 100, y: 2000), screens: [screen], isOn: allOn))
        XCTAssertEqual(target.tile, .topLeft)
        XCTAssertEqual(target.frame, CGRect(x: 0, y: 1067, width: 1920, height: 1068))
        // The window's top edge sits right under the menu bar.
        XCTAssertEqual(target.axFrame, CGRect(x: 0, y: 25, width: 1920, height: 1068))
        XCTAssertEqual(target.pixelSize, CGSize(width: 1920, height: 1068))

        let bottom = try XCTUnwrap(SnapPlanner.target(pointer: CGPoint(x: 3000, y: 10), screens: [screen], isOn: allOn))
        XCTAssertEqual(bottom.tile, .bottomRight)
        XCTAssertEqual(bottom.axFrame, CGRect(x: 1920, y: 1093, width: 1920, height: 1067))
    }

    func testFull4KScreenAt2xGivesHDInPixels() throws {
        // "Looks like 1920 x 1080" on a 4K screen, menu bar and Dock hidden.
        let frame = CGRect(x: 0, y: 0, width: 1920, height: 1080)
        let screen = Screen(id: "4K", frame: frame, visibleFrame: frame, scale: 2)
        let target = try XCTUnwrap(SnapPlanner.target(pointer: CGPoint(x: 1500, y: 800), screens: [screen], isOn: allOn))
        XCTAssertEqual(target.tile, .topRight)
        XCTAssertEqual(target.frame.size, CGSize(width: 960, height: 540))
        XCTAssertEqual(target.pixelSize, CGSize(width: 1920, height: 1080))
        XCTAssertEqual(target.axFrame, CGRect(x: 960, y: 0, width: 960, height: 540))
    }

    func testLaptopAndExternal4KOnTheRight() throws {
        let laptop = Screen(id: "laptop", frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
                            visibleFrame: CGRect(x: 0, y: 0, width: 1512, height: 945), scale: 2)
        let external = Screen(id: "4K", frame: CGRect(x: 1512, y: 0, width: 1920, height: 1080),
                              visibleFrame: CGRect(x: 1512, y: 0, width: 1920, height: 1055), scale: 2)
        let screens = [laptop, external]
        let target = try XCTUnwrap(SnapPlanner.target(pointer: CGPoint(x: 3000, y: 100), screens: screens, isOn: allOn))
        XCTAssertEqual(target.screenIndex, 1)
        XCTAssertEqual(target.screenID, "4K")
        XCTAssertEqual(target.tile, .bottomRight)
        XCTAssertEqual(target.frame, CGRect(x: 2472, y: 0, width: 960, height: 527))
        // Accessibility y is measured from the top of the laptop screen (the main screen).
        XCTAssertEqual(target.axFrame, CGRect(x: 2472, y: 455, width: 960, height: 527))
        XCTAssertEqual(target.pixelSize, CGSize(width: 1920, height: 1054))

        let onLaptop = try XCTUnwrap(SnapPlanner.target(pointer: CGPoint(x: 10, y: 900), screens: screens, isOn: allOn))
        XCTAssertEqual(onLaptop.screenIndex, 0)
        XCTAssertEqual(onLaptop.axFrame, CGRect(x: 0, y: 37, width: 756, height: 473))
    }

    func testThreeScreensWithOneOff() throws {
        let main = Screen(id: "main", frame: CGRect(x: 0, y: 0, width: 3840, height: 2160),
                          visibleFrame: CGRect(x: 0, y: 70, width: 3840, height: 2065), scale: 1)
        let left = Screen(id: "left", frame: CGRect(x: -2560, y: 0, width: 2560, height: 1440),
                          visibleFrame: CGRect(x: -2560, y: 0, width: 2560, height: 1415), scale: 1)
        let above = Screen(id: "above", frame: CGRect(x: 0, y: 2160, width: 1920, height: 1080),
                           visibleFrame: CGRect(x: 0, y: 2160, width: 1920, height: 1055), scale: 2)
        let screens = [main, left, above]
        var switches = ScreenSwitches()
        switches.toggle("left")

        XCTAssertNil(SnapPlanner.target(pointer: CGPoint(x: -100, y: 100), screens: screens, isOn: switches.isOn))

        let up = try XCTUnwrap(SnapPlanner.target(pointer: CGPoint(x: 100, y: 3000), screens: screens, isOn: switches.isOn))
        XCTAssertEqual(up.screenID, "above")
        XCTAssertEqual(up.tile, .topLeft)
        // Above the main screen, so the Accessibility y is negative.
        XCTAssertEqual(up.axFrame, CGRect(x: 0, y: -1055, width: 960, height: 528))

        let mainTarget = try XCTUnwrap(SnapPlanner.target(pointer: CGPoint(x: 100, y: 100), screens: screens, isOn: switches.isOn))
        XCTAssertEqual(mainTarget.tile, .bottomLeft)
        // The Dock takes the bottom 70 pt: the window stops above it.
        XCTAssertEqual(mainTarget.frame, CGRect(x: 0, y: 70, width: 1920, height: 1032))
        XCTAssertEqual(mainTarget.axFrame.maxY, 2160 - 70)
    }

    func testNoScreens() {
        XCTAssertNil(SnapPlanner.target(pointer: .zero, screens: [], isOn: allOn))
    }

    func testHalvesOnOneScreenAndQuartersOnTheOther() throws {
        let laptop = Screen(id: "laptop", frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
                            visibleFrame: CGRect(x: 0, y: 0, width: 1512, height: 945), scale: 2)
        let external = Screen(id: "4K", frame: CGRect(x: 0, y: 982, width: 3840, height: 2160),
                              visibleFrame: CGRect(x: 0, y: 982, width: 3840, height: 2135), scale: 1)
        let screens = [laptop, external]
        var layouts = ScreenLayouts()
        layouts.set("4K", .halves)

        let top = try XCTUnwrap(SnapPlanner.target(pointer: CGPoint(x: 3500, y: 2500), screens: screens,
                                                   isOn: allOn, layout: layouts.layout(of:)))
        XCTAssertEqual(top.screenID, "4K")
        XCTAssertEqual(top.layout, .halves)
        XCTAssertEqual(top.tile, .top)
        XCTAssertEqual(top.area, external.visibleFrame)
        XCTAssertEqual(top.frame, CGRect(x: 0, y: 2049, width: 3840, height: 1068))
        // Above the laptop (the main screen), so the Accessibility y is negative.
        XCTAssertEqual(top.axFrame, CGRect(x: 0, y: -2135, width: 3840, height: 1068))
        XCTAssertEqual(top.pixelSize, CGSize(width: 3840, height: 1068))

        let bottom = try XCTUnwrap(SnapPlanner.target(pointer: CGPoint(x: 10, y: 1000), screens: screens,
                                                      isOn: allOn, layout: layouts.layout(of:)))
        XCTAssertEqual(bottom.tile, .bottom)
        XCTAssertEqual(bottom.axFrame, CGRect(x: 0, y: -1067, width: 3840, height: 1067))

        // The laptop keeps 4 quarters.
        let onLaptop = try XCTUnwrap(SnapPlanner.target(pointer: CGPoint(x: 10, y: 900), screens: screens,
                                                        isOn: allOn, layout: layouts.layout(of:)))
        XCTAssertEqual(onLaptop.layout, .quarters)
        XCTAssertEqual(onLaptop.tile, .topLeft)
    }

    func testSideBySideHalvesOnARetinaScreen() throws {
        // The laptop at 2x with the Dock on the left: the left half is the full height of the usable
        // area, beside the Dock.
        let laptop = Screen(id: "laptop", frame: CGRect(x: 0, y: 0, width: 1800, height: 1125),
                            visibleFrame: CGRect(x: 60, y: 0, width: 1740, height: 1092), scale: 2)
        let left = try XCTUnwrap(SnapPlanner.target(pointer: CGPoint(x: 300, y: 1000), screens: [laptop],
                                                    isOn: allOn, layout: { _ in .columns }))
        XCTAssertEqual(left.layout, .columns)
        XCTAssertEqual(left.tile, .left)
        XCTAssertEqual(left.frame, CGRect(x: 60, y: 0, width: 870, height: 1092))
        XCTAssertEqual(left.axFrame, CGRect(x: 60, y: 33, width: 870, height: 1092))
        XCTAssertEqual(left.pixelSize, CGSize(width: 1740, height: 2184))

        let right = try XCTUnwrap(SnapPlanner.target(pointer: CGPoint(x: 1700, y: 10), screens: [laptop],
                                                     isOn: allOn, layout: { _ in .columns }))
        XCTAssertEqual(right.tile, .right)
        XCTAssertEqual(right.axFrame, CGRect(x: 930, y: 33, width: 870, height: 1092))
    }

    func testAScreenThatIsOffStaysOffInEveryLayout() {
        let screen = Screen(id: "4K", frame: CGRect(x: 0, y: 0, width: 3840, height: 2160),
                            visibleFrame: CGRect(x: 0, y: 0, width: 3840, height: 2135), scale: 1)
        for layout in Layout.allCases {
            XCTAssertNil(SnapPlanner.target(pointer: CGPoint(x: 100, y: 100), screens: [screen],
                                            isOn: { _ in false }, layout: { _ in layout }), "\(layout)")
        }
    }
}

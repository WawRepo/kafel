import XCTest
@testable import KafelCore

final class ScreenLayoutsTests: XCTestCase {
    func testANewScreenHasQuarters() {
        XCTAssertEqual(ScreenLayouts().layout(of: "any"), .quarters)
    }

    func testSetAndSave() {
        var layouts = ScreenLayouts()
        layouts.set("4K", .halves)
        XCTAssertEqual(layouts.layout(of: "4K"), .halves)
        XCTAssertEqual(layouts.layout(of: "laptop"), .quarters)
        XCTAssertEqual(layouts.saved, ["4K": "halves"])

        // Back to the default: nothing is saved for that screen.
        layouts.set("4K", .quarters)
        XCTAssertEqual(layouts.saved, [:])
    }

    func testSideBySideHalvesAreSavedToo() {
        var layouts = ScreenLayouts()
        layouts.set("4K", .columns)
        XCTAssertEqual(layouts.layout(of: "4K"), .columns)
        XCTAssertEqual(layouts.saved, ["4K": "columns"])
    }

    func testReadBackWhatWasSaved() {
        var layouts = ScreenLayouts()
        layouts.set("A", .halves)
        layouts.set("B", .columns)
        XCTAssertEqual(ScreenLayouts(saved: layouts.saved), layouts)
    }

    func testUnknownOrDefaultSavedValuesAreLeftOut() {
        let layouts = ScreenLayouts(saved: ["A": "halves", "B": "thirds", "C": "quarters", "D": "columns"])
        XCTAssertEqual(layouts.saved, ["A": "halves", "D": "columns"])
        XCTAssertEqual(layouts.layout(of: "B"), .quarters)
    }
}

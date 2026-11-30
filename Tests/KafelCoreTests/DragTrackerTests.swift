import CoreGraphics
import XCTest
@testable import KafelCore

final class DragTrackerTests: XCTestCase {
    private let start = CGRect(x: 100, y: 100, width: 800, height: 600)

    func testWindowMoveStartsADragOnceAndSnapsOnMouseUp() {
        var tracker = DragTracker()
        tracker.mouseDown(pointer: CGPoint(x: 400, y: 110), windowFrame: start)
        XCTAssertTrue(tracker.wantsWindowFrame)
        XCTAssertTrue(tracker.mouseDragged(pointer: CGPoint(x: 450, y: 130), windowFrame: start.offsetBy(dx: 50, dy: 20)))
        XCTAssertTrue(tracker.isDragging)
        XCTAssertFalse(tracker.wantsWindowFrame)
        XCTAssertFalse(tracker.mouseDragged(pointer: CGPoint(x: 900, y: 500), windowFrame: nil))
        XCTAssertTrue(tracker.mouseUp())
        XCTAssertEqual(tracker.phase, .idle)
    }

    func testVerticalMoveOnly() {
        var tracker = DragTracker()
        tracker.mouseDown(pointer: CGPoint(x: 400, y: 110), windowFrame: start)
        XCTAssertTrue(tracker.mouseDragged(pointer: CGPoint(x: 400, y: 140), windowFrame: start.offsetBy(dx: 0, dy: 30)))
    }

    func testNoWindowUnderThePointer() {
        var tracker = DragTracker()
        tracker.mouseDown(pointer: .zero, windowFrame: nil)
        XCTAssertFalse(tracker.wantsWindowFrame)
        XCTAssertFalse(tracker.mouseDragged(pointer: CGPoint(x: 300, y: 300), windowFrame: start))
        XCTAssertFalse(tracker.mouseUp())
    }

    func testResizeFromAnEdgeIsNotADrag() {
        var tracker = DragTracker()
        tracker.mouseDown(pointer: CGPoint(x: 900, y: 400), windowFrame: start)
        // Right edge moves, left edge stays.
        XCTAssertFalse(tracker.mouseDragged(pointer: CGPoint(x: 950, y: 400), windowFrame: CGRect(x: 100, y: 100, width: 850, height: 600)))
        XCTAssertEqual(tracker.phase, .ignored)
        XCTAssertFalse(tracker.mouseUp())
    }

    func testResizeFromACornerIsNotADrag() {
        var tracker = DragTracker()
        tracker.mouseDown(pointer: CGPoint(x: 100, y: 100), windowFrame: start)
        // Left and bottom edges move, right and top edges stay.
        XCTAssertFalse(tracker.mouseDragged(pointer: CGPoint(x: 80, y: 80), windowFrame: CGRect(x: 80, y: 80, width: 820, height: 620)))
        XCTAssertEqual(tracker.phase, .ignored)
    }

    func testOptionResizeFromTheCentreIsNotADrag() {
        // Option-drag on an edge: both side edges move apart, the centre stays.
        var tracker = DragTracker()
        tracker.mouseDown(pointer: CGPoint(x: 900, y: 400), windowFrame: start)
        XCTAssertFalse(tracker.mouseDragged(pointer: CGPoint(x: 950, y: 400), windowFrame: CGRect(x: 50, y: 100, width: 900, height: 600)))
        XCTAssertEqual(tracker.phase, .ignored)
        XCTAssertFalse(tracker.mouseUp())
        // Option-drag on a corner: all 4 edges move, the centre stays.
        tracker.mouseDown(pointer: CGPoint(x: 900, y: 700), windowFrame: start)
        XCTAssertFalse(tracker.mouseDragged(pointer: CGPoint(x: 930, y: 730), windowFrame: CGRect(x: 70, y: 70, width: 860, height: 660)))
        XCTAssertFalse(tracker.mouseUp())
    }

    func testMoveThatAlsoChangesTheSizeIsADrag() {
        // macOS gives a tiled window its old size back when it is dragged.
        var tracker = DragTracker()
        tracker.mouseDown(pointer: CGPoint(x: 960, y: 1070), windowFrame: CGRect(x: 0, y: 0, width: 1920, height: 1080))
        XCTAssertTrue(tracker.mouseDragged(pointer: CGPoint(x: 980, y: 1060), windowFrame: CGRect(x: 600, y: 470, width: 800, height: 600)))
    }

    func testContentDragNeverSnaps() {
        // Selecting text: the pointer goes far, the window stays.
        var tracker = DragTracker()
        tracker.mouseDown(pointer: CGPoint(x: 400, y: 400), windowFrame: start)
        XCTAssertFalse(tracker.mouseDragged(pointer: CGPoint(x: 450, y: 400), windowFrame: start))
        XCTAssertFalse(tracker.mouseDragged(pointer: CGPoint(x: 1400, y: 900), windowFrame: start))
        XCTAssertTrue(tracker.wantsWindowFrame)
        XCTAssertFalse(tracker.mouseUp())
    }

    func testLateWindowMoveAfterAFastDragStillCounts() {
        // A fast drag: the pointer is 300 pt away before the window's new frame shows.
        var tracker = DragTracker()
        tracker.mouseDown(pointer: CGPoint(x: 400, y: 110), windowFrame: start)
        XCTAssertFalse(tracker.mouseDragged(pointer: CGPoint(x: 550, y: 110), windowFrame: start))
        XCTAssertFalse(tracker.mouseDragged(pointer: CGPoint(x: 700, y: 110), windowFrame: nil))
        XCTAssertTrue(tracker.mouseDragged(pointer: CGPoint(x: 720, y: 110), windowFrame: start.offsetBy(dx: 320, dy: 0)))
        XCTAssertTrue(tracker.mouseUp())
    }

    func testUnreadableFrameOrTinyJitterKeepsWaiting() {
        var tracker = DragTracker()
        tracker.mouseDown(pointer: CGPoint(x: 400, y: 110), windowFrame: start)
        XCTAssertFalse(tracker.mouseDragged(pointer: CGPoint(x: 401, y: 110), windowFrame: nil))
        XCTAssertFalse(tracker.mouseDragged(pointer: CGPoint(x: 402, y: 110), windowFrame: start.offsetBy(dx: 0.5, dy: 0.5)))
        XCTAssertTrue(tracker.wantsWindowFrame)
        XCTAssertTrue(tracker.mouseDragged(pointer: CGPoint(x: 410, y: 110), windowFrame: start.offsetBy(dx: 10, dy: 0)))
    }

    func testNextPressStartsFresh() {
        var tracker = DragTracker()
        tracker.mouseDown(pointer: .zero, windowFrame: nil)
        _ = tracker.mouseUp()
        tracker.mouseDown(pointer: CGPoint(x: 400, y: 110), windowFrame: start)
        XCTAssertTrue(tracker.mouseDragged(pointer: CGPoint(x: 420, y: 110), windowFrame: start.offsetBy(dx: 20, dy: 0)))
    }
}

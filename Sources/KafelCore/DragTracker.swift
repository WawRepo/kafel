import CoreGraphics

/// Tells a window move apart from other mouse drags (selecting text, dragging a file, resizing).
///
/// The app feeds it the mouse events and the frame of the window that was under the pointer at
/// mouse down. When that window moves with the pointer, it is a window drag: Kafel shows the
/// quarters and snaps the window on mouse up.
public struct DragTracker: Equatable, Sendable {
    public enum Phase: Equatable, Sendable {
        /// No button down.
        case idle
        /// Button down on a window; it has not moved yet.
        case pressed(start: CGRect, pointer: CGPoint)
        /// The window moves with the pointer.
        case dragging
        /// Not a window move (no window, a resize, or the pointer went far and the window stayed).
        case ignored
    }

    /// An edge must move this many points to count.
    public static let threshold: CGFloat = 1
    /// When the pointer moves this far and the window has not moved, the drag is not a window move.
    public static let giveUpDistance: CGFloat = 120

    public private(set) var phase: Phase = .idle

    public init() {}

    /// True while the app still has to read the window's frame on each drag event.
    public var wantsWindowFrame: Bool {
        if case .pressed = phase { return true }
        return false
    }

    public var isDragging: Bool { phase == .dragging }

    /// The button went down. `windowFrame` is the frame of the window under the pointer, nil if there
    /// is none (or Kafel may not read it).
    public mutating func mouseDown(pointer: CGPoint, windowFrame: CGRect?) {
        if let windowFrame {
            phase = .pressed(start: windowFrame, pointer: pointer)
        } else {
            phase = .ignored
        }
    }

    /// The pointer moved with the button down. `windowFrame` is the window's frame now, nil if it
    /// could not be read this time. Returns true once: when the window move starts.
    public mutating func mouseDragged(pointer: CGPoint, windowFrame: CGRect?) -> Bool {
        guard case let .pressed(start, startPointer) = phase else { return false }
        if let now = windowFrame {
            let t = Self.threshold
            let left = abs(now.minX - start.minX) >= t
            let right = abs(now.maxX - start.maxX) >= t
            let bottom = abs(now.minY - start.minY) >= t
            let top = abs(now.maxY - start.maxY) >= t
            // A move shifts both opposite edges. A resize keeps at least one edge of each moved pair
            // in place. (A move can also change the size: macOS gives a tiled window its old size
            // back when it is dragged.)
            if (left && right) || (bottom && top) {
                phase = .dragging
                return true
            }
            if left || right || bottom || top {
                phase = .ignored
                return false
            }
        }
        let dx = pointer.x - startPointer.x
        let dy = pointer.y - startPointer.y
        if (dx * dx + dy * dy).squareRoot() >= Self.giveUpDistance {
            phase = .ignored
        }
        return false
    }

    /// The button went up. Returns true when a window move was in progress: snap the window.
    public mutating func mouseUp() -> Bool {
        defer { phase = .idle }
        return phase == .dragging
    }
}

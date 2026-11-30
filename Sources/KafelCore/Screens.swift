import CoreGraphics

/// One attached screen, as the app reads it from `NSScreen`.
public struct Screen: Equatable, Sendable {
    /// Stable id of the display (its UUID), used to save its on/off switch.
    public let id: String
    /// The whole screen, in AppKit global coordinates.
    public let frame: CGRect
    /// The screen without the menu bar and the Dock. Kafel splits this area.
    public let visibleFrame: CGRect
    /// Pixels per point: 2 on a Retina (HiDPI) mode, 1 otherwise.
    public let scale: CGFloat

    public init(id: String, frame: CGRect, visibleFrame: CGRect, scale: CGFloat) {
        self.id = id
        self.frame = frame
        self.visibleFrame = visibleFrame
        self.scale = scale
    }
}

/// Converts between the two global coordinate systems of macOS.
///
/// AppKit: origin at the bottom-left of the main screen, y grows up. Accessibility and Quartz:
/// origin at the top-left of the main screen, y grows down. The main screen is the one with the
/// menu bar: `NSScreen.screens[0]`. The same formula converts both ways.
public enum Coordinates {
    public static func flip(_ point: CGPoint, mainScreenHeight: CGFloat) -> CGPoint {
        CGPoint(x: point.x, y: mainScreenHeight - point.y)
    }

    public static func flip(_ rect: CGRect, mainScreenHeight: CGFloat) -> CGRect {
        let rect = rect.standardized
        return CGRect(x: rect.minX, y: mainScreenHeight - rect.maxY, width: rect.width, height: rect.height)
    }
}

public enum ScreenFinder {
    /// Index of the screen under a point (AppKit coordinates). A point on the edge two screens share
    /// belongs to the screen on its right or above. The pointer can sit on a screen's far edge (the
    /// very top of the main screen), so the far edge counts when no other screen has the point.
    /// A point outside every screen gets the nearest screen. Nil only when there are no screens.
    public static func index(of point: CGPoint, in frames: [CGRect]) -> Int? {
        if let index = frames.firstIndex(where: {
            point.x >= $0.minX && point.x < $0.maxX && point.y >= $0.minY && point.y < $0.maxY
        }) {
            return index
        }
        if let index = frames.firstIndex(where: {
            point.x >= $0.minX && point.x <= $0.maxX && point.y >= $0.minY && point.y <= $0.maxY
        }) {
            return index
        }
        return frames.indices.min { distance(point, frames[$0]) < distance(point, frames[$1]) }
    }

    private static func distance(_ point: CGPoint, _ rect: CGRect) -> CGFloat {
        let dx = max(rect.minX - point.x, 0, point.x - rect.maxX)
        let dy = max(rect.minY - point.y, 0, point.y - rect.maxY)
        return (dx * dx + dy * dy).squareRoot()
    }
}

import CoreGraphics

/// Where a dropped window goes.
public struct SnapTarget: Equatable, Sendable {
    public let screenIndex: Int
    public let screenID: String
    public let quarter: Quarter
    /// The split area of the screen (AppKit coordinates): where the overlay is drawn.
    public let area: CGRect
    /// The quarter in AppKit coordinates.
    public let frame: CGRect
    /// The quarter in Accessibility coordinates: the window's new position and size.
    public let axFrame: CGRect
    /// The quarter's size in pixels, shown in the overlay.
    public let pixelSize: CGSize
}

public enum SnapPlanner {
    /// The quarter under the pointer, or nil when Kafel is off for that screen.
    ///
    /// - Parameters:
    ///   - pointer: AppKit global coordinates (`NSEvent.mouseLocation`).
    ///   - screens: all attached screens, the main screen first (the order of `NSScreen.screens`).
    ///   - isOn: whether Kafel is on for a screen id.
    public static func target(pointer: CGPoint, screens: [Screen], isOn: (String) -> Bool) -> SnapTarget? {
        guard let main = screens.first,
              let index = ScreenFinder.index(of: pointer, in: screens.map(\.frame)) else { return nil }
        let screen = screens[index]
        guard isOn(screen.id) else { return nil }
        let grid = QuarterGrid(area: screen.visibleFrame)
        let quarter = grid.quarter(at: pointer)
        let frame = grid.frame(of: quarter)
        return SnapTarget(
            screenIndex: index,
            screenID: screen.id,
            quarter: quarter,
            area: grid.area,
            frame: frame,
            axFrame: Coordinates.flip(frame, mainScreenHeight: main.frame.maxY),
            pixelSize: CGSize(width: frame.width * screen.scale, height: frame.height * screen.scale)
        )
    }
}

import AppKit
import CoreGraphics

/// Reads windows from the window server (`CGWindowListCopyWindowInfo`). The window server knows
/// where a window is at once, also while the person drags it; an app's Accessibility answer can come
/// late or not at all. Reading window ids, positions and owners needs no permission.
///
/// Coordinates: origin at the top-left of the main screen, y grows down (the same as Accessibility).
enum WindowServer {
    struct Window: Equatable {
        var id: CGWindowID
        var pid: pid_t
        /// 0 for normal app windows. Menus, the Dock, the menu bar and floating panels are higher.
        var layer: Int
        var bounds: CGRect
        var owner: String
    }

    /// The windows on screen, front to back. Leaves out the desktop, see-through windows and Kafel's own.
    static func windows() -> [Window] {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String: Any]] else { return [] }
        let me = getpid()
        return list.compactMap(window(from:)).filter { $0.pid != me }
    }

    /// The window's frame now, nil when the window is gone.
    static func bounds(of id: CGWindowID) -> CGRect? {
        guard let list = CGWindowListCopyWindowInfo(.optionIncludingWindow, id) as? [[String: Any]] else { return nil }
        return list.lazy.compactMap(window(from:)).first { $0.id == id }?.bounds
    }

    /// App windows sit below this layer. The Dock (20) and Notification Center (21) keep see-through
    /// windows over the whole screen, and the menu bar is higher still.
    static let appLayers = 0..<Int(CGWindowLevelForKey(.dockWindow))

    /// The front app window under a point (Accessibility coordinates): a normal or floating window,
    /// never the Dock, Notification Center or the menu bar.
    static func frontWindow(at point: CGPoint) -> Window? {
        windows().first { appLayers.contains($0.layer) && $0.bounds.contains(point) }
    }

    /// The window server's window for an app window found through Accessibility: the front window of
    /// the same app with the same frame.
    static func match(pid: pid_t, frame: CGRect) -> Window? {
        windows().first { $0.pid == pid && WindowAX.isClose($0.bounds, frame, tolerance: 1) }
    }

    private static func window(from info: [String: Any]) -> Window? {
        guard let number = info[kCGWindowNumber as String] as? NSNumber,
              let pid = info[kCGWindowOwnerPID as String] as? NSNumber,
              let boundsInfo = info[kCGWindowBounds as String] as? NSDictionary,
              let bounds = CGRect(dictionaryRepresentation: boundsInfo as CFDictionary) else { return nil }
        if let alpha = info[kCGWindowAlpha as String] as? NSNumber, alpha.doubleValue <= 0 { return nil }
        return Window(id: CGWindowID(number.uint32Value), pid: pid.int32Value,
                      layer: (info[kCGWindowLayer as String] as? NSNumber)?.intValue ?? 0, bounds: bounds,
                      owner: info[kCGWindowOwnerName as String] as? String ?? "?")
    }
}

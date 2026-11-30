import AppKit
import ApplicationServices
import KafelCore

/// Finds, reads and moves other apps' windows through the Accessibility API. Every call needs the
/// Accessibility permission. Accessibility coordinates: origin at the top-left of the main screen,
/// y grows down.
enum WindowAX {
    private static let systemWide = AXUIElementCreateSystemWide()

    /// A hung app must not freeze Kafel: wait at most this long for any app's answer.
    static func setTimeout() {
        AXUIElementSetMessagingTimeout(systemWide, 0.5)
    }

    static var mainScreenHeight: CGFloat { NSScreen.screens.first?.frame.maxY ?? 0 }

    /// What the Accessibility hit-test found under a point.
    enum Lookup {
        case window(AXUIElement)
        /// No window Kafel may move; the text says why (for the log and the probe self-test).
        case none(String)
    }

    /// The app window under a point (AppKit coordinates), or nil when there is none or it is one
    /// Kafel leaves alone (full screen, a dialog, a panel, or Kafel's own).
    static func window(at point: CGPoint) -> AXUIElement? {
        if case let .window(window) = lookup(at: point) { return window }
        return nil
    }

    static func lookup(at point: CGPoint) -> Lookup {
        let p = Coordinates.flip(point, mainScreenHeight: mainScreenHeight)
        var hit: AXUIElement?
        let error = AXUIElementCopyElementAtPosition(systemWide, Float(p.x), Float(p.y), &hit)
        guard error == .success, let hit else { return .none("hit-test error \(error.rawValue)") }
        guard pid(of: hit) != getpid() else { return .none("Kafel's own window") }
        var window: AXUIElement?
        if string(hit, kAXRoleAttribute) == kAXWindowRole {
            window = hit
        } else if let owner = element(hit, kAXWindowAttribute) {
            window = owner
        } else {
            var current = hit
            for _ in 0..<30 {
                guard let parent = element(current, kAXParentAttribute) else { break }
                if string(parent, kAXRoleAttribute) == kAXWindowRole {
                    window = parent
                    break
                }
                current = parent
            }
        }
        guard let window else { return .none("no window above a \(string(hit, kAXRoleAttribute) ?? "?")") }
        if let reason = whyNotSnappable(window) { return .none(reason) }
        return .window(window)
    }

    /// The app's window with this frame (Accessibility coordinates), when Kafel may move it. For when
    /// the hit-test fails but the window server knows the window under the pointer.
    static func window(ofProcess pid: pid_t, frame: CGRect) -> AXUIElement? {
        windows(ofProcess: pid).first { window in
            guard let now = self.frame(window) else { return false }
            return isClose(now, frame, tolerance: 1) && isSnappable(window)
        }
    }

    static func isSnappable(_ window: AXUIElement) -> Bool {
        whyNotSnappable(window) == nil
    }

    /// Kafel moves only windows that say they are standard windows. When the app does not say (or
    /// does not answer in time), Kafel leaves the window alone: it could be a dialog.
    private static func whyNotSnappable(_ window: AXUIElement) -> String? {
        if bool(window, "AXFullScreen") == true { return "full screen" }
        if bool(window, kAXMinimizedAttribute) == true { return "minimized" }
        let subrole = string(window, kAXSubroleAttribute)
        if subrole == kAXStandardWindowSubrole { return nil }
        return "subrole \(subrole ?? "unknown")"
    }

    static func frame(_ window: AXUIElement) -> CGRect? {
        guard let origin = point(window, kAXPositionAttribute), let size = size(window, kAXSizeAttribute) else { return nil }
        return CGRect(origin: origin, size: size)
    }

    /// Moves and resizes the window. Size first (so the move to another screen is not clipped), then
    /// the position, then the size again (the screen it landed on may allow more).
    static func setFrame(_ window: AXUIElement, _ frame: CGRect) {
        // Some apps (Chrome, Electron) animate every change while this switch is on: turn it off
        // for the move, then back on.
        let app = AXUIElementCreateApplication(pid(of: window))
        let enhanced = bool(app, "AXEnhancedUserInterface") == true
        if enhanced { AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanFalse) }
        set(window, size: frame.size)
        set(window, position: frame.origin)
        set(window, size: frame.size)
        if enhanced { AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue) }
    }

    /// Snaps the window, then checks 3 times and snaps again if something moved it away (macOS's own
    /// edge tiling also acts on drop, and some apps settle their frame late). The check is exact:
    /// macOS's tile can sit just 1 pt inside the quarter. `stillWanted` says no when the person has
    /// pressed the mouse again since: then a new drag or resize wins.
    static func snap(_ window: AXUIElement, to frame: CGRect, stillWanted: @escaping () -> Bool = { true }) {
        setFrame(window, frame)
        for delay in [0.25, 0.6, 1.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                guard stillWanted() else { return }
                if let now = self.frame(window), !isClose(now, frame, tolerance: 0.5) { setFrame(window, frame) }
            }
        }
    }

    static func isClose(_ a: CGRect, _ b: CGRect, tolerance: CGFloat = 2) -> Bool {
        abs(a.minX - b.minX) <= tolerance && abs(a.minY - b.minY) <= tolerance
            && abs(a.width - b.width) <= tolerance && abs(a.height - b.height) <= tolerance
    }

    static func windows(ofProcess pid: pid_t) -> [AXUIElement] {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(AXUIElementCreateApplication(pid), kAXWindowsAttribute as CFString, &value) == .success,
              let list = value as? [AnyObject] else { return [] }
        return list.compactMap { item in
            CFGetTypeID(item) == AXUIElementGetTypeID() ? (item as! AXUIElement) : nil
        }
    }

    static func pid(of element: AXUIElement) -> pid_t {
        var pid: pid_t = 0
        AXUIElementGetPid(element, &pid)
        return pid
    }

    // MARK: - Attribute helpers

    private static func raw(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    private static func element(_ element: AXUIElement, _ name: String) -> AXUIElement? {
        guard let value = raw(element, name), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private static func string(_ element: AXUIElement, _ name: String) -> String? {
        raw(element, name) as? String
    }

    private static func bool(_ element: AXUIElement, _ name: String) -> Bool? {
        (raw(element, name) as? NSNumber)?.boolValue
    }

    private static func axValue(_ element: AXUIElement, _ name: String) -> AXValue? {
        guard let value = raw(element, name), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        return (value as! AXValue)
    }

    private static func point(_ element: AXUIElement, _ name: String) -> CGPoint? {
        var result = CGPoint.zero
        guard let value = axValue(element, name), AXValueGetValue(value, .cgPoint, &result) else { return nil }
        return result
    }

    private static func size(_ element: AXUIElement, _ name: String) -> CGSize? {
        var result = CGSize.zero
        guard let value = axValue(element, name), AXValueGetValue(value, .cgSize, &result) else { return nil }
        return result
    }

    private static func set(_ element: AXUIElement, position: CGPoint) {
        var position = position
        guard let value = AXValueCreate(.cgPoint, &position) else { return }
        AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, value)
    }

    private static func set(_ element: AXUIElement, size: CGSize) {
        var size = size
        guard let value = AXValueCreate(.cgSize, &size) else { return }
        AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, value)
    }
}

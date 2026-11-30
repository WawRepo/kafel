import AppKit
import KafelCore

/// Reads the attached screens from AppKit.
enum ScreenReader {
    static func screens(of attached: [NSScreen] = NSScreen.screens) -> [Screen] {
        attached.map {
            Screen(id: id(of: $0), frame: $0.frame, visibleFrame: $0.visibleFrame, scale: $0.backingScaleFactor)
        }
    }

    static func displayID(of screen: NSScreen) -> CGDirectDisplayID? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }

    /// The display's UUID: it stays the same across restarts and when the screen is plugged into
    /// another port, so the switch stays with the screen.
    static func id(of screen: NSScreen) -> String {
        guard let displayID = displayID(of: screen),
              let uuid = CGDisplayCreateUUIDFromDisplayID(displayID)?.takeRetainedValue(),
              let text = CFUUIDCreateString(nil, uuid) else {
            return screen.localizedName
        }
        return text as String
    }

    /// The pixels the screen shows now, for example 3840 x 2160.
    static func pixelSize(of screen: NSScreen) -> CGSize {
        if let displayID = displayID(of: screen), let mode = CGDisplayCopyDisplayMode(displayID) {
            return CGSize(width: mode.pixelWidth, height: mode.pixelHeight)
        }
        return CGSize(width: screen.frame.width * screen.backingScaleFactor,
                      height: screen.frame.height * screen.backingScaleFactor)
    }

    /// The pixels as text: "3840 × 2160".
    static func pixelText(of screen: NSScreen) -> String {
        let size = pixelSize(of: screen)
        return "\(Int(size.width)) × \(Int(size.height))"
    }

    /// "4K Display  3840 × 2160".
    static func label(of screen: NSScreen) -> String {
        "\(screen.localizedName)  \(pixelText(of: screen))"
    }
}

import AppKit
import ApplicationServices
import KafelCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = Settings(defaults: .standard)
    private var menu: StatusMenu?
    private var drags: DragController?
    private var trustTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        menu = StatusMenu(settings: settings)
        let drags = DragController(isOn: { [settings] id in settings.switches.isOn(id) },
                                   layout: { [settings] id in settings.layouts.layout(of: id) })
        drags.start()
        self.drags = drags

        // First launch: macOS shows its "allow Accessibility" dialog and adds Kafel to the list in
        // System Settings. Until the owner turns Kafel on there, the menu bar icon is a warning sign.
        if !AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary) {
            menu?.showTrusted(false)
            trustTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] timer in
                guard AXIsProcessTrusted() else { return }
                timer.invalidate()
                self?.menu?.showTrusted(true)
            }
        }
    }
}

/// The screen switches and layouts, saved in Kafel's own defaults (`io.github.wawrepo.kafel`).
final class Settings {
    private static let offKey = "screensOff"
    private static let layoutsKey = "screenLayouts"
    private let defaults: UserDefaults
    private(set) var switches: ScreenSwitches
    private(set) var layouts: ScreenLayouts

    init(defaults: UserDefaults) {
        self.defaults = defaults
        switches = ScreenSwitches(off: defaults.stringArray(forKey: Self.offKey) ?? [])
        layouts = ScreenLayouts(saved: defaults.dictionary(forKey: Self.layoutsKey) as? [String: String] ?? [:])
    }

    func set(_ screenID: String, on: Bool) {
        switches.set(screenID, on: on)
        defaults.set(switches.saved, forKey: Self.offKey)
    }

    func set(_ screenID: String, layout: Layout) {
        layouts.set(screenID, layout)
        defaults.set(layouts.saved, forKey: Self.layoutsKey)
    }
}

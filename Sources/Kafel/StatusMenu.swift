import AppKit
import ApplicationServices
import KafelCore

/// The menu bar item: per attached screen a layout picker and an on/off switch, the Accessibility
/// state, Quit.
final class StatusMenu: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let settings: Settings

    init(settings: Settings) {
        self.settings = settings
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu
        showTrusted(true)
    }

    /// The icon: four tiles, or a warning sign while Kafel may not move windows.
    func showTrusted(_ trusted: Bool) {
        let image = NSImage(systemSymbolName: trusted ? "square.grid.2x2" : "exclamationmark.triangle",
                            accessibilityDescription: "Kafel")
        image?.isTemplate = true
        item.button?.image = image
        item.button?.toolTip = trusted ? "Kafel" : "Kafel needs the Accessibility permission"
    }

    // The menu is built each time it opens, so it always lists the screens attached now.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        menu.addItem(.sectionHeader(title: "Kafel is on for"))
        // A menu item with its own view keeps the menu open on a click, so the person can flip
        // several switches; a click outside closes the menu.
        for screen in NSScreen.screens {
            let id = ScreenReader.id(of: screen)
            let entry = NSMenuItem()
            entry.view = SwitchRow(title: screen.localizedName, detail: ScreenReader.pixelText(of: screen),
                                   isOn: settings.switches.isOn(id), layout: settings.layouts.layout(of: id),
                                   onChange: { [settings] on in settings.set(id, on: on) },
                                   onLayout: { [settings] layout in settings.set(id, layout: layout) })
            menu.addItem(entry)
        }
        menu.addItem(.separator())
        if AXIsProcessTrusted() {
            let allowed = NSMenuItem(title: "Accessibility: allowed", action: nil, keyEquivalent: "")
            allowed.isEnabled = false
            menu.addItem(allowed)
        } else {
            let allow = NSMenuItem(title: "Allow Kafel in Accessibility…", action: #selector(openAccessibility), keyEquivalent: "")
            allow.target = self
            menu.addItem(allow)
        }
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit Kafel", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)
    }

    @objc private func openAccessibility() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

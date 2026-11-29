import AppKit
import ApplicationServices

/// The menu bar item: one tick box per attached screen, the Accessibility state, Quit.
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
        for screen in NSScreen.screens {
            let id = ScreenReader.id(of: screen)
            let entry = NSMenuItem(title: ScreenReader.label(of: screen), action: #selector(toggle(_:)), keyEquivalent: "")
            entry.target = self
            entry.representedObject = id
            entry.state = settings.switches.isOn(id) ? .on : .off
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

    @objc private func toggle(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        settings.toggle(id)
    }

    @objc private func openAccessibility() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}

import AppKit

let app = NSApplication.shared
if let mode = ProcessInfo.processInfo.environment["KAFEL_SELFTEST"] {
    exit(SelfTest.run(mode))
}
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()

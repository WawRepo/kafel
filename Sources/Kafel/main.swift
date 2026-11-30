import AppKit

let app = NSApplication.shared
#if KAFEL_SELFTESTS
// Development builds only (scripts/build-app.sh): release builds have no self-tests, so an
// environment variable cannot make a downloaded Kafel start other programs with its permission.
if let mode = ProcessInfo.processInfo.environment["KAFEL_SELFTEST"] {
    exit(SelfTest.run(mode))
}
#endif
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()

import AppKit
import ApplicationServices
import KafelCore
import os

/// Watches the mouse in all apps. When a window moves with the pointer, it shows the parts of the
/// screen under the pointer (its layout); on mouse up it snaps the window to the lit part.
///
/// Watching mouse events in other apps needs no permission. Reading and moving their windows needs
/// the Accessibility permission; without it nothing happens.
///
/// To see the move, Kafel reads the window's frame from the window server: it changes at once. An
/// app's own Accessibility answer can come late, so a fast drag looked like "the window did not move".
final class DragController {
    private static let log = Logger(subsystem: "io.github.wawrepo.kafel", category: "drag")

    private var tracker = DragTracker()
    private var window: AXUIElement?
    private var windowID: CGWindowID?
    private var screens: [Screen] = []
    private var monitor: Any?
    private let overlay = Overlay()
    private let isOn: (String) -> Bool
    private let layout: (String) -> Layout
    private var note = Note()
    /// Counts presses, so a re-snap after a drop gives way to the next press.
    private var presses = 0

    /// For the self-test: the window the press is on, as the window server knows it.
    var trackedWindowID: CGWindowID? { windowID }
    var isDragging: Bool { tracker.isDragging }
    /// For the self-test: where the last drop snapped to.
    private(set) var lastSnap: SnapTarget?

    init(isOn: @escaping (String) -> Bool, layout: @escaping (String) -> Layout = { _ in .quarters }) {
        self.isOn = isOn
        self.layout = layout
    }

    func start() {
        WindowAX.setTimeout()
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]) { [weak self] event in
            // Where the event happened, not where the pointer is now: Kafel may be a little behind.
            let pointer = event.cgEvent.map { Coordinates.flip($0.location, mainScreenHeight: WindowAX.mainScreenHeight) }
                ?? NSEvent.mouseLocation
            self?.handle(event.type, pointer: pointer, clickCount: event.type == .leftMouseDown ? event.clickCount : 1)
        }
    }

    /// `clickCount` is 2 for the second press of a double click.
    func handle(_ type: NSEvent.EventType, pointer: CGPoint, clickCount: Int = 1) {
        switch type {
        case .leftMouseDown:
            mouseDown(pointer, clickCount: clickCount)
        case .leftMouseDragged:
            note.events += 1
            note.distance = max(note.distance, hypot(pointer.x - note.start.x, pointer.y - note.start.y))
            if tracker.isDragging {
                updateOverlay(pointer)
            } else if tracker.wantsWindowFrame, tracker.mouseDragged(pointer: pointer, windowFrame: currentFrame()) {
                note.movedAt = note.events
                screens = ScreenReader.screens()
                updateOverlay(pointer)
            }
        case .leftMouseUp:
            mouseUp(pointer)
        default:
            break
        }
    }

    private func mouseDown(_ pointer: CGPoint, clickCount: Int) {
        presses += 1
        note = Note(start: pointer)
        window = nil
        windowID = nil
        lastSnap = nil
        overlay.hide()   // in case a release was missed
        // A double click on a title bar zooms the window while the button is down: not a move.
        guard clickCount < 2 else {
            tracker.mouseDown(pointer: pointer, windowFrame: nil)
            return
        }
        guard AXIsProcessTrusted() else {
            tracker.mouseDown(pointer: pointer, windowFrame: nil)
            return
        }
        let started = Date()
        let front = WindowServer.frontWindow(at: Coordinates.flip(pointer, mainScreenHeight: WindowAX.mainScreenHeight))
        note.app = front?.owner ?? "?"
        switch WindowAX.lookup(at: pointer) {
        case let .window(found):
            window = found
            let pid = WindowAX.pid(of: found)
            if let frame = WindowAX.frame(found) {
                if let front, front.pid == pid, WindowAX.isClose(front.bounds, frame, tolerance: 1) {
                    windowID = front.id
                } else if let match = WindowServer.match(pid: pid, frame: frame) {
                    // An app window, not one above the Dock or the menu bar.
                    if WindowServer.appLayers.contains(match.layer) { windowID = match.id } else { window = nil }
                }
            }
            note.found = window == nil ? "none (layer)" : windowID == nil ? "accessibility only" : "accessibility"
        case let .none(reason):
            // The hit-test can fail while an app is slow to answer. The window server still knows the
            // window under the pointer: find the same window among the app's windows by its frame.
            if let front, front.layer == 0, let found = WindowAX.window(ofProcess: front.pid, frame: front.bounds) {
                window = found
                windowID = front.id
                note.found = "window server (hit-test: \(reason))"
            } else {
                note.found = "none (\(reason))"
            }
        }
        note.lookupMs = Date().timeIntervalSince(started) * 1000
        tracker.mouseDown(pointer: pointer, windowFrame: currentFrame())
    }

    private func mouseUp(_ pointer: CGPoint) {
        // macOS can report one release twice (seen after window drags): act on the first only.
        guard tracker.phase != .idle else { return }
        let phase = tracker.phase
        let snap = tracker.mouseUp()
        overlay.hide()
        let result: String
        if snap, let window {
            if let target = SnapPlanner.target(pointer: pointer, screens: screens, isOn: isOn, layout: layout) {
                let press = presses
                WindowAX.snap(window, to: target.axFrame) { [weak self] in self?.presses == press }
                lastSnap = target
                result = "snap to screen \(target.screenIndex) \(target.tile.name)"
            } else {
                result = "no snap: Kafel is off for this screen"
            }
        } else {
            switch phase {
            case .pressed: result = "no snap: the window did not move"
            case .ignored: result = window == nil ? "no snap: no window" : "no snap: a resize"
            default: result = "no snap"
            }
        }
        // One line per drag on a window (not per click), so a missed drag can be explained. Debug
        // level: macOS keeps it only while someone watches the log live:
        // /usr/bin/log stream --level debug --predicate 'subsystem == "io.github.wawrepo.kafel"'
        if note.distance >= 20, window != nil {
            let movedAt = note.movedAt.map(String.init) ?? "never"
            Self.log.debug("""
                drag app=\(self.note.app, privacy: .public) found=\(self.note.found, privacy: .public) \
                lookup=\(Int(self.note.lookupMs))ms window-server=\(self.windowID != nil) \
                events=\(self.note.events) moved-at-event=\(movedAt, privacy: .public) \
                distance=\(Int(self.note.distance))pt result=\(result, privacy: .public)
                """)
        }
        window = nil
        windowID = nil
    }

    /// The window's frame now: from the window server when it knows the window, else from the app.
    private func currentFrame() -> CGRect? {
        windowID.flatMap(WindowServer.bounds(of:)) ?? window.flatMap(WindowAX.frame)
    }

    private func updateOverlay(_ pointer: CGPoint) {
        if let target = SnapPlanner.target(pointer: pointer, screens: screens, isOn: isOn, layout: layout) {
            overlay.show(target)
        } else {
            overlay.hide()
        }
    }

    /// What happened during one press, for the log line.
    private struct Note {
        var start = CGPoint.zero
        var app = "?"
        var found = ""
        var lookupMs = 0.0
        var events = 0
        var movedAt: Int?
        var distance: CGFloat = 0
    }
}

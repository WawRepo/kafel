import AppKit
import ApplicationServices
import KafelCore

/// Watches the mouse in all apps. When a window moves with the pointer, it shows the 4 quarters of
/// the screen under the pointer; on mouse up it snaps the window to the lit quarter.
///
/// Watching mouse events in other apps needs no permission. Reading and moving their windows needs
/// the Accessibility permission; without it nothing happens.
final class DragController {
    private var tracker = DragTracker()
    private var window: AXUIElement?
    private var screens: [Screen] = []
    private var monitor: Any?
    private let overlay = Overlay()
    private let isOn: (String) -> Bool

    init(isOn: @escaping (String) -> Bool) {
        self.isOn = isOn
    }

    func start() {
        WindowAX.setTimeout()
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]) { [weak self] event in
            self?.handle(event.type, pointer: NSEvent.mouseLocation)
        }
    }

    func handle(_ type: NSEvent.EventType, pointer: CGPoint) {
        switch type {
        case .leftMouseDown:
            window = AXIsProcessTrusted() ? WindowAX.window(at: pointer) : nil
            tracker.mouseDown(pointer: pointer, windowFrame: window.flatMap(WindowAX.frame))
        case .leftMouseDragged:
            if tracker.isDragging {
                updateOverlay(pointer)
            } else if tracker.wantsWindowFrame, let window,
                      tracker.mouseDragged(pointer: pointer, windowFrame: WindowAX.frame(window)) {
                screens = ScreenReader.screens()
                updateOverlay(pointer)
            }
        case .leftMouseUp:
            let snap = tracker.mouseUp()
            overlay.hide()
            if snap, let window, let target = SnapPlanner.target(pointer: pointer, screens: screens, isOn: isOn) {
                WindowAX.snap(window, to: target.axFrame)
            }
            window = nil
        default:
            break
        }
    }

    private func updateOverlay(_ pointer: CGPoint) {
        if let target = SnapPlanner.target(pointer: pointer, screens: screens, isOn: isOn) {
            overlay.show(target)
        } else {
            overlay.hide()
        }
    }
}

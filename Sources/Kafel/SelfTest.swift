#if KAFEL_SELFTESTS
import AppKit
import ApplicationServices
import KafelCore

/// Checks that run the real app code without a person. Only in development builds (the
/// `KAFEL_SELFTESTS` flag, set by `scripts/build-app.sh`, never by `scripts/release.sh`).
/// Start with `KAFEL_SELFTEST=<mode>`:
///
/// - `render`: draws the overlay for a few screen sizes and all 3 layouts, and the menu's screen rows
///   (light and dark) into PNG files in `KAFEL_OUT`, and checks that a switch and a layout picker save
///   their screen (in a throw-away defaults domain, never Kafel's own).
/// - `screens`: prints the attached screens and the parts of each layout.
/// - `snap`: opens a test window in a second process and snaps it to every part of all 3 layouts on
///   every screen through the Accessibility API, then reads the frame back. Needs the Accessibility permission
///   (exit code 2 without it). It moves only its own test window, never the mouse.
/// - `probe`: read only. For each app window on screen: does the Accessibility hit-test on its title
///   bar find it, and how long do the app and the window server take to answer. Moves nothing.
/// - `testwindow`: the test window for `snap` (used by `snap` itself).
///
/// Prints `selftest: PASS/FAIL` lines. Exit code 1 on a failure.
enum SelfTest {
    static func run(_ mode: String) -> Int32 {
        #if arch(x86_64)
        print("selftest: info this is the x86_64 (Intel) code")
        #elseif arch(arm64)
        print("selftest: info this is the arm64 (Apple Silicon) code")
        #endif
        switch mode {
        case "render": return render()
        case "screens": return screens()
        case "snap": return snap()
        case "probe": return probe()
        case "testwindow": return testWindow()
        default:
            print("selftest: FAIL unknown mode \(mode) (render, screens, snap, probe)")
            return 1
        }
    }

    // MARK: - render

    private static func render() -> Int32 {
        guard let out = ProcessInfo.processInfo.environment["KAFEL_OUT"].map({ ($0 as NSString).expandingTildeInPath }) else {
            print("selftest: FAIL render needs KAFEL_OUT (a folder)")
            return 1
        }
        try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
        let fourK = Screen(id: "a", frame: CGRect(x: 0, y: 0, width: 3840, height: 2160),
                           visibleFrame: CGRect(x: 0, y: 0, width: 3840, height: 2135), scale: 1)
        let laptop = Screen(id: "c", frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
                            visibleFrame: CGRect(x: 0, y: 70, width: 1512, height: 875), scale: 2)
        let cases: [(String, Screen, Layout, CGPoint)] = [
            ("4k-1x", fourK, .quarters, CGPoint(x: 500, y: 2000)),
            ("4k-2x", Screen(id: "b", frame: CGRect(x: 0, y: 0, width: 1920, height: 1080),
                             visibleFrame: CGRect(x: 0, y: 0, width: 1920, height: 1055), scale: 2), .quarters, CGPoint(x: 1500, y: 100)),
            ("laptop", laptop, .quarters, CGPoint(x: 1400, y: 900)),
            ("4k-1x-halves", fourK, .halves, CGPoint(x: 3000, y: 300)),
            ("laptop-halves", laptop, .halves, CGPoint(x: 200, y: 900)),
            ("4k-1x-columns", fourK, .columns, CGPoint(x: 500, y: 300)),
            ("laptop-columns", laptop, .columns, CGPoint(x: 1400, y: 900)),
        ]
        var failures = 0
        for (name, screen, layout, pointer) in cases {
            guard let target = SnapPlanner.target(pointer: pointer, screens: [screen], isOn: { _ in true },
                                                  layout: { _ in layout }) else {
                print("selftest: FAIL render \(name): no target")
                failures += 1
                continue
            }
            let path = (out as NSString).appendingPathComponent("overlay-\(name).png")
            if writeOverlay(target, to: path) {
                print("selftest: PASS render \(name) \(target.tile.name) \(target.pixelSize) \(path)")
            } else {
                print("selftest: FAIL render \(name)")
                failures += 1
            }
        }
        failures += menuRows(out: out)
        // The README's picture of the menu (copy these to docs/images/).
        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            let path = (out as NSString).appendingPathComponent("readme-menu-\(name).png")
            if ReadmeMenuPicture.write(appearance: appearance, to: path) {
                print("selftest: PASS render README menu \(name) \(path)")
            } else {
                print("selftest: FAIL render README menu \(name)")
                failures += 1
            }
        }
        return failures == 0 ? 0 : 1
    }

    /// The screen rows as the menu shows them, in light and dark mode, and their saving.
    private static func menuRows(out: String) -> Int {
        var failures = 0
        let suite = "io.github.wawrepo.kafel.selftest"
        guard let defaults = UserDefaults(suiteName: suite) else { return 1 }
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = Settings(defaults: defaults)
        let rows = [("Built-in Display", "3024 × 1964", "laptop"), ("4K Display", "3840 × 2160", "monitor")].map { title, detail, id in
            SwitchRow(title: title, detail: detail, isOn: settings.switches.isOn(id), layout: settings.layouts.layout(of: id),
                      onChange: { on in settings.set(id, on: on) }, onLayout: { layout in settings.set(id, layout: layout) })
        }
        rows[1].flip()
        let saved = defaults.stringArray(forKey: "screensOff") ?? []
        let ok1 = saved == ["monitor"] && rows[1].toggle.state == .off && rows[0].toggle.state == .on
        print("selftest: \(ok1 ? "PASS" : "FAIL") menu: switching the 4K display off saves \(saved)")
        rows[1].flip()
        let again = defaults.stringArray(forKey: "screensOff") ?? []
        let ok2 = again.isEmpty && rows[1].toggle.state == .on
        print("selftest: \(ok2 ? "PASS" : "FAIL") menu: switching it on again saves \(again)")
        failures += (ok1 ? 0 : 1) + (ok2 ? 0 : 1)

        func layouts() -> [String: String] { defaults.dictionary(forKey: "screenLayouts") as? [String: String] ?? [:] }
        rows[1].pick(.halves)
        let halves = layouts()
        let ok3 = halves == ["monitor": "halves"] && settings.layouts.layout(of: "monitor") == .halves
            && settings.layouts.layout(of: "laptop") == .quarters && rows[1].layout == .halves
        print("selftest: \(ok3 ? "PASS" : "FAIL") menu: picking 2 halves for the 4K display saves \(halves)")
        let reread = Settings(defaults: defaults)
        let ok4 = reread.layouts.layout(of: "monitor") == .halves && reread.switches.isOn("monitor")
        print("selftest: \(ok4 ? "PASS" : "FAIL") menu: a new start reads the 4K display's layout back")
        rows[1].pick(.columns)
        let columns = layouts()
        let ok8 = columns == ["monitor": "columns"] && settings.layouts.layout(of: "monitor") == .columns
            && rows[1].layout == .columns && rows[1].picker.segmentCount == 3
        print("selftest: \(ok8 ? "PASS" : "FAIL") menu: picking 2 halves left and right for the 4K display saves \(columns)")
        let ok9 = Settings(defaults: defaults).layouts.layout(of: "monitor") == .columns
        print("selftest: \(ok9 ? "PASS" : "FAIL") menu: a new start reads left and right back")
        failures += [ok8, ok9].filter { !$0 }.count
        rows[1].pick(.quarters)
        let back = layouts()
        let ok5 = back.isEmpty && settings.layouts.layout(of: "monitor") == .quarters
        print("selftest: \(ok5 ? "PASS" : "FAIL") menu: picking 4 quarters again saves \(back)")
        rows[1].flip()
        let ok6 = !rows[1].picker.isEnabled && rows[0].picker.isEnabled
        print("selftest: \(ok6 ? "PASS" : "FAIL") menu: the picker of a screen that is off is dimmed")
        rows[1].flip()
        let ok7 = rows[1].picker.isEnabled
        print("selftest: \(ok7 ? "PASS" : "FAIL") menu: it is active again when the screen is on")
        failures += [ok3, ok4, ok5, ok6, ok7].filter { !$0 }.count
        rows[0].pick(.halves)   // draw one row with 2 halves
        rows[1].flip()          // and one row off

        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            let width = rows.map(\.frame.width).max()! + 40
            let header = NSTextField(labelWithString: "Kafel is on for")
            header.font = .boldSystemFont(ofSize: NSFont.smallSystemFontSize)
            header.textColor = .secondaryLabelColor
            let panel = NSView(frame: CGRect(x: 0, y: 0, width: width, height: 26 + SwitchRow.height * 2 + 8))
            panel.appearance = NSAppearance(named: appearance)
            header.frame = CGRect(x: SwitchRow.leading, y: panel.frame.height - 24, width: 200, height: 18)
            panel.addSubview(header)
            for (index, row) in rows.enumerated() {
                row.removeFromSuperview()
                row.frame = CGRect(x: 0, y: panel.frame.height - 26 - SwitchRow.height * CGFloat(index + 1), width: width, height: SwitchRow.height)
                panel.addSubview(row)
            }
            panel.layoutSubtreeIfNeeded()
            guard let rep = panel.bitmapImageRepForCachingDisplay(in: panel.bounds) else { failures += 1; continue }
            // The menu's own background is a blur; a plain fill stands in for it.
            panel.appearance!.performAsCurrentDrawingAppearance {
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
                NSColor.windowBackgroundColor.setFill()
                panel.bounds.fill()
                NSGraphicsContext.restoreGraphicsState()
            }
            panel.cacheDisplay(in: panel.bounds, to: rep)
            let path = (out as NSString).appendingPathComponent("menu-\(name).png")
            if let png = rep.representation(using: .png, properties: [:]), FileManager.default.createFile(atPath: path, contents: png) {
                print("selftest: PASS render menu \(name) \(path)")
            } else {
                print("selftest: FAIL render menu \(name)")
                failures += 1
            }
        }
        return failures
    }

    private static func writeOverlay(_ target: SnapTarget, to path: String) -> Bool {
        let size = target.area.size
        let shrink = min(1, 1600 / size.width)
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * shrink),
                                         pixelsHigh: Int(size.height * shrink), bitsPerSample: 8, samplesPerPixel: 4,
                                         hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                         bytesPerRow: 0, bitsPerPixel: 0),
              let context = NSGraphicsContext(bitmapImageRep: rep) else { return false }
        let view = OverlayView(frame: CGRect(origin: .zero, size: size))
        view.model = OverlayView.Model(target: target)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        context.cgContext.scaleBy(x: shrink, y: shrink)
        // A desktop and a window being dragged, so the picture looks like the real thing.
        NSGradient(starting: .systemIndigo, ending: .systemTeal)?.draw(in: view.bounds, angle: 90)
        NSColor.white.setFill()
        NSBezierPath(roundedRect: CGRect(x: size.width * 0.12, y: size.height * 0.45, width: size.width * 0.3,
                                         height: size.height * 0.35), xRadius: 10, yRadius: 10).fill()
        view.draw(view.bounds)
        NSGraphicsContext.restoreGraphicsState()
        guard let png = rep.representation(using: .png, properties: [:]) else { return false }
        return FileManager.default.createFile(atPath: path, contents: png)
    }

    // MARK: - screens

    private static func screens() -> Int32 {
        let attached = NSScreen.screens
        let screens = ScreenReader.screens(of: attached)
        for (index, screen) in attached.enumerated() {
            let info = screens[index]
            print("screen \(index): \(ScreenReader.label(of: screen)), scale \(info.scale), frame \(info.frame), usable \(info.visibleFrame)")
            for layout in Layout.allCases {
                let grid = TileGrid(area: info.visibleFrame, layout: layout)
                for tile in layout.tiles {
                    let frame = grid.frame(of: tile)
                    guard let target = SnapPlanner.target(pointer: CGPoint(x: frame.midX, y: frame.midY), screens: screens,
                                                          isOn: { _ in true }, layout: { _ in layout }) else { continue }
                    print("  \(tile.name): window frame \(target.axFrame), \(Int(target.pixelSize.width)) × \(Int(target.pixelSize.height)) px")
                }
            }
        }
        print("selftest: PASS screens \(screens.count)")
        return 0
    }

    // MARK: - snap

    private static func snap() -> Int32 {
        guard AXIsProcessTrusted() else {
            print("selftest: SKIP snap: this process may not use Accessibility")
            return 2
        }
        WindowAX.setTimeout()
        guard let executable = Bundle.main.executableURL else { return 1 }
        let helper = Process()
        helper.executableURL = executable
        var environment = ProcessInfo.processInfo.environment
        environment["KAFEL_SELFTEST"] = "testwindow"
        helper.environment = environment
        do {
            try helper.run()
        } catch {
            print("selftest: FAIL snap: cannot start the test window: \(error)")
            return 1
        }
        defer { helper.terminate() }

        var found: AXUIElement?
        for _ in 0..<50 {
            if let first = WindowAX.windows(ofProcess: helper.processIdentifier).first {
                found = first
                break
            }
            wait(0.1)
        }
        guard let window = found else {
            print("selftest: FAIL snap: the test window did not appear")
            return 1
        }
        var failures = 0
        func check(_ ok: Bool, _ text: String) {
            print("selftest: \(ok ? "PASS" : "FAIL") \(text)")
            if !ok { failures += 1 }
        }

        // A window moved through Accessibility reads back moved, and the tracker calls it a drag.
        if let start = WindowAX.frame(window) {
            var tracker = DragTracker()
            tracker.mouseDown(pointer: .zero, windowFrame: start)
            WindowAX.setFrame(window, start.offsetBy(dx: 40, dy: 30))
            wait(0.2)
            check(tracker.mouseDragged(pointer: CGPoint(x: 40, y: 30), windowFrame: WindowAX.frame(window)), "drag seen")
        } else {
            check(false, "read the test window's frame")
        }

        // The whole drag path of the app, fed with pointer positions (the real mouse never moves):
        // press on the title bar, the window moves, drop on a quarter of the last screen.
        if let start = WindowAX.frame(window) {
            var layoutNow = Layout.quarters
            let controller = DragController(isOn: { _ in true }, layout: { _ in layoutNow })
            let height = WindowAX.mainScreenHeight
            let press = Coordinates.flip(CGPoint(x: start.midX, y: start.minY + 10), mainScreenHeight: height)
            controller.handle(.leftMouseDown, pointer: press)
            check(controller.trackedWindowID != nil, "drag path: the window server knows the test window")
            // In a real drag the window server moves the window before Kafel sees the event. Here the
            // test app moves it, a little later: wait until the window server shows the new frame.
            let moved = start.offsetBy(dx: 60, dy: 40)
            WindowAX.setFrame(window, moved)
            let asked = Date()
            while ms(since: asked) < 1000,
                  !(controller.trackedWindowID.flatMap(WindowServer.bounds(of:)).map { WindowAX.isClose($0, moved, tolerance: 1) } ?? false) {
                wait(0.005)
            }
            print("selftest: info the window server showed the move after \(Int(ms(since: asked))) ms")
            controller.handle(.leftMouseDragged, pointer: CGPoint(x: press.x + 60, y: press.y - 40))
            check(controller.isDragging, "drag path: the move is seen at the first drag event")
            let last = ScreenReader.screens().last ?? Screen(id: "-", frame: .zero, visibleFrame: .zero, scale: 1)
            let quarter = TileGrid(area: last.visibleFrame).frame(of: .topRight)
            let drop = CGPoint(x: quarter.midX, y: quarter.midY)
            controller.handle(.leftMouseDragged, pointer: drop)
            controller.handle(.leftMouseUp, pointer: drop)
            wait(0.8)
            let got = WindowAX.frame(window)
            let wanted = controller.lastSnap?.axFrame
            check(controller.lastSnap?.tile == .topRight && got != nil && wanted != nil && WindowAX.isClose(got!, wanted!, tolerance: 1),
                  "drag path: drop snaps to top right: wanted \(wanted.map { "\($0)" } ?? "nothing"), got \(got.map { "\($0)" } ?? "nothing")")
            // The fallback when the hit-test fails: find the window by the window server's frame.
            if let id = WindowServer.match(pid: helper.processIdentifier, frame: got ?? .zero)?.id,
               let bounds = WindowServer.bounds(of: id) {
                let again = WindowAX.window(ofProcess: helper.processIdentifier, frame: bounds)
                check(again.flatMap(WindowAX.frame).map { WindowAX.isClose($0, bounds, tolerance: 1) } ?? false,
                      "drag path: the window server's frame finds the same window")
            } else {
                check(false, "drag path: the window server's frame finds the same window")
            }

            // Drag the window by its title bar to `by` points away; returns the pointer then.
            func drag(from frame: CGRect, by offset: CGVector, clickCount: Int = 1) -> CGPoint {
                let down = Coordinates.flip(CGPoint(x: frame.midX, y: frame.minY + 10), mainScreenHeight: height)
                controller.handle(.leftMouseDown, pointer: down, clickCount: clickCount)
                let target = frame.offsetBy(dx: offset.dx, dy: offset.dy)
                WindowAX.setFrame(window, target)
                let asked = Date()
                while ms(since: asked) < 1000, !(WindowAX.frame(window).map { WindowAX.isClose($0, target, tolerance: 1) } ?? false) {
                    wait(0.005)
                }
                wait(0.05)
                let pointer = CGPoint(x: down.x + offset.dx, y: down.y - offset.dy)
                controller.handle(.leftMouseDragged, pointer: pointer)
                return pointer
            }

            // macOS's own edge tiling can place the window just after the drop, 1 pt inside the
            // quarter. Kafel's later check puts it back exactly.
            if let before = WindowAX.frame(window) {
                _ = drag(from: before, by: CGVector(dx: -70, dy: 40))
                controller.handle(.leftMouseDragged, pointer: drop)
                controller.handle(.leftMouseUp, pointer: drop)
                let quarter = controller.lastSnap?.axFrame ?? .zero
                wait(0.1)
                WindowAX.setFrame(window, quarter.insetBy(dx: 1, dy: 1))
                wait(1.3)
                let now = WindowAX.frame(window)
                check(now.map { WindowAX.isClose($0, quarter, tolerance: 0.5) } ?? false,
                      "drag path: a 1 pt tile by macOS after the drop is undone: wanted \(quarter), got \(now.map { "\($0)" } ?? "nothing")")
            }

            // A press right after a drop cancels the re-snap: the person's next move or resize wins.
            if let snapped = WindowAX.frame(window) {
                _ = drag(from: snapped, by: CGVector(dx: -50, dy: 30))
                controller.handle(.leftMouseDragged, pointer: drop)
                controller.handle(.leftMouseUp, pointer: drop)
                let free = CGRect(x: snapped.minX + 100, y: snapped.minY + 100, width: 500, height: 400)
                let down = Coordinates.flip(CGPoint(x: free.midX, y: free.minY + 10), mainScreenHeight: height)
                controller.handle(.leftMouseDown, pointer: down)
                WindowAX.setFrame(window, free)
                controller.handle(.leftMouseUp, pointer: down)
                wait(1.2)
                let now = WindowAX.frame(window)
                check(now.map { WindowAX.isClose($0, free, tolerance: 1) } ?? false,
                      "drag path: a new press cancels the re-snap: wanted \(free), got \(now.map { "\($0)" } ?? "nothing")")
            }

            // With 2 halves, the same drag drops into the bottom half: the full width of the screen.
            layoutNow = .halves
            if let before = WindowAX.frame(window) {
                _ = drag(from: before, by: CGVector(dx: 60, dy: -40))
                let half = TileGrid(area: last.visibleFrame, layout: .halves).frame(of: .bottom)
                let low = CGPoint(x: half.minX + 50, y: half.midY)
                controller.handle(.leftMouseDragged, pointer: low)
                controller.handle(.leftMouseUp, pointer: low)
                wait(1.2)
                let now = WindowAX.frame(window)
                let wanted = controller.lastSnap?.axFrame
                check(controller.lastSnap?.layout == .halves && controller.lastSnap?.tile == .bottom
                        && wanted?.width == last.visibleFrame.width && now != nil && wanted != nil
                        && WindowAX.isClose(now!, wanted!, tolerance: 1),
                      "drag path: with 2 halves a drop snaps to the bottom half: wanted \(wanted.map { "\($0)" } ?? "nothing"), got \(now.map { "\($0)" } ?? "nothing")")
            }

            // With 2 halves left and right, a drop near the bottom right snaps to the right half: the
            // full height of the screen.
            layoutNow = .columns
            if let before = WindowAX.frame(window) {
                _ = drag(from: before, by: CGVector(dx: -60, dy: 40))
                let half = TileGrid(area: last.visibleFrame, layout: .columns).frame(of: .right)
                let low = CGPoint(x: half.maxX - 50, y: half.minY + 50)
                controller.handle(.leftMouseDragged, pointer: low)
                controller.handle(.leftMouseUp, pointer: low)
                wait(1.2)
                let now = WindowAX.frame(window)
                let wanted = controller.lastSnap?.axFrame
                check(controller.lastSnap?.layout == .columns && controller.lastSnap?.tile == .right
                        && wanted?.height == last.visibleFrame.height && now != nil && wanted != nil
                        && WindowAX.isClose(now!, wanted!, tolerance: 1),
                      "drag path: with 2 halves left and right a drop snaps to the right half: wanted \(wanted.map { "\($0)" } ?? "nothing"), got \(now.map { "\($0)" } ?? "nothing")")
            }
            layoutNow = .quarters

            // The second press of a double click zooms the window: never a move.
            if let before = WindowAX.frame(window) {
                _ = drag(from: before, by: CGVector(dx: 80, dy: 50), clickCount: 2)
                check(!controller.isDragging, "drag path: a double click is not a move")
                controller.handle(.leftMouseUp, pointer: drop)
                check(controller.lastSnap == nil, "drag path: a double click does not snap")
            }
        }

        let attached = NSScreen.screens
        let screens = ScreenReader.screens(of: attached)
        let names = attached.map(\.localizedName)
        // Each snap's later checks give way to the next snap, as a new press does in the app.
        var snaps = 0
        for (index, screen) in screens.enumerated() {
            for layout in Layout.allCases {
                let grid = TileGrid(area: screen.visibleFrame, layout: layout)
                for tile in layout.tiles {
                    let frame = grid.frame(of: tile)
                    let center = CGPoint(x: frame.midX, y: frame.midY)
                    let label = "\(names[index]) \(tile.name)"
                    guard let target = SnapPlanner.target(pointer: center, screens: screens, isOn: { _ in true }, layout: { _ in layout }),
                          target.screenIndex == index, target.tile == tile else {
                        check(false, "plan \(label)")
                        continue
                    }
                    snaps += 1
                    let mine = snaps
                    WindowAX.snap(window, to: target.axFrame) { snaps == mine }
                    wait(0.8)
                    let got = WindowAX.frame(window)
                    check(got.map { WindowAX.isClose($0, target.axFrame, tolerance: 1) } ?? false,
                          "snap \(label): wanted \(target.axFrame), got \(got.map { "\($0)" } ?? "nothing")")
                    // The window under the part's middle is the test window (it floats above others).
                    let hit = WindowAX.window(at: center)
                    check(hit.map { WindowAX.pid(of: $0) == helper.processIdentifier } ?? false, "find window at \(label)")
                }
            }
        }
        return failures == 0 ? 0 : 1
    }

    // MARK: - probe

    private static func probe() -> Int32 {
        guard AXIsProcessTrusted() else {
            print("selftest: SKIP probe: this process may not use Accessibility")
            return 2
        }
        WindowAX.setTimeout()
        let all = WindowServer.windows()
        var count = 0
        for (index, info) in all.enumerated() where info.layer == 0 && info.bounds.width >= 100 && info.bounds.height >= 60 {
            // A point on the title bar, unless a window in front covers it.
            let point = CGPoint(x: info.bounds.midX, y: info.bounds.minY + 12)
            let label = "\(info.owner) \(Int(info.bounds.width))×\(Int(info.bounds.height))"
            if all[..<index].contains(where: { WindowServer.appLayers.contains($0.layer) && $0.bounds.contains(point) }) {
                print("probe: \(label): title bar covered")
                continue
            }
            count += 1
            let appKitPoint = Coordinates.flip(point, mainScreenHeight: WindowAX.mainScreenHeight)
            var started = Date()
            let lookup = WindowAX.lookup(at: appKitPoint)
            let lookupMs = ms(since: started)
            var found: String
            switch lookup {
            case let .window(window):
                let frame = WindowAX.frame(window)
                found = frame.map { WindowAX.isClose($0, info.bounds, tolerance: 1) } == true ? "found" : "found, other frame \(frame.map { "\($0)" } ?? "?")"
            case let .none(reason):
                found = "none: \(reason)"
            }
            started = Date()
            let front = WindowServer.frontWindow(at: point)
            if front?.id != info.id { found += "; window server front: \(front?.owner ?? "none")" }
            let fallback = WindowAX.window(ofProcess: info.pid, frame: info.bounds)
            let fallbackMs = ms(since: started)
            var axTimes: [Double] = []
            var cgTimes: [Double] = []
            if let window = fallback ?? WindowAX.window(at: appKitPoint) {
                for _ in 0..<10 {
                    started = Date()
                    _ = WindowAX.frame(window)
                    axTimes.append(ms(since: started))
                    started = Date()
                    _ = WindowServer.bounds(of: info.id)
                    cgTimes.append(ms(since: started))
                }
            }
            func stat(_ t: [Double]) -> String {
                t.isEmpty ? "-" : String(format: "avg %.1f max %.1f ms", t.reduce(0, +) / Double(t.count), t.max()!)
            }
            print("probe: \(label): hit-test \(found) in \(Int(lookupMs)) ms; by frame \(fallback == nil ? "none" : "found") in \(Int(fallbackMs)) ms; app frame \(stat(axTimes)); window server \(stat(cgTimes))")
        }
        print("selftest: PASS probe \(count) windows")
        return 0
    }

    private static func ms(since date: Date) -> Double {
        Date().timeIntervalSince(date) * 1000
    }

    private static func testWindow() -> Int32 {
        NSApp.setActivationPolicy(.accessory)
        let window = NSWindow(contentRect: CGRect(x: 200, y: 200, width: 420, height: 300),
                              styleMask: [.titled, .resizable, .closable], backing: .buffered, defer: false)
        window.title = "Kafel self-test"
        window.minSize = CGSize(width: 100, height: 80)
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.orderFrontRegardless()
        // Never outlive the test.
        DispatchQueue.main.asyncAfter(deadline: .now() + 90) { exit(0) }
        NSApp.run()
        return 0
    }

    private static func wait(_ seconds: TimeInterval) {
        RunLoop.current.run(until: Date(timeIntervalSinceNow: seconds))
    }
}
#endif

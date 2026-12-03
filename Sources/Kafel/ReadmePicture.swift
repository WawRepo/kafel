#if KAFEL_SELFTESTS
import AppKit
import KafelCore

/// The README's picture of Kafel's menu: a strip of desktop with the menu bar icon, and the open menu
/// under it. The screen rows (layout picker and switch) are the app's real `SwitchRow` views; the
/// screen names are made up.
/// Drawn by the `render` self-test, in light and dark.
final class ReadmeMenuPicture: NSView {
    static let size = CGSize(width: 440, height: 216)

    private let menuFrame = CGRect(x: 24, y: 38, width: 392, height: 156)
    /// False when a row needs more width than the menu has (its name would break onto 2 lines).
    private(set) var rowsFit = true
    private let iconFrame = CGRect(x: 30, y: 3, width: 34, height: 22)

    override var isFlipped: Bool { true }

    init() {
        super.init(frame: CGRect(origin: .zero, size: Self.size))
        let rows: [(String, String, Layout)] = [("Built-in Display", "3024 × 1964", .quarters),
                                                ("4K Display", "3840 × 2160", .columns)]
        for (index, (title, detail, layout)) in rows.enumerated() {
            let row = SwitchRow(title: title, detail: detail, isOn: true, layout: layout, onChange: { _ in }, onLayout: { _ in })
            rowsFit = rowsFit && row.frame.width <= menuFrame.width
            row.frame = CGRect(x: menuFrame.minX, y: menuFrame.minY + 30 + CGFloat(index) * SwitchRow.height,
                               width: menuFrame.width, height: SwitchRow.height)
            addSubview(row)
        }
    }

    required init?(coder: NSCoder) { nil }

    private var isDark: Bool { effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua }

    override func draw(_ dirtyRect: NSRect) {
        // A desktop.
        NSGradient(starting: NSColor(srgbRed: 0.33, green: 0.38, blue: 0.86, alpha: 1),
                   ending: NSColor(srgbRed: 0.18, green: 0.62, blue: 0.75, alpha: 1))!.draw(in: bounds, angle: 90)
        // The menu bar, with Kafel's icon pressed.
        (isDark ? NSColor.black.withAlphaComponent(0.35) : NSColor.white.withAlphaComponent(0.45)).setFill()
        CGRect(x: 0, y: 0, width: bounds.width, height: 28).fill()
        (isDark ? NSColor.white.withAlphaComponent(0.22) : NSColor.black.withAlphaComponent(0.12)).setFill()
        NSBezierPath(roundedRect: iconFrame, xRadius: 6, yRadius: 6).fill()
        symbol("square.grid.2x2", size: 14, color: .labelColor, centeredIn: iconFrame)
        for (index, name) in ["wifi", "battery.75percent", "magnifyingglass"].enumerated() {
            symbol(name, size: 14, color: .labelColor,
                   centeredIn: CGRect(x: bounds.width - 40 - CGFloat(index) * 34, y: 3, width: 30, height: 22))
        }

        // The menu.
        let panel = NSBezierPath(roundedRect: menuFrame, xRadius: 12, yRadius: 12)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
        shadow.shadowBlurRadius = 18
        shadow.shadowOffset = NSSize(width: 0, height: -6)
        shadow.set()
        (isDark ? NSColor(white: 0.17, alpha: 1) : NSColor(white: 0.965, alpha: 1)).setFill()
        panel.fill()
        NSGraphicsContext.restoreGraphicsState()
        (isDark ? NSColor.white.withAlphaComponent(0.18) : NSColor.black.withAlphaComponent(0.12)).setStroke()
        panel.lineWidth = 0.5
        panel.stroke()

        let x = menuFrame.minX + SwitchRow.leading
        text("Kafel is on for", at: CGPoint(x: x, y: menuFrame.minY + 9),
             font: .boldSystemFont(ofSize: 11), color: .secondaryLabelColor)
        var y = menuFrame.minY + 30 + 2 * SwitchRow.height + 5
        separator(at: y)
        text("Accessibility: allowed", at: CGPoint(x: x, y: y + 6), font: .menuFont(ofSize: 0), color: .tertiaryLabelColor)
        y += 30
        separator(at: y)
        symbol("xmark.square", size: 13, color: .labelColor, centeredIn: CGRect(x: x - 2, y: y + 6, width: 18, height: 18))
        text("Quit Kafel", at: CGPoint(x: x + 24, y: y + 6), font: .menuFont(ofSize: 0), color: .labelColor)
        let shortcut = NSAttributedString(string: "⌘Q", attributes: [.font: NSFont.menuFont(ofSize: 0),
                                                                     .foregroundColor: NSColor.tertiaryLabelColor])
        shortcut.draw(at: CGPoint(x: menuFrame.maxX - SwitchRow.trailing - shortcut.size().width, y: y + 6))
    }

    private func separator(at y: CGFloat) {
        NSColor.separatorColor.setFill()
        CGRect(x: menuFrame.minX + 12, y: y, width: menuFrame.width - 24, height: 1).fill()
    }

    private func text(_ string: String, at point: CGPoint, font: NSFont, color: NSColor) {
        NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: color]).draw(at: point)
    }

    private func symbol(_ name: String, size: CGFloat, color: NSColor, centeredIn rect: CGRect) {
        let configuration = NSImage.SymbolConfiguration(pointSize: size, weight: .regular)
            .applying(NSImage.SymbolConfiguration(hierarchicalColor: color))
        guard let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(configuration) else { return }
        let imageSize = image.size
        image.draw(in: CGRect(x: rect.midX - imageSize.width / 2, y: rect.midY - imageSize.height / 2,
                              width: imageSize.width, height: imageSize.height),
                   from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }

    /// Writes the picture at 2x to `path`.
    static func write(appearance: NSAppearance.Name, to path: String) -> Bool {
        let view = ReadmeMenuPicture()
        guard view.rowsFit else { return false }
        view.appearance = NSAppearance(named: appearance)
        view.layoutSubtreeIfNeeded()
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2),
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return false }
        rep.size = size
        view.cacheDisplay(in: view.bounds, to: rep)
        guard let png = rep.representation(using: .png, properties: [:]) else { return false }
        return FileManager.default.createFile(atPath: path, contents: png)
    }
}
#endif

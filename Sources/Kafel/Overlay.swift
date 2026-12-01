import AppKit
import KafelCore

/// A see-through window over the split area of one screen. It draws the parts of the screen's layout
/// and lights the one the window will fill. It never takes a click.
final class Overlay {
    private var panel: NSPanel?
    private let view = OverlayView()
    private var shown: SnapTarget?

    func show(_ target: SnapTarget) {
        guard target != shown else { return }
        shown = target
        let panel = self.panel ?? makePanel()
        if panel.frame != target.area { panel.setFrame(target.area, display: false) }
        view.model = OverlayView.Model(target: target)
        panel.orderFrontRegardless()
    }

    func hide() {
        shown = nil
        panel?.orderOut(nil)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        panel.contentView = view
        self.panel = panel
        return panel
    }
}

final class OverlayView: NSView {
    struct Model: Equatable {
        /// The parts in the view's coordinates, in `layout.tiles` order.
        var tiles: [Tile]
        var frames: [CGRect]
        var lit: Tile
        /// The lit part's size in pixels, for example "1920 × 1068".
        var label: String

        init(target: SnapTarget) {
            let grid = TileGrid(area: target.area, layout: target.layout)
            let origin = target.area.origin
            tiles = target.layout.tiles
            frames = grid.frames.map { $0.offsetBy(dx: -origin.x, dy: -origin.y) }
            lit = target.tile
            label = "\(Int(target.pixelSize.width.rounded())) × \(Int(target.pixelSize.height.rounded()))"
        }
    }

    var model: Model? {
        didSet { if model != oldValue { needsDisplay = true } }
    }

    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard let model else { return }
        let accent = NSColor.controlAccentColor
        for (tile, frame) in zip(model.tiles, model.frames) {
            let lit = tile == model.lit
            let path = NSBezierPath(roundedRect: frame.insetBy(dx: 8, dy: 8), xRadius: 14, yRadius: 14)
            (lit ? accent.withAlphaComponent(0.30) : NSColor.black.withAlphaComponent(0.10)).setFill()
            path.fill()
            // A dark line under a light one: the edges show on light and dark windows.
            path.lineWidth = lit ? 6 : 4
            NSColor.black.withAlphaComponent(0.30).setStroke()
            path.stroke()
            path.lineWidth = lit ? 3 : 1.5
            (lit ? accent : NSColor.white.withAlphaComponent(0.75)).setStroke()
            path.stroke()
            if lit { drawLabel(model.label, in: frame) }
        }
    }

    private func drawLabel(_ text: String, in frame: CGRect) {
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.6)
        shadow.shadowBlurRadius = 6
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: min(56, frame.height / 10), weight: .semibold),
            .foregroundColor: NSColor.white,
            .shadow: shadow,
        ]
        let string = NSAttributedString(string: text, attributes: attributes)
        let size = string.size()
        string.draw(at: CGPoint(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2))
    }
}

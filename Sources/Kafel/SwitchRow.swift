import AppKit
import KafelCore

/// A menu row for one screen: a name, a grey detail, a layout picker (4 quarters, or 2 halves top and
/// bottom or left and right) and an
/// Apple on/off switch on the right. A click on the switch or anywhere on the row outside the picker
/// flips the switch. As the view of a menu item, it keeps the menu open.
final class SwitchRow: NSView {
    /// Lines the name up with the menu's own text (section header, "Accessibility: allowed").
    static let leading: CGFloat = 21
    static let trailing: CGFloat = 14
    static let height: CGFloat = 28

    let toggle = NSSwitch()
    let picker: NSSegmentedControl
    private let onChange: (Bool) -> Void
    private let onLayout: (Layout) -> Void

    /// What each layout is called in the picker's tooltips and for VoiceOver.
    static func name(of layout: Layout) -> String {
        switch layout {
        case .quarters: return "4 quarters"
        case .halves: return "2 halves: top and bottom"
        case .columns: return "2 halves: left and right"
        }
    }

    /// The picker's icons: the screen split in 4, into top and bottom, and into left and right.
    static func image(of layout: Layout) -> NSImage? {
        switch layout {
        case .quarters: return NSImage(systemSymbolName: "rectangle.split.2x2", accessibilityDescription: name(of: layout))
        case .halves: return NSImage(systemSymbolName: "rectangle.split.1x2", accessibilityDescription: name(of: layout))
        case .columns: return NSImage(systemSymbolName: "rectangle.split.2x1", accessibilityDescription: name(of: layout))
        }
    }

    init(title: String, detail: String, isOn: Bool, layout: Layout,
         onChange: @escaping (Bool) -> Void, onLayout: @escaping (Layout) -> Void) {
        self.onChange = onChange
        self.onLayout = onLayout
        picker = NSSegmentedControl(images: Layout.allCases.map { Self.image(of: $0) ?? NSImage() },
                                    trackingMode: .selectOne, target: nil, action: nil)
        super.init(frame: .zero)

        let text = NSMutableAttributedString(string: title, attributes: [
            .font: NSFont.menuFont(ofSize: 0), .foregroundColor: NSColor.labelColor,
        ])
        text.append(NSAttributedString(string: "  \(detail)", attributes: [
            .font: NSFont.menuFont(ofSize: 0), .foregroundColor: NSColor.secondaryLabelColor,
        ]))
        let label = NSTextField(labelWithAttributedString: text)
        label.lineBreakMode = .byTruncatingTail
        label.translatesAutoresizingMaskIntoConstraints = false
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        picker.controlSize = .small
        picker.selectedSegment = Layout.allCases.firstIndex(of: layout) ?? 0
        for (segment, choice) in Layout.allCases.enumerated() {
            picker.setToolTip(Self.name(of: choice), forSegment: segment)
        }
        picker.setAccessibilityLabel("Layout for \(title)")
        picker.target = self
        picker.action = #selector(picked)
        picker.isEnabled = isOn
        picker.translatesAutoresizingMaskIntoConstraints = false

        toggle.controlSize = .small
        toggle.state = isOn ? .on : .off
        toggle.target = self
        toggle.action = #selector(switched)
        toggle.setAccessibilityLabel(title)
        toggle.translatesAutoresizingMaskIntoConstraints = false

        addSubview(label)
        addSubview(picker)
        addSubview(toggle)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.leading),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            picker.leadingAnchor.constraint(greaterThanOrEqualTo: label.trailingAnchor, constant: 20),
            picker.centerYAnchor.constraint(equalTo: centerYAnchor),
            toggle.leadingAnchor.constraint(equalTo: picker.trailingAnchor, constant: 10),
            toggle.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.trailing),
            toggle.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        // The menu takes its width from the widest row and stretches the others to it.
        let width = Self.leading + label.intrinsicContentSize.width + 20 + picker.intrinsicContentSize.width + 10
            + toggle.intrinsicContentSize.width + Self.trailing
        setFrameSize(NSSize(width: ceil(width), height: Self.height))
        autoresizingMask = [.width]
    }

    required init?(coder: NSCoder) { nil }

    /// A click on the row, outside the switch and the picker.
    override func mouseUp(with event: NSEvent) {
        flip()
    }

    func flip() {
        toggle.state = toggle.state == .on ? .off : .on
        switched()
    }

    /// Picks a layout, as a click on its icon does.
    func pick(_ layout: Layout) {
        picker.selectedSegment = Layout.allCases.firstIndex(of: layout) ?? 0
        picked()
    }

    var layout: Layout { Layout.allCases[max(0, picker.selectedSegment)] }

    @objc private func switched() {
        picker.isEnabled = toggle.state == .on
        onChange(toggle.state == .on)
    }

    @objc private func picked() {
        onLayout(layout)
    }
}

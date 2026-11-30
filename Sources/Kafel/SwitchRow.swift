import AppKit

/// A menu row: a name, a grey detail, and an Apple on/off switch on the right. A click on the switch
/// or anywhere on the row flips it. As the view of a menu item, it keeps the menu open.
final class SwitchRow: NSView {
    /// Lines the name up with the menu's own text (section header, "Accessibility: allowed").
    static let leading: CGFloat = 21
    static let trailing: CGFloat = 14
    static let height: CGFloat = 28

    let toggle = NSSwitch()
    private let onChange: (Bool) -> Void

    init(title: String, detail: String, isOn: Bool, onChange: @escaping (Bool) -> Void) {
        self.onChange = onChange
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

        toggle.controlSize = .small
        toggle.state = isOn ? .on : .off
        toggle.target = self
        toggle.action = #selector(switched)
        toggle.setAccessibilityLabel(title)
        toggle.translatesAutoresizingMaskIntoConstraints = false

        addSubview(label)
        addSubview(toggle)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Self.leading),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            toggle.leadingAnchor.constraint(greaterThanOrEqualTo: label.trailingAnchor, constant: 20),
            toggle.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.trailing),
            toggle.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        // The menu takes its width from the widest row and stretches the others to it.
        let width = Self.leading + label.intrinsicContentSize.width + 20 + toggle.intrinsicContentSize.width + Self.trailing
        setFrameSize(NSSize(width: ceil(width), height: Self.height))
        autoresizingMask = [.width]
    }

    required init?(coder: NSCoder) { nil }

    /// A click on the row, outside the switch.
    override func mouseUp(with event: NSEvent) {
        flip()
    }

    func flip() {
        toggle.state = toggle.state == .on ? .off : .on
        switched()
    }

    @objc private func switched() {
        onChange(toggle.state == .on)
    }
}

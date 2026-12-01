/// The layout per screen. Kafel saves only the screens that are not on the default (4 quarters), so a
/// new screen starts with 4 quarters.
public struct ScreenLayouts: Equatable, Sendable {
    public private(set) var chosen: [String: Layout]

    /// `saved` is the value from `saved` below. Unknown names are left out.
    public init(saved: [String: String] = [:]) {
        chosen = saved.compactMapValues(Layout.init(rawValue:)).filter { $0.value != .quarters }
    }

    public func layout(of screenID: String) -> Layout {
        chosen[screenID] ?? .quarters
    }

    public mutating func set(_ screenID: String, _ layout: Layout) {
        chosen[screenID] = layout == .quarters ? nil : layout
    }

    /// The value to save: screen id to layout name.
    public var saved: [String: String] { chosen.mapValues(\.rawValue) }
}

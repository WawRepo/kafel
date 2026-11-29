/// The tick box per screen. Kafel saves the screens that are off, so a new screen starts on.
public struct ScreenSwitches: Equatable, Sendable {
    public private(set) var off: Set<String>

    public init(off: [String] = []) {
        self.off = Set(off)
    }

    public func isOn(_ screenID: String) -> Bool {
        !off.contains(screenID)
    }

    public mutating func toggle(_ screenID: String) {
        if off.contains(screenID) {
            off.remove(screenID)
        } else {
            off.insert(screenID)
        }
    }

    /// The value to save, in a fixed order.
    public var saved: [String] { off.sorted() }
}

import CoreGraphics

/// One of the four equal parts of a screen.
public enum Quarter: Int, CaseIterable, Sendable {
    case topLeft, topRight, bottomLeft, bottomRight

    public var name: String {
        switch self {
        case .topLeft: return "top left"
        case .topRight: return "top right"
        case .bottomLeft: return "bottom left"
        case .bottomRight: return "bottom right"
        }
    }
}

/// Splits an area into 4 quarters that cover it with no gap and no overlap.
///
/// Coordinates are AppKit's: y grows up, so "top" is the larger y. Sizes are whole points: when a
/// side has an odd length, the right column and the top row get the extra point.
public struct QuarterGrid: Equatable, Sendable {
    public let area: CGRect

    public init(area: CGRect) {
        self.area = area.standardized
    }

    /// Width of the left column.
    public var leftWidth: CGFloat { (area.width / 2).rounded(.down) }
    /// Height of the bottom row.
    public var bottomHeight: CGFloat { (area.height / 2).rounded(.down) }

    private var splitX: CGFloat { area.minX + leftWidth }
    private var splitY: CGFloat { area.minY + bottomHeight }

    public func frame(of quarter: Quarter) -> CGRect {
        let rightWidth = area.maxX - splitX
        let topHeight = area.maxY - splitY
        switch quarter {
        case .topLeft: return CGRect(x: area.minX, y: splitY, width: leftWidth, height: topHeight)
        case .topRight: return CGRect(x: splitX, y: splitY, width: rightWidth, height: topHeight)
        case .bottomLeft: return CGRect(x: area.minX, y: area.minY, width: leftWidth, height: bottomHeight)
        case .bottomRight: return CGRect(x: splitX, y: area.minY, width: rightWidth, height: bottomHeight)
        }
    }

    /// The quarter under a point. A point on a split line belongs to the right or top quarter. A
    /// point outside the area (for example in the menu bar) gets the nearest quarter.
    public func quarter(at point: CGPoint) -> Quarter {
        let left = point.x < splitX
        let top = point.y >= splitY
        switch (top, left) {
        case (true, true): return .topLeft
        case (true, false): return .topRight
        case (false, true): return .bottomLeft
        case (false, false): return .bottomRight
        }
    }
}

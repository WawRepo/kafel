import CoreGraphics

/// How a screen splits. The person picks it per screen in the menu.
public enum Layout: String, CaseIterable, Sendable {
    /// 4 equal quarters: 2 columns and 2 rows. The default.
    case quarters
    /// 2 halves, one above the other: top and bottom, each the full width.
    case halves
    /// 2 halves side by side: left and right, each the full height.
    case columns

    /// The parts of the layout, in reading order.
    public var tiles: [Tile] {
        switch self {
        case .quarters: return [.topLeft, .topRight, .bottomLeft, .bottomRight]
        case .halves: return [.top, .bottom]
        case .columns: return [.left, .right]
        }
    }
}

/// One part of a screen.
public enum Tile: Int, CaseIterable, Sendable {
    case topLeft, topRight, bottomLeft, bottomRight
    case top, bottom
    case left, right

    public var name: String {
        switch self {
        case .topLeft: return "top left"
        case .topRight: return "top right"
        case .bottomLeft: return "bottom left"
        case .bottomRight: return "bottom right"
        case .top: return "top half"
        case .bottom: return "bottom half"
        case .left: return "left half"
        case .right: return "right half"
        }
    }
}

/// Splits an area into the parts of a layout. The parts cover the area with no gap and no overlap.
///
/// Coordinates are AppKit's: y grows up, so "top" is the larger y. Sizes are whole points: when a
/// side has an odd length, the right column and the top row get the extra point. All layouts use the
/// same split lines, so the top half is as high as a top quarter and the left half is as wide as a
/// left quarter.
public struct TileGrid: Equatable, Sendable {
    public let area: CGRect
    public let layout: Layout

    public init(area: CGRect, layout: Layout = .quarters) {
        self.area = area.standardized
        self.layout = layout
    }

    /// Width of the left column.
    public var leftWidth: CGFloat { (area.width / 2).rounded(.down) }
    /// Height of the bottom row.
    public var bottomHeight: CGFloat { (area.height / 2).rounded(.down) }

    private var splitX: CGFloat { area.minX + leftWidth }
    private var splitY: CGFloat { area.minY + bottomHeight }

    /// The frames of the layout's parts, in `layout.tiles` order.
    public var frames: [CGRect] { layout.tiles.map(frame(of:)) }

    /// The frame of a part. A part of another layout gets its frame too (the self-tests use this).
    public func frame(of tile: Tile) -> CGRect {
        let rightWidth = area.maxX - splitX
        let topHeight = area.maxY - splitY
        switch tile {
        case .topLeft: return CGRect(x: area.minX, y: splitY, width: leftWidth, height: topHeight)
        case .topRight: return CGRect(x: splitX, y: splitY, width: rightWidth, height: topHeight)
        case .bottomLeft: return CGRect(x: area.minX, y: area.minY, width: leftWidth, height: bottomHeight)
        case .bottomRight: return CGRect(x: splitX, y: area.minY, width: rightWidth, height: bottomHeight)
        case .top: return CGRect(x: area.minX, y: splitY, width: area.width, height: topHeight)
        case .bottom: return CGRect(x: area.minX, y: area.minY, width: area.width, height: bottomHeight)
        case .left: return CGRect(x: area.minX, y: area.minY, width: leftWidth, height: area.height)
        case .right: return CGRect(x: splitX, y: area.minY, width: rightWidth, height: area.height)
        }
    }

    /// The part of the layout under a point. A point on a split line belongs to the right or top part.
    /// A point outside the area (for example in the menu bar) gets the nearest part.
    public func tile(at point: CGPoint) -> Tile {
        let left = point.x < splitX
        let top = point.y >= splitY
        switch (layout, top, left) {
        case (.halves, true, _): return .top
        case (.halves, false, _): return .bottom
        case (.columns, _, true): return .left
        case (.columns, _, false): return .right
        case (.quarters, true, true): return .topLeft
        case (.quarters, true, false): return .topRight
        case (.quarters, false, true): return .bottomLeft
        case (.quarters, false, false): return .bottomRight
        }
    }
}

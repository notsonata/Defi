import DefiModel

/// A side of a display that no other display touches, where a dragged file can rest.
public struct DragSessionEdge: Equatable, Sendable {
  public let x: Double
  public let top: Double
  public let bottom: Double
  /// -1 for a left edge, 1 for a right one.
  public let direction: Int

  public init(x: Double, top: Double, bottom: Double, direction: Int) {
    self.x = x
    self.top = top
    self.bottom = bottom
    self.direction = direction
  }
}

/// The outer side edges of `screens`: a side shared with a neighbouring display leads there instead.
public func dragSessionEdges(_ screens: [Rect]) -> [DragSessionEdge] {
  func touches(_ x: Double, _ screen: Rect, _ other: Rect) -> Bool {
    other != screen && other.y < screen.y + screen.height && other.y + other.height > screen.y
      && (abs(other.x - x) < 1 || abs(other.x + other.width - x) < 1)
  }
  return screens.flatMap { screen -> [DragSessionEdge] in
    let left = screen.x, right = screen.x + screen.width
    var edges: [DragSessionEdge] = []
    if !screens.contains(where: { touches(left, screen, $0) }) {
      edges.append(DragSessionEdge(x: left, top: screen.y, bottom: screen.y + screen.height, direction: -1))
    }
    if !screens.contains(where: { touches(right, screen, $0) }) {
      edges.append(DragSessionEdge(x: right, top: screen.y, bottom: screen.y + screen.height, direction: 1))
    }
    return edges
  }
}

/// Steps the strip a column at a time while a dragged file or text rests at a side edge,
/// as macOS moves to the next Space.
public struct DragSessionEdgeDwell: Equatable, Sendable {
  /// Points from the edge that count as at the edge.
  public static let zoneWidth = 8.0
  /// Seconds at the edge before the first step: a drag passing by does not scroll.
  public static let dwell = 0.3
  /// Seconds between later steps while the pointer stays.
  public static let repeatInterval = 0.45

  private var direction = 0
  private var nextStep = 0.0

  public init() {}

  /// The direction to step now, if any.
  public mutating func update(x: Double, y: Double, time: Double, edges: [DragSessionEdge]) -> Int? {
    let edge = edges.first { edge in
      y >= edge.top && y < edge.bottom
        && (edge.direction < 0 ? x <= edge.x + Self.zoneWidth : x >= edge.x - Self.zoneWidth)
    }
    guard let edge else {
      direction = 0
      return nil
    }
    guard edge.direction == direction else {
      direction = edge.direction
      nextStep = time + Self.dwell
      return nil
    }
    guard time >= nextStep else { return nil }
    nextStep = time + Self.repeatInterval
    return direction
  }

  public mutating func reset() { direction = 0 }
}

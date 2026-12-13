import DefiModel
import Foundation

extension RuntimeState {
  /// Records the width of the column holding `windowID` for the window's app.
  /// Called only where the user chose the width, never after Defi settles or clamps one.
  public mutating func rememberAppWidth(of windowID: WindowID) {
    guard remembersAppWidths, let appID = windows[windowID]?.appID.lowercased(), !appID.isEmpty,
      let location = location(containing: windowID),
      let (monitorIndex, workspaceIndex) = workspaceLocation(for: location.workspaceID),
      let column = monitors[monitorIndex].workspaces[workspaceIndex].columns.first(where: {
        $0.windows.contains(windowID)
      }),
      appWidths[appID] != column.width
    else { return }
    appWidths[appID] = column.width
    appWidthsGeneration &+= 1
  }

  /// The rule's width first, then the app's remembered width, then the default.
  func openingColumnWidth(appID: String, ruleWidth: Double?, defaultWidth: Double) -> ColumnWidth {
    if let ruleWidth { return .fraction(ruleWidth) }
    if remembersAppWidths, let remembered = appWidths[appID.lowercased()] { return remembered }
    return .fraction(defaultWidth)
  }
}

/// One saved width; fractions stay fractions and points stay points.
public struct StoredAppWidth: Codable, Equatable, Sendable {
  public var fraction: Double?
  public var points: Double?

  public init(_ width: ColumnWidth) {
    switch width {
    case .fraction(let value): fraction = value
    case .pixels(let value): points = value
    }
  }

  public var width: ColumnWidth? {
    if let fraction, fraction.isFinite, fraction > 0, fraction <= 1 { return .fraction(fraction) }
    if let points, points.isFinite, points > 0 { return .pixels(points) }
    return nil
  }
}

public func encodeAppWidths(_ widths: [String: ColumnWidth]) throws -> Data {
  let encoder = JSONEncoder()
  encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
  return try encoder.encode(widths.mapValues(StoredAppWidth.init))
}

/// A missing or unreadable file, or a bad entry, leaves the defaults.
public func decodeAppWidths(_ data: Data?) -> [String: ColumnWidth] {
  guard let data, let stored = try? JSONDecoder().decode([String: StoredAppWidth].self, from: data) else {
    return [:]
  }
  return Dictionary(uniqueKeysWithValues: stored.compactMap { key, value in
    value.width.map { (key.lowercased(), $0) }
  })
}

/// Which trackpad swipes do what.
public enum GestureLayout: String, Codable, Equatable, Sendable, CaseIterable {
  /// The strip, workspace and Overview swipes as `[input]` sets them up one by one.
  case classic
  /// Four fingers for everything: sideways moves the strip, up opens the Overview, and down
  /// cycles the windows of the focused column, or closes the Overview while it is open.
  case desk
}

/// How a released trackpad swipe picks its column or workspace.
public enum SwipeRelease: String, Codable, Equatable, Sendable, CaseIterable {
  /// Where the release's momentum would carry the strip, nearest resting place first.
  case nearest
  /// The way the fingers were moving as they lifted, as macOS Spaces does.
  case direction
}

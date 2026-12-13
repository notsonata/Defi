import DefiModel

/// Release speeds below this, in points per second, count as fingers that slowed to settle.
public let swipeSettleFullscreenSpeed: Double = 300

/// Whether a sideways swipe enters the native fullscreen Space of the placeholder it settled on:
/// the swipe moved the selection onto the placeholder and the fingers had slowed down, so a fast
/// flick across placeholders enters none.
public func swipeSettleEntersFullscreen(
  enabled: Bool,
  selected: WindowID?,
  previouslySelected: WindowID?,
  placeholders: Set<WindowID>,
  releaseSpeed: Double
) -> Bool {
  guard enabled, let selected, selected != previouslySelected, placeholders.contains(selected) else {
    return false
  }
  return abs(releaseSpeed) < swipeSettleFullscreenSpeed
}

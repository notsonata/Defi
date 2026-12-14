import DefiModel

/// When a direction-first release commits: the fingers moving the swipe's way at
/// `speed` points per second or more, after `travel` of one step.
public struct SwipeReleaseThresholds: Equatable, Sendable {
  public var travel: Double
  public var speed: Double

  public init(travel: Double, speed: Double) {
    self.travel = travel
    self.speed = speed
  }

  /// Strip and workspace swipes.
  public static let strip = SwipeReleaseThresholds(travel: 0.10, speed: 300)
  /// Single steps inside a native fullscreen Space.
  public static let fullscreen = SwipeReleaseThresholds(travel: 0.15, speed: 450)
}

public enum SwipeReleaseDecision: Equatable, Sendable {
  /// Steps from where the swipe started: 0 returns there, 1 or -1 goes one step.
  case step(Int)
  /// The fingers were nearly still: the nearest resting place decides.
  case nearest
}

/// Where a direction-first swipe settles. `progress` and `speed` are scaled points along the
/// axis, positive toward step 1; `stepSize` is the distance of one step that way; `reach`
/// holds the steps that exist.
public func directionFirstSwipeRelease(
  progress: Double,
  speed: Double,
  stepSize: Double,
  reach: ClosedRange<Int>,
  thresholds: SwipeReleaseThresholds = .strip
) -> SwipeReleaseDecision {
  guard abs(speed) >= thresholds.speed else { return .nearest }
  // Moving back against the swipe, or a twitch short of the threshold, returns.
  guard progress * speed > 0, stepSize > 0 else { return .step(0) }
  let committed = directionFirstSwipeDetent(
    progress: progress, stepSize: stepSize, reach: reach, thresholds: thresholds)
  return .step(committed)
}

/// The step a direction-first release would commit to if the fingers lifted now, moving:
/// what the haptic detent marks.
public func directionFirstSwipeDetent(
  progress: Double,
  stepSize: Double,
  reach: ClosedRange<Int>,
  thresholds: SwipeReleaseThresholds = .strip
) -> Int {
  guard stepSize > 0, abs(progress) >= thresholds.travel * stepSize else { return 0 }
  let direction = progress > 0 ? 1 : -1
  return reach.contains(direction) ? direction : 0
}

extension ScrollGestureSnapRests {
  /// Where a sideways direction-first release settles, or nil when the nearest resting
  /// place decides. `progress` and `speed` are scaled points toward later columns; `current`
  /// is where the strip is drawn, in strip widths. A swipe that carried the strip past the
  /// next column goes on to the resting place ahead of the fingers, so it can pass several.
  public func directionFirstRelease(
    progress: Double, speed: Double, stripWidth: Double, current: Double? = nil,
    thresholds: SwipeReleaseThresholds = .strip
  ) -> (column: Int, offset: Double, focus: ScrollFocus?)? {
    if let current, abs(speed) >= thresholds.speed,
      let passed = passing(current: current, direction: speed > 0 ? 1 : -1, threshold: thresholds.travel)
    {
      return passed
    }
    let toward = adjacent(progress >= 0 ? 1 : -1)
    switch directionFirstSwipeRelease(
      progress: progress, speed: speed,
      stepSize: toward.map { $0.distance * stripWidth } ?? 0,
      reach: reach, thresholds: thresholds)
    {
    case .nearest: return nil
    case .step(let step):
      guard step != 0, let next = adjacent(step) else { return origin }
      return (next.column, next.offset, next.focus)
    }
  }

  /// The column a moving release at `progress` would land on, for the haptic detent.
  public func directionFirstDetent(
    progress: Double, stripWidth: Double, current: Double? = nil, thresholds: SwipeReleaseThresholds = .strip
  ) -> Int? {
    if let current, progress != 0,
      let passed = passing(current: current, direction: progress > 0 ? 1 : -1, threshold: thresholds.travel)
    {
      return passed.column
    }
    let toward = adjacent(progress >= 0 ? 1 : -1)
    let step = directionFirstSwipeDetent(
      progress: progress, stepSize: toward.map { $0.distance * stripWidth } ?? 0,
      reach: reach, thresholds: thresholds)
    return step == 0 ? origin?.column : adjacent(step)?.column
  }

  private var reach: ClosedRange<Int> {
    (adjacent(-1) == nil ? 0 : -1)...(adjacent(1) == nil ? 0 : 1)
  }
}

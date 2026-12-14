import DefiCore
import DefiModel
import Testing

struct SwipeReleaseTests {
  private let viewport = Rect(x: 0, y: 0, width: 1_000, height: 700)

  @Test(arguments: [
    (120.0, 600.0, SwipeReleaseDecision.step(1)), (-120.0, -600.0, .step(-1)),
    (120.0, 100.0, .nearest), (800.0, -600.0, .step(0)), (-800.0, 600.0, .step(0)),
    (800.0, 50.0, .nearest), (60.0, 600.0, .step(0)), (100.0, 300.0, .step(1)),
  ])
  func `A release commits by the fingers' direction when they move`(
    progress: Double, speed: Double, decision: SwipeReleaseDecision
  ) {
    #expect(directionFirstSwipeRelease(progress: progress, speed: speed, stepSize: 1_000, reach: -1...1) == decision)
  }

  @Test(arguments: [(-1...0, 500.0, 900.0), (0...1, -500.0, -900.0), (0...0, 500.0, 900.0)])
  func `A release at the first or last step stays where it started`(reach: ClosedRange<Int>, progress: Double, speed: Double) {
    #expect(directionFirstSwipeRelease(progress: progress, speed: speed, stepSize: 1_000, reach: reach) == .step(0))
    #expect(directionFirstSwipeDetent(progress: progress, stepSize: 1_000, reach: reach) == 0)
  }

  @Test(arguments: [(99.0, 0), (100.0, 1), (-100.0, -1), (-99.0, 0)])
  func `The detent marks a tenth of a step`(progress: Double, step: Int) {
    #expect(directionFirstSwipeDetent(progress: progress, stepSize: 1_000, reach: -1...1) == step)
  }

  @Test
  func `Fullscreen steps keep their firmer thresholds`() {
    let fullscreen = SwipeReleaseThresholds.fullscreen
    #expect(directionFirstSwipeRelease(progress: 151, speed: 450, stepSize: 1_000, reach: -1...1, thresholds: fullscreen) == .step(1))
    #expect(directionFirstSwipeRelease(progress: 149, speed: 450, stepSize: 1_000, reach: -1...1, thresholds: fullscreen) == .step(0))
    #expect(directionFirstSwipeRelease(progress: 151, speed: 449, stepSize: 1_000, reach: -1...1, thresholds: fullscreen) == .nearest)
  }

  private func rests(focused: Int) throws -> ScrollGestureSnapRests {
    let workspace = makeWorkspace(fracCols(0.5, count: 4), focused: focused)
    let rest = focusedColumnScrollTarget(workspace: workspace, viewport: viewport, settings: LayoutSettings()).offset
    return try #require(ScrollGestureSnapRests(workspace: workspace, viewport: viewport, settings: LayoutSettings(), rest: rest))
  }

  @Test(arguments: [(0, 1, 1), (2, -1, 1), (2, 1, 3), (1, -1, 0)])
  func `A short fast swipe moves to the next column`(focused: Int, direction: Int, column: Int) throws {
    let rests = try rests(focused: focused)
    let step = try #require(rests.adjacent(direction))
    let progress = Double(direction) * step.distance * 1_000 * 0.12
    let landing = try #require(rests.directionFirstRelease(
      progress: progress, speed: Double(direction) * 600, stripWidth: 1_000))
    #expect(landing.column == column && abs(landing.offset - step.offset) < 1e-9)
    #expect(rests.directionFirstDetent(progress: progress, stripWidth: 1_000) == column)
  }

  @Test(arguments: [0, 3])
  func `A fast swipe past the end of the strip returns to the selected column`(focused: Int) throws {
    let rests = try rests(focused: focused)
    let direction = focused == 0 ? -1.0 : 1.0
    let landing = try #require(rests.directionFirstRelease(progress: direction * 400, speed: direction * 900, stripWidth: 1_000))
    let origin = try #require(rests.origin)
    #expect(landing.column == focused && abs(landing.offset - origin.offset) < 1e-9)
  }

  @Test
  func `A long swipe pulled back returns and a slow release falls to the nearest column`() throws {
    let rests = try rests(focused: 1)
    let back = try #require(rests.directionFirstRelease(progress: 450, speed: -700, stripWidth: 1_000))
    #expect(back.column == 1)
    #expect(rests.directionFirstRelease(progress: 450, speed: 40, stripWidth: 1_000) == nil)
  }

  @Test
  func `A long fast swipe passes several columns`() throws {
    let rests = try rests(focused: 0)
    let origin = try #require(rests.origin)
    let far = try #require(rests.passing(current: origin.offset + 10, direction: 1, threshold: 0.1))
    #expect(far.column == 3)
    let landing = try #require(rests.directionFirstRelease(
      progress: 1_000, speed: 900, stripWidth: 1_000, current: origin.offset + 1.0))
    #expect(landing.column > 1)
    #expect(rests.directionFirstDetent(progress: 1_000, stripWidth: 1_000, current: origin.offset + 1.0) == landing.column)
  }

  @Test
  func `A long swipe moving back at the end settles just behind, not where it started`() throws {
    let rests = try rests(focused: 0)
    let origin = try #require(rests.origin)
    let far = try #require(rests.passing(current: origin.offset + 10, direction: 1, threshold: 0.1))
    let back = try #require(rests.directionFirstRelease(
      progress: 1_000, speed: -700, stripWidth: 1_000, current: far.offset - 0.2))
    #expect(back.column > 0 && back.column < far.column)
  }

  @Test
  func `A swipe short of the next resting place moves on, not back`() throws {
    let rests = try rests(focused: 0)
    let origin = try #require(rests.origin)
    let step = try #require(rests.adjacent(1))
    #expect(rests.passing(current: origin.offset + step.distance * 0.5, direction: 1, threshold: 0.1) == nil)
    let landing = try #require(rests.directionFirstRelease(
      progress: step.distance * 120, speed: 600, stripWidth: 1_000, current: origin.offset + step.distance * 0.12))
    #expect(landing.column >= step.column && landing.offset > origin.offset + step.distance * 0.12)
  }
}

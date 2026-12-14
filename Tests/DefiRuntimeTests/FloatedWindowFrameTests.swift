import DefiModel
import Testing

@testable import DefiRuntime

struct FloatedWindowFrameTests {
  private let viewport = Rect(x: 0, y: 37, width: 1600, height: 1000)

  @Test("A full-size tiled window floats smaller and centered")
  func fullSizeWindowShrinksAndCenters() {
    let floated = floatedWindowFrame(Rect(x: 2, y: 39, width: 1596, height: 996), in: viewport)
    #expect(floated == Rect(x: 200, y: 162, width: 1200, height: 750))
  }

  @Test("A narrow column keeps its width and moves to the middle")
  func narrowColumnKeepsItsWidth() {
    let floated = floatedWindowFrame(Rect(x: 2, y: 39, width: 600, height: 996), in: viewport)
    #expect(floated == Rect(x: 500, y: 162, width: 600, height: 750))
  }
}

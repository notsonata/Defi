import DefiModel
import Testing

@testable import DefiCore

struct DragSessionEdgeTests {
  private let main = Rect(x: 0, y: 0, width: 1_000, height: 800)

  @Test
  func `A side shared with another display is no edge`() {
    let edges = dragSessionEdges([main, Rect(x: 1_000, y: 0, width: 800, height: 600)])
    #expect(edges.map(\.x) == [0, 1_800])
    #expect(edges.map(\.direction) == [-1, 1])
  }

  @Test
  func `Resting at an edge steps after the dwell, then repeats`() {
    let edges = dragSessionEdges([main])
    var dwell = DragSessionEdgeDwell()
    #expect(dwell.update(x: 998, y: 400, time: 0, edges: edges) == nil)
    #expect(dwell.update(x: 999, y: 400, time: 0.25, edges: edges) == nil)
    #expect(dwell.update(x: 999, y: 400, time: 0.31, edges: edges) == 1)
    #expect(dwell.update(x: 999, y: 400, time: 0.7, edges: edges) == nil)
    #expect(dwell.update(x: 999, y: 400, time: 0.77, edges: edges) == 1)
  }

  @Test
  func `Leaving the edge starts the dwell again`() {
    let edges = dragSessionEdges([main])
    var dwell = DragSessionEdgeDwell()
    _ = dwell.update(x: 2, y: 400, time: 0, edges: edges)
    #expect(dwell.update(x: 500, y: 400, time: 0.3, edges: edges) == nil)
    #expect(dwell.update(x: 2, y: 400, time: 0.5, edges: edges) == nil)
    #expect(dwell.update(x: 2, y: 400, time: 0.75, edges: edges) == nil)
    #expect(dwell.update(x: 2, y: 400, time: 0.81, edges: edges) == -1)
  }
}

import DefiModel
import DefiRuntime
import Testing

struct MouseDropFloatTests {
  private let monitorID = MonitorID(rawValue: 1)
  private let screen = Rect(x: 0, y: 0, width: 1_000, height: 700)

  @Test
  func `A drop tiles near the side edges and the top and floats elsewhere`() {
    #expect(mouseDropTiles(at: (40, 400), screen: screen))
    #expect(mouseDropTiles(at: (960, 400), screen: screen))
    #expect(mouseDropTiles(at: (500, 20), screen: screen))
    #expect(!mouseDropTiles(at: (500, 400), screen: screen))
    #expect(!mouseDropTiles(at: (500, 690), screen: screen))
  }

  @Test
  func `A tiled window dropped mid screen floats and tiles again at an edge`() throws {
    var state = try makeRuntimeState(windowCount: 3, monitorID: monitorID)
    let id = WindowID(rawValue: 2)
    #expect(floatDroppedWindow(id, state: &state))
    #expect(state.windows[id]?.floating == true)
    #expect(state.monitors[0].workspaces[0].floatingWindows == [id])
    #expect(!state.monitors[0].workspaces[0].columns.flatMap(\.windows).contains(id))
    #expect(!floatDroppedWindow(id, state: &state))

    #expect(tileDroppedFloatingWindow(id, pointer: (20, 350), state: &state, viewports: [monitorID: screen]))
    #expect(state.windows[id]?.floating == false)
    #expect(state.monitors[0].workspaces[0].floatingWindows.isEmpty)
    #expect(state.monitors[0].workspaces[0].columns.flatMap(\.windows).contains(id))
  }
}

import DefiConfig
import DefiModel
import Testing

@testable import DefiRuntime

struct FloatNewWindowsTests {
  private let monitorID = mid(1)

  @Test
  func `A new window opens floating at its own frame`() throws {
    var state = try makeState(tiled: [window(10)])
    let opened = window(11)
    reconcileWindows([window(10), opened], config: floatingConfig(), state: &state)
    let workspace = state.monitors[0].workspaces[0]
    #expect(workspace.floatingWindows == [opened.id])
    #expect(workspace.columns.flatMap(\.windows) == [wid(10)])
    #expect(state.windows[opened.id]?.floating == true)
    #expect(state.windows[opened.id]?.floatingOrigin == .configured)
    #expect(state.windows[opened.id]?.frame == opened.frame)
  }

  @Test
  func `A force-tiled rule still tiles`() throws {
    var state = try makeState(tiled: [window(20)])
    let config = floatingConfig(rules: [Rule(appID: "app-21", window: .forceTiled)])
    reconcileWindows([window(20), window(21)], config: config, state: &state)
    let workspace = state.monitors[0].workspaces[0]
    #expect(workspace.floatingWindows.isEmpty)
    #expect(workspace.columns.flatMap(\.windows) == [wid(20), wid(21)])
  }

  @Test
  func `Windows already tiled stay tiled`() throws {
    var state = try makeState(tiled: [window(30), window(31)])
    reconcileWindows([window(30), window(31)], config: floatingConfig(), state: &state)
    #expect(state.monitors[0].workspaces[0].floatingWindows.isEmpty)
    #expect(state.monitors[0].workspaces[0].columns.flatMap(\.windows) == [wid(30), wid(31)])
  }

  @Test
  func `Windows found when Defi starts keep tiling`() {
    var state = makeSingleMonitorState(monitorID, config: floatingConfig())
    reconcileWindows([window(40), window(41)], config: floatingConfig(), appliesOpenFocus: false, state: &state)
    #expect(state.monitors[0].workspaces[0].floatingWindows.isEmpty)
    #expect(state.monitors[0].workspaces[0].columns.flatMap(\.windows) == [wid(40), wid(41)])
  }

  @Test
  func `A window back from minimize keeps tiling`() throws {
    var state = try makeState(tiled: [window(50)])
    state.latestWindowID = wid(52)
    reconcileWindows([window(50), window(51)], config: floatingConfig(), state: &state)
    #expect(state.monitors[0].workspaces[0].floatingWindows.isEmpty)
  }

  @Test
  func `The key is off by default`() throws {
    var state = try makeState(tiled: [window(60)])
    reconcileWindows([window(60), window(61)], config: Config(), state: &state)
    #expect(state.monitors[0].workspaces[0].floatingWindows.isEmpty)
  }

  @Test
  func `Tiling a floated new window joins after the focused column`() throws {
    var state = try makeState(tiled: [window(70), window(71)])
    focusWindow(wid(70), state: &state)
    reconcileWindows([window(70), window(71), window(72)], config: floatingConfig(), state: &state)
    focusWindow(wid(72), state: &state)
    try reduce(.toggleFloating, on: monitorID, state: &state)
    #expect(state.monitors[0].workspaces[0].columns.flatMap(\.windows) == [wid(70), wid(72), wid(71)])
    #expect(state.windows[wid(72)]?.floatingOrigin == .user)
  }

  @Test
  func `The decision keeps rule floats and automatic floats as they are`() {
    #expect(floatingNewWindowDecision(RuleDecision(), observedFloating: false).floating)
    #expect(!floatingNewWindowDecision(RuleDecision(forceTiling: true), observedFloating: false).floating)
    #expect(floatingNewWindowDecision(RuleDecision(floating: true), observedFloating: false) == RuleDecision(floating: true))
    #expect(floatingNewWindowDecision(RuleDecision(), observedFloating: true) == RuleDecision())
  }

  private func floatingConfig(rules: [Rule] = []) -> Config {
    Config(layout: LayoutConfig(floatNewWindows: true), rules: rules)
  }

  private func makeState(tiled windows: [Window]) throws -> RuntimeState {
    var state = makeSingleMonitorState(monitorID, config: floatingConfig())
    for w in windows { try discoverWindow(w, decision: RuleDecision(), state: &state) }
    state.latestWindowID = windows.map(\.id).max { $0.rawValue < $1.rawValue }
    return state
  }

  private func window(_ rawValue: UInt64) -> Window {
    testWindow(
      rawValue, appID: "app-\(rawValue)", frame: Rect(x: 120, y: 90, width: 640, height: 420),
      monitorID: monitorID)
  }
}

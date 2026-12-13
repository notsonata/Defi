import DefiConfig
import DefiCore
import DefiModel
@testable import DefiRuntime
import Testing

struct GroupWindowsByAppTests {
  private let monitorID = MonitorID(rawValue: 1)

  private func grouping() -> (Config, RuntimeState) {
    var config = Config()
    config.layout.groupWindowsByApp = true
    return (config, makeSingleMonitorState(monitorID, config: config))
  }

  private func open(
    _ rawID: UInt64, _ appID: String, config: Config, focus: Bool = true, state: inout RuntimeState
  ) throws {
    let window = testWindow(rawID, appID: appID, monitorID: monitorID)
    state.windows[window.id] = window
    var decision = config.decision(for: window)
    decision.openFocused = focus
    try discoverWindow(window, decision: decision, state: &state)
  }

  private func columns(_ state: RuntimeState) -> [[WindowID]] {
    state.monitors[0].workspaces[0].columns.map(\.windows)
  }

  @Test
  func `A second window of an app joins its column as a focused tab`() throws {
    var (config, state) = grouping()
    try open(1, "com.example.browser", config: config, state: &state)
    try open(2, "com.example.notes", config: config, state: &state)
    try open(3, "COM.example.Browser", config: config, state: &state)

    #expect(columns(state) == [[WindowID(rawValue: 1), WindowID(rawValue: 3)], [WindowID(rawValue: 2)]])
    let workspace = state.monitors[0].workspaces[0]
    #expect(workspace.columns[0].isTabbed)
    #expect(workspace.focusedColumn == 0 && workspace.columns[0].focusedWindow == 1)
  }

  @Test
  func `The focused matching column wins over a nearer one`() throws {
    var (config, state) = grouping()
    try open(1, "a", config: config, state: &state)
    try open(2, "b", config: config, state: &state)
    state.monitors[0].workspaces[0].columns.append(Column(window: WindowID(rawValue: 9), width: .fraction(0.5)))
    state.windows[WindowID(rawValue: 9)] = testWindow(9, appID: "a", monitorID: monitorID)
    state.monitors[0].workspaces[0].focusedColumn = 2

    try open(3, "a", config: config, state: &state)
    #expect(state.monitors[0].workspaces[0].columns[2].windows.last == WindowID(rawValue: 3))
  }

  @Test
  func `A tab opened without focus leaves focus where it was`() throws {
    var (config, state) = grouping()
    try open(1, "a", config: config, state: &state)
    try open(2, "b", config: config, state: &state)
    let before = state.monitors[0].workspaces[0].selectedWindowID

    try open(3, "a", config: config, focus: false, state: &state)
    #expect(state.monitors[0].workspaces[0].columns[0].windows == [WindowID(rawValue: 1), WindowID(rawValue: 3)])
    #expect(state.monitors[0].workspaces[0].selectedWindowID == before)
  }

  @Test
  func `Rule-placed windows and the setting left off open their own column`() throws {
    var (config, state) = grouping()
    config.rules = [Rule(appID: "forced", window: .forceTiled)]
    try open(1, "forced", config: config, state: &state)
    try open(2, "forced", config: config, state: &state)
    #expect(columns(state).count == 2)

    var off = makeSingleMonitorState(monitorID)
    try open(1, "a", config: Config(), state: &off)
    try open(2, "a", config: Config(), state: &off)
    #expect(columns(off).count == 2)
  }
}

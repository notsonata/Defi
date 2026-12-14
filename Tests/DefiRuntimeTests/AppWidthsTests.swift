import DefiConfig
import DefiModel
import Foundation
import Testing

@testable import DefiRuntime

struct AppWidthsTests {
  private let monitorID = mid(1)

  @Test
  func `A new column takes the app's remembered width`() throws {
    var state = makeState()
    state.appWidths["com.example.editor"] = .pixels(912)
    try discoverWindow(window(1, app: "com.example.Editor"), decision: RuleDecision(), state: &state)
    #expect(state.monitors[0].workspaces[0].columns[0].width == .pixels(912))
  }

  @Test
  func `A rule's initial width comes before the remembered one`() throws {
    var state = makeState()
    state.appWidths["com.example.editor"] = .fraction(0.4)
    try discoverWindow(
      window(2, app: "com.example.editor"), decision: RuleDecision(initialColumnWidth: 0.6), state: &state)
    #expect(state.monitors[0].workspaces[0].columns[0].width == .fraction(0.6))
  }

  @Test
  func `Without the key the default width applies and nothing is recorded`() throws {
    var state = makeState(remembers: false)
    state.appWidths["com.example.editor"] = .fraction(0.4)
    try discoverWindow(window(3, app: "com.example.editor"), decision: RuleDecision(), state: &state)
    #expect(state.monitors[0].workspaces[0].columns[0].width == .fraction(state.layout.defaultColumnWidth))
    try reduce(.maximizeColumn, on: monitorID, state: &state)
    #expect(state.appWidths["com.example.editor"] == .fraction(0.4))
    #expect(state.appWidthsGeneration == 0)
  }

  @Test
  func `Width commands record the focused app's width`() throws {
    var state = makeState()
    try discoverWindow(window(4, app: "com.example.Term"), decision: RuleDecision(), state: &state)
    try reduce(.maximizeColumn, on: monitorID, state: &state)
    #expect(state.appWidths["com.example.term"] == .fraction(1))
    try reduce(.cycleWidth(.next), on: monitorID, state: &state)
    #expect(state.appWidths["com.example.term"] == state.monitors[0].workspaces[0].columns[0].width)
  }

  @Test
  func `A floating window that tiles takes the app's remembered width`() throws {
    var state = makeState()
    state.appWidths["com.example.editor"] = .pixels(912)
    try discoverWindow(
      window(6, app: "com.example.Editor"), decision: RuleDecision(floating: true), state: &state)
    #expect(state.monitors[0].workspaces[0].columns.isEmpty)
    try reduce(.toggleFloating, on: monitorID, state: &state)
    #expect(state.monitors[0].workspaces[0].columns.first?.width == .pixels(912))
  }

  @Test
  func `Recording the same width again changes nothing`() throws {
    var state = makeState()
    try discoverWindow(window(5, app: "app"), decision: RuleDecision(), state: &state)
    state.rememberAppWidth(of: wid(5))
    state.rememberAppWidth(of: wid(5))
    #expect(state.appWidthsGeneration == 1)
  }

  @Test
  func `Widths round-trip with their kind`() throws {
    let widths: [String: ColumnWidth] = ["a": .fraction(0.5), "b": .pixels(800)]
    #expect(decodeAppWidths(try encodeAppWidths(widths)) == widths)
  }

  @Test
  func `A missing, corrupt or bad file falls back to defaults`() {
    #expect(decodeAppWidths(nil).isEmpty)
    #expect(decodeAppWidths(Data("not json".utf8)).isEmpty)
    let mixed = Data(#"{"good":{"fraction":0.5},"zero":{"points":0},"wide":{"fraction":3},"empty":{}}"#.utf8)
    #expect(decodeAppWidths(mixed) == ["good": .fraction(0.5)])
  }

  private func makeState(remembers: Bool = true) -> RuntimeState {
    makeSingleMonitorState(monitorID, config: Config(layout: LayoutConfig(rememberAppWidths: remembers)))
  }

  private func window(_ rawValue: UInt64, app: String) -> Window {
    testWindow(rawValue, appID: app, monitorID: monitorID)
  }
}

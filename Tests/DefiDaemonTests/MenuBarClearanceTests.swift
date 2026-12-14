import DefiModel
import Testing

@testable import DefiDaemon

struct MenuBarClearanceTests {
  private let viewport = Rect(x: 0, y: 37, width: 1710, height: 1075)
  private let settings = LayoutSettings(outerTopGap: 2, outerBottomGap: 2)

  @Test("A floating window flush with the menu bar moves below the top gap")
  func flushWindowMovesBelowTheTopGap() {
    let cleared = menuBarClearedFrame(
      Rect(x: 1, y: 37, width: 1708, height: 1074), viewport: viewport, settings: settings)
    #expect(cleared == Rect(x: 1, y: 39, width: 1708, height: 1071))
  }

  @Test("A floating window below the top gap stays where it is")
  func lowerWindowStays() {
    #expect(menuBarClearedFrame(
      Rect(x: 200, y: 39, width: 800, height: 600), viewport: viewport, settings: settings) == nil)
    #expect(menuBarClearedFrame(
      Rect(x: 200, y: 300, width: 800, height: 600), viewport: viewport, settings: settings) == nil)
  }

  @Test("A small window keeps its height")
  func smallWindowKeepsItsHeight() {
    let cleared = menuBarClearedFrame(
      Rect(x: 200, y: 37, width: 800, height: 600), viewport: viewport, settings: settings)
    #expect(cleared == Rect(x: 200, y: 39, width: 800, height: 600))
  }
}

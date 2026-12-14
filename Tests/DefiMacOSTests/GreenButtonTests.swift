import ApplicationServices
import CoreGraphics
import DefiModel
import Testing

@testable import DefiMacOS

struct GreenButtonTests {
  private let id = WindowID(rawValue: 7)

  @Test
  func `Each modifier does what the table says`() {
    #expect(greenButtonAction(windowID: id, tiled: false, option: false, command: false) == .tile(id))
    #expect(greenButtonAction(windowID: id, tiled: true, option: false, command: false) == .float(id))
    #expect(greenButtonAction(windowID: id, tiled: false, option: true, command: false) == nil)
    #expect(greenButtonAction(windowID: id, tiled: true, option: true, command: false) == nil)
    #expect(greenButtonAction(windowID: id, tiled: true, option: false, command: true) == nil)
    #expect(greenButtonAction(windowID: id, tiled: false, option: false, command: true) == nil)
    #expect(greenButtonAction(windowID: id, tiled: true, option: true, command: true) == nil)
  }

  @Test
  func `Actions name the tiling they expect`() {
    #expect(!GreenButtonAction.tile(id).expectsTiled)
    #expect(GreenButtonAction.float(id).expectsTiled)
    #expect(GreenButtonAction.float(id).windowID == id)
  }

  @Test
  func `Only the title bar corner reads Accessibility`() {
    let corner = trafficLightCorner(of: CGRect(x: 200, y: 100, width: 800, height: 600))
    #expect(corner.contains(CGPoint(x: 250, y: 112)))
    #expect(!corner.contains(CGPoint(x: 320, y: 112)))
    #expect(!corner.contains(CGPoint(x: 250, y: 170)))
    #expect(trafficLightCorner(of: CGRect(x: 0, y: 0, width: 60, height: 40)).size == CGSize(width: 60, height: 40))
  }

  @Test
  func `Both green button subroles count`() {
    #expect(isGreenButtonSubrole(kAXFullScreenButtonSubrole))
    #expect(isGreenButtonSubrole(kAXZoomButtonSubrole))
    #expect(!isGreenButtonSubrole(kAXCloseButtonSubrole))
    #expect(!isGreenButtonSubrole(nil))
  }
}

import DefiCore
import DefiModel
import Testing

struct SwipeFullscreenTests {
  private let tiled = WindowID(rawValue: 1)
  private let placeholder = WindowID(rawValue: 2)

  private func enters(
    enabled: Bool = true, selected: WindowID?, previous: WindowID?, speed: Double
  ) -> Bool {
    swipeSettleEntersFullscreen(
      enabled: enabled, selected: selected, previouslySelected: previous,
      placeholders: [placeholder], releaseSpeed: speed)
  }

  @Test
  func `A slowed swipe onto a placeholder enters it`() {
    #expect(enters(selected: placeholder, previous: tiled, speed: 120))
    #expect(enters(selected: placeholder, previous: tiled, speed: -120))
    #expect(enters(selected: placeholder, previous: nil, speed: 0))
  }

  @Test
  func `A fast flick only selects the placeholder`() {
    #expect(!enters(selected: placeholder, previous: tiled, speed: swipeSettleFullscreenSpeed))
    #expect(!enters(selected: placeholder, previous: tiled, speed: -900))
  }

  @Test
  func `Tiled windows, an unmoved selection and the setting off enter nothing`() {
    #expect(!enters(selected: tiled, previous: placeholder, speed: 0))
    #expect(!enters(selected: placeholder, previous: placeholder, speed: 0))
    #expect(!enters(enabled: false, selected: placeholder, previous: tiled, speed: 0))
    #expect(!enters(selected: nil, previous: tiled, speed: 0))
  }
}

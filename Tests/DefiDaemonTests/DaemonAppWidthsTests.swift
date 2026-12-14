import DefiModel
import DefiRuntime
import Foundation
import Testing

@testable import DefiDaemon

struct DaemonAppWidthsTests {
  @Test("Remembered widths are written from the topology queue")
  @NavigationActor
  func rememberedWidthsAreWrittenFromTheTopologyQueue() async throws {
    try await withTestDaemon(prefix: "defi-app-widths", config: "[layout]\nremember_app_widths = true\n") { daemon in
      daemon.state.appWidths["com.example.editor"] = .fraction(0.4)
      daemon.state.appWidthsGeneration &+= 1
      daemon.persistAppWidths()
      let item = try #require(daemon.appWidthsSaveWorkItem)
      daemon.topologySaveQueue.sync { item.perform() }
      let url = Daemon.appWidthsURL(beside: daemon.topologyStore.url)
      #expect(decodeAppWidths(try? Data(contentsOf: url)) == ["com.example.editor": .fraction(0.4)])
    }
  }
}

import DefiModel
import DefiRuntime
import Foundation

@NavigationActor
extension Daemon {
  nonisolated static func appWidthsURL(beside topologyURL: URL) -> URL {
    topologyURL.deletingLastPathComponent().appending(path: "app-widths.json")
  }

  /// Saves the widths the user chose a moment after the last change, as the topology is saved.
  func persistAppWidths() {
    guard state.appWidthsGeneration != savedAppWidthsGeneration else { return }
    savedAppWidthsGeneration = state.appWidthsGeneration
    appWidthsSaveWorkItem?.cancel()
    let widths = state.appWidths
    let url = Self.appWidthsURL(beside: topologyStore.url)
    let operation: @Sendable () -> Void = { [weak self] in
      self?.writeAppWidths(widths, to: url)
    }
    let item = DispatchWorkItem(block: operation)
    appWidthsSaveWorkItem = item
    topologySaveQueue.asyncAfter(deadline: .now() + Self.topologySaveDebounce, execute: item)
  }

  func flushPendingAppWidthsWrite() {
    guard let item = appWidthsSaveWorkItem else { return }
    item.cancel()
    appWidthsSaveWorkItem = nil
    let widths = state.appWidths
    let url = Self.appWidthsURL(beside: topologyStore.url)
    topologySaveQueue.sync { writeAppWidths(widths, to: url) }
  }

  nonisolated private func writeAppWidths(_ widths: [String: ColumnWidth], to url: URL) {
    do {
      try FileManager.default.createDirectory(
        at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      try encodeAppWidths(widths).write(to: url, options: .atomic)
    } catch {
      NavigationActor.enqueue { [weak self] in
        NavigationActor.assumeIsolated { self?.log("app width persistence failed: \(error)") }
      }
    }
  }
}

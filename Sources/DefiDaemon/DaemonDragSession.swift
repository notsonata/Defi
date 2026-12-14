import DefiCore
import DefiMacOS
import DefiModel
import Foundation

@NavigationActor
extension Daemon {
  func installDragSessionMonitor() {
    dragSessionMonitor?.stop()
    dragSessionMonitor = nil
    guard windowManagementStarted, config.input.dragEdgeScroll else { return }
    let monitor = DragSessionMonitor { [weak self] direction in
      NavigationActor.enqueue { self?.handleDragSessionEdge(direction) }
    }
    do {
      try monitor.start()
      dragSessionMonitor = monitor
      publishDragSessionEdges()
    } catch {
      log("drag session event tap unavailable: \(error)")
    }
  }

  func publishDragSessionEdges() {
    dragSessionMonitor?.setEdges(dragSessionEdges(latestMonitors.map(\.physicalFrame)))
  }

  func handleDragSessionEdge(_ direction: Int) {
    guard desktopSessionActive, !overviewState.isOpen else { return }
    _ = handle("focus-column \(direction < 0 ? "left" : "right")")
  }
}

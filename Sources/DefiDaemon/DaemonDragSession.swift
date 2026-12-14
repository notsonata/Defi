import CoreGraphics
import DefiCore
import DefiMacOS
import DefiModel
import DefiRuntime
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

  /// Glides the strip under the pointer one resting place on, as a swipe settles, and leaves
  /// focus with the app the drag came from: activating another app mid-drag made it stutter.
  func handleDragSessionEdge(_ direction: Int) {
    guard desktopSessionActive, !overviewState.isOpen else { return }
    let pointer = mousePointer()
    guard let monitorID = pointer.flatMap({ point in
        scrollPanMonitorID(at: CGPoint(x: point.x, y: point.y),
          displays: latestMonitors.map { ($0.id, $0.physicalFrame) })
      }) ?? activeMonitorID,
      let viewport = viewportsByMonitor[monitorID],
      let monitor = state.monitors.first(where: { $0.id == monitorID }),
      let workspace = monitor.workspaces.first(where: { $0.id == monitor.activeWorkspace })
    else { return }
    let windows = workspace.columns.flatMap(\.windows).compactMap { state.windows[$0] }
    guard let rests = ScrollGestureSnapRests(workspace: workspace, viewport: viewport, windows: windows,
        settings: state.layout, rest: workspace.targetScrollOffset),
      let next = rests.adjacent(direction),
      // A full screen app's placeholder ends the strip here: stepping onto it took the drag
      // into that app's Space.
      !workspace.columns[next.column].windows.contains(where: state.nativeFullscreenWindowIDs.contains),
      settleScrollGesture(monitorID: monitorID, workspaceID: workspace.id, column: next.column,
        offset: next.offset, focus: next.focus, state: &state)
    else { return }
    synchronizeScrollOffsets(state: &state, viewports: viewportsByMonitor)
    commandGeneration &+= 1
    platform.recordPerformanceTrace("drag-session-step direction=\(direction) column=\(next.column)")
    beginFrameAnimationActivity()
    applyCurrentLayout(monitorIDs: [monitorID], asynchronousPositions: true, updateVisibility: true,
      positionTimeoutSeconds: 0.05, animated: true, positionsOnly: true, source: "command-animation")
    needsDesktopSync = true
    scheduleTick()
    persistTopology()
  }
}

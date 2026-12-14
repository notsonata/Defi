import DefiMacOS
import DefiModel
import DefiRuntime
import Foundation

@NavigationActor
extension Daemon {
  /// A floating window dragged by its title bar and let go near a side or top edge tiles there.
  func tileReleasedFloatingWindow(_ snapshot: DesktopSnapshot) {
    guard config.input.dragToFloat, !overviewState.isOpen else {
      floatingDragStart = nil
      return
    }
    if snapshot.leftMouseButtonDown {
      if floatingDragStart == nil, let focused = snapshot.focusedWindowID,
        state.windows[focused]?.floating == true,
        let frame = snapshot.windows.first(where: { $0.id == focused })?.frame
      {
        floatingDragStart = (focused, frame)
      }
      return
    }
    guard let start = floatingDragStart else { return }
    floatingDragStart = nil
    guard platform.leftPressPointerDragged, state.windows[start.windowID]?.floating == true,
      let released = platform.windowServerFrame(start.windowID)
        ?? snapshot.windows.first(where: { $0.id == start.windowID })?.frame,
      mouseFrameWasTranslated(from: start.frame, to: released),
      let pointer = mousePointer(),
      latestMonitors.contains(where: {
        $0.physicalFrame.contains(centerOf: Rect(x: pointer.x, y: pointer.y, width: 0, height: 0))
      }),
      !mouseDropFloats(at: pointer)
    else { return }
    if tileDroppedFloatingWindow(start.windowID, pointer: pointer, state: &state,
      viewports: viewportsByMonitor, monitorFrames: physicalMonitorFrames)
    {
      floatingWindowFrames[start.windowID] = nil
      platform.recordPerformanceTrace("mouse-drop window=\(start.windowID.rawValue) tiled")
    }
  }
}

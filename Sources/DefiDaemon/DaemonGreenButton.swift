import DefiMacOS
import DefiModel
import Foundation

@NavigationActor
extension Daemon {
  func installGreenButton() {
    greenButton?.stop()
    greenButton = nil
    guard windowManagementStarted, config.input.greenButtonMaximizes else { return }
    let monitor = GreenButtonMonitor { [weak self] action in
      NavigationActor.enqueue { self?.handleGreenButton(action) }
    }
    do {
      try monitor.start()
      greenButton = monitor
      publishGreenButtonTargets()
    } catch {
      log("green button event tap unavailable: \(error)")
    }
  }

  /// Dialogs, sheets, pop-ups and native full screen windows keep macOS's green button.
  func publishGreenButtonTargets() {
    guard let greenButton else { return }
    var targets: [WindowID: Bool] = [:]
    for (windowID, window) in state.windows
    where window.transientOwnerID == nil && !window.isModal
      && window.floatingOrigin != .automatic
      && !state.nativeFullscreenWindowIDs.contains(windowID)
    {
      targets[windowID] = !window.floating
    }
    greenButton.setTargets(targets)
  }

  /// The tap read the window's tiling a moment ago; a click that no longer matches does nothing.
  func handleGreenButton(_ action: GreenButtonAction) {
    let windowID = action.windowID
    guard desktopSessionActive, !overviewState.isOpen,
      let window = state.windows[windowID],
      window.transientOwnerID == nil, !window.isModal,
      !state.nativeFullscreenWindowIDs.contains(windowID),
      state.location(containing: windowID) != nil,
      window.floating != action.expectsTiled
    else { return }
    // Focusing the window it already shows ran a motion of its own before the float began.
    let selected = state.monitorID(containing: windowID).flatMap { state.selectedWindowID(on: $0) }
    if selected != windowID { _ = handle("focus-window-id \(windowID.rawValue)") }
    _ = handle("toggle-floating")
  }
}

import ApplicationServices
import CoreGraphics
import DefiModel
import Foundation

public enum GreenButtonAction: Equatable, Sendable {
  case tile(WindowID)
  case float(WindowID)
  case toggleFullWidth(WindowID)

  public var windowID: WindowID {
    switch self {
    case .tile(let id), .float(let id), .toggleFullWidth(let id): id
    }
  }

  /// The tiling the window had when it was clicked; the daemon acts only while it still has it.
  public var expectsTiled: Bool {
    if case .tile = self { return false }
    return true
  }
}

/// Command and Option on a floating window leave the click to macOS.
func greenButtonAction(windowID: WindowID, tiled: Bool, option: Bool, command: Bool) -> GreenButtonAction? {
  guard !command else { return nil }
  switch (tiled, option) {
  case (false, false): return .tile(windowID)
  case (true, false): return .toggleFullWidth(windowID)
  case (true, true): return .float(windowID)
  case (false, true): return nil
  }
}

/// Title bar buttons sit in this corner of a window, toolbar windows included.
func trafficLightCorner(of frame: CGRect) -> CGRect {
  CGRect(x: frame.minX, y: frame.minY, width: min(frame.width, 100), height: min(frame.height, 56))
}

func isGreenButtonSubrole(_ subrole: String?) -> Bool {
  subrole == kAXFullScreenButtonSubrole || subrole == kAXZoomButtonSubrole
}

public enum GreenButtonMonitorError: Error {
  case eventTapUnavailable
}

/// A filtering tap that takes green button clicks on managed windows. Every other click
/// passes untouched; the Accessibility read runs only inside a window's button corner.
public final class GreenButtonMonitor: @unchecked Sendable {
  private let lock = NSLock()
  private var tiledByWindowID: [WindowID: Bool] = [:]
  private var runLoop: CFRunLoop?
  private var port: CFMachPort?
  private var source: CFRunLoopSource?
  private var reference: Unmanaged<GreenButtonMonitor>?
  private var swallowedMouseUpNumber: Int64?
  private let ready = DispatchSemaphore(value: 0)
  private let deliver: @Sendable (GreenButtonAction) -> Void

  public init(deliver: @escaping @Sendable (GreenButtonAction) -> Void) {
    self.deliver = deliver
  }

  /// Managed windows by ID, true when tiled. Windows not listed keep macOS's green button.
  public func setTargets(_ targets: [WindowID: Bool]) {
    lock.withLock { tiledByWindowID = targets }
  }

  public func start() throws {
    let mask = CGEventMask(1 << CGEventType.leftMouseDown.rawValue)
      | CGEventMask(1 << CGEventType.leftMouseUp.rawValue)
    let callback: CGEventTapCallBack = { _, type, event, userInfo in
      guard let userInfo else { return Unmanaged.passUnretained(event) }
      return Unmanaged<GreenButtonMonitor>.fromOpaque(userInfo).takeUnretainedValue()
        .handle(type: type, event: event)
    }
    let reference = Unmanaged.passRetained(self)
    guard let port = CGEvent.tapCreate(
      tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
      eventsOfInterest: mask, callback: callback, userInfo: reference.toOpaque()
    ) else {
      reference.release()
      throw GreenButtonMonitorError.eventTapUnavailable
    }
    guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0) else {
      CFMachPortInvalidate(port)
      reference.release()
      throw GreenButtonMonitorError.eventTapUnavailable
    }
    lock.withLock {
      self.port = port
      self.source = source
      self.reference = reference
    }
    let thread = Thread { [self] in run() }
    thread.name = "com.qeude.defi.green-button"
    thread.qualityOfService = .userInteractive
    thread.start()
    ready.wait()
  }

  private func run() {
    let runLoop = CFRunLoopGetCurrent()!
    let (port, source) = lock.withLock {
      self.runLoop = runLoop
      return (self.port, self.source)
    }
    if let port, let source {
      CFRunLoopAddSource(runLoop, source, .commonModes)
      CGEvent.tapEnable(tap: port, enable: true)
    }
    ready.signal()
    CFRunLoopRun()
  }

  public func stop() {
    let (port, source, reference, runLoop) = lock.withLock {
      defer {
        self.port = nil
        self.source = nil
        self.reference = nil
      }
      return (self.port, self.source, self.reference, self.runLoop)
    }
    guard let port else { return }
    CGEvent.tapEnable(tap: port, enable: false)
    let cleanup: () -> Void = {
      if let runLoop, let source { CFRunLoopRemoveSource(runLoop, source, .commonModes) }
      CFMachPortInvalidate(port)
      reference?.release()
      if let runLoop { CFRunLoopStop(runLoop) }
    }
    if let runLoop {
      CFRunLoopPerformBlock(runLoop, CFRunLoopMode.commonModes.rawValue, cleanup)
      CFRunLoopWakeUp(runLoop)
    } else {
      cleanup()
    }
  }

  private func handle(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
    switch type {
    case .tapDisabledByTimeout, .tapDisabledByUserInput:
      if let port = lock.withLock({ self.port }) { CGEvent.tapEnable(tap: port, enable: true) }
      return Unmanaged.passUnretained(event)
    case .leftMouseUp:
      let number = event.getIntegerValueField(.mouseEventNumber)
      guard swallowedMouseUpNumber == number else { return Unmanaged.passUnretained(event) }
      swallowedMouseUpNumber = nil
      return nil
    case .leftMouseDown:
      guard let action = action(for: event) else { return Unmanaged.passUnretained(event) }
      swallowedMouseUpNumber = event.getIntegerValueField(.mouseEventNumber)
      deliver(action)
      return nil
    default:
      return Unmanaged.passUnretained(event)
    }
  }

  private func action(for event: CGEvent) -> GreenButtonAction? {
    let flags = event.flags
    guard !flags.contains(.maskCommand), !flags.contains(.maskControl) else { return nil }
    let handling = event.getIntegerValueField(.mouseEventWindowUnderMousePointerThatCanHandleThisEvent)
    let under = event.getIntegerValueField(.mouseEventWindowUnderMousePointer)
    let candidates = [handling, under].filter { $0 > 0 }.map { WindowID(rawValue: UInt64($0)) }
    let targets = lock.withLock { tiledByWindowID }
    guard let windowID = candidates.first(where: { targets[$0] != nil }), let tiled = targets[windowID],
      let action = greenButtonAction(
        windowID: windowID, tiled: tiled, option: flags.contains(.maskAlternate), command: false)
    else { return nil }
    let location = event.location
    guard let owner = windowOwner(windowID),
      trafficLightCorner(of: owner.frame).contains(location),
      greenButtonIsUnder(location, processID: owner.processID)
    else { return nil }
    return action
  }

  private func windowOwner(_ windowID: WindowID) -> (frame: CGRect, processID: pid_t)? {
    guard let records = CGWindowListCopyWindowInfo(.optionIncludingWindow, CGWindowID(windowID.rawValue))
      as? [[String: Any]],
      let record = records.first,
      let processID = (record[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value,
      let bounds = record[kCGWindowBounds as String] as? NSDictionary,
      let frame = CGRect(dictionaryRepresentation: bounds)
    else { return nil }
    return (frame, processID)
  }

  private func greenButtonIsUnder(_ location: CGPoint, processID: pid_t) -> Bool {
    let application = AXUIElementCreateApplication(processID)
    AXUIElementSetMessagingTimeout(application, 0.05)
    var element: AXUIElement?
    guard AXUIElementCopyElementAtPosition(application, Float(location.x), Float(location.y), &element) == .success,
      let element
    else { return false }
    AXUIElementSetMessagingTimeout(element, 0.05)
    var subrole: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, kAXSubroleAttribute as CFString, &subrole) == .success else {
      return false
    }
    return isGreenButtonSubrole(subrole as? String)
  }
}

import AppKit
import CoreGraphics
import DefiCore
import Foundation

/// Watches drags of files, text and other items, never window moves or text selections: a
/// drag writes the drag pasteboard as it starts. While one rests at a side edge it asks the
/// strip to step a column, as macOS moves to the next Space. The tap only listens.
public final class DragSessionMonitor: @unchecked Sendable {
  private let lock = NSLock()
  private var edges: [DragSessionEdge] = []
  private var runLoop: CFRunLoop?
  private var port: CFMachPort?
  private var source: CFRunLoopSource?
  private var reference: Unmanaged<DragSessionMonitor>?
  private var timer: CFRunLoopTimer?
  private var pressedChangeCount: Int?
  private var dwell = DragSessionEdgeDwell()
  private let ready = DispatchSemaphore(value: 0)
  private let deliver: @Sendable (Int) -> Void

  /// `deliver` gets -1 to step left and 1 to step right, on the monitor's own thread.
  public init(deliver: @escaping @Sendable (Int) -> Void) {
    self.deliver = deliver
  }

  public func setEdges(_ edges: [DragSessionEdge]) {
    lock.withLock { self.edges = edges }
  }

  public func start() throws {
    let mask = CGEventMask(1 << CGEventType.leftMouseDown.rawValue)
      | CGEventMask(1 << CGEventType.leftMouseDragged.rawValue)
      | CGEventMask(1 << CGEventType.leftMouseUp.rawValue)
    let callback: CGEventTapCallBack = { _, type, event, userInfo in
      if let userInfo {
        Unmanaged<DragSessionMonitor>.fromOpaque(userInfo).takeUnretainedValue().handle(type: type, event: event)
      }
      return Unmanaged.passUnretained(event)
    }
    let reference = Unmanaged.passRetained(self)
    guard let port = CGEvent.tapCreate(
      tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .listenOnly,
      eventsOfInterest: mask, callback: callback, userInfo: reference.toOpaque()
    ), let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0) else {
      reference.release()
      throw GreenButtonMonitorError.eventTapUnavailable
    }
    lock.withLock {
      self.port = port
      self.source = source
      self.reference = reference
    }
    let thread = Thread { [self] in run() }
    thread.name = "com.qeude.defi.drag-session"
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
    let cleanup: () -> Void = { [self] in
      stopTimer()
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

  private func handle(type: CGEventType, event: CGEvent) {
    switch type {
    case .tapDisabledByTimeout, .tapDisabledByUserInput:
      if let port = lock.withLock({ self.port }) { CGEvent.tapEnable(tap: port, enable: true) }
    case .leftMouseDown:
      pressedChangeCount = NSPasteboard(name: .drag).changeCount
      endDrag()
    case .leftMouseUp:
      pressedChangeCount = nil
      endDrag()
    case .leftMouseDragged:
      guard pressedChangeCount != nil else { return }
      check(at: event.location)
    default:
      break
    }
  }

  private func check(at location: CGPoint) {
    let edges = lock.withLock { self.edges }
    let atEdge = edges.contains { edge in
      Double(location.y) >= edge.top && Double(location.y) < edge.bottom
        && (edge.direction < 0
          ? Double(location.x) <= edge.x + DragSessionEdgeDwell.zoneWidth
          : Double(location.x) >= edge.x - DragSessionEdgeDwell.zoneWidth)
    }
    // Read only at an edge: the drag pasteboard changes once a drag has begun.
    guard atEdge, let pressed = pressedChangeCount, NSPasteboard(name: .drag).changeCount != pressed else {
      if !atEdge { endDrag() }
      return
    }
    if let step = dwell.update(
      x: Double(location.x), y: Double(location.y), time: ProcessInfo.processInfo.systemUptime, edges: edges)
    {
      deliver(step)
    }
    startTimer()
  }

  /// A pointer held still sends no events: the timer keeps the dwell going.
  private func startTimer() {
    guard timer == nil, let runLoop = lock.withLock({ self.runLoop }) else { return }
    let timer = CFRunLoopTimerCreateWithHandler(
      kCFAllocatorDefault, CFAbsoluteTimeGetCurrent() + 0.1, 0.1, 0, 0
    ) { [weak self] _ in
      guard let self, self.pressedChangeCount != nil, let location = CGEvent(source: nil)?.location else {
        self?.endDrag()
        return
      }
      self.check(at: location)
    }
    self.timer = timer
    CFRunLoopAddTimer(runLoop, timer, .commonModes)
  }

  private func stopTimer() {
    guard let timer else { return }
    CFRunLoopTimerInvalidate(timer)
    self.timer = nil
  }

  private func endDrag() {
    stopTimer()
    dwell.reset()
  }
}

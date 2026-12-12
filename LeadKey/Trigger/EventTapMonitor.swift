import AppKit
import CoreGraphics

/// A listen-only `CGEventTap` for modifier, key-down and mouse-down events.
///
/// Listen-only taps need **Input Monitoring** permission (not Accessibility) and can't change or
/// swallow events, so the leader modifier keeps working normally in other apps.
final class EventTapMonitor {
    var onEvent: ((ModifierTapDetector.Event) -> Void)?

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    var isRunning: Bool { tap != nil }

    /// Returns `false` if the tap couldn't be created, which almost always means no permission yet.
    @discardableResult
    func start() -> Bool {
        if isRunning { return true }

        let types: [CGEventType] = [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: eventTapCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        self.tap = tap
        self.runLoopSource = source
        return true
    }

    func stop() {
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        tap = nil
        runLoopSource = nil
    }

    isolated deinit {
        stop()
    }

    fileprivate func handle(_ event: TapEvent) {
        switch event {
        case .disabled:
            // The system turns off taps it thinks are slow. Turn it back on.
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
        case .input(let input):
            onEvent?(input)
        }
    }
}

/// Plain-value copy of what we need from a `CGEvent`, so nothing non-Sendable crosses actors.
private enum TapEvent: Sendable {
    case disabled
    case input(ModifierTapDetector.Event)

    nonisolated init?(type: CGEventType, event: CGEvent) {
        let now = ProcessInfo.processInfo.systemUptime
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            self = .disabled
        case .flagsChanged:
            let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
            self = .input(.flagsChanged(keyCode: keyCode, flags: event.flags.rawValue, time: now))
        case .keyDown:
            self = .input(.keyDown(time: now))
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            self = .input(.mouseDown(time: now))
        default:
            return nil
        }
    }
}

nonisolated private func eventTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    refcon: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    if let refcon, let tapEvent = TapEvent(type: type, event: event) {
        let monitor = Unmanaged<EventTapMonitor>.fromOpaque(refcon).takeUnretainedValue()
        // The tap's run loop source is on the main run loop.
        MainActor.assumeIsolated {
            monitor.handle(tapEvent)
        }
    }
    return Unmanaged.passUnretained(event)
}

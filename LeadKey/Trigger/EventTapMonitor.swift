import AppKit
import Carbon.HIToolbox
import CoreGraphics

/// A session-level `CGEventTap` for modifier, key and mouse-down events.
///
/// - `.listenOnly` (tap mode) can only watch. It needs **Input Monitoring**.
/// - `.active` (hold mode) can swallow events by returning `true` from `onEvent`. It needs
///   **Accessibility**.
final class EventTapMonitor {
    enum Mode { case listenOnly, active }

    /// Return `true` to swallow the event (only honored in `.active` mode).
    var onEvent: ((KeyEvent) -> Bool)?

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private(set) var mode: Mode = .listenOnly

    var isRunning: Bool { tap != nil }

    /// Returns `false` if the tap couldn't be created.
    @discardableResult
    func start(mode: Mode) -> Bool {
        if isRunning, self.mode == mode { return true }
        stop()
        self.mode = mode

        var types: [CGEventType] = [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        if mode == .active { types.append(.keyUp) }
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: mode == .active ? .defaultTap : .listenOnly,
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

    /// Returns `true` to swallow the event.
    fileprivate func handle(_ event: TapEvent) -> Bool {
        switch event {
        case .disabled:
            // The system turns off taps it thinks are slow. Turn it back on.
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return false
        case .input(let input):
            let consume = onEvent?(input) ?? false
            return mode == .active && consume
        }
    }
}

/// Plain-value copy of what we need from a `CGEvent`, so nothing non-Sendable crosses actors.
private enum TapEvent: Sendable {
    case disabled
    case input(KeyEvent)

    nonisolated init?(type: CGEventType, event: CGEvent) {
        let now = ProcessInfo.processInfo.systemUptime
        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            self = .disabled
        case .flagsChanged:
            self = .input(.flagsChanged(keyCode: keyCode, flags: event.flags.rawValue, time: now))
        case .keyDown:
            let press = KeyPress(
                keyCode: keyCode,
                flags: event.flags.rawValue,
                characters: NSEvent(cgEvent: event)?.charactersIgnoringModifiers
            )
            self = .input(.keyDown(
                press,
                isRepeat: event.getIntegerValueField(.keyboardEventAutorepeat) != 0,
                secureInput: IsSecureEventInputEnabled(),
                time: now
            ))
        case .keyUp:
            self = .input(.keyUp(keyCode: keyCode))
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
    guard let refcon, let tapEvent = TapEvent(type: type, event: event) else {
        return Unmanaged.passUnretained(event)
    }
    let monitor = Unmanaged<EventTapMonitor>.fromOpaque(refcon).takeUnretainedValue()
    // The tap's run loop source is on the main run loop.
    let consume = MainActor.assumeIsolated {
        monitor.handle(tapEvent)
    }
    return consume ? nil : Unmanaged.passUnretained(event)
}

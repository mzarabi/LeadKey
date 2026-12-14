import Foundation

/// A physical modifier key. Left and right are distinct.
nonisolated enum ModifierKey: String, CaseIterable, Identifiable, Sendable {
    case rightCommand, leftCommand
    case rightOption, leftOption
    case rightControl, leftControl
    case rightShift, leftShift
    case function

    var id: String { rawValue }

    /// Virtual key code reported in `flagsChanged` events (Carbon `kVK_*`).
    var keyCode: UInt16 {
        switch self {
        case .rightCommand: 54
        case .leftCommand: 55
        case .rightOption: 61
        case .leftOption: 58
        case .rightControl: 62
        case .leftControl: 59
        case .rightShift: 60
        case .leftShift: 56
        case .function: 63
        }
    }

    /// Device-dependent flag bit (IOKit `NX_DEVICE*KEYMASK`) that is set while this exact key is down.
    var deviceFlag: UInt64 {
        switch self {
        case .leftControl: 0x0000_0001
        case .leftShift: 0x0000_0002
        case .rightShift: 0x0000_0004
        case .leftCommand: 0x0000_0008
        case .rightCommand: 0x0000_0010
        case .leftOption: 0x0000_0020
        case .rightOption: 0x0000_0040
        case .rightControl: 0x0000_2000
        case .function: 0x0080_0000 // NX_SECONDARYFNMASK
        }
    }

    /// Device-independent `CGEventFlags` bit for this kind of modifier (either side).
    var isShift: Bool { self == .rightShift || self == .leftShift }

    var independentFlag: UInt64 {
        switch self {
        case .rightCommand, .leftCommand: 0x0010_0000
        case .rightOption, .leftOption: 0x0008_0000
        case .rightControl, .leftControl: 0x0004_0000
        case .rightShift, .leftShift: 0x0002_0000
        case .function: 0x0080_0000
        }
    }

    static let allDeviceFlags: UInt64 = allCases.reduce(0) { $0 | $1.deviceFlag }

    var displayName: String {
        switch self {
        case .rightCommand: "Right Command ⌘"
        case .leftCommand: "Left Command ⌘"
        case .rightOption: "Right Option ⌥"
        case .leftOption: "Left Option ⌥"
        case .rightControl: "Right Control ⌃"
        case .leftControl: "Left Control ⌃"
        case .rightShift: "Right Shift ⇧"
        case .leftShift: "Left Shift ⇧"
        case .function: "Fn / Globe"
        }
    }

    /// SF Symbol for the key.
    var symbolName: String {
        switch self {
        case .rightCommand, .leftCommand: "command"
        case .rightOption, .leftOption: "option"
        case .rightControl, .leftControl: "control"
        case .rightShift, .leftShift: "shift"
        case .function: "globe"
        }
    }
}

/// Detects a lone tap (or double tap) of one modifier key from a stream of low-level events.
///
/// A tap is press-then-release of the configured key within `maxHoldDuration`, with no other key,
/// modifier or mouse button pressed in between. So using the key normally (for example ⌘C) never fires.
nonisolated struct ModifierTapDetector: Sendable {
    enum Event: Sendable {
        case flagsChanged(keyCode: UInt16, flags: UInt64, time: TimeInterval)
        case keyDown(time: TimeInterval)
        case mouseDown(time: TimeInterval)
    }

    var key: ModifierKey
    var requireDoubleTap: Bool
    var maxHoldDuration: TimeInterval
    var doubleTapInterval: TimeInterval

    private var pressStart: TimeInterval?
    private var interrupted = false
    private var lastTap: TimeInterval?

    /// A press longer than this is a hold, not a tap.
    static let defaultMaxHold: TimeInterval = 0.35
    /// The second tap of a double tap must land within this long of the first.
    static let defaultDoubleTapInterval: TimeInterval = 0.4

    init(
        key: ModifierKey,
        requireDoubleTap: Bool = false,
        maxHoldDuration: TimeInterval = Self.defaultMaxHold,
        doubleTapInterval: TimeInterval = Self.defaultDoubleTapInterval
    ) {
        self.key = key
        self.requireDoubleTap = requireDoubleTap
        self.maxHoldDuration = maxHoldDuration
        self.doubleTapInterval = doubleTapInterval
    }

    /// Feeds one event. Returns `true` when the leader should fire.
    mutating func handle(_ event: Event) -> Bool {
        switch event {
        case .keyDown, .mouseDown:
            interrupt()
            return false

        case let .flagsChanged(keyCode, flags, time):
            guard keyCode == key.keyCode else {
                // Another modifier changed: it's a chord, not a lone tap.
                interrupt()
                return false
            }

            if flags & key.deviceFlag != 0 {
                // Key went down. Only arm if no other modifier is already held.
                let others = ModifierKey.allDeviceFlags & ~key.deviceFlag
                if flags & others != 0 {
                    pressStart = nil
                    lastTap = nil
                } else {
                    pressStart = time
                    interrupted = false
                }
                return false
            }

            // Key went up.
            defer { pressStart = nil }
            guard let start = pressStart, !interrupted, time - start <= maxHoldDuration else {
                lastTap = nil
                return false
            }
            guard requireDoubleTap else { return true }
            if let last = lastTap, time - last <= doubleTapInterval {
                lastTap = nil
                return true
            }
            lastTap = time
            return false
        }
    }

    private mutating func interrupt() {
        interrupted = true
        lastTap = nil
    }
}

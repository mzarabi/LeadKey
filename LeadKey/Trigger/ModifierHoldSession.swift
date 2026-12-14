import Foundation

/// A key press seen by the event tap, reduced to plain values.
nonisolated struct KeyPress: Equatable, Sendable {
    var keyCode: UInt16
    /// Raw `CGEventFlags` bits.
    var flags: UInt64
    /// Characters ignoring modifiers except Shift (like `NSEvent.charactersIgnoringModifiers`).
    var characters: String?

    var hasShift: Bool { flags & ModifierKey.rightShift.independentFlag != 0 }
    var hasControl: Bool { flags & ModifierKey.rightControl.independentFlag != 0 }
    var hasOption: Bool { flags & ModifierKey.rightOption.independentFlag != 0 }
}

/// Low-level events from the event tap.
nonisolated enum KeyEvent: Sendable {
    case flagsChanged(keyCode: UInt16, flags: UInt64, time: TimeInterval)
    case keyDown(KeyPress, isRepeat: Bool, secureInput: Bool, time: TimeInterval)
    case keyUp(keyCode: UInt16)
    case mouseDown(time: TimeInterval)
}

/// Hold-mode leader: hold the trigger modifier and type the sequence while holding it.
///
/// While the trigger is held, keys the leader can handle are consumed (the frontmost app never
/// sees them) along with their key-ups and auto-repeats. The first key it can't handle is let
/// through and ends the session, so the modifier keeps working for ordinary shortcuts.
nonisolated struct ModifierHoldSession: Sendable {
    enum Effect: Equatable, Sendable {
        case none
        /// Trigger went down on its own: a new sequence starts.
        case armed
        /// A key to run in the panel.
        case key(KeyPress)
        /// Trigger released. `keysPressed` is how many keys were handled during the hold.
        case released(keysPressed: Int)
        /// Session ended by something else (unhandled key, click, secure input, other ⌘).
        case cancel
    }

    struct Decision: Equatable, Sendable {
        var consume: Bool
        var effect: Effect

        static let pass = Decision(consume: false, effect: .none)
    }

    let key: ModifierKey

    private(set) var isHeld = false
    private(set) var isActive = false
    private(set) var keysPressed = 0
    private var suppressedKeys: Set<UInt16> = []

    init(key: ModifierKey) {
        self.key = key
    }

    /// - Parameter canHandle: whether the leader has something for this key right now.
    mutating func handle(_ event: KeyEvent, canHandle: (KeyPress) -> Bool) -> Decision {
        switch event {
        case let .flagsChanged(keyCode, flags, _):
            if keyCode == key.keyCode {
                return triggerChanged(down: flags & key.deviceFlag != 0, flags: flags)
            }
            // ⇧ ⌥ ⌃ are fine mid-hold (uppercase, sticky, run-group). Another ⌘ means a normal shortcut.
            if isActive, keyCode == ModifierKey.rightCommand.keyCode || keyCode == ModifierKey.leftCommand.keyCode {
                isActive = false
                return Decision(consume: false, effect: .cancel)
            }
            return .pass

        case let .keyDown(press, isRepeat, secureInput, _):
            if suppressedKeys.contains(press.keyCode), isRepeat {
                return Decision(consume: true, effect: .none)
            }
            guard isHeld, isActive else { return .pass }
            guard !secureInput, canHandle(press) else {
                isActive = false
                return Decision(consume: false, effect: .cancel)
            }
            suppressedKeys.insert(press.keyCode)
            if isRepeat { return Decision(consume: true, effect: .none) }
            keysPressed += 1
            return Decision(consume: true, effect: .key(press))

        case let .keyUp(keyCode):
            if suppressedKeys.remove(keyCode) != nil {
                return Decision(consume: true, effect: .none)
            }
            return .pass

        case .mouseDown:
            guard isActive else { return .pass }
            isActive = false
            return Decision(consume: false, effect: .cancel)
        }
    }

    private mutating func triggerChanged(down: Bool, flags: UInt64) -> Decision {
        if down {
            let others = ModifierKey.allDeviceFlags & ~key.deviceFlag
            isHeld = true
            keysPressed = 0
            // Only start a session if the trigger is pressed on its own.
            isActive = flags & others == 0
            return Decision(consume: false, effect: isActive ? .armed : .none)
        }
        guard isHeld else { return .pass }
        isHeld = false
        let wasActive = isActive
        isActive = false
        return Decision(consume: false, effect: wasActive ? .released(keysPressed: keysPressed) : .none)
    }
}

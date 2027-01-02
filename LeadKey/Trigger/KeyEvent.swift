import Foundation

nonisolated struct KeyPress: Equatable, Sendable {
    var keyCode: UInt16
    var flags: UInt64
    /// Characters ignoring modifiers except Shift (like `NSEvent.charactersIgnoringModifiers`).
    var characters: String?
}

/// What the event tap reports.
nonisolated enum KeyEvent: Sendable {
    case flagsChanged(keyCode: UInt16, flags: UInt64, time: TimeInterval)
    case keyDown(KeyPress, isRepeat: Bool, secureInput: Bool, time: TimeInterval)
    case keyUp(keyCode: UInt16)
    case mouseDown(time: TimeInterval)
}

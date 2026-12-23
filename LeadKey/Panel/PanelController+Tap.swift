import AppKit

/// Tap mode with Accessibility: the event tap hands the panel its keys, so it never has to
/// become the key window and the app you were using keeps keyboard focus.
extension PanelController: TapSessionDelegate {
    var isTapSessionOpen: Bool { isTapSession && isVisible }

    func tapSessionHandle(_ press: KeyPress) -> Bool {
        let flags = NSEvent.ModifierFlags(rawValue: UInt(press.flags)).intersection(.deviceIndependentFlagsMask)
        return process(keyCode: press.keyCode, characters: press.characters, flags: flags)
    }

    func tapSessionEnded() {
        hide()
    }
}

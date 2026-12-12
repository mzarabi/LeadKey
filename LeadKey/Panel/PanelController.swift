import AppKit
import SwiftUI

/// Shows and hides the leader panel and turns key presses into navigation and actions.
final class PanelController: NSObject, NSWindowDelegate {
    let state: PanelState
    private let preferences: Preferences
    var onOpenSettings: () -> Void = {}

    private static let panelSize = NSSize(width: 760, height: 620)
    private var cheatsheetTask: Task<Void, Never>?

    private lazy var panel: LeaderPanel = {
        let panel = LeaderPanel(size: Self.panelSize)
        let host = NSHostingView(rootView: PanelView(state: state))
        host.sizingOptions = []
        panel.contentView = host
        panel.delegate = self
        panel.keyHandler = { [weak self] event in self?.handle(event) ?? false }
        return panel
    }()

    init(config: ConfigStore, preferences: Preferences) {
        self.state = PanelState(config: config)
        self.preferences = preferences
    }

    var isVisible: Bool { panel.isVisible }

    /// Called when the leader key fires.
    func toggle() {
        guard isVisible else { return show() }
        switch preferences.reactivateBehavior {
        case .hide: hide()
        case .reset: reset()
        }
    }

    func show() {
        prepareToShow()
        panel.makeKeyAndOrderFront(nil)
    }

    /// Shows the panel without taking keyboard focus (hold mode: keys arrive through the event tap).
    private func showPassive() {
        prepareToShow()
        panel.orderFrontRegardless()
    }

    private func prepareToShow() {
        state.leaderSymbol = preferences.triggerMode == .shortcut
            ? "command" : preferences.modifierKey.symbolName
        reset()
        position()
    }

    func hide() {
        cheatsheetTask?.cancel()
        isHolding = false
        panel.orderOut(nil)
    }

    private func reset() {
        state.pathKeys = []
        state.showCheatsheet = preferences.cheatsheetMode == .always
        scheduleCheatsheet()
    }

    private func scheduleCheatsheet() {
        cheatsheetTask?.cancel()
        guard preferences.cheatsheetMode == .afterDelay else { return }
        let delay = preferences.cheatsheetDelay
        cheatsheetTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled, let self else { return }
            withAnimation(.smooth(duration: 0.2)) { self.state.showCheatsheet = true }
        }
    }

    private func position() {
        let mouse = NSEvent.mouseLocation
        let screen: NSScreen? = switch preferences.panelScreen {
        case .mouse: NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
        case .primary: NSScreen.screens.first
        }
        guard let visible = (screen ?? NSScreen.main)?.visibleFrame else { return }
        let size = Self.panelSize
        // Content is top-aligned in the panel, so anchor the panel's top about a fifth down the screen.
        let top = visible.maxY - visible.height * 0.18
        let origin = NSPoint(x: visible.midX - size.width / 2, y: top - size.height)
        panel.setFrame(NSRect(origin: origin, size: size), display: false)
    }

    // MARK: Keys

    private func handle(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

        switch event.keyCode {
        case 53: // Escape
            hide()
            return true
        case 51: // Delete
            if state.pathKeys.isEmpty { hide() } else { state.pathKeys.removeLast() }
            return true
        default:
            break
        }

        if flags.contains(.command) {
            switch event.charactersIgnoringModifiers {
            case ",":
                hide()
                onOpenSettings()
            case "w", ".":
                hide()
            default:
                return false
            }
            return true
        }

        return handleKey(keyCode: event.keyCode, characters: event.charactersIgnoringModifiers, modifiers: flags)
    }

    /// Keys shared by the focused panel and hold mode: Esc, ⌫, ? and item keys.
    @discardableResult
    private func handleKey(keyCode: UInt16, characters: String?, modifiers: NSEvent.ModifierFlags) -> Bool {
        switch keyCode {
        case 53: // Escape
            hide()
            return true
        case 51: // Delete
            if state.pathKeys.isEmpty { hide() } else { state.pathKeys.removeLast() }
            return true
        default:
            break
        }

        guard let key = character(keyCode: keyCode, characters: characters, shift: modifiers.contains(.shift)) else {
            return false
        }

        if key == "?", !state.items.contains(where: { $0.key == "?" }) {
            withAnimation(.smooth(duration: 0.2)) { state.showCheatsheet.toggle() }
            return true
        }

        press(key, modifiers: modifiers)
        return true
    }

    private func character(keyCode: UInt16, characters: String?, shift: Bool) -> String? {
        if preferences.forceUSLayout, let char = USKeyLayout.character(for: keyCode, shift: shift) {
            return char
        }
        guard let characters, characters.count == 1 else { return nil }
        return characters
    }

    /// Handles one key in the current group.
    /// - ⌥ on an action: run it in the background and keep the panel open.
    /// - ⌃ on a group: run every action inside it.
    /// - Returns: `true` if the key matched something.
    @discardableResult
    func press(_ key: String, modifiers: NSEvent.ModifierFlags = [], execute: Bool = true) -> Bool {
        guard let node = state.items.first(where: { $0.key == key }) else {
            withAnimation(.linear(duration: 0.3)) { state.rejectCount += 1 }
            return false
        }

        switch node.content {
        case .group:
            if modifiers.contains(.control) {
                guard execute else { return true }
                hide()
                node.allActions.forEach { ActionRunner.run($0) }
            } else {
                withAnimation(.smooth(duration: 0.15)) { state.pathKeys.append(key) }
            }
        case .action(let action):
            guard execute else { return true }
            if modifiers.contains(.option) {
                ActionRunner.run(action, activate: false)
            } else {
                hide()
                ActionRunner.run(action)
            }
        }
        return true
    }

    // MARK: Hold mode

    /// True from the moment the hold-mode trigger goes down until the hold ends.
    private var isHolding = false

    /// Modifiers on a held key, minus the trigger itself (so holding ⌥ as the leader isn't "sticky").
    private func holdModifiers(_ press: KeyPress) -> NSEvent.ModifierFlags {
        let trigger = preferences.modifierKey.independentFlag
        return NSEvent.ModifierFlags(rawValue: UInt(press.flags & ~trigger))
            .intersection(.deviceIndependentFlagsMask)
    }

    private func holdCharacters(_ press: KeyPress) -> String? {
        // With Shift as the leader every key would arrive uppercase.
        preferences.modifierKey.independentFlag == 0x0002_0000 ? press.characters?.lowercased() : press.characters
    }

    // MARK: NSWindowDelegate

    func windowDidResignKey(_ notification: Notification) {
        hide()
    }
}

extension PanelController: HoldModeDelegate {
    func holdArmed() {
        if isVisible {
            switch preferences.reactivateBehavior {
            case .hide: hide()
            case .reset: reset()
            }
        } else {
            state.pathKeys = []
        }
        isHolding = true
    }

    func holdShowPanel() {
        guard isHolding, !isVisible else { return }
        showPassive()
    }

    func holdCanHandle(_ press: KeyPress) -> Bool {
        guard isHolding else { return false }
        if press.keyCode == 53 || press.keyCode == 51 { return isVisible }
        let shift = holdModifiers(press).contains(.shift)
        guard let key = character(keyCode: press.keyCode, characters: holdCharacters(press), shift: shift) else {
            return false
        }
        return state.items.contains { $0.key == key } || key == "?"
    }

    func holdKey(_ press: KeyPress) {
        if !isVisible { showPassive() }
        isHolding = true
        handleKey(keyCode: press.keyCode, characters: holdCharacters(press), modifiers: holdModifiers(press))
    }

    /// Releasing the leader with the panel still open (in a group, or before typing anything)
    /// hands the panel keyboard focus so the sequence can be finished without holding.
    func holdReleased(keysPressed: Int) {
        guard isHolding else { return }
        isHolding = false
        if isVisible { panel.makeKeyAndOrderFront(nil) }
    }

    func holdCancelled() {
        guard isHolding else { return }
        isHolding = false
        if isVisible, !panel.isKeyWindow { hide() }
    }
}

import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Hold mode: the leader is held while you type, and releasing it runs what was typed. Keys
/// arrive through the event tap, so the panel never takes focus. Everything about the hold
/// (the keys so far, the launcher's reveal timer) lives here; the panel only shows the result.
final class HoldMode: HoldModeDelegate {
    private unowned let panel: PanelController
    private var state: PanelState { panel.state }
    private var preferences: Preferences { panel.preferences }

    private(set) var isHolding = false
    private var sequence = HoldSequence()
    private var launcherTask: Task<Void, Never>?

    private static let selectionKeys: Set<UInt16> = [UInt16(kVK_DownArrow), UInt16(kVK_UpArrow), UInt16(kVK_Tab)]

    init(panel: PanelController) {
        self.panel = panel
    }

    /// The panel closed or started over: forget the hold.
    func reset() {
        launcherTask?.cancel()
        isHolding = false
        sequence.clear()
    }

    func holdArmed() {
        if panel.isVisible {
            panel.applyReactivateBehavior()
        } else {
            state.pathKeys = []
            state.launcherOpen = false
            state.query = ""
            sequence.clear()
        }
        state.canCopy = false
        isHolding = true
        if preferences.searchEnabled { AppCatalog.shared.load() }
        scheduleLauncher()
    }

    /// While holding, printable keys are ours: part of a key sequence or a search. With search
    /// off, an unassigned first key stays a normal shortcut, but once a sequence has started or
    /// the panel is up it's still taken, so a typo can't fire ⌘X or ⌘Q in the app in front.
    /// Keys without text (arrows, F-keys, Return, Tab) pass through and end the hold.
    func holdCanHandle(_ press: KeyPress) -> Bool {
        guard isHolding else { return false }
        if press.keyCode == UInt16(kVK_Escape) || press.keyCode == UInt16(kVK_Delete) {
            return panel.isVisible || !sequence.isEmpty
        }
        if Self.selectionKeys.contains(press.keyCode) { return state.mode == .launcher && panel.isVisible }
        guard let key = PanelController.character(characters(press)) else { return false }
        if sequence.isEmpty, !panel.isVisible, isUnassigned(key) { return false }
        return key.isPrintable
    }

    /// Whether typing `key` next would match nothing, with no search to fall back on.
    private func isUnassigned(_ key: String) -> Bool {
        guard !preferences.searchEnabled else { return false }
        if case .search = HoldResolution.resolve(sequence.adding(key), nodes: state.config.nodes) { return true }
        return false
    }

    func holdKey(_ press: KeyPress) {
        switch press.keyCode {
        case UInt16(kVK_DownArrow), UInt16(kVK_UpArrow), UInt16(kVK_Tab):
            panel.stepSelection(back: press.keyCode == UInt16(kVK_UpArrow) || (press.keyCode == UInt16(kVK_Tab) && press.hasShift))
            return
        case UInt16(kVK_Escape):
            panel.hide()
            return
        case UInt16(kVK_Delete):
            if sequence.isEmpty {
                panel.hide()
                isHolding = true
                return
            }
            sequence.removeLast()
        default:
            guard let key = PanelController.character(characters(press)) else { return }
            guard !isUnassigned(key) else {
                if !panel.isVisible { panel.showPassive() }
                withAnimation(.linear(duration: 0.3)) { state.rejectCount += 1 }
                return
            }
            if !preferences.searchEnabled, runOnPress(key, modifiers: modifiers(press)) { return }
            sequence.append(key, modifiers: modifiers(press))
        }
        showTyped()
    }

    /// Modifiers on a held key, minus the trigger itself (so holding ⌥ as the leader isn't "sticky").
    private func modifiers(_ press: KeyPress) -> NSEvent.ModifierFlags {
        let trigger = preferences.modifierKey.independentFlag
        return NSEvent.ModifierFlags(rawValue: UInt(press.flags & ~trigger))
            .intersection(.deviceIndependentFlagsMask)
    }

    private func characters(_ press: KeyPress) -> String? {
        // With Shift as the leader every key would arrive uppercase.
        preferences.modifierKey.isShift ? press.characters?.lowercased() : press.characters
    }

    /// With search off a key can't be the start of a query, so there's no reason to wait for
    /// the release. The hold stays armed, so more keys can run before letting go.
    /// - Returns: `true` if `key` ran something.
    private func runOnPress(_ key: String, modifiers: NSEvent.ModifierFlags) -> Bool {
        let actions: [Action]
        var actionModifiers = modifiers
        switch HoldResolution.resolve(sequence.adding(key), nodes: state.config.nodes) {
        case .action(let node, _):
            actions = node.action.map { [$0] } ?? []
        case .group(let keys) where modifiers.contains(.control):
            // Looked up from the config: `state.items` can be stale while the panel fades out.
            var node: Node?
            var level = state.config.nodes
            for step in keys {
                node = level.first { $0.key == step }
                level = node?.children ?? []
            }
            actions = node?.allActions ?? []
            actionModifiers = []
        default:
            return false
        }
        panel.hide()
        isHolding = true
        actions.forEach { panel.perform($0, modifiers: actionModifiers) }
        return true
    }

    private func showTyped() {
        // Once the launcher is up it stays up while you type, even over letters that are your
        // own keys, so it doesn't fade out and back in. Releasing still runs the binding.
        if state.launcherOpen, panel.isVisible, !sequence.isEmpty {
            state.query = sequence.keys.joined()
            state.pathKeys = []
            return
        }
        switch HoldResolution.resolve(sequence.keys, nodes: state.config.nodes) {
        case .empty:
            state.query = ""
            state.pathKeys = []
        case .group(let keys):
            state.query = ""
            state.launcherOpen = false
            withAnimation(.smooth(duration: 0.15)) { state.pathKeys = keys }
        case .action(_, let path):
            state.query = ""
            state.launcherOpen = false
            state.pathKeys = Array(path.dropLast())
        case .search(let query):
            guard preferences.searchEnabled else { return }
            state.launcherOpen = false
            state.query = query
            // A quick type-and-release needs no UI. Enough letters, or enough time, brings up the launcher.
            let typedEnough = preferences.launcherOnTyping && query.count >= preferences.launcherMinLetters
            // An answer is only there to be read, so it can't wait for the delay.
            if typedEnough || panel.isVisible || state.answer != nil {
                launcherTask?.cancel()
                if !panel.isVisible { panel.showPassive() }
                panel.syncMode()
            } else {
                scheduleLauncher()
            }
            return
        }

        if !state.pathKeys.isEmpty {
            launcherTask?.cancel()
            if !panel.isVisible { panel.showPassive() }
            panel.syncMode()
        } else if state.launcherOpen {
            panel.syncMode()
        } else {
            if panel.isVisible {
                panel.hide()
                isHolding = true
            }
            scheduleLauncher()
        }
    }

    /// Opens the launcher once the leader has been held for the search delay: empty when
    /// nothing is typed, or with the matches so far for a short query. Not while you're
    /// partway through a key sequence, where the pill is what you want.
    private func scheduleLauncher() {
        launcherTask?.cancel()
        guard preferences.searchEnabled, preferences.launcherOnHold, isHolding,
              state.pathKeys.isEmpty, !state.launcherOpen else { return }
        let open = { [weak self] in
            guard let self, self.isHolding, self.state.pathKeys.isEmpty else { return }
            if self.sequence.isEmpty { self.state.launcherOpen = true }
            if !self.panel.isVisible { self.panel.showPassive() }
            self.panel.syncMode()
        }
        let delay = preferences.searchDelay
        guard delay > 0 else { return open() }
        launcherTask = Task {
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            withAnimation(.smooth(duration: 0.2)) { open() }
        }
    }

    /// Releasing the leader runs what was typed: the bound action, or the top search result.
    /// Ending on a group hands the pill keyboard focus so the sequence can be finished.
    func holdReleased() {
        guard isHolding else { return }
        isHolding = false
        launcherTask?.cancel()
        let modifiers = sequence.lastModifiers

        switch HoldResolution.resolve(sequence.keys, nodes: state.config.nodes) {
        case .empty:
            panel.hide()

        case .group(let keys):
            if modifiers.contains(.control) {
                state.pathKeys = Array(keys.dropLast())
                panel.press(keys[keys.count - 1], modifiers: modifiers)
            } else {
                sequence.clear()
                if !panel.isVisible { panel.showPassive() }
                panel.takeKeyboardFocus()
            }

        case .action(let node, _):
            panel.hide()
            guard let action = node.action else { return }
            panel.perform(action, modifiers: modifiers)

        case .search:
            // Already read while holding: letting go just closes the panel.
            guard state.answer == nil else { return panel.hide() }
            guard !panel.runSelectedResult() else { return }
            guard panel.isVisible else { return panel.hide() }
            withAnimation(.linear(duration: 0.3)) { state.rejectCount += 1 }
            Task { [weak self] in
                try? await Task.sleep(for: .seconds(0.4))
                guard let self, !self.isHolding else { return }
                self.panel.hide()
            }
        }
    }

    func holdCancelled() {
        guard isHolding else { return }
        reset()
        state.query = ""
        if panel.isVisible, !panel.hasKeyboardFocus { panel.hide() }
    }
}

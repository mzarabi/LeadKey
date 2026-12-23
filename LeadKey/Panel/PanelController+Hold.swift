import AppKit
import Carbon.HIToolbox
import SwiftUI

extension PanelController: HoldModeDelegate {
    func holdArmed() {
        if isVisible {
            applyReactivateBehavior()
        } else {
            state.pathKeys = []
            state.launcherOpen = false
            state.query = ""
            typed = []
        }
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
        if press.keyCode == UInt16(kVK_Escape) || press.keyCode == UInt16(kVK_Delete) { return isVisible || !typed.isEmpty }
        if Self.selectionKeys.contains(press.keyCode) { return state.mode == .launcher && isVisible }
        guard let key = character(holdCharacters(press)) else { return false }
        if typed.isEmpty, !isVisible, key != "?", isUnassigned(key) { return false }
        return key.isPrintable
    }

    /// Whether typing `key` next would match nothing, with no search to fall back on.
    private func isUnassigned(_ key: String) -> Bool {
        guard !preferences.searchEnabled else { return false }
        if case .search = HoldResolution.resolve(typed + [key], nodes: state.config.nodes) { return true }
        return false
    }

    func holdKey(_ press: KeyPress) {
        switch press.keyCode {
        case UInt16(kVK_DownArrow), UInt16(kVK_UpArrow), UInt16(kVK_Tab):
            stepSelection(back: press.keyCode == UInt16(kVK_UpArrow) || (press.keyCode == UInt16(kVK_Tab) && press.hasShift))
            return
        case UInt16(kVK_Escape):
            hide()
            return
        case UInt16(kVK_Delete):
            if typed.isEmpty {
                hide()
                isHolding = true
                return
            }
            typed.removeLast()
            if !typedModifiers.isEmpty { typedModifiers.removeLast() }
        default:
            guard let key = character(holdCharacters(press)) else { return }
            guard !isUnassigned(key) else {
                if !isVisible { showPassive() }
                withAnimation(.linear(duration: 0.3)) { state.rejectCount += 1 }
                return
            }
            if !preferences.searchEnabled, runOnPress(key, modifiers: holdModifiers(press)) { return }
            typed.append(key)
            typedModifiers.append(holdModifiers(press))
        }
        showTyped()
    }

    /// With search off a key can't be the start of a query, so there's no reason to wait for
    /// the release. The hold stays armed, so more keys can run before letting go.
    /// - Returns: `true` if `key` ran something.
    private func runOnPress(_ key: String, modifiers: NSEvent.ModifierFlags) -> Bool {
        let actions: [Action]
        var actionModifiers = modifiers
        switch HoldResolution.resolve(typed + [key], nodes: state.config.nodes) {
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
        hide()
        isHolding = true
        actions.forEach { perform($0, modifiers: actionModifiers) }
        return true
    }

    private func showTyped() {
        // Once the launcher is up it stays up while you type, even over letters that are your
        // own keys, so it doesn't fade out and back in. Releasing still runs the binding.
        if state.launcherOpen, isVisible, !typed.isEmpty {
            state.query = typed.joined()
            state.pathKeys = []
            return
        }
        switch HoldResolution.resolve(typed, nodes: state.config.nodes) {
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
            if typedEnough || isVisible {
                launcherTask?.cancel()
                if !isVisible { showPassive() }
                syncMode()
            } else {
                scheduleLauncher()
            }
            return
        }

        if !state.pathKeys.isEmpty {
            launcherTask?.cancel()
            if !isVisible { showPassive() }
            syncMode()
        } else if state.launcherOpen {
            syncMode()
        } else {
            if isVisible {
                hide()
                isHolding = true
            }
            scheduleLauncher()
        }
    }

    /// Releasing the leader runs what was typed: the bound action, or the top search result.
    /// Ending on a group hands the pill keyboard focus so the sequence can be finished.
    func holdReleased() {
        guard isHolding else { return }
        isHolding = false
        launcherTask?.cancel()
        let modifiers = lastModifiers

        switch HoldResolution.resolve(typed, nodes: state.config.nodes) {
        case .empty:
            hide()

        case .group(let keys):
            if modifiers.contains(.control) {
                state.pathKeys = Array(keys.dropLast())
                press(keys[keys.count - 1], modifiers: modifiers)
            } else {
                typed = []
                if !isVisible { showPassive() }
                panel.makeKeyAndOrderFront(nil)
            }

        case .action(let node, _):
            hide()
            guard let action = node.action else { return }
            perform(action, modifiers: modifiers)

        case .search:
            guard runSelectedResult() else {
                guard isVisible else { return hide() }
                withAnimation(.linear(duration: 0.3)) { state.rejectCount += 1 }
                Task { [weak self] in
                    try? await Task.sleep(for: .seconds(0.4))
                    guard let self, !self.isHolding else { return }
                    self.hide()
                }
                return
            }
        }
    }

    func holdCancelled() {
        guard isHolding else { return }
        isHolding = false
        launcherTask?.cancel()
        typed = []
        state.query = ""
        if isVisible, !panel.isKeyWindow { hide() }
    }
}

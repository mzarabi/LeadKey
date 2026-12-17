import AppKit
import Carbon.HIToolbox
import SwiftUI

final class PanelController: NSObject, NSWindowDelegate {
    let state: PanelState
    private let preferences: Preferences
    var onOpenSettings: () -> Void = {}
    var appTracker: AppTracker?

    private static let panelSize = NSSize(width: 960, height: 760)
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

    /// On screen and not on its way out. A panel that's fading out counts as hidden, so
    /// showing it again just reverses the fade.
    var isVisible: Bool { panel.isVisible && !isFadingOut }

    private var isFadingOut = false
    /// Bumped on every present and hide, so a pending order-out from an earlier hide is skipped.
    private var presentation = 0

    func toggle() {
        guard isVisible else { return show() }
        applyReactivateBehavior()
    }

    private func applyReactivateBehavior() {
        switch preferences.reactivateBehavior {
        case .hide: hide()
        case .reset: reset()
        }
    }

    private func toggleCheatsheet() {
        withAnimation(.smooth(duration: 0.2)) { state.showCheatsheet.toggle() }
    }

    /// Runs an action after the panel closes: ⌥ runs it in the background, otherwise it's
    /// activated, honoring the same-app preference.
    private func perform(_ action: Action, modifiers: NSEvent.ModifierFlags = []) {
        if modifiers.contains(.option) {
            ActionRunner.run(action, activate: false)
        } else {
            ActionRunner.run(action, sameApp: preferences.sameAppBehavior)
        }
    }

    func show() {
        state.leaderSymbol = preferences.modifierKey.symbolName
        reset()
        present(key: true)
    }

    /// Hold mode: show without taking keyboard focus (keys arrive through the event tap) and
    /// without resetting the path typed so far.
    private func showPassive() {
        state.leaderSymbol = preferences.modifierKey.symbolName
        present(key: false)
    }

    /// Orders the window in, then springs the content in on the next turn so the insertion
    /// is actually drawn. Showing again mid-fade-out reverses the fade in place.
    private func present(key: Bool) {
        presentation += 1
        state.reduceAnimations = preferences.reduceAnimations
        state.searchHistoryEnabled = preferences.searchHistoryEnabled
        panel.alphaValue = preferences.panelOpacity
        applyAppearance()
        let wasFading = isFadingOut
        isFadingOut = false
        if !panel.isVisible || !wasFading { position() }
        if key { panel.makeKeyAndOrderFront(nil) } else { panel.orderFrontRegardless() }
        guard !state.isShown || wasFading else { return }

        let current = presentation
        let springIn = { [weak self] in
            guard let self, self.presentation == current else { return }
            withAnimation(.spring(duration: 0.22, bounce: 0.15)) { self.state.isShown = true }
        }
        if wasFading { springIn() } else { DispatchQueue.main.async(execute: springIn) }
    }

    /// Fades the content out, then orders the window out and clears what it showed. Clearing
    /// afterwards keeps the content from reflowing while it fades.
    func hide() {
        cheatsheetTask?.cancel()
        isHolding = false
        typed = []
        guard panel.isVisible, !isFadingOut else {
            if !panel.isVisible { clearContent() }
            return
        }
        isFadingOut = true
        presentation += 1
        let current = presentation
        withAnimation(.easeOut(duration: 0.12)) { state.isShown = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) { [weak self] in
            guard let self, self.presentation == current else { return }
            self.isFadingOut = false
            self.panel.orderOut(nil)
            self.clearContent()
        }
    }

    private func clearContent() {
        state.isShown = false
        state.pathKeys = []
        state.showCheatsheet = false
        state.query = ""
    }

    private func reset() {
        state.query = ""
        typed = []
        state.pathKeys = []
        state.showCheatsheet = false
        scheduleCheatsheet()
    }

    /// Opens the cheatsheet for the current level after the configured pause, unless it's
    /// already open (then it just follows navigation) or turned off (then only ? opens it).
    private func scheduleCheatsheet() {
        cheatsheetTask?.cancel()
        guard preferences.cheatsheetAfterPause, !state.showCheatsheet else { return }
        let delay = preferences.cheatsheetDelay
        cheatsheetTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled, let self else { return }
            if !self.isVisible {
                // Hold mode at the top level: nothing is on screen until now.
                guard self.isHolding else { return }
                self.showPassive()
            }
            withAnimation(.smooth(duration: 0.2)) { self.state.showCheatsheet = true }
        }
    }

    private func applyAppearance() {
        // Assign only on change, so unchanged preferences don't invalidate the panel's views.
        var style = state.style
        style.theme = preferences.panelTheme
        style.scale = preferences.panelSize.scale
        style.design = switch preferences.panelFont {
        case .system: .default
        case .rounded: .rounded
        case .serif: .serif
        case .monospaced: .monospaced
        }
        style.accent = switch preferences.panelAccent {
        case .system: nil
        case .blue: .blue
        case .purple: .purple
        case .pink: .pink
        case .red: .red
        case .orange: .orange
        case .yellow: .yellow
        case .green: .green
        case .graphite: .gray
        }
        if state.style != style { state.style = style }
        panel.appearance = switch preferences.colorScheme {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    /// Pins the panel window to the chosen corner or edge and aligns the content there, so the
    /// pill and the cheatsheet grow away from that spot.
    private func position() {
        let mouse = NSEvent.mouseLocation
        let screen: NSScreen? = switch preferences.panelScreen {
        case .mouse: NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
        case .primary: NSScreen.screens.first
        }
        guard let visible = (screen ?? NSScreen.main)?.visibleFrame else { return }
        let size = Self.panelSize
        let corner = preferences.panelPosition
        state.alignment = Alignment(
            horizontal: corner.isLeft ? .leading : corner.isRight ? .trailing : .center,
            vertical: corner.isTop ? .top : .bottom
        )
        let x = corner.isLeft ? visible.minX : corner.isRight ? visible.maxX - size.width : visible.midX - size.width / 2
        let y = corner.isTop ? visible.maxY - size.height : visible.minY
        panel.setFrame(NSRect(origin: NSPoint(x: x, y: y), size: size), display: false)
    }

    // MARK: Keys

    private func handle(_ event: NSEvent) -> Bool {
        // Keys typed during the fade-out belong to nothing.
        guard !isFadingOut else { return true }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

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

    @discardableResult
    private func handleKey(keyCode: UInt16, characters: String?, modifiers: NSEvent.ModifierFlags) -> Bool {
        switch keyCode {
        case UInt16(kVK_Escape):
            hide()
            return true
        case UInt16(kVK_Delete):
            if state.pathKeys.isEmpty {
                hide()
            } else {
                state.pathKeys.removeLast()
                scheduleCheatsheet()
            }
            return true
        default:
            break
        }

        guard let key = character(characters) else {
            return false
        }

        if key == "?", !state.items.contains(where: { $0.key == "?" }) {
            toggleCheatsheet()
            return true
        }

        press(key, modifiers: modifiers)
        return true
    }

    private func character(_ characters: String?) -> String? {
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
                // Open cheatsheet follows along; otherwise it appears after a pause in this group.
                scheduleCheatsheet()
            }
        case .action(let action):
            guard execute else { return true }
            if modifiers.contains(.option) {
                perform(action, modifiers: modifiers)
            } else {
                hide()
                perform(action)
            }
        }
        return true
    }

    // MARK: Hold mode

    private static let selectionKeys: Set<UInt16> = [UInt16(kVK_DownArrow), UInt16(kVK_UpArrow), UInt16(kVK_Tab)]

    private var isHolding = false
    private var typed: [String] = [] {
        didSet { if typed.isEmpty { typedModifiers = [] } }
    }
    /// Modifiers on each typed key, so deleting a key also drops the modifiers it was typed with.
    private var typedModifiers: [NSEvent.ModifierFlags] = []
    private var lastModifiers: NSEvent.ModifierFlags { typedModifiers.last ?? [] }

    /// Modifiers on a held key, minus the trigger itself (so holding ⌥ as the leader isn't "sticky").
    private func holdModifiers(_ press: KeyPress) -> NSEvent.ModifierFlags {
        let trigger = preferences.modifierKey.independentFlag
        return NSEvent.ModifierFlags(rawValue: UInt(press.flags & ~trigger))
            .intersection(.deviceIndependentFlagsMask)
    }

    private func holdCharacters(_ press: KeyPress) -> String? {
        // With Shift as the leader every key would arrive uppercase.
        preferences.modifierKey.isShift ? press.characters?.lowercased() : press.characters
    }

    // MARK: NSWindowDelegate

    func windowDidResignKey(_ notification: Notification) {
        hide()
    }
}

extension PanelController: HoldModeDelegate {
    func holdArmed() {
        if isVisible {
            applyReactivateBehavior()
        } else {
            state.pathKeys = []
            state.showCheatsheet = false
            state.query = ""
            typed = []
        }
        isHolding = true
        if preferences.searchEnabled { AppCatalog.shared.load() }
        scheduleCheatsheet()
    }

    /// While holding, printable keys are ours: part of a key sequence or a search. With search
    /// off, an unassigned first key stays a normal shortcut, but once a sequence has started or
    /// the panel is up it's still taken, so a typo can't fire ⌘X or ⌘Q in the app in front.
    /// Keys without text (arrows, F-keys, Return, Tab) pass through and end the hold.
    func holdCanHandle(_ press: KeyPress) -> Bool {
        guard isHolding else { return false }
        if press.keyCode == UInt16(kVK_Escape) || press.keyCode == UInt16(kVK_Delete) { return isVisible || !typed.isEmpty }
        // ↓ ↑ Tab choose a search result; otherwise they pass through.
        if press.keyCode == UInt16(kVK_Tab), !state.isSearching { return preferences.tabBehavior != .off }
        if Self.selectionKeys.contains(press.keyCode) { return state.isSearching && isVisible }
        guard let key = character(holdCharacters(press)) else { return false }
        if typed.isEmpty, !isVisible, key != "?", isUnassigned(key) { return false }
        return key.unicodeScalars.allSatisfy { scalar in
            !scalar.properties.generalCategory.isControlOrPrivateUse
        }
    }

    /// Whether typing `key` next would match nothing, with no search to fall back on.
    private func isUnassigned(_ key: String) -> Bool {
        guard !preferences.searchEnabled else { return false }
        if case .search = HoldResolution.resolve(typed + [key], nodes: state.config.nodes) { return true }
        return false
    }

    func holdKey(_ press: KeyPress) {
        switch press.keyCode {
        case UInt16(kVK_Tab) where !state.isSearching: // switch app or window, and keep holding
            switch preferences.tabBehavior {
            case .lastApp: appTracker?.activatePrevious()
            case .cycleWindows:
                if let app = NSWorkspace.shared.frontmostApplication {
                    AppToggle.cycleWindows(of: app, forward: !press.hasShift)
                }
            case .off: break
            }
            return
        case UInt16(kVK_DownArrow), UInt16(kVK_UpArrow), UInt16(kVK_Tab):
            let back = press.keyCode == UInt16(kVK_UpArrow) || (press.keyCode == UInt16(kVK_Tab) && press.hasShift)
            state.selectedIndex = PanelState.step(
                state.selectedIndex, by: back ? -1 : 1, count: state.results.count
            )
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
            // ? opens the cheatsheet unless it's bound here or part of a search.
            if key == "?", !state.isSearching, !state.items.contains(where: { $0.key == "?" }) {
                toggleCheatsheet()
                if state.showCheatsheet, !isVisible { showPassive() }
                return
            }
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
        switch HoldResolution.resolve(typed, nodes: state.config.nodes) {
        case .empty:
            state.query = ""
            state.pathKeys = []
        case .group(let keys):
            state.query = ""
            withAnimation(.smooth(duration: 0.15)) { state.pathKeys = keys }
        case .action(_, let path):
            state.query = ""
            state.pathKeys = Array(path.dropLast())
        case .search(let query):
            guard preferences.searchEnabled else { return }
            state.showCheatsheet = false
            state.query = query
            // A quick type-and-release needs no UI; the results appear if you keep holding.
            if !isVisible { scheduleSearchPanel() }
            return
        }

        if !state.pathKeys.isEmpty || state.showCheatsheet {
            if !isVisible { showPassive() }
            if !state.isSearching { scheduleCheatsheet() }
        } else {
            // Back at the top level: hide the pill, wait for the pause again.
            if isVisible {
                hide()
                isHolding = true
            }
            scheduleCheatsheet()
        }
    }

    private func scheduleSearchPanel() {
        cheatsheetTask?.cancel()
        let delay = preferences.searchDelay
        guard delay > 0 else { return showPassive() }
        cheatsheetTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled, let self, self.isHolding, self.state.isSearching else { return }
            withAnimation(.smooth(duration: 0.2)) { self.showPassive() }
        }
    }

    /// Releasing the leader runs what was typed: the bound action, or the top search result.
    /// Ending on a group hands the pill keyboard focus so the sequence can be finished.
    func holdReleased() {
        guard isHolding else { return }
        isHolding = false
        cheatsheetTask?.cancel()
        let modifiers = lastModifiers

        switch HoldResolution.resolve(typed, nodes: state.config.nodes) {
        case .empty:
            // Nothing typed: the cheatsheet was only a peek, so letting go closes it.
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
            guard let result = state.selectedResult, let action = result.action else {
                guard isVisible else { return hide() }
                withAnimation(.linear(duration: 0.3)) { state.rejectCount += 1 }
                Task { [weak self] in
                    try? await Task.sleep(for: .seconds(0.4))
                    guard let self, !self.isHolding else { return }
                    self.hide()
                }
                return
            }
            if preferences.searchHistoryEnabled {
                SearchHistory.shared.record(query: state.query, itemKey: result.itemKey)
            }
            hide()
            perform(action)
        }
    }

    func holdCancelled() {
        guard isHolding else { return }
        isHolding = false
        cheatsheetTask?.cancel()
        typed = []
        state.query = ""
        if isVisible, !panel.isKeyWindow { hide() }
    }
}

private extension Unicode.GeneralCategory {
    var isControlOrPrivateUse: Bool {
        self == .control || self == .privateUse || self == .format || self == .unassigned
    }
}

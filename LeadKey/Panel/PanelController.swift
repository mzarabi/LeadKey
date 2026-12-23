import AppKit
import Carbon.HIToolbox
import SwiftUI

final class PanelController: NSObject, NSWindowDelegate {
    let state: PanelState
    let preferences: Preferences
    var onOpenSettings: () -> Void = {}
    /// Whether the event tap can swallow keys while the panel is up (Tap mode with
    /// Accessibility). Then the panel never takes keyboard focus from the app in front.
    var keysArriveViaTap: () -> Bool = { false }
    /// The panel was opened by a tap and its keys come through the event tap.
    var isTapSession = false

    private static let panelSize = NSSize(width: 960, height: 760)
    var launcherTask: Task<Void, Never>?

    lazy var panel: LeaderPanel = {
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
        super.init()
        // With no key window to resign, switching apps is how a focus-free panel learns it's no longer wanted.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { if self?.isTapSession == true { self?.hide() } }
        }
    }

    /// On screen and not on its way out. A panel that's fading out counts as hidden, so
    /// showing it again just reverses the fade.
    var isVisible: Bool { panel.isVisible && !isFadingOut }

    var isFadingOut = false
    /// Bumped on every present and hide, so a pending order-out from an earlier hide is skipped.
    private var presentation = 0

    func toggle() {
        guard isVisible else { return show() }
        applyReactivateBehavior()
    }

    func applyReactivateBehavior() {
        switch preferences.reactivateBehavior {
        case .hide: hide()
        case .reset: reset()
        }
    }

    /// Runs an action after the panel closes: ⌥ runs it in the background, otherwise it's
    /// activated, honoring the same-app preference.
    func perform(_ action: Action, modifiers: NSEvent.ModifierFlags = []) {
        if modifiers.contains(.option) {
            ActionRunner.run(action, activate: false)
        } else {
            ActionRunner.run(action, sameApp: preferences.sameAppBehavior, instantSpaces: preferences.instantSpaceSwitch)
        }
    }

    /// Tap mode, second tap: the launcher, with keyboard focus. Typing, ↑↓ and Return go through
    /// `handleLauncherKey`.
    func openLauncher() {
        guard preferences.searchEnabled else { return toggle() }
        AppCatalog.shared.load()
        // The pill the first tap opened is dropped at once and the launcher presented fresh,
        // the same way holding does, so nothing slides over from the pill's corner.
        if panel.isVisible { dismissInstantly() }
        reset()
        state.launcherOpen = true
        present(key: true)
    }

    func show() {
        reset()
        present(key: true)
    }

    /// Hold mode: show without taking keyboard focus (keys arrive through the event tap) and
    /// without resetting the path typed so far.
    func showPassive() {
        present(key: false)
    }

    /// Orders the window in, then springs the content in on the next turn so the insertion
    /// is actually drawn. Showing again mid-fade-out reverses the fade in place.
    private func present(key: Bool) {
        presentation += 1
        state.reduceAnimations = preferences.reduceAnimations
        state.searchHistoryEnabled = preferences.searchHistoryEnabled
        applyMode()
        let wasFading = isFadingOut
        isFadingOut = false
        if !panel.isVisible || !wasFading { position() }
        isTapSession = key && keysArriveViaTap()
        if key, !isTapSession { panel.makeKeyAndOrderFront(nil) } else { panel.orderFrontRegardless() }
        guard !state.isShown || wasFading else { return }

        let current = presentation
        let springIn = { [weak self] in
            guard let self, self.presentation == current else { return }
            withAnimation(.spring(duration: 0.22, bounce: 0.15)) { self.state.isShown = true }
        }
        if wasFading { springIn() } else { DispatchQueue.main.async(execute: springIn) }
    }

    /// Closes the window with no fade, for when another presentation follows straight away.
    private func dismissInstantly() {
        launcherTask?.cancel()
        presentation += 1
        isFadingOut = false
        isTapSession = false
        panel.orderOut(nil)
        clearContent()
    }

    /// Fades the content out, then orders the window out and clears what it showed. Clearing
    /// afterwards keeps the content from reflowing while it fades.
    func hide() {
        launcherTask?.cancel()
        isHolding = false
        isTapSession = false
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
        state.launcherOpen = false
        state.query = ""
        state.invalidateResults()
        shownMode = nil
    }

    private func reset() {
        state.query = ""
        typed = []
        state.pathKeys = []
        state.launcherOpen = false
    }

    /// Opens the launcher once the leader has been held for the search delay: with nothing
    /// typed it lists what you pick most, and with a short query it shows the matches so far.
    /// Not while you're partway through a key sequence, where the pill is what you want.
    func scheduleLauncher() {
        launcherTask?.cancel()
        guard preferences.searchEnabled, preferences.launcherOnHold, isHolding,
              state.pathKeys.isEmpty, !state.launcherOpen else { return }
        let open = { [weak self] in
            guard let self, self.isHolding, self.state.pathKeys.isEmpty else { return }
            if self.typed.isEmpty { self.state.launcherOpen = true }
            if !self.isVisible { self.showPassive() }
            self.syncMode()
        }
        let delay = preferences.searchDelay
        guard delay > 0 else { return open() }
        launcherTask = Task {
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            withAnimation(.smooth(duration: 0.2)) { open() }
        }
    }

    /// The launcher always sits in the middle and the pill where you put it, so switching
    /// between them while the window is up places it again.
    private var shownMode: PanelState.Mode?

    func syncMode() {
        guard shownMode != state.mode else { return }
        applyMode()
        if panel.isVisible { position() }
    }

    private func applyMode() {
        shownMode = state.mode
        panel.alphaValue = preferences.panelOpacity
        applyAppearance()
    }

    private func applyAppearance() {
        let style = PanelStyle(
            theme: preferences.panelTheme, size: preferences.panelSize,
            font: preferences.panelFont, accent: preferences.panelAccent)
        if state.style != style { state.style = style }
        panel.appearance = switch preferences.colorScheme {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    /// Pins the panel window to the chosen corner or edge and aligns the content there, so the
    /// pill and the launcher grow away from that spot.
    private func position() {
        let mouse = NSEvent.mouseLocation
        let screen: NSScreen? = switch preferences.panelScreen {
        case .mouse: NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
        case .primary: NSScreen.screens.first
        }
        guard let visible = (screen ?? NSScreen.main)?.visibleFrame else { return }
        let size = Self.panelSize
        // The launcher sits in the upper middle with its top pinned, so the search field stays
        // put while results come and go. The pill goes where it was put.
        let launcher = state.mode == .launcher
        let corner = preferences.panelPosition
        let leading = !launcher && corner.isLeft
        let trailing = !launcher && corner.isRight
        let atTop = launcher || corner.isTop
        // Not animated: the content would otherwise slide over from where it was last shown.
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) {
            state.alignment = Alignment(
                horizontal: leading ? .leading : trailing ? .trailing : .center,
                vertical: atTop ? .top : .bottom
            )
        }
        let x = leading ? visible.minX : trailing ? visible.maxX - size.width : visible.midX - size.width / 2
        let top = launcher ? visible.midY + visible.height * 0.18 : visible.maxY
        let y = atTop ? max(visible.minY, top - size.height) : visible.minY
        panel.setFrame(NSRect(origin: NSPoint(x: x, y: y), size: size), display: false)
    }

    // MARK: Keys

    private func handle(_ event: NSEvent) -> Bool {
        // Keys typed during the fade-out belong to nothing.
        guard !isFadingOut else { return true }
        return process(
            keyCode: event.keyCode, characters: event.charactersIgnoringModifiers,
            flags: event.modifierFlags.intersection(.deviceIndependentFlagsMask))
    }

    /// One key for the panel, from its own window or from the event tap.
    /// - Returns: `true` if the key was used.
    func process(keyCode: UInt16, characters: String?, flags: NSEvent.ModifierFlags) -> Bool {
        if flags.contains(.command) {
            switch characters {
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

        return handleKey(keyCode: keyCode, characters: characters, modifiers: flags)
    }

    @discardableResult
    private func handleKey(keyCode: UInt16, characters: String?, modifiers: NSEvent.ModifierFlags) -> Bool {
        if state.mode == .launcher, !isHolding, let handled = handleLauncherKey(keyCode: keyCode, characters: characters) {
            return handled
        }

        switch keyCode {
        case UInt16(kVK_Escape):
            hide()
            return true
        case UInt16(kVK_Delete):
            if state.pathKeys.isEmpty {
                hide()
            } else {
                state.pathKeys.removeLast()
            }
            return true
        default:
            break
        }

        guard let key = character(characters) else {
            return false
        }

        press(key, modifiers: modifiers)
        return true
    }

    /// The launcher with keyboard focus (opened by a double tap): typed text is the query.
    /// - Returns: `nil` to leave the key to the normal handling (Escape).
    private func handleLauncherKey(keyCode: UInt16, characters: String?) -> Bool? {
        switch keyCode {
        case UInt16(kVK_Escape):
            return nil
        case UInt16(kVK_Delete):
            if state.query.isEmpty { hide() } else { state.query.removeLast() }
        case UInt16(kVK_DownArrow), UInt16(kVK_UpArrow), UInt16(kVK_Tab):
            stepSelection(back: keyCode == UInt16(kVK_UpArrow))
        case UInt16(kVK_Return), UInt16(kVK_ANSI_KeypadEnter):
            if !runSelectedResult() { withAnimation(.linear(duration: 0.3)) { state.rejectCount += 1 } }
        default:
            guard let key = character(characters), key.isPrintable else { return true }
            state.query.append(key)
        }
        return true
    }

    func stepSelection(back: Bool) {
        state.selectedIndex = PanelState.step(state.selectedIndex, by: back ? -1 : 1, count: state.results.count)
    }

    /// Runs the highlighted result, remembering the pick.
    /// - Returns: `false` if there's nothing to run.
    func runSelectedResult() -> Bool {
        guard let result = state.selectedResult, let action = result.action else { return false }
        if preferences.searchHistoryEnabled {
            SearchHistory.shared.record(query: state.query, itemKey: result.itemKey)
        }
        hide()
        perform(action)
        return true
    }

    func character(_ characters: String?) -> String? {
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
                perform(action, modifiers: modifiers)
            } else {
                hide()
                perform(action)
            }
        }
        return true
    }

    // MARK: Hold mode

    static let selectionKeys: Set<UInt16> = [UInt16(kVK_DownArrow), UInt16(kVK_UpArrow), UInt16(kVK_Tab)]

    var isHolding = false
    var typed: [String] = [] {
        didSet { if typed.isEmpty { typedModifiers = [] } }
    }
    /// Modifiers on each typed key, so deleting a key also drops the modifiers it was typed with.
    var typedModifiers: [NSEvent.ModifierFlags] = []
    var lastModifiers: NSEvent.ModifierFlags { typedModifiers.last ?? [] }

    /// Modifiers on a held key, minus the trigger itself (so holding ⌥ as the leader isn't "sticky").
    func holdModifiers(_ press: KeyPress) -> NSEvent.ModifierFlags {
        let trigger = preferences.modifierKey.independentFlag
        return NSEvent.ModifierFlags(rawValue: UInt(press.flags & ~trigger))
            .intersection(.deviceIndependentFlagsMask)
    }

    func holdCharacters(_ press: KeyPress) -> String? {
        // With Shift as the leader every key would arrive uppercase.
        preferences.modifierKey.isShift ? press.characters?.lowercased() : press.characters
    }

    // MARK: NSWindowDelegate

    func windowDidResignKey(_ notification: Notification) {
        hide()
    }
}

extension String {
    /// Whether every character is something you could type, not a control or private-use code.
    var isPrintable: Bool {
        unicodeScalars.allSatisfy { !$0.properties.generalCategory.isControlOrPrivateUse }
    }
}

extension Unicode.GeneralCategory {
    var isControlOrPrivateUse: Bool {
        self == .control || self == .privateUse || self == .format || self == .unassigned
    }
}

import AppKit
import Observation

/// Wires the pieces together: config → panel, preferences → trigger, trigger → panel.
@Observable
final class AppModel {
    let preferences: Preferences
    let config: ConfigStore
    let trigger = TriggerManager()
    @ObservationIgnored let appTracker = AppTracker()

    @ObservationIgnored private(set) lazy var panel = PanelController(config: config, preferences: preferences)
    @ObservationIgnored private lazy var settingsWindow: SettingsWindowController = {
        let controller = SettingsWindowController(model: self)
        controller.onVisibilityChange = { [weak self] open in
            self?.settingsOpen = open
            self?.applyDockVisibility()
        }
        return controller
    }()
    /// Settings gets a Dock icon while it's open, even when the app is menu-bar only.
    @ObservationIgnored private var settingsOpen = false

    init() {
        let preferences = Preferences()
        self.preferences = preferences
        self.config = ConfigStore(url: preferences.configURL)
    }

    func start() {
        // Load the config before the trigger can fire, so the first panel is never empty.
        config.start()

        appTracker.start()
        panel.appTracker = appTracker
        panel.onOpenSettings = { [weak self] in self?.showSettings() }
        trigger.onTrigger = { [weak self] in self?.panel.toggle() }
        trigger.holdDelegate = panel
        applyTriggerPreferences()
        observeTriggerPreferences()
        applyDockVisibility()
        observeDockVisibility()
    }

    func showSettings(tab: SettingsTab? = nil) {
        settingsWindow.show(tab: tab)
    }

    func setConfigPath(_ path: String) {
        preferences.configPath = path
        config.setURL(preferences.configURL)
    }

    /// A manual reload of the config.
    func reload() {
        config.reload()
    }

    func handle(_ url: URL) {
        guard let command = URLCommand(url: url) else { return }
        switch command {
        case .activate:
            panel.show()
        case .hide:
            panel.hide()
        case .reload:
            reload()
        case .settings:
            showSettings()
        case .navigate(let keys, let execute):
            // Any app or web page can open a leadkey:// URL, so running actions needs opting in.
            let execute = execute && preferences.allowURLActions
            panel.show()
            for key in keys {
                guard panel.press(key, execute: execute) else { break }
            }
        }
    }

    // MARK: Dock

    /// The app is an `LSUIElement`, so it starts without a Dock icon, except while Settings is
    /// open. Switching policy while Settings is open hides the window as the app deactivates, so
    /// bring it back.
    private func applyDockVisibility() {
        let policy: NSApplication.ActivationPolicy = preferences.appVisibility.showsDock || settingsOpen ? .regular : .accessory
        if NSApp.activationPolicy() != policy {
            NSApp.setActivationPolicy(policy)
            if settingsOpen {
                NSApp.activate()
                settingsWindow.window?.makeKeyAndOrderFront(nil)
            }
        }
        // The menu bar icon turns into a warning for these; with only a Dock icon, badge it.
        let warning = config.hasProblems || trigger.needsPermission
        NSApp.dockTile.badgeLabel = policy == .regular && warning ? "!" : nil
    }

    private func observeDockVisibility() {
        withObservationTracking {
            _ = preferences.appVisibility
            _ = config.hasProblems
            _ = trigger.needsPermission
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.applyDockVisibility()
                self?.observeDockVisibility()
            }
        }
    }

    private func applyTriggerPreferences() {
        trigger.configure(
            mode: preferences.triggerMode,
            key: preferences.modifierKey,
            doubleTap: preferences.doubleTap
        )
    }

    private func observeTriggerPreferences() {
        withObservationTracking {
            _ = preferences.triggerMode
            _ = preferences.modifierKey
            _ = preferences.doubleTap
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.applyTriggerPreferences()
                self?.observeTriggerPreferences()
            }
        }
    }
}

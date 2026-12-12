import AppKit
import Observation

/// Wires the pieces together: config → panel, preferences → trigger, trigger → panel.
@Observable
final class AppModel {
    let preferences: Preferences
    let config: ConfigStore
    let trigger = TriggerManager()

    @ObservationIgnored private(set) lazy var panel = PanelController(config: config, preferences: preferences)
    @ObservationIgnored private lazy var settingsWindow = SettingsWindowController(model: self)

    init() {
        let preferences = Preferences()
        self.preferences = preferences
        self.config = ConfigStore(url: preferences.configURL)
    }

    func start() {
        // Load the config before the trigger can fire, so the first panel is never empty.
        config.start()
        ShellEnvironment.shared.refresh()

        panel.onOpenSettings = { [weak self] in self?.showSettings() }
        trigger.onTrigger = { [weak self] in self?.panel.toggle() }
        trigger.holdDelegate = panel
        applyTriggerPreferences()
        observeTriggerPreferences()
    }

    func showSettings(tab: SettingsTab? = nil) {
        settingsWindow.show(tab: tab)
    }

    func setConfigPath(_ path: String) {
        preferences.configPath = path
        config.setURL(preferences.configURL)
    }

    /// A manual reload: the config, and the shell environment in case a profile changed.
    func reload() {
        config.reload()
        ShellEnvironment.shared.refresh()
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
            panel.show()
            for key in keys {
                guard panel.press(key, execute: execute) else { break }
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

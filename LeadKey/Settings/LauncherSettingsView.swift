import SwiftUI

/// The launcher: hold the leader and type "team", let go, and Microsoft Teams opens.
/// It has its own look, separate from the key pill on the Appearance page.
struct LauncherSettingsView: View {
    @Bindable var preferences: Preferences

    private var isHold: Bool { preferences.triggerMode == .modifierHold }
    private var isTap: Bool { preferences.triggerMode == .modifierTap }

    var body: some View {
        SettingsPage {
            SettingsSection(
                title: "Launcher",
                subtitle: """
                    Launch apps without giving them a key. Hold the leader, type "team", let go, and \
                    Microsoft Teams opens. In Tap mode, tap twice, type, and press Return. \
                    Your keys always come first.
                    """
            ) {
                SettingsRow(.searchEnabled, controlAlignment: .top) {
                    SettingsSwitch(isOn: $preferences.searchEnabled)
                }
                SettingsRow(.launcherOnDoubleTap) {
                    SettingsSwitch(isOn: $preferences.launcherOnDoubleTap)
                }
                .settingsEnabled(preferences.searchEnabled && isTap)
                SettingsRow(.launcherOnHold) {
                    SettingsSwitch(isOn: $preferences.launcherOnHold)
                }
                .settingsEnabled(preferences.searchEnabled && isHold)
                SettingsRow(.searchDelay) {
                    SettingsSlider(value: $preferences.searchDelay, range: 0...3, step: 0.1) {
                        if preferences.searchDelay == 0 {
                            Text("Immediately")
                        } else {
                            Text("\(preferences.searchDelay, format: .number.precision(.fractionLength(1))) s")
                        }
                    }
                }
                .settingsEnabled(preferences.searchEnabled && isHold && preferences.launcherOnHold)
                SettingsRow(.launcherOnTyping) {
                    SettingsSwitch(isOn: $preferences.launcherOnTyping)
                }
                .settingsEnabled(preferences.searchEnabled && isHold)
                SettingsRow(.launcherLetters) {
                    Picker("", selection: $preferences.launcherMinLetters) {
                        ForEach(Array(Preferences.launcherLettersRange), id: \.self) { count in
                            Text(count == 1 ? "1 letter" : "\(count) letters").tag(count)
                        }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                .settingsEnabled(preferences.searchEnabled && isHold && preferences.launcherOnTyping)
                SettingsRow(.searchHistory) {
                    SettingsSwitch(isOn: $preferences.searchHistoryEnabled)
                }
                .settingsEnabled(preferences.searchEnabled)
                SettingsRow(.forgetSearch) {
                    Button("Forget") { SearchHistory.shared.clear() }
                }
                .settingsEnabled(preferences.searchEnabled)
            }
        }
        .animation(.default, value: preferences.triggerMode)
    }
}

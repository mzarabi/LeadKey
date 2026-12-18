import SwiftUI

/// Hold-the-leader-and-type search: whether it's on, when results appear and what it remembers.
/// Always shown in Leader Key settings, but the page dims it unless the trigger is Hold.
struct SearchSettingsSection: View {
    @Bindable var preferences: Preferences

    var body: some View {
        SettingsSection(
            title: "Search (Hold mode only)",
            subtitle: """
                Launch apps without giving them a key. Hold the leader, type "team", let go, and \
                Microsoft Teams opens. Your keys always come first.
                """
        ) {
            SettingsRow(.searchEnabled, controlAlignment: .top) {
                SettingsSwitch(isOn: $preferences.searchEnabled)
            }
            SettingsRow(.searchDelay) {
                SettingsSlider(value: $preferences.searchDelay, range: 0...3, step: 0.1) {
                    if preferences.searchDelay == 0 {
                        Text("Immediately")
                    } else {
                        Text("\(preferences.searchDelay, format: .number.precision(.fractionLength(1))) s")
                    }
                }
            }
            .settingsEnabled(preferences.searchEnabled)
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
}

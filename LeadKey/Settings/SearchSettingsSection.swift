import SwiftUI

/// Hold-the-leader-and-type search: whether it's on, when results appear and what it remembers.
/// Always shown in Leader Key settings, but the page dims it unless the trigger is Hold.
struct SearchSettingsSection: View {
    @Bindable var preferences: Preferences

    var body: some View {
        SettingsSection(title: "Search (Hold mode only)") {
            SettingsRow(
                title: "Search apps and keys",
                subtitle: """
                    Launch apps without giving them a key. Hold the leader, type "team", let go, and \
                    Microsoft Teams opens. Your keys always come first.
                    """,
                controlAlignment: .top
            ) {
                SettingsSwitch(isOn: $preferences.searchEnabled)
            }
            SettingsRow(
                title: "Show results after",
                subtitle: "You don't need the list: letting go opens the best match. Keep holding to see it and pick another with ↑↓."
            ) {
                SettingsSlider(value: $preferences.searchDelay, range: 0...3, step: 0.1) {
                    if preferences.searchDelay == 0 {
                        Text("Immediately")
                    } else {
                        Text("\(preferences.searchDelay, format: .number.precision(.fractionLength(1))) s")
                    }
                }
            }
            .settingsEnabled(preferences.searchEnabled)
            SettingsRow(
                title: "Remember what you pick",
                subtitle: "If you pick Teams for \"te\", it ranks higher next time. Stays on this Mac."
            ) {
                SettingsSwitch(isOn: $preferences.searchHistoryEnabled)
            }
            .settingsEnabled(preferences.searchEnabled)
            SettingsRow(title: "Search history", subtitle: "Clear what search has learned.") {
                Button("Forget") { SearchHistory.shared.clear() }
            }
            .settingsEnabled(preferences.searchEnabled)
        }
    }
}

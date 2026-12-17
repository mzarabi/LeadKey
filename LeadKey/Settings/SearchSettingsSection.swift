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
            SettingsRow(
                title: "Enable search",
                subtitle: "Changes when things launch: on, when you let go of the modifier. Off, as soon as you press the key.",
                controlAlignment: .top
            ) {
                SettingsSwitch(isOn: $preferences.searchEnabled)
            }
            SettingsRow(
                title: "Show results after",
                subtitle: "Keep holding to see the list and pick with ↑↓."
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

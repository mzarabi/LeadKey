import SwiftUI

/// Hold-the-leader-and-type search: when results appear and what it remembers.
/// Always shown in Leader Key settings, but the page dims it unless the trigger is Hold.
struct SearchSettingsSection: View {
    @Bindable var preferences: Preferences

    var body: some View {
        SettingsSection(title: "Search (Hold mode only)") {
            SettingsRow(
                title: "Show results after",
                subtitle: "Hold the leader and type to search keys and apps."
            ) {
                SettingsSlider(value: $preferences.searchDelay, range: 0...3, step: 0.1) {
                    if preferences.searchDelay == 0 {
                        Text("Immediately")
                    } else {
                        Text("\(preferences.searchDelay, format: .number.precision(.fractionLength(1))) s")
                    }
                }
            }
            SettingsRow(title: "Remember what you pick", subtitle: "Rank results you picked before higher.") {
                SettingsSwitch(isOn: $preferences.searchHistoryEnabled)
            }
            SettingsRow(title: "Search history", subtitle: "Clear what search has learned.") {
                Button("Forget") { SearchHistory.shared.clear() }
            }
        }
    }
}

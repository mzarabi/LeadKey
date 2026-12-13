import SwiftUI

/// Hold-the-leader-and-type search: when results appear and what it remembers.
struct SearchSettingsView: View {
    @Bindable var preferences: Preferences

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Results") {
                SettingsRow(
                    title: "Show results after",
                    subtitle: "Hold the leader and type to search your keys and installed apps; let go to open the highlighted result."
                ) {
                    HStack {
                        Slider(value: $preferences.searchDelay, in: 0...3, step: 0.1)
                            .frame(width: 140)
                        Group {
                            if preferences.searchDelay == 0 {
                                Text("Immediately")
                            } else {
                                Text("\(preferences.searchDelay, format: .number.precision(.fractionLength(1))) s")
                                    .monospacedDigit()
                            }
                        }
                        .foregroundStyle(.secondary)
                        .frame(width: 76, alignment: .trailing)
                    }
                }
                SettingsRow(title: "Remember what you pick", subtitle: "Search ranks results you chose before higher.") {
                    Toggle("", isOn: $preferences.searchHistoryEnabled)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
                SettingsRow(title: "Search history", subtitle: "Clear everything search has learned from your picks.") {
                    Button("Forget") { SearchHistory.shared.clear() }
                }
            }
        }
    }
}

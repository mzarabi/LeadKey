import SwiftUI

/// How the panel behaves once it's open: app keys, search and the cheatsheet.
struct BehaviorSettingsView: View {
    @Bindable var preferences: Preferences

    var body: some View {
        SettingsPage {
            SettingsSection(title: "Apps") {
                SettingsRow(
                    title: "App key when the app is in front",
                    subtitle: "Hide it or bring its next window forward. Cycling windows needs Accessibility; without it, LeadKey hides the app."
                ) {
                    Picker("", selection: $preferences.sameAppBehavior) {
                        ForEach(SameAppBehavior.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }

            SettingsSection(title: "Search") {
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
                SettingsRow(title: "Search history", subtitle: "Search remembers what you pick and ranks it higher.") {
                    Button("Forget") { SearchHistory.shared.clear() }
                }
            }

            SettingsSection(title: "Cheatsheet") {
                SettingsRow(
                    title: "Show cheatsheet after a pause",
                    subtitle: "Wait after the leader key, or inside a group, to see what you can press. Press ? any time to show or hide it."
                ) {
                    Toggle("", isOn: $preferences.cheatsheetAfterPause)
                        .labelsHidden()
                        .toggleStyle(.switch)
                }
                if preferences.cheatsheetAfterPause {
                    SettingsRow(title: "Pause") {
                        HStack {
                            Slider(value: $preferences.cheatsheetDelay, in: 0.2...3, step: 0.1)
                                .frame(width: 140)
                            Text("\(preferences.cheatsheetDelay, format: .number.precision(.fractionLength(1))) s")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .frame(width: 44, alignment: .trailing)
                        }
                    }
                }
                SettingsRow(title: "Leader key again") {
                    Picker("", selection: $preferences.reactivateBehavior) {
                        Text("Closes LeadKey").tag(ReactivateBehavior.hide)
                        Text("Goes back to the top").tag(ReactivateBehavior.reset)
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }
        }
    }
}

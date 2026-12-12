import ServiceManagement
import SwiftUI

struct GeneralSettingsView: View {
    @Bindable var preferences: Preferences
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginItemError: String?

    var body: some View {
        Form {
            Section {
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
                if let loginItemError {
                    Text(loginItemError).font(.caption).foregroundStyle(.red)
                }
                Picker("Show LeadKey in", selection: $preferences.appVisibility) {
                    ForEach(AppVisibility.allCases) { Text($0.title).tag($0) }
                }
            } footer: {
                if preferences.appVisibility == .hidden {
                    Text("Open LeadKey again from Finder or Spotlight to get back to Settings.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }

            Section("Where") {
                Picker("Position", selection: $preferences.panelPosition) {
                    ForEach(PanelPosition.allCases) { Text($0.title).tag($0) }
                }
                Picker("Screen", selection: $preferences.panelScreen) {
                    Text("Screen with the pointer").tag(PanelScreen.mouse)
                    Text("Primary screen").tag(PanelScreen.primary)
                }
            }

            Section {
                Picker("App key when the app is in front", selection: $preferences.sameAppBehavior) {
                    ForEach(SameAppBehavior.allCases) { Text($0.title).tag($0) }
                }
            } header: {
                Text("Apps")
            } footer: {
                Text("Press an app's key while it's already in front to hide it or bring its next window forward. Cycling windows needs Accessibility; without it, LeadKey hides the app.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                LabeledContent("Show results after") {
                    HStack {
                        Slider(value: $preferences.searchDelay, in: 0...3, step: 0.1)
                        Group {
                            if preferences.searchDelay == 0 {
                                Text("Immediately")
                            } else {
                                Text(preferences.searchDelay, format: .number.precision(.fractionLength(1)))
                                    .monospacedDigit()
                                    + Text(" s").foregroundStyle(.secondary)
                            }
                        }
                        .frame(width: 76, alignment: .trailing)
                    }
                }
                LabeledContent("Search history") {
                    Button("Forget") { SearchHistory.shared.clear() }
                }
            } header: {
                Text("Search")
            } footer: {
                Text("Hold the leader and type to search your keys and installed apps; let go to open the highlighted result. Results show if you keep holding. Search remembers what you pick and ranks it higher.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                Toggle("Show cheatsheet after a pause", isOn: $preferences.cheatsheetAfterPause)
                if preferences.cheatsheetAfterPause {
                    LabeledContent("Pause") {
                        HStack {
                            Slider(value: $preferences.cheatsheetDelay, in: 0.2...3, step: 0.1)
                            Text(preferences.cheatsheetDelay, format: .number.precision(.fractionLength(1)))
                                .monospacedDigit()
                                .frame(width: 28, alignment: .trailing)
                            Text("s").foregroundStyle(.secondary)
                        }
                    }
                }
                Picker("Leader key again", selection: $preferences.reactivateBehavior) {
                    Text("Closes LeadKey").tag(ReactivateBehavior.hide)
                    Text("Goes back to the top").tag(ReactivateBehavior.reset)
                }
            } header: {
                Text("Cheatsheet")
            } footer: {
                Text("Wait after the leader key, or inside a group, and the cheatsheet shows what you can press there. Press ? any time to show or hide it.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginItemError = nil
        } catch {
            loginItemError = error.localizedDescription
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

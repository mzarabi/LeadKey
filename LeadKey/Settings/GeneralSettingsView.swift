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
                Toggle("Show in menu bar", isOn: $preferences.showMenuBarIcon)
            } footer: {
                if !preferences.showMenuBarIcon {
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

            Section {
                Toggle("Use US key positions", isOn: $preferences.forceUSLayout)
            } footer: {
                Text("Match keys by their position on a US keyboard, whatever input source is active.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("While LeadKey is open") {
                LabeledContent("⌥ + key", value: "Run, keep LeadKey open")
                LabeledContent("⌃ + group key", value: "Run everything in the group")
                LabeledContent("⌫", value: "Go back")
                LabeledContent("?", value: "Show or hide the cheatsheet")
                LabeledContent("⌘ ,", value: "Settings")
            }
        }
        .formStyle(.grouped)
        .frame(width: 500, height: 680)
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

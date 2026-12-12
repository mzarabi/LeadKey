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

            Section("Panel") {
                Picker("Show on", selection: $preferences.panelScreen) {
                    Text("Screen with the pointer").tag(PanelScreen.mouse)
                    Text("Primary screen").tag(PanelScreen.primary)
                }
                Picker("Show all keys", selection: $preferences.cheatsheetMode) {
                    Text("After a pause").tag(CheatsheetMode.afterDelay)
                    Text("Always").tag(CheatsheetMode.always)
                    Text("Only when pressing ?").tag(CheatsheetMode.onRequest)
                }
                if preferences.cheatsheetMode == .afterDelay {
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
                Picker("Leader key while open", selection: $preferences.reactivateBehavior) {
                    Text("Closes the panel").tag(ReactivateBehavior.hide)
                    Text("Goes back to the top").tag(ReactivateBehavior.reset)
                }
            }

            Section {
                Toggle("Use US key positions", isOn: $preferences.forceUSLayout)
            } footer: {
                Text("Match keys by their position on a US keyboard, whatever input source is active.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section("In the panel") {
                LabeledContent("⌥ + key", value: "Run, keep the panel open")
                LabeledContent("⌃ + group key", value: "Run everything in the group")
                LabeledContent("⌫", value: "Go back")
                LabeledContent("?", value: "Show all keys")
                LabeledContent("⌘ ,", value: "Settings")
            }
        }
        .formStyle(.grouped)
        .frame(width: 500, height: 600)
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

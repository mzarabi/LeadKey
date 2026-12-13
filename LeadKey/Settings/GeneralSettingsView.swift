import ServiceManagement
import SwiftUI

struct GeneralSettingsView: View {
    @Bindable var preferences: Preferences
    let trigger: TriggerManager
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginItemError: String?

    var body: some View {
        SettingsPage {
            LeaderKeySettingsSections(preferences: preferences, trigger: trigger)

            SettingsSection(title: "Startup") {
                SettingsRow(title: "Launch at login", subtitle: loginItemError) {
                    Toggle("", isOn: $launchAtLogin)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .onChange(of: launchAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
                }
                SettingsRow(
                    title: "Show LeadKey in",
                    subtitle: preferences.appVisibility == .hidden
                        ? "Open LeadKey again from Finder or Spotlight to get back to Settings." : nil
                ) {
                    Picker("", selection: $preferences.appVisibility) {
                        ForEach(AppVisibility.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }

            SettingsSection(title: "Where") {
                SettingsRow(title: "Position") {
                    Picker("", selection: $preferences.panelPosition) {
                        ForEach(PanelPosition.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
                SettingsRow(title: "Screen") {
                    Picker("", selection: $preferences.panelScreen) {
                        Text("Screen with the pointer").tag(PanelScreen.mouse)
                        Text("Primary screen").tag(PanelScreen.primary)
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            }
        }
        .onAppear { trigger.refreshAccess() }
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

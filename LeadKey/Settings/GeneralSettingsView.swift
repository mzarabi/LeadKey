import ServiceManagement
import SwiftUI

struct GeneralSettingsView: View {
    @Bindable var preferences: Preferences
    let trigger: TriggerManager
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginItemError: String?

    var body: some View {
        SettingsPage {
            PermissionSettingsSection(preferences: preferences, trigger: trigger)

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
                        ? "Reopen LeadKey from Finder to get back here." : nil
                ) {
                    Picker("", selection: $preferences.appVisibility) {
                        ForEach(AppVisibility.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }

            SettingsSection(title: "Automation") {
                SettingsRow(
                    title: "Let leadkey:// URLs run actions",
                    subtitle: "Off: URLs can still open the panel and navigate, but never run anything."
                ) {
                    Toggle("", isOn: $preferences.allowURLActions)
                        .labelsHidden()
                        .toggleStyle(.switch)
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

import ApplicationServices
import ServiceManagement
import SwiftUI

struct GeneralSettingsView: View {
    @Bindable var preferences: Preferences
    let trigger: TriggerManager
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginItemError: String?
    @State private var isTrusted = AXIsProcessTrusted()

    var body: some View {
        SettingsPage {
            PermissionSettingsSection(trigger: trigger)

            SettingsSection(title: "Leader key") {
                SettingsRow(.modifier, subtitle: "Using it in a shortcut, like ⌘C, won't trigger it.") {
                    Picker("", selection: $preferences.modifierKey) {
                        ForEach(ModifierKey.allCases) { Text($0.displayName).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }

            SettingsSection(title: "Startup") {
                SettingsRow(.launchAtLogin, subtitle: loginItemError) {
                    SettingsSwitch(isOn: $launchAtLogin)
                        .onChange(of: launchAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
                }
                SettingsRow(
                    .appVisibility,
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

            SettingsSection(title: "Apps") {
                SettingsRow(.sameApp) {
                    Picker("", selection: $preferences.sameAppBehavior) {
                        ForEach(SameAppBehavior.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                SettingsRow(.instantSpaces) {
                    if isTrusted {
                        SettingsSwitch(isOn: $preferences.instantSpaceSwitch)
                    } else {
                        Button("Grant Access…") { trigger.requestAccessibility() }
                    }
                }
            }
            SettingsSection(title: "Panel") {
                SettingsRow(.position) {
                    Picker("", selection: $preferences.panelPosition) {
                        ForEach(PanelPosition.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                SettingsRow(.screen) {
                    Picker("", selection: $preferences.panelScreen) {
                        Text("Screen with the pointer").tag(PanelScreen.mouse)
                        Text("Primary screen").tag(PanelScreen.primary)
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
                SettingsRow(.reactivate) {
                    Picker("", selection: $preferences.reactivateBehavior) {
                        Text("Closes LeadKey").tag(ReactivateBehavior.hide)
                        Text("Goes back to the top").tag(ReactivateBehavior.reset)
                    }
                    .labelsHidden()
                    .settingsMenu()
                }
            }
            SettingsSection(title: "Automation") {
                SettingsRow(.urlActions) {
                    SettingsSwitch(isOn: $preferences.allowURLActions)
                }
            }
        }
        .onAppear(perform: refreshAccess)
        // Access is granted in System Settings, so look again on the way back.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshAccess()
        }
    }

    private func refreshAccess() {
        trigger.refreshAccess()
        isTrusted = AXIsProcessTrusted()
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

struct PermissionSettingsSection: View {
    let trigger: TriggerManager

    var body: some View {
        SettingsSection(title: "Permission") {
            if trigger.hasPermission {
                SettingsRow(.permission, title: "Input Monitoring") {
                    Label("Granted", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            } else {
                SettingsRow(
                    .permission,
                    title: "Input Monitoring",
                    subtitle: "Needed to notice a modifier tap. Still stuck? Reopen LeadKey."
                ) {
                    Button("Grant Access…") { trigger.requestAccess() }
                }
            }
        }
    }
}

import SwiftUI

@main
struct LeadKeyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        let preferences = appDelegate.model.preferences
        // Read-only on purpose: macOS reports even a reorder drag as a removal, so the icon is only
        // hidden from the Settings picker, never by writing `false` back from here.
        let inserted = Binding(get: { preferences.showsMenuBar }, set: { _ in })

        MenuBarExtra(isInserted: inserted) {
            MenuContent(model: appDelegate.model)
        } label: {
            MenuBarLabel(model: appDelegate.model)
        }
    }
}

private struct MenuBarLabel: View {
    let model: AppModel

    var body: some View {
        let warning = model.config.hasProblems || model.trigger.needsPermission
        if warning {
            Image(systemName: "exclamationmark.triangle")
        } else {
            Image("MenuBarIcon")
        }
    }
}

private struct MenuContent: View {
    let model: AppModel

    var body: some View {
        if model.trigger.needsPermission {
            Button("Allow \(model.trigger.mode.permissionName)…", systemImage: "exclamationmark.triangle") {
                model.trigger.requestAccess()
            }
            Divider()
        }
        if model.config.hasProblems {
            Button("Config Has Problems…", systemImage: "exclamationmark.triangle") {
                model.showSettings(tab: .keys)
            }
            Divider()
        }

        Button("Settings…") { model.showSettings() }
            .keyboardShortcut(",")

        Divider()

        Button("Reload Config") { model.reload() }
            .keyboardShortcut("r")

        Divider()

        Button("Quit LeadKey") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}

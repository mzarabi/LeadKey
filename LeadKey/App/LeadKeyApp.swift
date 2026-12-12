import SwiftUI

@main
struct LeadKeyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("LeadKey", systemImage: "command") {
            Button("Quit LeadKey") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        }
    }
}

import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()

    func applicationDidFinishLaunching(_ notification: Notification) {
        model.start()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        urls.forEach(model.handle)
    }

    /// Launching the app again (Finder, Spotlight) opens Settings. That's the way back in when
    /// the menu bar icon is hidden.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        model.showSettings()
        return true
    }

    /// Right-clicking the Dock icon offers the same shortcuts as the menu bar menu.
    func applicationDockMenu(_ sender: NSApplication) -> NSMenu? {
        let menu = NSMenu()
        for (title, action) in [
            ("Open LeadKey", #selector(openPanel)),
            ("Edit Keys…", #selector(editKeys)),
            ("Reload Config", #selector(reloadConfig)),
        ] {
            menu.addItem(withTitle: title, action: action, keyEquivalent: "").target = self
        }
        return menu
    }

    @objc private func openPanel() { model.panel.show() }
    @objc private func editKeys() { model.showSettings(tab: .keys) }
    @objc private func reloadConfig() { model.reload() }
}

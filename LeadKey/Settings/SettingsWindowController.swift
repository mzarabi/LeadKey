import AppKit
import SwiftUI

/// A sidebar Settings window. It's managed from AppKit so it can be opened from anywhere
/// (panel ⌘, menu bar, URL scheme, re-launch).
final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let navigation = SettingsNavigation()
    /// Called after Settings opens or closes, so the Dock icon can follow.
    var onVisibilityChange: (Bool) -> Void = { _ in }

    init(model: AppModel) {
        let host = NSHostingController(rootView: SettingsRootView(model: model, navigation: navigation))
        host.sizingOptions = []

        let window = NSWindow(contentViewController: host)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titleVisibility = .visible
        window.toolbarStyle = .unified
        window.titlebarSeparatorStyle = .none
        window.titlebarAppearsTransparent = false
        window.isMovableByWindowBackground = false
        window.setContentSize(NSSize(width: 1080, height: 680))
        window.contentMinSize = NSSize(width: 900, height: 560)
        window.isReleasedWhenClosed = false
        window.setFrameAutosaveName("LeadKeySettings")
        super.init(window: window)
        window.delegate = self
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func show(tab: SettingsTab? = nil) {
        if let tab { navigation.selection = tab }
        guard let window else { return }
        if !window.isVisible { window.center() }
        showWindow(nil)
        NSApp.activate()
        onVisibilityChange(true)
    }

    func windowWillClose(_ notification: Notification) {
        onVisibilityChange(false)
    }
}

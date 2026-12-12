import AppKit
import SwiftUI

enum SettingsTab: Int, CaseIterable {
    case general, keys, trigger, config, about
}

/// A standard toolbar-tab Settings window. It's managed from AppKit so it can be opened from
/// anywhere (panel ⌘, menu bar, URL scheme, re-launch).
final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let tabs = NSTabViewController()

    init(model: AppModel) {
        tabs.tabStyle = .toolbar
        tabs.canPropagateSelectedChildViewControllerTitle = true

        let window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.delegate = self

        addTab("General", symbol: "gearshape", GeneralSettingsView(preferences: model.preferences))
        addTab("Keys", symbol: "keyboard", KeysSettingsView(model: model))
        addTab("Leader Key", symbol: "command", TriggerSettingsView(preferences: model.preferences, trigger: model.trigger))
        addTab("Config", symbol: "doc.text", ConfigSettingsView(model: model))
        addTab("About", symbol: "info.circle", AboutSettingsView())
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private func addTab(_ title: String, symbol: String, _ view: some View) {
        // Every tab gets the same size so the window does not jump when switching tabs.
        let host = NSHostingController(rootView: view.frame(width: 580, height: 560))
        host.sizingOptions = .preferredContentSize
        host.title = title
        let item = NSTabViewItem(viewController: host)
        item.label = title
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
        tabs.addTabViewItem(item)
    }

    func show(tab: SettingsTab? = nil) {
        if let tab { tabs.selectedTabViewItemIndex = tab.rawValue }
        guard let window else { return }
        // Show a Dock icon while Settings is open, like a normal app window.
        NSApp.setActivationPolicy(.regular)
        if !window.isVisible { window.center() }
        showWindow(nil)
        NSApp.activate()
    }

    func windowWillClose(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}

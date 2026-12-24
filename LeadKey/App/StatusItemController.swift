import AppKit

final class StatusItemController: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let model: AppModel

    init(model: AppModel) {
        self.model = model
        super.init()
        item.button?.imagePosition = .imageOnly
        item.button?.setAccessibilityLabel("LeadKey")
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        render()
    }

    private func render() {
        let (warning, visible) = withObservationTracking {
            (model.config.hasProblems || model.trigger.needsPermission, model.preferences.showsMenuBar)
        } onChange: { [weak self] in
            Task { @MainActor in self?.render() }
        }
        if item.isVisible != visible { item.isVisible = visible }
        let image = warning
            ? NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: "LeadKey needs attention")
            : NSImage(named: "MenuBarIcon")
        image?.isTemplate = true
        item.button?.image = image
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if model.trigger.needsPermission {
            add(to: menu, "Allow \(model.trigger.mode.permissionName)…", #selector(requestAccess), warning: true)
            menu.addItem(.separator())
        }
        if model.config.hasProblems {
            add(to: menu, "Config Has Problems…", #selector(showKeys), warning: true)
            menu.addItem(.separator())
        }
        add(to: menu, "Settings…", #selector(showSettings), key: ",")
        menu.addItem(.separator())
        add(to: menu, "Reload Config", #selector(reload), key: "r")
        menu.addItem(.separator())
        add(to: menu, "Quit LeadKey", #selector(quit), key: "q")
    }

    private func add(to menu: NSMenu, _ title: String, _ action: Selector, key: String = "", warning: Bool = false) {
        let entry = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
        entry.target = self
        if warning { entry.image = NSImage(systemSymbolName: "exclamationmark.triangle", accessibilityDescription: nil) }
    }

    @objc private func requestAccess() { model.trigger.requestAccess() }
    @objc private func showKeys() { model.showSettings(tab: .keys) }
    @objc private func showSettings() { model.showSettings() }
    @objc private func reload() { model.reload() }
    @objc private func quit() { NSApp.terminate(nil) }
}

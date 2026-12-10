import AppKit
import Combine
import OSLog
import HeadroomCore

@MainActor
final class StatusItemController: NSObject {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let dashboard: QuotaDashboardModel
    private let panel: QuotaPanelController
    private let login: LoginItemController
    private var regions: [MenuBarHitRegion] = []
    var customize: () -> Void = {}
    private var observation: AnyCancellable?
    private var prefs: AppPreferences { dashboard.preferences }

    init(dashboard: QuotaDashboardModel, panel: QuotaPanelController, login: LoginItemController) {
        self.dashboard = dashboard
        self.panel = panel
        self.login = login
        super.init()
        item.behavior = .terminationOnRemoval
        guard let button = item.button else { return }
        button.target = self
        button.action = #selector(click)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.setAccessibilityTitle("Headroom")
        observation = dashboard.$menuBarSummary.sink { [weak self, weak button] summary in
            let rendered = StatusBarRenderer.render(summary)
            self?.regions = rendered.regions
            button?.image = rendered.image
            button?.toolTip = summary.tooltip
            button?.setAccessibilityValue(summary.accessibilityValue)
        }
    }
    @objc private func click() {
        guard let button = item.button else { return }
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            panel.hide()
            login.reload()
            let menu = makeMenu()
            AppLogger.menuBar.info("Context menu opened")
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.isFlipped ? button.bounds.maxY : 0), in: button)
        } else {
            let target = clickedProvider(in: button, event: event)
            AppLogger.menuBar.info("Status item clicked, target=\(target?.rawValue ?? "default", privacy: .public)")
            if let target, prefs.enabled.contains(target), dashboard.selectedProvider != target {
                dashboard.selectedProvider = target
                panel.presentation.reset = false
                if panel.isShown { return }
            }
            panel.toggle(relativeTo: button)
        }
    }

    private func clickedProvider(in button: NSStatusBarButton, event: NSEvent?) -> QuotaProviderID? {
        guard !regions.isEmpty, let event, event.type == .leftMouseUp, let image = button.image, let window = button.window else { return nil }
        let left = button.bounds.midX - image.size.width / 2
        // MenuBarAgent may forward a centered action event for every point in the item.
        let location = window.convertPoint(fromScreen: NSEvent.mouseLocation)
        let x = button.convert(location, from: nil).x - left
        return regions.first { $0.range.contains(x) }?.provider ?? (x < 0 ? regions.first?.provider : regions.last?.provider)
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        let copy = prefs.copy
        func add(_ title: String, _ action: Selector, key: String = "", to parent: NSMenu, checked: Bool = false, value: String? = nil) {
            let entry = parent.addItem(withTitle: title, action: action, keyEquivalent: key)
            entry.target = self
            entry.state = checked ? .on : .off
            entry.representedObject = value
        }
        func submenu(_ title: String) -> NSMenu {
            let entry = menu.addItem(withTitle: title, action: nil, keyEquivalent: "")
            let child = NSMenu(title: title)
            entry.submenu = child
            return child
        }
        add(copy.text("立即刷新全部", "Refresh all"), #selector(refresh), key: "r", to: menu)
        let display = submenu(copy.text("菜单栏显示", "Menu bar appearance"))
        add(copy.text("图标 + 百分比", "Icon and percent"), #selector(style(_:)), to: display, checked: prefs.menuBarDisplayMode == .iconAndPercent, value: MenuBarDisplayMode.iconAndPercent.rawValue)
        add(copy.text("仅图标", "Icon only"), #selector(style(_:)), to: display, checked: prefs.menuBarDisplayMode == .iconOnly, value: MenuBarDisplayMode.iconOnly.rawValue)
        add(copy.text("自定义菜单栏项…", "Customize menu bar…"), #selector(customizeMenuBar), to: menu)
        menu.addItem(.separator())
        add(copy.text("设置…", "Settings…"), #selector(settings), key: ",", to: menu)
        add(copy.text("开机自动启动", "Launch at login"), #selector(toggleLogin), to: menu, checked: login.status == .enabled)
        menu.addItem(.separator())
        add(copy.text("退出 Headroom", "Quit Headroom"), #selector(quit), key: "q", to: menu)
        return menu
    }
    @objc private func style(_ sender: NSMenuItem) {
        if let value = sender.representedObject as? String, let mode = MenuBarDisplayMode(rawValue: value) { prefs.menuBarDisplayMode = mode }
    }
    @objc private func refresh() { dashboard.refreshAll() }
    @objc private func customizeMenuBar() { customize() }
    @objc private func settings() { panel.openSettings() }
    @objc private func toggleLogin() { login.setEnabled(login.status != .enabled) }
    @objc private func quit() { NSApp.terminate(nil) }
}

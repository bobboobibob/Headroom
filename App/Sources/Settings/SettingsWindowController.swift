import SwiftUI
import OSLog
import Combine

@MainActor
final class SettingsWindowController {
    private let navigation = SettingsNavigation()
    private let window: NSWindow
    private let dashboard: QuotaDashboardModel
    private let login: LoginItemController
    private var appearanceObservation: AnyCancellable?

    init(dashboard: QuotaDashboardModel, login: LoginItemController) {
        self.dashboard = dashboard
        self.login = login
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 660, height: 520),
                          styleMask: [.titled,.closable,.miniaturizable,.resizable,.fullSizeContentView], backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.titlebarSeparatorStyle = .none
        window.isMovableByWindowBackground = false
        window.toolbar = nil
        window.contentViewController = NSHostingController(rootView: SettingsShellView(prefs: dashboard.preferences, login: login, navigation: navigation, dashboard: dashboard))
        window.setContentSize(NSSize(width: 660, height: 520))
        window.contentMinSize = NSSize(width: 600, height: 440)
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.center()
        appearanceObservation = dashboard.preferences.$appearanceMode.sink { [weak window] mode in
            window?.appearance = mode.nsAppearance
        }
    }
    func show(section: SettingsSection? = nil) {
        window.appearance = dashboard.preferences.appearanceMode.nsAppearance
        if let section { navigation.selection = section }
        login.reload()
        window.title = dashboard.preferences.copy.text("Headroom 设置", "Headroom Settings")
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        AppLogger.settings.info("Opened settings")
    }
}

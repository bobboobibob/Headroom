import SwiftUI
import OSLog

@main
struct HeadroomApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    var body: some Scene {
        Settings { EmptyView() }
            .commands {
                CommandGroup(replacing: .appSettings) {
                    Button(delegate.dashboard.preferences.copy.text("设置…", "Settings…"), action: delegate.openSettings)
                        .keyboardShortcut(",")
                }
            }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let dashboard = QuotaDashboardModel()
    let login = LoginItemController()
    private lazy var panel = QuotaPanelController(dashboard: dashboard)
    private lazy var settings = SettingsWindowController(dashboard: dashboard, login: login)
    private var status: StatusItemController?
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        Task { await dashboard.stop(); sender.reply(toApplicationShouldTerminate: true) }
        return .terminateLater
    }
    func openSettings() {
        panel.hide()
        settings.show()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        AstaSansFontRegistrar.registerBundledFonts()
        panel.openSettings = { [weak self] in self?.openSettings() }
        status = StatusItemController(dashboard: dashboard, panel: panel, login: login)
        status?.customize = { [weak self] in
            self?.panel.hide()
            self?.settings.show(section: .general)
        }
        dashboard.start()
        AppLogger.menuBar.info("Headroom launched")
    }
}

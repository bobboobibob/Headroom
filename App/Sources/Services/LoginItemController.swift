import AppKit
import ServiceManagement
import OSLog

@MainActor
final class LoginItemController: ObservableObject {
    @Published private(set) var status = SMAppService.mainApp.status
    func reload() { status = SMAppService.mainApp.status }
    func setEnabled(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
        } catch {
            AppLogger.settings.error("Login item change failed")
            NSAlert(error: error).runModal()
        }
        reload()
        if status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }
}

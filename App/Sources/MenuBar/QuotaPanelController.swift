import SwiftUI
import OSLog
import Combine

private final class QuotaFloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class QuotaPanelController {
    let presentation = PanelPresentation()
    let dashboard: QuotaDashboardModel
    var openSettings: () -> Void = {}
    private let panel = QuotaFloatingPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                            backing: .buffered, defer: false)
    private weak var button: NSStatusBarButton?
    private var monitors: [Any] = []
    private var generation = 0
    private(set) var isShown = false
    private var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    private var appearanceObservation: AnyCancellable?

    init(dashboard: QuotaDashboardModel) {
        self.dashboard = dashboard
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.isFloatingPanel = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.title = "Headroom"
        appearanceObservation = dashboard.preferences.$appearanceMode.sink { [weak panel] mode in
            panel?.appearance = mode.nsAppearance
        }
    }

    func toggle(relativeTo button: NSStatusBarButton) {
        panel.appearance = dashboard.preferences.appearanceMode.nsAppearance
        if isShown { hide(); return }
        guard let screen = button.window?.screen ?? NSScreen.main else { return }
        generation += 1
        self.button = button
        isShown = true
        presentation.reset = false
        presentation.maxHeight = min(680, screen.visibleFrame.height - 40)
        presentation.width = min(520, screen.visibleFrame.width - 16)
        let root = QuotaPanelRootView(dashboard: dashboard, panel: presentation, codex: dashboard.codexStore,
            openSettings: { [weak self] in self?.openSettings() },
            resize: { [weak self] height in self?.resize(height) })
        let host = NSHostingController(rootView: root)
        host.sizingOptions = []
        panel.contentViewController = host
        resize(min(presentation.maxHeight, 554))
        panel.alphaValue = reduceMotion ? 1 : 0
        panel.makeKeyAndOrderFront(nil)
        if !reduceMotion {
            NSAnimationContext.runAnimationGroup { ctx in ctx.duration = 0.14; panel.animator().alphaValue = 1 }
        }
        installMonitors()
        dashboard.refreshIfStale()
        AppLogger.panel.info("Panel opened")
    }
    private var anchor: NSRect? {
        guard let button, let window = button.window else { return nil }
        return window.convertToScreen(button.convert(button.bounds, to: nil))
    }
    private func resize(_ height: CGFloat) {
        guard isShown, let anchor, let screen = button?.window?.screen ?? NSScreen.main else { return }
        let visible = screen.visibleFrame.insetBy(dx: 8, dy: 8)
        let size = NSSize(width: min(presentation.width, visible.width), height: min(height, visible.height))
        let left = anchor.midX - size.width / 2
        let top = min(anchor.minY - 6, screen.visibleFrame.maxY - 6)
        let rect = NSRect(x: max(visible.minX, min(left, visible.maxX - size.width)),
                          y: max(visible.minY, min(top - size.height, visible.maxY - size.height)),
                          width: size.width, height: size.height)
        if rect != panel.frame { panel.setFrame(rect, display: true) }
    }
    private func outsideClick() {
        let point = NSEvent.mouseLocation
        if !panel.frame.contains(point), anchor?.contains(point) != true { hide() }
    }
    private func installMonitors() {
        let mouse: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mouse, handler: { [weak self] _ in self?.outsideClick() }) { monitors.append(global) }
        if let local = NSEvent.addLocalMonitorForEvents(matching: mouse.union(.keyDown), handler: { [weak self] event in
            guard let self else { return event }
            if event.type != .keyDown { self.outsideClick(); return event }
            guard self.panel.isKeyWindow else { return event }
            if event.keyCode == 53 {
                if self.presentation.reset { self.presentation.reset = false } else { self.hide() }
                return nil
            }
            guard event.modifierFlags.intersection([.command,.control,.option,.shift]) == .command,
                  let key = event.charactersIgnoringModifiers?.lowercased() else { return event }
            switch key {
            case "r": self.dashboard.refreshSelected()
            case ",": self.openSettings()
            case "q": NSApp.terminate(nil)
            default:
                guard let index = Int(key), (1...9).contains(index), self.dashboard.preferences.visible.count >= index else { return event }
                self.dashboard.selectedProvider = self.dashboard.preferences.visible[index - 1]
                self.presentation.reset = false
            }
            return nil
        }) { monitors.append(local) }
    }
    func hide() {
        guard isShown else { return }
        isShown = false
        let version = generation
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
        dashboard.codexStore.resetController.cancelConfirmation()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = reduceMotion ? 0 : 0.14
            panel.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.generation == version, !self.isShown else { return }
                self.panel.orderOut(nil)
                self.panel.contentViewController = nil
            }
        }
        AppLogger.panel.info("Panel closed")
    }
}

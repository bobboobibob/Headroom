import AppKit
import Combine
import OSLog
import HeadroomCore

@MainActor
final class QuotaDashboardModel: ObservableObject {
    let preferences: AppPreferences
    let codexStore: CodexStatusStore
    let claudeService = ClaudeQuotaService()
    let antigravityService = AntigravityQuotaService()
    let agentQuotaStore = AgentQuotaStore()
    @Published private(set) var claude: IslandClaudeUsage?
    @Published private(set) var antigravity: AntigravityUsage?
    @Published private(set) var external: [QuotaProviderID: AgentQuotaState] = [:]
    @Published private(set) var needsLogin = Set<QuotaProviderID>()
    @Published private(set) var loading = Set<QuotaProviderID>()
    @Published var selectedProvider: QuotaProviderID? {
        didSet { preferences.defaults.set(selectedProvider?.rawValue, forKey: "selectedProvider") }
    }
    @Published private(set) var menuBarSummary = MenuBarSummaryBuilder.build(items: [], entries: [], mode: .iconAndPercent, privacy: false)

    private var jobs: [QuotaProviderID: Task<Void, Never>] = [:]
    private var checked: [QuotaProviderID: Date] = [:]
    private var observers = Set<AnyCancellable>()
    private var poll: Task<Void, Never>?
    private var wake: Task<Void, Never>?
    private var lastInterval = 0
    private var pendingManual = Set<QuotaProviderID>()
    private var active = Set<QuotaProviderID>()
    private var running = false

    init() {
        let preferences = AppPreferences()
        self.preferences = preferences
        codexStore = CodexStatusStore(preferences: preferences)
        selectedProvider = preferences.defaults.string(forKey: "selectedProvider").flatMap(QuotaProviderID.init(rawValue:))
    }

    func start() {
        guard !running else { return }
        running = true
        preferences.objectWillChange.receive(on: RunLoop.main).sink { [weak self] in self?.reconcile() }.store(in: &observers)
        codexStore.$islandUsage.receive(on: RunLoop.main).sink { [weak self] _ in self?.updateSummary() }.store(in: &observers)
        let center = NSWorkspace.shared.notificationCenter
        Publishers.Merge(center.publisher(for: NSWorkspace.didWakeNotification), center.publisher(for: NSWorkspace.screensDidWakeNotification))
            .receive(on: RunLoop.main).sink { [weak self] _ in
                self?.wake?.cancel()
                self?.wake = Task { [weak self] in
                    do { try await Task.sleep(for: .seconds(2)) } catch { return }
                    self?.refreshAll(manual: false)
                }
            }.store(in: &observers)
        reconcile()
    }

    private func reconcile() {
        let visible = preferences.visible
        if !visible.contains(where: { $0 == selectedProvider }) { selectedProvider = visible.first }
        var desired = preferences.enabled
        if preferences.privacyMode { desired.remove(.claudeCode) }
        for id in active.subtracting(desired) {
            jobs.removeValue(forKey: id)?.cancel()
            checked[id] = nil
            loading.remove(id)
            external[id] = nil
            needsLogin.remove(id)
            pendingManual.remove(id)
            if id == .codex { codexStore.disable() }
            if id == .claudeCode { claude = nil }
            if id == .antigravity { antigravity = nil }
        }
        let added = desired.subtracting(active)
        active = desired
        for id in added { refresh(id, manual: false) }
        let interval = preferences.refreshIntervalSeconds
        if interval != lastInterval {
            lastInterval = interval
            poll?.cancel()
            poll = Task { [weak self] in
                while !Task.isCancelled {
                    do { try await Task.sleep(for: .seconds(interval)) } catch { return }
                    self?.refreshAll(manual: false)
                }
            }
        }
        objectWillChange.send()
        updateSummary()
    }

    func credentialsChanged(for id: QuotaProviderID) {
        jobs.removeValue(forKey: id)?.cancel()
        loading.remove(id)
        needsLogin.remove(id)
        external[id] = nil
        refresh(id, manual: false)
    }

    func refreshAll(manual: Bool = true) { for id in active { refresh(id, manual: manual) } }
    func refreshSelected() { if let selectedProvider { refresh(selectedProvider, manual: true) } }
    func refreshIfStale(maxAge: TimeInterval = 60) {
        for id in active where Date().timeIntervalSince(checked[id] ?? .distantPast) >= maxAge { refresh(id, manual: false) }
    }

    func refresh(_ id: QuotaProviderID, manual: Bool = true) {
        guard running, active.contains(id) else { return }
        if jobs[id] != nil {
            if manual { pendingManual.insert(id) }
            return
        }
        loading.insert(id)
        if id.quotaSource != nil && external[id] == nil { external[id] = .loading }
        updateSummary()
        jobs[id] = Task {
            AppLogger.quotaSync.info("Refreshing \(id.rawValue, privacy: .public)")
            switch id {
            case .codex: await codexStore.refresh(policy: .coalesce)
            case .claudeCode:
                let value = await claudeService.read()
                guard !Task.isCancelled else { return }
                claude = value
            case .antigravity:
                let value = await antigravityService.read(manual: manual)
                guard !Task.isCancelled else { return }
                antigravity = value
            default:
                do {
                    let report = try await agentQuotaStore.read(id, manual: manual)
                    guard !Task.isCancelled else { return }
                    external[id] = .current(report)
                    needsLogin.remove(id)
                } catch {
                    guard !Task.isCancelled else { return }
                    external[id] = .unavailable
                    let status = (error as? NativeQuotaClient.HTTPStatus)?.code
                    if (error as? URLError)?.code == .userAuthenticationRequired || status == 401 || status == 403 { needsLogin.insert(id) }
                    else { needsLogin.remove(id) }
                }
            }
            guard !Task.isCancelled else { return }
            checked[id] = Date()
            jobs[id] = nil
            loading.remove(id)
            updateSummary()
            if pendingManual.remove(id) != nil { refresh(id, manual: true) }
        }
    }

    private func quotaEntry(for id: QuotaProviderID) -> ProviderQuotaEntry {
        let windows: [ProviderQuotaWindow]
        let snapshot = codexStore.snapshot
        switch id {
        case .codex, .claudeCode:
            let standard = id == .codex ? snapshot?.quotaWindows ?? [] : [claude?.fiveHour, claude?.sevenDay].compactMap { $0 }
            var values = standard.map { window in
                ProviderQuotaWindow(id: window.id.rawValue, title: IslandUsageQuotaLabels.title(minutes: window.windowDurationMinutes, copy: preferences.copy),
                                    durationMinutes: window.windowDurationMinutes, remainingPercent: window.remainingPercent, resetsAt: window.resetsAt)
            }
            if id == .codex, let spark = snapshot?.sparkQuota {
                values.append(.init(id: "spark", title: "Spark", durationMinutes: spark.windowDurationMinutes,
                                    isSpark: true, remainingPercent: spark.remainingPercent, resetsAt: spark.resetsAt))
            }
            windows = values
        case .antigravity:
            windows = antigravity?.account?.windows.map {
                .init(id: $0.title, title: $0.title, remainingPercent: $0.remaining, resetsAt: $0.resetsAt)
            } ?? []
        default:
            windows = external[id]?.report?.windows.map {
                .init(id: $0.title, title: $0.title, remainingPercent: $0.remaining, resetsAt: $0.resetsAt)
            } ?? []
        }
        return .init(id, windows: windows, fallbackPercent: id == .codex ? snapshot?.remainingPercent : nil,
                     fallbackReset: id == .codex ? snapshot?.resetsAt : nil, loading: loading.contains(id), balance: external[id]?.report?.balance)
    }

    func availableWindowPreferences(for provider: QuotaProviderID, currentSelection: MenuBarWindowPreference) -> [MenuBarWindowPreference] {
        let windows = quotaEntry(for: provider).windows
        var options: [MenuBarWindowPreference] = [.auto]
        switch provider {
        case .dsh: return []
        case .codex, .claudeCode:
            options += [.fiveHour, .weekly]
            if windows.contains(where: { $0.isSpark }) { options.append(.spark) }
        case .kimiCode, .openCode:
            options += [.fiveHour, .weekly, .monthly]
            options += windows.filter { $0.cadence == nil }.map { .named($0.title) }
        case .devinDesktop, .devinCLI: options += [.daily, .weekly]
        case .copilotCLI, .geminiCLI, .cursor, .antigravity:
            let titles: [String]
            switch provider {
            case .copilotCLI: titles = ["Premium", "Chat"]
            case .geminiCLI: titles = ["Pro", "Flash", "Flash Lite"]
            case .cursor where windows.isEmpty: titles = ["Plan", "Auto", "API", "Weekly"]
            default: titles = []
            }
            options += (titles + windows.map(\.title)).map(MenuBarWindowPreference.named)
        }
        options.append(currentSelection)
        var seen = Set<MenuBarWindowPreference>()
        return options.filter { seen.insert($0).inserted }
    }

    private func updateSummary() {
        let summary = MenuBarSummaryBuilder.build(items: preferences.menuBarItems, entries: preferences.visible.map(quotaEntry(for:)),
            mode: preferences.menuBarDisplayMode, privacy: preferences.privacyMode, chinese: preferences.resolvedLanguage.localeIdentifier.hasPrefix("zh"))
        if menuBarSummary != summary { menuBarSummary = summary }
    }

    func stop() async {
        running = false
        poll?.cancel()
        wake?.cancel()
        observers.removeAll()
        jobs.values.forEach { $0.cancel() }
        jobs.removeAll()
        await codexStore.stop()
    }
}

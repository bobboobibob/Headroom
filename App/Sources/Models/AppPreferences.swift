import SwiftUI
import OSLog
import HeadroomCore

@MainActor
final class AppPreferences: ObservableObject {
    enum Language: String, CaseIterable, Identifiable {
        case simplifiedChinese, english, japanese, korean, traditionalChinese, spanish
        var id: String { rawValue }
        var localeIdentifier: String {
            switch self {
            case .simplifiedChinese: "zh-Hans"
            case .english: "en"
            case .japanese: "ja"
            case .korean: "ko"
            case .traditionalChinese: "zh-Hant"
            case .spanish: "es"
            }
        }
        var nativeName: String {
            switch self {
            case .simplifiedChinese: "简体中文"
            case .english: "English"
            case .japanese: "日本語"
            case .korean: "한국어"
            case .traditionalChinese: "繁體中文"
            case .spanish: "Español"
            }
        }
        var usesLatinLayout: Bool { self == .english || self == .spanish }
        static func resolve(preferredLanguages: [String]) -> Language {
            for identifier in preferredLanguages {
                let tag = identifier.replacingOccurrences(of: "_", with: "-").lowercased()
                let parts = tag.split(separator: "-")
                switch parts.first {
                case "ja": return .japanese
                case "ko": return .korean
                case "es": return .spanish
                case "en": return .english
                case "zh":
                    if parts.contains("hans") { return .simplifiedChinese }
                    return parts.contains("hant") || parts.contains("tw") || parts.contains("hk") || parts.contains("mo")
                        ? .traditionalChinese : .simplifiedChinese
                default: continue
                }
            }
            return .english
        }
        static var systemResolved: Language { resolve(preferredLanguages: Locale.preferredLanguages) }
    }

    @Published var appearanceMode: AppAppearanceMode {
        didSet {
            defaults.set(appearanceMode.rawValue, forKey: "appearanceMode")
            AppLogger.settings.info("Appearance mode updated, mode=\(self.appearanceMode.rawValue, privacy: .public)")
        }
    }

    let defaults: UserDefaults
    @Published private(set) var enabled: Set<QuotaProviderID> { didSet { defaults.set(enabled.map(\.rawValue), forKey: "enabled") } }
    static let maxMenuBarItems = MenuBarQuotaItem.limit
    @Published private(set) var menuBarItems: [MenuBarQuotaItem] {
        didSet {
            persistMenuBarItems()
            AppLogger.settings.info("Menu bar configuration updated, items=\(self.menuBarItems.count, privacy: .public)")
        }
    }
    @Published var menuBarDisplayMode: MenuBarDisplayMode { didSet { defaults.set(menuBarDisplayMode.rawValue, forKey: "menuBarDisplayMode") } }
    @Published var customLanguage: Language? { didSet { defaults.set(customLanguage?.rawValue, forKey: "customLanguage") } }
    @Published var refreshIntervalSeconds: Int { didSet { defaults.set(refreshIntervalSeconds, forKey: "refreshIntervalSeconds") } }
    @Published var proxyConfiguration: ProxyConfiguration { didSet { defaults.set(try? JSONEncoder().encode(proxyConfiguration), forKey: "proxyConfiguration") } }
    @Published var privacyMode: Bool { didSet { defaults.set(privacyMode, forKey: "privacyMode") } }
    @Published var resetCreditUsageDisabled: Bool { didSet { defaults.set(resetCreditUsageDisabled, forKey: "resetCreditUsageDisabled") } }
    @Published var showEstimatedCost: Bool { didSet { defaults.set(showEstimatedCost, forKey: "showEstimatedCost") } }
    @Published var showTokenActivity: Bool { didSet { defaults.set(showTokenActivity, forKey: "showTokenActivity") } }
    @Published var showDailyTokens: Bool { didSet { defaults.set(showDailyTokens, forKey: "showDailyTokens") } }
    @Published var showThirtyDayTokens: Bool { didSet { defaults.set(showThirtyDayTokens, forKey: "showThirtyDayTokens") } }
    @Published var showLifetimeTokens: Bool { didSet { defaults.set(showLifetimeTokens, forKey: "showLifetimeTokens") } }
    private static let legacyBundleDomain = "com.alcolife.quotabar"
    private static let legacyMigrationFlag = "migratedFromLegacyQuotaDomainV1"

    private static func migrateLegacyPreferencesIfNeeded(into defaults: UserDefaults) {
        guard defaults === UserDefaults.standard, !defaults.bool(forKey: legacyMigrationFlag) else { return }
        let legacy = defaults.persistentDomain(forName: legacyBundleDomain) ?? [:]
        let keys = [
            "enabled", "menuBarItems", "menuBarPreferredProvider", "menuBarDisplayMode",
            "appearanceMode", "customLanguage", "refreshIntervalSeconds", "proxyConfiguration",
            "privacyMode", "resetCreditUsageDisabled", "showEstimatedCost", "showTokenActivity",
            "showDailyTokens", "showThirtyDayTokens", "showLifetimeTokens", "selectedProvider"
        ]
        var migratedCount = 0
        for key in keys where defaults.object(forKey: key) == nil {
            guard let value = legacy[key] else { continue }
            defaults.set(value, forKey: key)
            migratedCount += 1
        }
        defaults.set(true, forKey: legacyMigrationFlag)
        if migratedCount > 0 {
            AppLogger.settings.info("Migrated legacy preferences, count=\(migratedCount, privacy: .public)")
        }
    }

    init(defaults: UserDefaults = .standard) {
        Self.migrateLegacyPreferencesIfNeeded(into: defaults)
        self.defaults = defaults
        appearanceMode = AppAppearanceMode.resolve(rawValue: defaults.string(forKey: "appearanceMode"))
        let initialProviders = Set((defaults.stringArray(forKey: "enabled") ?? ["codex","antigravity","claudeCode"]).compactMap(QuotaProviderID.init(rawValue:)))
        enabled = initialProviders
        let savedItems = defaults.data(forKey: "menuBarItems").flatMap { try? JSONDecoder().decode([MenuBarQuotaItem].self, from: $0) }
        let legacy = defaults.string(forKey: "menuBarPreferredProvider").flatMap(QuotaProviderID.init(rawValue:))
        menuBarItems = Self.normalized(savedItems ?? legacy.map { [.init(provider: $0)] } ?? [], enabled: initialProviders)
        menuBarDisplayMode = defaults.string(forKey: "menuBarDisplayMode").flatMap(MenuBarDisplayMode.init(rawValue:)) ?? .iconAndPercent
        customLanguage = defaults.string(forKey: "customLanguage").flatMap(Language.init(rawValue:))
        refreshIntervalSeconds = [60,180,300,600,900].first { $0 == defaults.integer(forKey: "refreshIntervalSeconds") } ?? 300
        proxyConfiguration = defaults.data(forKey: "proxyConfiguration").flatMap { try? JSONDecoder().decode(ProxyConfiguration.self, from: $0) } ?? Self.systemProxy
        privacyMode = defaults.object(forKey: "privacyMode") as? Bool ?? false
        resetCreditUsageDisabled = defaults.object(forKey: "resetCreditUsageDisabled") as? Bool ?? false
        showEstimatedCost = defaults.object(forKey: "showEstimatedCost") as? Bool ?? true
        showTokenActivity = defaults.object(forKey: "showTokenActivity") as? Bool ?? true
        showDailyTokens = defaults.object(forKey: "showDailyTokens") as? Bool ?? true
        showThirtyDayTokens = defaults.object(forKey: "showThirtyDayTokens") as? Bool ?? true
        showLifetimeTokens = defaults.object(forKey: "showLifetimeTokens") as? Bool ?? true
        if savedItems != menuBarItems { persistMenuBarItems() }
    }

    private static func normalized(_ items: [MenuBarQuotaItem], enabled: Set<QuotaProviderID>) -> [MenuBarQuotaItem] {
        var result: [MenuBarQuotaItem] = []
        for item in items where providers.contains(item.provider) && enabled.contains(item.provider) {
            guard !result.contains(where: { $0.id == item.id || ($0.provider == item.provider && $0.window == item.window) }) else { continue }
            result.append(item)
            if result.count == maxMenuBarItems { break }
        }
        if result.isEmpty, let first = providers.first(where: enabled.contains) { result.append(.init(provider: first)) }
        return result
    }

    private func persistMenuBarItems() {
        if let data = try? JSONEncoder().encode(menuBarItems) { defaults.set(data, forKey: "menuBarItems") }
    }

    func addMenuBarItem(provider: QuotaProviderID, window: MenuBarWindowPreference) {
        guard enabled.contains(provider), menuBarItems.count < Self.maxMenuBarItems,
              !menuBarItems.contains(where: { $0.provider == provider && $0.window == window }) else { return }
        menuBarItems.append(.init(provider: provider, window: window))
    }

    func removeMenuBarItem(id: UUID) {
        guard menuBarItems.count > 1 else { return }
        menuBarItems.removeAll { $0.id == id }
    }

    func moveMenuBarItem(id: UUID, direction: Int) {
        guard [-1, 1].contains(direction), let index = menuBarItems.firstIndex(where: { $0.id == id }),
              menuBarItems.indices.contains(index + direction) else { return }
        menuBarItems.swapAt(index, index + direction)
    }

    func updateMenuBarItemWindow(id: UUID, window: MenuBarWindowPreference) {
        guard let i = menuBarItems.firstIndex(where: { $0.id == id }),
              !menuBarItems.contains(where: { $0.id != id && $0.provider == menuBarItems[i].provider && $0.window == window }) else { return }
        menuBarItems[i].window = window
    }

    func setProviderEnabled(_ id: QuotaProviderID, _ isEnabled: Bool) {
        if isEnabled { enabled.insert(id) } else { enabled.remove(id) }
        let updated = Self.normalized(menuBarItems, enabled: enabled)
        if menuBarItems != updated { menuBarItems = updated }
    }

    private static var systemProxy: ProxyConfiguration {
        var proxy = ProxyConfiguration.default
        proxy.useSystemProxy = true
        return proxy
    }
    var resolvedLanguage: Language { customLanguage ?? .systemResolved }
    var copy: AppCopy { AppCopy(language: resolvedLanguage) }
    static let providers: [QuotaProviderID] = [.codex, .antigravity, .claudeCode, .dsh, .kimiCode, .openCode, .geminiCLI, .copilotCLI, .cursor, .devinDesktop]
    var visible: [QuotaProviderID] { Self.providers.filter(enabled.contains) }
}
extension AppAppearanceMode {
    var nsAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    var forcedColorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

struct AppCopy {
    let language: AppPreferences.Language
    /// For predefined labels already stored as strings; interpolated copy uses text(_:_:).
    func named(_ simplifiedChinese: String, _ english: String) -> String {
        text(LocalizedCopy(simplifiedChinese), LocalizedCopy(english))
    }
    func text(_ simplifiedChinese: LocalizedCopy, _ english: LocalizedCopy) -> String {
        AppLocalization.text(chinese: simplifiedChinese, english: english, language: language.localeIdentifier)
    }

}
private struct AppLanguageKey: EnvironmentKey {
    static let defaultValue: AppPreferences.Language? = nil
}
extension EnvironmentValues {
    var appLanguage: AppPreferences.Language? {
        get { self[AppLanguageKey.self] }
        set { self[AppLanguageKey.self] = newValue }
    }
}

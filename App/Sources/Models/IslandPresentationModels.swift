import HeadroomCore

typealias IslandAgentProvider = QuotaProviderID
// Core usage data stays visible; only the two optional charts follow panel preferences.
struct IslandUsageOptions: Equatable {
    private(set) var providerOrder = IslandAgentProvider.allCases.filter { $0 != .devinCLI }
    var codexEnabled = true
    var claudeEnabled = false
    var quota = true
    var spark = true
    var credits = true
    var dailyTokens = true
    var monthlyTokens = true
    var lifetimeTokens = true
    var cost = true
    var activity = true
    var reset = true
    var hasTokenMetrics: Bool { dailyTokens || monthlyTokens || lifetimeTokens }
    init() {}
    @MainActor init(preferences: AppPreferences) {
        providerOrder = preferences.visible
        codexEnabled = preferences.enabled.contains(.codex)
        claudeEnabled = preferences.enabled.contains(.claudeCode)
        dailyTokens = preferences.showDailyTokens
        monthlyTokens = preferences.showThirtyDayTokens
        lifetimeTokens = preferences.showLifetimeTokens
        cost = preferences.showEstimatedCost
        activity = preferences.showTokenActivity
    }
    func providers(claude: IslandClaudeUsage?, antigravity: AntigravityUsage?, external: [IslandAgentProvider: AgentQuotaState]) -> [IslandAgentProvider] { providerOrder }
}
enum IslandUsageQuotaLabels {
    static func title(minutes: Int?, copy: AppCopy, compact: Bool = false) -> String {
        switch minutes {
        case 300: compact ? copy.text("5小时", "5h") : copy.text("5 小时额度", "5-hour quota")
        case 10_080: compact ? copy.text("每周", "Weekly") : copy.text("每周额度", "Weekly quota")
        case .some(let minutes): compact ? copy.text("\(minutes)分钟", "\(minutes)m") : copy.text("\(minutes)分钟额度", "\(minutes)-minute quota")
        case nil: copy.text("额度", "Quota")
        }
    }

    static func accountTitle(_ title: String, copy: AppCopy, compact: Bool = false) -> String {
        if compact {
            switch title {
            case "Gemini 5-hour": return copy.text("Gemini 5小时", "Gemini 5h")
            case "Gemini weekly": return copy.text("Gemini 每周", "Gemini Weekly")
            case "Claude/GPT 5-hour": return copy.text("Claude/GPT 5小时", "Claude/GPT 5h")
            case "Claude/GPT weekly": return copy.text("Claude/GPT 每周", "Claude/GPT Weekly")
            case "5-hour": return copy.text("5小时", "5h")
            case "Daily": return copy.text("每日", "Daily")
            case "Weekly": return copy.text("每周", "Weekly")
            case "Monthly": return copy.text("每月", "Monthly")
            case "Requests": return copy.text("请求", "Requests")
            case "Plan": return copy.text("套餐", "Plan")
            case "Personal limit": return copy.text("个人限额", "Personal")
            default: break
            }
            if let cadence = title.split(separator: " ").last {
                let short: String? = switch cadence.lowercased() {
                case "5-hour": Self.title(minutes: 300, copy: copy, compact: true)
                case "daily": copy.text("每日", "Daily")
                case "weekly": Self.title(minutes: 10_080, copy: copy, compact: true)
                case "monthly": copy.text("每月", "Monthly")
                default: nil
                }
                if let short { return String(title.dropLast(cadence.count)) + short }
            }
            return title
        }
        return switch title {
        case "Gemini 5-hour": copy.text("Gemini 5 小时", "Gemini 5-hour")
        case "Gemini weekly": copy.text("Gemini 周额度", "Gemini weekly")
        case "Claude/GPT 5-hour": copy.text("Claude/GPT 5 小时", "Claude/GPT 5-hour")
        case "Claude/GPT weekly": copy.text("Claude/GPT 周额度", "Claude/GPT weekly")
        case "5-hour": copy.text("5 小时额度", "5-hour quota")
        case "Daily": copy.text("每日额度", "Daily quota")
        case "Weekly": copy.text("每周额度", "Weekly quota")
        case "Monthly": copy.text("每月额度", "Monthly quota")
        case "Requests": copy.text("请求额度", "Requests")
        case "Plan": copy.text("套餐额度", "Plan")
        case "Personal limit": copy.text("个人限额", "Personal limit")
        default: title
        }
    }

    static func orderedAccountWindows(_ windows: [AntigravityAccount.Window]) -> [AntigravityAccount.Window] {
        var familyOrder: [String] = []
        var grouped: [String: [AntigravityAccount.Window]] = [:]
        for item in windows {
            let family = familyKey(for: item.title)
            if grouped[family] == nil { familyOrder.append(family) }
            grouped[family, default: []].append(item)
        }
        return familyOrder.flatMap { family in
            (grouped[family] ?? []).enumerated().sorted { lhs, rhs in
                let leftRank = cadenceRank(for: lhs.element.title)
                let rightRank = cadenceRank(for: rhs.element.title)
                return leftRank != rightRank ? leftRank < rightRank : lhs.offset < rhs.offset
            }.map(\.element)
        }
    }

    private static func familyKey(for title: String) -> String {
        for suffix in [" 5-hour", " weekly", " monthly"] where title.lowercased().hasSuffix(suffix) {
            return String(title.dropLast(suffix.count))
        }
        return title
    }

    private static func cadenceRank(for title: String) -> Int {
        let lower = title.lowercased()
        if lower == "5-hour" || lower.hasSuffix(" 5-hour") { return 0 }
        if lower == "weekly" || lower.hasSuffix(" weekly") { return 1 }
        if lower == "monthly" || lower.hasSuffix(" monthly") { return 2 }
        return 3
    }

    static func antigravityEmptyStatus(_ usage: AntigravityUsage?, copy: AppCopy) -> String {
        usage?.didCheckAccount == true
            ? copy.text("实时额度暂不可用", "Live quota unavailable")
            : copy.text("等待数据", "Waiting for data")
    }
}

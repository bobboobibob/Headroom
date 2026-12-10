import Foundation

public enum MenuBarDisplayMode: String, Codable, Sendable { case iconAndPercent, iconOnly }

public enum MenuBarWindowPreference: Hashable, Sendable, Codable {
    case auto, fiveHour, weekly, monthly, daily, spark, named(String)

    private static let codes: [Self: String] = [
        .auto: "auto", .fiveHour: "fiveHour", .weekly: "weekly", .monthly: "monthly", .daily: "daily", .spark: "spark"
    ]

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let code = try container.decode(String.self)
        if let known = Self.codes.first(where: { $0.value == code }) {
            self = known.key
        } else if code.hasPrefix("named:"), code.count > 6 {
            self = .named(String(code.dropFirst(6)))
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown quota window")
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        if case let .named(name) = self { try container.encode("named:" + name) }
        else { try container.encode(Self.codes[self]) }
    }

    public func displayTitle(chinese: Bool) -> String {
        switch self {
        case .auto: chinese ? "自动" : "Automatic"
        case .fiveHour: chinese ? "5 小时额度" : "5-hour"
        case .weekly: chinese ? "每周额度" : "Weekly"
        case .monthly: chinese ? "每月额度" : "Monthly"
        case .daily: chinese ? "每日额度" : "Daily"
        case .spark: chinese ? "Spark 额度" : "Spark"
        case .named(let title): title
        }
    }

    func compactTag(chinese: Bool) -> String {
        switch self {
        case .auto: return chinese ? "自" : "Auto"
        case .fiveHour: return "5h"
        case .weekly: return chinese ? "周" : "7d"
        case .monthly: return chinese ? "月" : "Mo"
        case .daily: return chinese ? "日" : "1d"
        case .spark: return "Spk"
        case .named(let name):
            let words = name.split(whereSeparator: { $0.isWhitespace || $0 == "-" })
            return words.count > 1 ? String(words.compactMap(\.first).prefix(4)).uppercased() : String(name.prefix(4))
        }
    }
}

public struct MenuBarQuotaItem: Identifiable, Hashable, Codable, Sendable {
    public static let limit = 3
    public let id: UUID
    public let provider: QuotaProviderID
    public var window: MenuBarWindowPreference
    public init(id: UUID = UUID(), provider: QuotaProviderID, window: MenuBarWindowPreference = .auto) {
        self.id = id
        self.provider = provider
        self.window = window
    }
}

public struct ProviderQuotaWindow: Hashable, Sendable {
    public let id: String
    public let title: String
    public let durationMinutes: Int?
    public let isSpark: Bool
    public let remainingPercent: Int
    public let resetsAt: Date?

    public init(id: String, title: String, durationMinutes: Int? = nil, isSpark: Bool = false, remainingPercent: Int, resetsAt: Date? = nil) {
        self.id = id
        self.title = title
        self.durationMinutes = durationMinutes
        self.isSpark = isSpark
        self.remainingPercent = min(100, max(0, remainingPercent))
        self.resetsAt = resetsAt
    }

    public var cadence: MenuBarWindowPreference? {
        if isSpark { return .spark }
        switch durationMinutes {
        case 300: return .fiveHour
        case 10_080: return .weekly
        case 1_440: return .daily
        case let n? where (40_320...44_640).contains(n): return .monthly
        default:
            switch title.lowercased().split(separator: " ").last {
            case "5-hour", "5h": return .fiveHour
            case "weekly", "7-day", "7d": return .weekly
            case "monthly": return .monthly
            case "daily": return .daily
            default: return nil
            }
        }
    }
}

public struct ProviderQuotaEntry: Equatable, Sendable {
    public let provider: QuotaProviderID
    public let windows: [ProviderQuotaWindow]
    public let fallbackPercent: Int?
    public let fallbackReset: Date?
    public let loading: Bool
    public let balance: String?

    public init(_ provider: QuotaProviderID, windows: [ProviderQuotaWindow] = [], fallbackPercent: Int? = nil,
                fallbackReset: Date? = nil, loading: Bool = false, balance: String? = nil) {
        self.provider = provider
        self.windows = windows
        self.fallbackPercent = fallbackPercent.map { min(100, max(0, $0)) }
        self.fallbackReset = fallbackReset
        self.loading = loading
        self.balance = balance
    }

    func resolve(_ preference: MenuBarWindowPreference) -> ProviderQuotaWindow? {
        switch preference {
        case .auto:
            let candidates = windows.filter { !$0.isSpark }
            if provider == .antigravity || provider == .geminiCLI {
                return candidates.min { $0.remainingPercent < $1.remainingPercent }
            }
            return candidates.first
        case .named(let name):
            return windows.first { $0.id == name || $0.title.caseInsensitiveCompare(name) == .orderedSame }
        default:
            return windows.first { $0.cadence == preference }
        }
    }
}

public struct MenuBarSegment: Equatable, Sendable {
    public let provider: QuotaProviderID
    public let compactTag: String?
    public let text: String?
    public let severity: MenuBarSummary.Severity
    public let reset: Date?
    public let accessibilityDescription: String
}

public struct MenuBarSummary: Equatable, Sendable {
    public enum Severity: Sendable { case unknown, normal, warning, critical, exhausted }
    public let segments: [MenuBarSegment]
    public let tooltip: String
    public let accessibilityValue: String
}

public enum MenuBarSummaryBuilder {
    public static func build(items: [MenuBarQuotaItem], entries: [ProviderQuotaEntry], mode: MenuBarDisplayMode,
                             privacy: Bool, chinese: Bool = true) -> MenuBarSummary {
        var selected = items.compactMap { item in entries.first { $0.provider == item.provider }.map { ($0, item.window) } }
        if selected.isEmpty {
            let first = entries.first { $0.resolve(.auto) != nil || $0.fallbackPercent != nil } ?? entries.first
            selected = [(first ?? ProviderQuotaEntry(.codex), .auto)]
        }
        selected = Array(selected.prefix(MenuBarQuotaItem.limit))
        var usedTags: [QuotaProviderID: Set<String>] = [:]
        let segments = selected.map { entry, preference in
            let repeated = selected.filter { $0.0.provider == entry.provider }.count > 1
            var tag: String?
            if repeated {
                let base = preference.compactTag(chinese: chinese)
                var candidate = base
                var suffix = 1
                while !usedTags[entry.provider, default: []].insert(candidate).inserted {
                    suffix += 1
                    candidate = String(base.prefix(3)) + String(suffix)
                }
                tag = candidate
            }
            return segment(entry, preference, tag: tag,
                           mode: mode, privacy: privacy, chinese: chinese)
        }
        let value = entries.isEmpty ? (chinese ? "未启用 Agent" : "No agents enabled")
            : segments.map(\.accessibilityDescription).joined(separator: "\n")
        let extra = entries.filter { entry in !segments.contains { $0.provider == entry.provider } }
            .map { segment($0, .auto, tag: nil, mode: mode, privacy: privacy, chinese: chinese).accessibilityDescription }
        return .init(segments: segments, tooltip: ([value] + extra).joined(separator: "\n"), accessibilityValue: value)
    }

    private static func segment(_ entry: ProviderQuotaEntry, _ preference: MenuBarWindowPreference, tag: String?,
                                mode: MenuBarDisplayMode, privacy: Bool, chinese: Bool) -> MenuBarSegment {
        let window = entry.resolve(preference)
        let percent = window?.remainingPercent ?? (preference == .auto ? entry.fallbackPercent : nil)
        let balance = preference == .auto ? entry.balance : nil
        let title = window?.title ?? (entry.provider == .dsh ? (chinese ? "账户余额" : "Balance") : preference.displayTitle(chinese: chinese))
        let reset = privacy ? nil : window?.resetsAt ?? (window == nil && preference == .auto ? entry.fallbackReset : nil)
        let severity: MenuBarSummary.Severity = switch privacy ? -1 : percent ?? -1 {
        case -1: .unknown
        case 0: .exhausted
        case 1...10: .critical
        case 11...20: .warning
        default: .normal
        }
        let number = privacy ? "••%" : percent.map { "\($0)%" } ?? balance ?? (entry.loading ? "…" : "--")
        var description = entry.provider.quotaName + " · " + title
        if !privacy {
            description += "  " + (percent.map { chinese ? "剩余 \($0)%" : "\($0)% remaining" } ?? balance
                ?? (entry.loading ? (chinese ? "加载中" : "Loading") : (chinese ? "暂无数据" : "Unavailable")))
            if severity == .exhausted { description += chinese ? " · 已耗尽" : " · Exhausted" }
            if severity == .warning || severity == .critical { description += chinese ? " · 额度偏低" : " · Low quota" }
            if let reset { description += (chinese ? " · 重置 " : " · Resets ") + reset.formatted(date: .abbreviated, time: .shortened) }
        }
        return .init(provider: entry.provider, compactTag: tag, text: mode == .iconOnly ? nil : number,
                     severity: severity, reset: reset, accessibilityDescription: description)
    }
}

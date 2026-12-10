import Foundation
import HeadroomCore
struct IslandClaudeUsage: Equatable {
    enum QuotaState: Equatable {
        /// No local source can supply windows until the status line is enabled.
        case off
        /// A source is enabled but has not reported current windows yet.
        case waiting
        case available
    }
    var presentation: CurrentCodexPresentation
    var fiveHour: CodexQuotaWindowPresentation?
    var sevenDay: CodexQuotaWindowPresentation?
    var quotaState: QuotaState
    var planName: String?
    var extraUsageEnabled: Bool?
    var extraUsagePercent: Int?

}

extension IslandClaudeUsage {
    static func presentation(rateLimits: ClaudeCodeRateLimits?, usage: ClaudeCodeUsageSummary?,
                                         profile: ClaudeCodeAccountProfile? = nil, statusLineEnabled: Bool = true,
                                         now: Date = Date()) -> IslandClaudeUsage? {
        guard rateLimits != nil || usage != nil || profile != nil else { return nil }
        // The newest local report wins; a window past its reset time is no longer current.
        let limits = [rateLimits, profile?.cachedRateLimits].compactMap { $0 }.max { $0.capturedAt < $1.capturedAt }
        func window(_ value: ClaudeCodeRateLimits.Window?, minutes: Int, id: String) -> CodexQuotaWindowPresentation? {
            guard let value, value.resetsAt.map({ $0 > now }) ?? true else { return nil }
            let remaining = value.remainingPercent
            return .init(id: EntityID(rawValue: "claude-code." + id), usedPercent: 100 - remaining, remainingPercent: remaining,
                         windowDurationMinutes: minutes, resetsAt: value.resetsAt)
        }
        let fiveHour = window(limits?.fiveHour, minutes: 300, id: "five-hour")
        let sevenDay = window(limits?.sevenDay, minutes: 10_080, id: "seven-day")
        let windows = [fiveHour, sevenDay].compactMap { $0 }
        let primary = windows.first
        let lowest = windows.map(\.remainingPercent).min()
        let availability: CurrentCodexPresentation.Availability = lowest.map { $0 <= 0 ? .exhausted : ($0 <= 10 ? .limited : .ready) } ?? .ready
        let days = usage?.days ?? []
        let activity = days.map { DailyTokenActivity(date: $0.date, tokens: $0.tokens, modelPriced: true, estimatedCost: $0.estimatedCost) }
        let latest = days.last
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian); formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd"
        // The footer time describes the quota when one is shown, else the token scan.
        let updated = windows.isEmpty ? (usage?.updatedAt ?? now) : (limits?.capturedAt ?? now)
        let snapshot = CurrentCodexPresentation(availability: availability, planType: "Claude Code",
            usedPercent: primary?.usedPercent ?? 0, remainingPercent: primary?.remainingPercent ?? 0,
            windowDurationMinutes: primary?.windowDurationMinutes, resetsAt: primary?.resetsAt,
            quotaWindows: windows, sparkQuota: nil, creditBalance: nil, hasCredits: false, unlimitedCredits: false,
            availableResetCredits: nil, lifetimeTokens: usage?.lifetimeTokens, recentDailyTokens: latest?.tokens,
            recentDailyDate: latest.map { formatter.string(from: $0.date) }, tokenActivity: activity, lastUpdatedAt: updated)
        let state: QuotaState = !windows.isEmpty ? .available : (statusLineEnabled || limits != nil ? .waiting : .off)
        let extraPercent = profile?.extraUsagePercent.map { Int(min(100, max(0, $0)).rounded()) }
        return IslandClaudeUsage(presentation: snapshot, fiveHour: fiveHour, sevenDay: sevenDay,
            quotaState: state, planName: profile?.planName, extraUsageEnabled: profile?.extraUsageEnabled,
            extraUsagePercent: extraPercent)
    }
}

import Foundation
import Testing
@testable import HeadroomCore

struct MenuBarSummaryBuilderTests {
    private func window(_ name: String, _ percent: Int, minutes: Int? = nil, spark: Bool = false) -> ProviderQuotaWindow {
        .init(id: name, title: name, durationMinutes: minutes, isSpark: spark, remainingPercent: percent)
    }

    @Test(arguments: [(-1, 0), (0, 0), (10, 10), (20, 20), (101, 100)])
    func boundaries(input: (Int, Int)) throws {
        let summary = MenuBarSummaryBuilder.build(items: [], entries: [.init(.codex, fallbackPercent: input.0)], mode: .iconAndPercent, privacy: false)
        let segment = try #require(summary.segments.first)
        #expect(segment.text == "\(input.1)%")
        let expected: MenuBarSummary.Severity = input.1 == 0 ? .exhausted : input.1 <= 10 ? .critical : input.1 <= 20 ? .warning : .normal
        #expect(segment.severity == expected)
        #expect(segment.compactTag == nil)
    }

    @Test func orderLimitAndTooltip() {
        let ids: [QuotaProviderID] = [.cursor, .claudeCode, .codex, .antigravity]
        for count in 2...4 {
            let summary = MenuBarSummaryBuilder.build(items: ids.prefix(count).map { .init(provider: $0) },
                entries: ids.reversed().map { .init($0) }, mode: .iconAndPercent, privacy: false)
            #expect(summary.segments.map(\.provider) == Array(ids.prefix(min(count, 3))))
            #expect(summary.tooltip.components(separatedBy: "\n").count == 4)
        }
    }

    @Test(arguments: [QuotaProviderID.codex, .claudeCode])
    func explicitWindow(provider: QuotaProviderID) {
        let windows = [window("Spark", 33, minutes: 300, spark: true), window("Primary", 54, minutes: 300), window("Weekly", 72)]
        let preferences: [MenuBarWindowPreference] = [.fiveHour, .weekly, .spark]
        let items = preferences.map { MenuBarQuotaItem(provider: provider, window: $0) }
        let summary = MenuBarSummaryBuilder.build(items: items, entries: [.init(provider, windows: windows)], mode: .iconAndPercent, privacy: false)
        #expect(summary.segments.map(\.text) == ["54%", "72%", "33%"])
        #expect(summary.segments.map(\.compactTag) == ["5h", "周", "Spk"])
        let missing = MenuBarSummaryBuilder.build(items: [items[0]], entries: [.init(provider, windows: [windows[0]], fallbackPercent: 99)],
                                                  mode: .iconAndPercent, privacy: false)
        #expect(missing.segments.first?.text == "--")
    }

    @Test(arguments: [QuotaProviderID.antigravity, .geminiCLI, .cursor])
    func namedAndAutomatic(provider: QuotaProviderID) {
        let entry = ProviderQuotaEntry(provider, windows: [window("Pro", 91), window("Flash Lite", 15)])
        #expect(entry.resolve(.auto)?.remainingPercent == (provider == .cursor ? 91 : 15))
        #expect(entry.resolve(.named("FLASH LITE"))?.remainingPercent == 15)
        #expect(entry.resolve(.named("Flash")) == nil)
    }

    @Test func similarModelNamesRemainDistinct() {
        let items = ["Gemini Pro", "Gemini Preview"].map { MenuBarQuotaItem(provider: .antigravity, window: .named($0)) }
        let summary = MenuBarSummaryBuilder.build(items: items, entries: [.init(.antigravity)], mode: .iconAndPercent, privacy: false)
        #expect(Set(summary.segments.compactMap(\.compactTag)).count == 2)
        #expect(summary.tooltip.contains("Gemini Preview"))
    }

    @Test func balancePrivacyAndEmpty() throws {
        let items = [MenuBarQuotaItem(provider: .dsh)]
        let entries = [ProviderQuotaEntry(.dsh, balance: "12.50 CNY")]
        let visible = MenuBarSummaryBuilder.build(items: items, entries: entries, mode: .iconAndPercent, privacy: false)
        #expect(visible.segments.first?.text == "12.50 CNY")
        let icon = MenuBarSummaryBuilder.build(items: items, entries: entries, mode: .iconOnly, privacy: true)
        #expect(icon.segments.first?.text == nil)
        #expect(!icon.tooltip.contains("12.50"))
        let hidden = MenuBarSummaryBuilder.build(items: items, entries: entries, mode: .iconAndPercent, privacy: true)
        #expect(hidden.segments.first?.text == "••%")
        #expect(!hidden.accessibilityValue.contains("CNY"))
        let empty = MenuBarSummaryBuilder.build(items: items, entries: [], mode: .iconAndPercent, privacy: false)
        #expect(empty.segments.first?.text == "--")
        let prefs: [MenuBarWindowPreference] = [.auto, .spark, .fiveHour, .weekly, .daily, .monthly, .named("Gemini 5-hour")]
        #expect(try JSONDecoder().decode([MenuBarWindowPreference].self, from: JSONEncoder().encode(prefs)) == prefs)
    }
}

import SwiftUI

struct SettingsUsagePage: View {
    @ObservedObject var prefs: AppPreferences
    var body: some View {
        let copy = prefs.copy
        SettingsSectionBlock(copy.text("图表与统计", "Charts and statistics")) {
            SettingsToggle(title: copy.text("近 30 天成本估算", "30-day estimated cost"), isOn: $prefs.showEstimatedCost)
            SettingsToggle(title: copy.text("Token 活动热力图", "Token activity heatmap"), isOn: $prefs.showTokenActivity)
            SettingsToggle(title: copy.text("近 1 天 Tokens", "Tokens in the last day"), isOn: $prefs.showDailyTokens)
            SettingsToggle(title: copy.text("近 30 天 Tokens", "Tokens in the last 30 days"), isOn: $prefs.showThirtyDayTokens)
            SettingsToggle(title: copy.text("累计 Tokens", "Lifetime tokens"), isOn: $prefs.showLifetimeTokens)
        }
        SettingsSectionBlock(copy.text("操作保护", "Action protection")) {
            SettingsToggle(title: copy.text("禁用额度重置卡", "Disable reset credit use"), isOn: $prefs.resetCreditUsageDisabled)
        }
    }
}

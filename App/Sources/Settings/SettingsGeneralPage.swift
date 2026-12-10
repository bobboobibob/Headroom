import SwiftUI
import HeadroomCore

struct SettingsGeneralPage: View {
    @ObservedObject var dashboard: QuotaDashboardModel
    @ObservedObject var prefs: AppPreferences
    @ObservedObject var login: LoginItemController
    private var copy: AppCopy { prefs.copy }
    private var chinese: Bool { prefs.resolvedLanguage.localeIdentifier.hasPrefix("zh") }

    var body: some View {
        SettingsSectionBlock(copy.text("基础设置", "Preferences")) {
            SettingsRow(title: copy.text("语言", "Language")) {
                Picker(copy.text("语言", "Language"), selection: $prefs.customLanguage) {
                    Text(copy.text("跟随系统", "System default")).tag(nil as AppPreferences.Language?)
                    ForEach(AppPreferences.Language.allCases) { Text($0.nativeName).tag(Optional($0)) }
                }.fixedSize()
            }
            SettingsRow(title: copy.text("外观", "Appearance")) {
                Picker(copy.text("外观", "Appearance"), selection: $prefs.appearanceMode) {
                    ForEach(AppAppearanceMode.allCases) { mode in
                        Text(copy.named(mode.displayTitle(chinese: true), mode.displayTitle(chinese: false))).tag(mode)
                    }
                }.fixedSize()
            }
            SettingsRow(title: copy.text("刷新间隔", "Refresh interval")) {
                Picker(copy.text("刷新间隔", "Refresh interval"), selection: $prefs.refreshIntervalSeconds) {
                    ForEach([60,180,300,600,900], id: \.self) { seconds in
                        Text(copy.text("\(seconds / 60) 分钟", "\(seconds / 60) min")).tag(seconds)
                    }
                }.fixedSize()
            }
            SettingsToggle(title: copy.text("隐私模式", "Privacy mode"), isOn: $prefs.privacyMode)
            SettingsToggle(title: copy.text("开机自动启动", "Launch at login"), isOn: Binding(get: { login.status == .enabled }, set: login.setEnabled))
        }
        SettingsSectionBlock(copy.text("菜单栏显示", "Menu bar")) {
            SettingsRow(title: copy.text("显示样式", "Appearance")) {
                Picker(copy.text("显示样式", "Appearance"), selection: $prefs.menuBarDisplayMode) {
                    Text(copy.text("图标 + 百分比", "Icon and percent")).tag(MenuBarDisplayMode.iconAndPercent)
                    Text(copy.text("仅图标", "Icon only")).tag(MenuBarDisplayMode.iconOnly)
                }.fixedSize()
            }
            if prefs.menuBarDisplayMode == .iconOnly {
                Text(copy.text("悬停图标可查看已启用 Agent 的额度。", "Hover over the icon to see usage for enabled agents."))
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                ForEach(prefs.menuBarItems) { item in itemRow(item) }
                if prefs.menuBarItems.count < AppPreferences.maxMenuBarItems {
                    if prefs.visible.isEmpty {
                        Text(copy.text("在「Agent 接入」启用一个厂商即可添加。", "Enable a provider in Agents to add it here."))
                            .font(.caption).foregroundStyle(.secondary)
                    } else {
                        Menu {
                            ForEach(prefs.visible) { id in
                                let next = nextWindow(for: id)
                                Button(id.quotaName) { if let next { prefs.addMenuBarItem(provider: id, window: next) } }
                                    .disabled(next == nil)
                            }
                        } label: {
                            Label(copy.text("添加厂商（\(prefs.menuBarItems.count)/3）", "Add provider (\(prefs.menuBarItems.count)/3)"), systemImage: "plus")
                        }.fixedSize().controlSize(.small)
                    }
                }
            }
        }
    }

    private func nextWindow(for id: QuotaProviderID) -> MenuBarWindowPreference? {
        let used = prefs.menuBarItems.filter { $0.provider == id }.map(\.window)
        if used.isEmpty { return .auto }
        if id == .dsh { return nil }
        let options = dashboard.availableWindowPreferences(for: id, currentSelection: .auto)
        if (used.contains(.auto) || used.contains(.fiveHour)), options.contains(.weekly), !used.contains(.weekly) { return .weekly }
        if used.contains(.weekly), options.contains(.fiveHour), !used.contains(.fiveHour) { return .fiveHour }
        return options.first { !used.contains($0) }
    }

    private func itemRow(_ item: MenuBarQuotaItem) -> some View {
        let options = dashboard.availableWindowPreferences(for: item.provider, currentSelection: item.window)
        let name = item.provider.quotaName
        return HStack(spacing: 8) {
            IslandUsageBrandIcon(provider: item.provider, size: 16)
            Text(name).lineLimit(1)
            Spacer(minLength: 2)
            if options.isEmpty { Text(copy.text("账户余额", "Balance")).font(.caption).foregroundStyle(.secondary) }
            else {
                Picker(name + " " + copy.text("额度窗口", "Quota window"), selection: Binding(get: { item.window }, set: {
                    prefs.updateMenuBarItemWindow(id: item.id, window: $0)
                })) {
                    ForEach(options, id: \.self) { option in
                        Text(option.displayTitle(chinese: chinese)).tag(option)
                            .disabled(prefs.menuBarItems.contains { $0.id != item.id && $0.provider == item.provider && $0.window == option })
                    }
                }.labelsHidden().controlSize(.small).frame(maxWidth: 150, alignment: .trailing)
            }
            if prefs.menuBarItems.count > 1 {
                HStack(spacing: 2) {
                    action("chevron.up", copy.text("上移", "Move up"), item) { prefs.moveMenuBarItem(id: item.id, direction: -1) }
                        .disabled(item.id == prefs.menuBarItems.first?.id)
                    action("chevron.down", copy.text("下移", "Move down"), item) { prefs.moveMenuBarItem(id: item.id, direction: 1) }
                        .disabled(item.id == prefs.menuBarItems.last?.id)
                    action("minus.circle", copy.text("移除", "Remove"), item) { prefs.removeMenuBarItem(id: item.id) }
                }
            }
        }.frame(minHeight: 26)
    }

    private func action(_ symbol: String, _ verb: String, _ item: MenuBarQuotaItem, perform: @escaping () -> Void) -> some View {
        let label = verb + " " + item.provider.quotaName + " · " + item.window.displayTitle(chinese: chinese)
        return Button(action: perform) { Image(systemName: symbol).frame(width: 20, height: 22).contentShape(Rectangle()) }
            .buttonStyle(.borderless).accessibilityLabel(label).help(label)
    }
}

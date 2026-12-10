import SwiftUI

enum SettingsSection: String, CaseIterable, Identifiable {
    case general, usage, agents, proxy
    var id: Self { self }
    var symbol: String {
        switch self { case .general: "gearshape"; case .usage: "chart.bar"; case .agents: "square.grid.2x2"; case .proxy: "network" }
    }
    func title(_ copy: AppCopy) -> String {
        switch self {
        case .general: copy.text("通用", "General")
        case .usage: copy.text("用量模块", "Usage")
        case .agents: copy.text("Agent 接入", "Agents")
        case .proxy: copy.text("网络代理", "Network proxy")
        }
    }
}
@MainActor
final class SettingsNavigation: ObservableObject {
    @Published var selection: SettingsSection = .general
}

struct SettingsShellView: View {
    @ObservedObject var prefs: AppPreferences
    @ObservedObject var login: LoginItemController
    @ObservedObject var navigation: SettingsNavigation
    let dashboard: QuotaDashboardModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var hovered: SettingsSection?

    private var resolvedColorScheme: ColorScheme { prefs.appearanceMode.forcedColorScheme ?? colorScheme }
    private var theme: QuotaTheme {
        QuotaTheme(colorScheme: resolvedColorScheme, reduceTransparency: reduceTransparency,
                   increasedContrast: contrast == .increased)
    }

    var body: some View {
        Group {
            if #available(macOS 26, *), !reduceTransparency {
                GlassEffectContainer(spacing: 12) { surface }
            } else {
                surface
            }
        }
        .environment(\.colorScheme, resolvedColorScheme)
        .environment(\.islandGlassColorScheme, resolvedColorScheme)
        .environment(\.locale, Locale(identifier: prefs.resolvedLanguage.localeIdentifier))
        .frame(minWidth: 600, minHeight: 440)
        .ignoresSafeArea(.container, edges: .top)
    }

    private var surface: some View {
        HStack(spacing: 0) {
            VStack(spacing: 4) {
                ForEach(SettingsSection.allCases) { section in
                    let selected = navigation.selection == section
                    let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
                    Button { navigation.selection = section } label: {
                        HStack(spacing: 8) {
                            Image(systemName: section.symbol).frame(width: 18)
                                .foregroundStyle(selected ? theme.primaryText : theme.secondaryText)
                            Text(section.title(prefs.copy)).foregroundStyle(theme.primaryText)
                        }
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                        .background {
                            shape.fill(selected ? theme.settingsSidebarSelectionFill : (hovered == section ? theme.settingsSidebarHoverFill : .clear))
                                .shadow(color: selected && !theme.isDark ? .black.opacity(0.06) : .clear, radius: 2, y: 1)
                        }
                        .overlay {
                            if selected { shape.strokeBorder(theme.settingsSidebarSelectionStroke, lineWidth: 0.5).allowsHitTesting(false) }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .onHover { inside in hovered = inside ? section : (hovered == section ? nil : hovered) }
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
                Spacer()
            }
            .padding(.horizontal, 10).padding(.top, 44).frame(width: 152)
            .background(theme.settingsSidebarTint)
            .overlay(alignment: .trailing) {
                Rectangle().fill(theme.settingsSidebarDivider).frame(width: 0.5).allowsHitTesting(false)
            }
            SettingsPageContainer(title: navigation.selection.title(prefs.copy)) {
                switch navigation.selection {
                case .general: SettingsGeneralPage(dashboard: dashboard, prefs: prefs, login: login)
                case .usage: SettingsUsagePage(prefs: prefs)
                case .agents: SettingsAgentsPage(dashboard: dashboard, prefs: prefs)
                case .proxy: SettingsProxyPage(prefs: prefs, store: dashboard.codexStore)
                }
            }.id(navigation.selection)
        }
        .modifier(QuotaGlassBackdrop(shape: Rectangle(), tint: theme.settingsGlassTint, solidBackground: theme.settingsSolidBackground))
    }
}

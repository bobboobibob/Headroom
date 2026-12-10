import SwiftUI
import HeadroomCore

@MainActor
final class PanelPresentation: ObservableObject {
    @Published var reset = false
    @Published var maxHeight: CGFloat = 680
    @Published var width: CGFloat = 520
}

struct QuotaPanelRootView: View {
    @ObservedObject var dashboard: QuotaDashboardModel
    @ObservedObject var panel: PanelPresentation
    @ObservedObject var codex: CodexStatusStore
    let openSettings: () -> Void
    let resize: (CGFloat) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    private var resolvedColorScheme: ColorScheme { prefs.appearanceMode.forcedColorScheme ?? colorScheme }
    private var theme: QuotaTheme {
        QuotaTheme(colorScheme: resolvedColorScheme, reduceTransparency: reduceTransparency,
                   increasedContrast: contrast == .increased)
    }
    @State private var usageHeight: CGFloat = 510
    @State private var resetHeight: CGFloat = 420
    @State private var serial: UInt64 = 0
    @State private var flying = false
    @State private var retainedReset = false
    private var prefs: AppPreferences { dashboard.preferences }
    private var copy: AppCopy { prefs.copy }
    private var height: CGFloat { min(panel.maxHeight, panel.reset ? resetHeight + 44 : usageHeight) }
    private var provider: QuotaProviderID { dashboard.selectedProvider ?? .codex }
    private var utilities: IslandUtilityActions {
        .init(refreshing: dashboard.loading.contains(provider), copy: copy, refresh: dashboard.refreshSelected)
    }
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 24, style: .continuous) }

    private var surface: some View {
        contents.modifier(QuotaGlassBackdrop(shape: shape, tint: theme.panelGlassTint, solidBackground: theme.panelSolidBackground))
    }

    var body: some View {
        Group {
            if #available(macOS 26, *), !reduceTransparency {
                GlassEffectContainer(spacing: 12) {
                    surface
                }
            } else { surface }
        }
        .frame(width: panel.width, height: height, alignment: .top)
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(theme.panelBorder, lineWidth: 0.5).allowsHitTesting(false)
            if !theme.isDark && !reduceTransparency {
                shape.inset(by: 0.5).strokeBorder(theme.panelInnerTopHighlight, lineWidth: 0.5)
                    .mask(LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .center))
                    .allowsHitTesting(false)
            }
        }
        .environment(\.appLanguage, prefs.resolvedLanguage)
        .environment(\.colorScheme, resolvedColorScheme)
        .environment(\.islandGlassColorScheme, resolvedColorScheme)
        .onChange(of: height, initial: true) { _, value in resize(value) }
        .onChange(of: panel.reset) { _, newValue in
            serial &+= 1
            flying = !reduceMotion && retainedReset
            if !newValue {
                codex.resetController.cancelConfirmation()
                if !flying { retainedReset = false }
            }
        }
        .onChange(of: dashboard.selectedProvider) { _, _ in clearReset() }
        .onChange(of: prefs.privacyMode) { _, privacy in if privacy { clearReset() } }
        .task(id: serial) {
            guard flying else { return }
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
            finish(serial)
        }
    }
    private func clearReset() {
        panel.reset = false
        retainedReset = false
        flying = false
        codex.resetController.cancelConfirmation()
    }
    private func finish(_ value: UInt64) {
        guard value == serial else { return }
        flying = false
        retainedReset = panel.reset
    }

    private var contents: some View {
        VStack(spacing: 0) {
            if panel.reset {
                HStack {
                    Button { panel.reset = false } label: {
                        Label(copy.text("返回额度", "Back to usage"), systemImage: "chevron.left")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(theme.primaryText)
                    Spacer()
                    PanelSettingsButton(copy: copy, action: openSettings)
                }
                .padding(.horizontal, IslandBoardLayout.listInset).frame(height: 44)
            }
            pages
        }
    }

    private var pages: some View {
        let maxPage = panel.maxHeight - 44
        let data = IslandResetPageData(snapshot: provider == .claudeCode ? dashboard.claude?.presentation : codex.islandUsage.snapshot)
        return ZStack(alignment: .top) {
            IslandUsageBento(snapshot: codex.islandUsage.snapshot, usageState: codex.islandUsage.state,
                english: prefs.resolvedLanguage == .english, contentWidth: panel.width - 56,
                options: .init(preferences: prefs), privacy: prefs.privacyMode, playbackEnabled: !reduceMotion && !panel.reset && !flying,
                hidesTicket: flying, onReset: { retainedReset = true; panel.reset = true }, utilities: utilities,
                onOpenSettings: openSettings, maximumHeight: panel.maxHeight, onHeightChange: { usageHeight = $0 }, claudeUsage: dashboard.claude,
                antigravityUsage: dashboard.antigravity ?? AntigravityUsage(), agentQuotas: dashboard.external, provider: $dashboard.selectedProvider)
                .frame(height: min(usageHeight, panel.maxHeight), alignment: .top)
                .opacity(panel.reset ? 0 : 1).allowsHitTesting(!panel.reset).accessibilityHidden(panel.reset)
            if panel.reset || retainedReset {
                IslandResetPage(data: data, usageState: codex.islandUsage.state, english: prefs.resolvedLanguage == .english,
                    playbackEnabled: !reduceMotion && panel.reset && !flying, hidesTicket: flying, utilities: utilities,
                    maximumHeight: maxPage, onHeightChange: { resetHeight = $0 }, provider: provider,
                    resetController: codex.resetController, isPresented: panel.reset && !flying)
                    .frame(height: min(resetHeight, maxPage), alignment: .top)
                    .opacity(panel.reset ? 1 : 0).allowsHitTesting(panel.reset).accessibilityHidden(!panel.reset)
            }
        }
        .overlayPreferenceValue(IslandResetTicketAnchors.self) { anchors in
            GeometryReader { proxy in
                let target = anchors[.reset].map { proxy[$0] } ?? .zero
                IslandResetTicketFlightView(serial: serial, toReset: panel.reset, active: flying,
                    source: anchors[.usage].map { proxy[$0] } ?? .zero, destination: target,
                    reduceMotion: reduceMotion, provider: provider, isEmpty: data.creditAvailability == .empty,
                    onCompletion: finish)
                if panel.reset && provider == .codex {
                    IslandResetDustOverlay(controller: codex.resetController, cardRect: target,
                        playbackEnabled: !flying && !reduceMotion, reduceMotion: reduceMotion)
                }
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

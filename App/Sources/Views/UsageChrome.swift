import AppKit
import Combine
import SwiftUI
import HeadroomCore
enum IslandBoardLayout {
    static let listInset: CGFloat = 28
    static let pageScrollerTrailingInset: CGFloat = 18
}
enum IslandChromeMetrics {
    static let horizontalInset: CGFloat = 28
    static let labelInset: CGFloat = 8
    static let buttonSize: CGFloat = 24
    static let fontSize: CGFloat = 12
    static let iconFont = Font.system(size: 11, weight: .semibold)
    static let quotaRingDiameter: CGFloat = 12
    static let quotaRingLineWidth: CGFloat = 2
    static let quotaRingLeadingInset = (buttonSize - quotaRingDiameter) / 2
    static let bottomInset: CGFloat = 12
    static let footerHeight = buttonSize + bottomInset
    static let font = Font.system(size: fontSize, weight: .medium)
    static let navigationFont = Font.system(size: fontSize, weight: .regular)
    static let providerIconDiameter: CGFloat = 16
    static let providerLeadingInset = (buttonSize - providerIconDiameter) / 2
    static let providerTrailingInset: CGFloat = 12
}

private struct IslandGlassActiveKey: EnvironmentKey {
    static let defaultValue = true
}
private struct IslandLiquidGlassEnabledKey: EnvironmentKey {
    static let defaultValue = true
}
private struct IslandGlassColorSchemeKey: EnvironmentKey {
    static let defaultValue: ColorScheme? = nil
}
extension EnvironmentValues {
    var islandGlassColorScheme: ColorScheme {
        get { self[IslandGlassColorSchemeKey.self] ?? colorScheme }
        set { self[IslandGlassColorSchemeKey.self] = newValue }
    }
    var islandLiquidGlassEnabled: Bool {
        get { self[IslandLiquidGlassEnabledKey.self] }
        set { self[IslandLiquidGlassEnabledKey.self] = newValue }
    }
    var islandGlassActive: Bool {
        get { self[IslandGlassActiveKey.self] }
        set { self[IslandGlassActiveKey.self] = newValue }
    }
}
struct IslandGlassColorScheme: ViewModifier {
    @Environment(\.islandGlassColorScheme) private var scheme
    func body(content: Content) -> some View { content.environment(\.colorScheme, scheme) }
}

/// Explicit foreground for nonactivating panels; the scoped appearance is still
/// resolved from the system, but foreground brightness never depends on focus.
struct IslandGlassForeground: ViewModifier {
    @Environment(\.islandGlassColorScheme) private var scheme
    func body(content: Content) -> some View {
        content.foregroundStyle((scheme == .light ? Color.black : .white).opacity(0.86))
    }
}

// Shared native material: static styling, system batching, no per-frame work.
// Applied to cards and controls; chart cells and task archive icons stay plain.
struct IslandGlassSurface<Outline: InsettableShape>: ViewModifier {
    let outline: Outline
    var tintOverride: Color?
    var solidOverride: Color?
    @Environment(\.quotaTheme) private var theme
    private var tint: Color { tintOverride ?? theme.utilityTint(clearSurface: false) }
    private var solidTint: Color { solidOverride ?? theme.utilitySolidTint }
    var clearSurface = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.islandGlassActive) private var active
    @Environment(\.islandLiquidGlassEnabled) private var liquidGlassEnabled
    @Environment(\.self) private var environment
    private var usesSolidFill: Bool { reduceTransparency || !liquidGlassEnabled }
    private var separatesDarkTint: Bool {
        guard #available(macOS 27.0, *) else { return false }
        let color = tint.resolve(in: environment)
        // macOS 27 composites near-black native tints as an opaque-looking
        // material. Keep light controls and semantic accent tints unchanged.
        return color.opacity > 0 && max(color.red, color.green, color.blue) <= 0.2
    }
    @available(macOS 26.0, *)
    private var material: Glass {
        guard active && !usesSolidFill else { return .identity }
        let glass: Glass = clearSurface ? .clear : .regular
        // Clear glass avoids regular's pale backing under our separate dark
        // fill. The fill supplies the charcoal tone and limited backdrop color.
        return separatesDarkTint ? .clear : glass.tint(tint)
    }
    @ViewBuilder func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            // Keep the content/anchor identity when a page becomes hidden.
            // Identity disables the material without replacing the card subtree.
            content
                .background {
                    if active && !usesSolidFill && separatesDarkTint {
                        // Retain the original fill strength, independently of
                        // native tint compositing, without dimming text/icons.
                        outline.fill(tint).allowsHitTesting(false)
                    }
                }
                .glassEffect(material, in: outline)
                .background {
                    if active && usesSolidFill { outline.fill(solidTint) }
                }
                .overlay {
                    if active && usesSolidFill {
                        outline.strokeBorder(theme.ink.opacity(reduceTransparency || theme.increasedContrast ? 0.30 : 0.12), lineWidth: 0.5).allowsHitTesting(false)
                    }
                }
        } else {
            content.background {
                if active {
                    if usesSolidFill { outline.fill(solidTint) }
                    else if clearSurface { outline.fill(.ultraThinMaterial) }
                    else { outline.fill(.regularMaterial).overlay(outline.fill(solidTint.opacity(0.85))) }
                }
            }
            .overlay {
                if active {
                    outline.strokeBorder(theme.ink.opacity(reduceTransparency || theme.increasedContrast ? 0.30 : 0.24), lineWidth: 0.5)
                        .allowsHitTesting(false)
                }
            }
        }
    }
}

extension View {
    func islandGlass<Outline: InsettableShape>(_ outline: Outline, tint: Color? = nil, solidTint: Color? = nil, clearSurface: Bool = false) -> some View {
        modifier(IslandGlassSurface(outline: outline, tintOverride: tint, solidOverride: solidTint, clearSurface: clearSurface))
    }
}

private struct IslandCardSurface<Outline: InsettableShape>: ViewModifier {
    let outline: Outline
    let fill: Color
    let solid: Color
    let topHighlight: Double
    let glassBacking: Bool
    @Environment(\.quotaTheme) private var theme
    @Environment(\.islandGlassActive) private var active
    @Environment(\.islandLiquidGlassEnabled) private var liquid
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        // Avoid nesting a second .regular glass card inside a light glass panel,
        // which adds macOS's heavy elevated glass drop shadow even at rest.
        let showGlass = active && glassBacking && liquid && !reduceTransparency && theme.isDark
        content.background {
            if showGlass {
                // The translucent wash belongs to the backdrop. Metal and text draw above it.
                outline.fill(fill.opacity(0.68))
                    .modifier(IslandNativeBackdropMaterial(shape: outline))
                    .allowsHitTesting(false)
            } else if active {
                outline.fill(liquid && !reduceTransparency ? fill : solid)
            }
        }
        .overlay {
            if active && (!showGlass || contrast == .increased) {
                let strong = contrast == .increased
                outline.strokeBorder(LinearGradient(
                    colors: [theme.ink.opacity(strong ? 0.30 : (theme.isDark ? topHighlight : max(0.055, topHighlight * 0.30))),
                             theme.ink.opacity(strong ? 0.30 : (theme.isDark ? 0.05 : 0.03))],
                    startPoint: .top, endPoint: .bottom), lineWidth: 0.5)
                    .allowsHitTesting(false)
            }
        }
    }
}

extension View {
    func islandCardSurface<Outline: InsettableShape>(_ outline: Outline, fill: Color,
                                                     solid: Color, topHighlight: Double = 0.12,
                                                     glassBacking: Bool = false) -> some View {
        modifier(IslandCardSurface(outline: outline, fill: fill, solid: solid,
                                   topHighlight: topHighlight, glassBacking: glassBacking))
    }

}

// Center fitting titles on the island, but let overflowing titles use the
struct IslandChromeFooter<Leading: View, Trailing: View>: View {
    @Environment(\.islandGlassColorScheme) private var scheme
    let leading: Leading
    let trailing: Trailing
    init(@ViewBuilder leading: () -> Leading, @ViewBuilder trailing: () -> Trailing) {
        self.leading = leading(); self.trailing = trailing()
    }
    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            leading.padding(.leading, IslandChromeMetrics.labelInset)
            Spacer(minLength: 8)
            trailing
        }.font(IslandChromeMetrics.font)
            .foregroundStyle((scheme == .light ? Color.black : .white).opacity(0.86))
            .frame(height: IslandChromeMetrics.buttonSize)
            .padding(.horizontal, IslandChromeMetrics.horizontalInset)
            .padding(.bottom, IslandChromeMetrics.bottomInset)
            .modifier(IslandGlassColorScheme())
    }
}

// Keep the toolbar reachable when restored cards exceed the display height.
struct IslandPageLayout<Header: View, Content: View, Footer: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let maximumHeight: CGFloat?
    let onHeightChange: (CGFloat) -> Void
    let verticalEdgeFadeHeight: CGFloat
    let fixedHeaderHeight: CGFloat?
    let contentID: AnyHashable
    let header: Header
    let content: Content
    let footer: Footer
    @State private var measuredHeaderHeight: CGFloat = 0
    @State private var contentHeight: CGFloat = 400
    @State private var measuredContentID: AnyHashable?
    @State private var committedScrollHeight: CGFloat = 400

    init(maximumHeight: CGFloat?, onHeightChange: @escaping (CGFloat) -> Void,
         verticalEdgeFadeHeight: CGFloat = 0,
         fixedHeaderHeight: CGFloat? = nil,
         contentID: AnyHashable = AnyHashable(0),
         @ViewBuilder header: () -> Header,
         @ViewBuilder content: () -> Content,
         @ViewBuilder footer: () -> Footer) {
        self.maximumHeight = maximumHeight
        self.onHeightChange = onHeightChange
        self.verticalEdgeFadeHeight = verticalEdgeFadeHeight
        self.fixedHeaderHeight = fixedHeaderHeight
        self.contentID = contentID
        self.header = header()
        self.content = content()
        self.footer = footer()
    }

    init(maximumHeight: CGFloat?, onHeightChange: @escaping (CGFloat) -> Void,
         verticalEdgeFadeHeight: CGFloat = 0,
         contentID: AnyHashable = AnyHashable(0),
         @ViewBuilder content: () -> Content,
         @ViewBuilder footer: () -> Footer) where Header == EmptyView {
        self.maximumHeight = maximumHeight
        self.onHeightChange = onHeightChange
        self.verticalEdgeFadeHeight = verticalEdgeFadeHeight
        self.fixedHeaderHeight = 0
        self.contentID = contentID
        self.header = EmptyView()
        self.content = content()
        self.footer = footer()
    }

    private var resolvedHeaderHeight: CGFloat {
        if Header.self == EmptyView.self { return 0 }
        return fixedHeaderHeight ?? measuredHeaderHeight
    }

    private func resolvedScrollHeight(for rawContentHeight: CGFloat) -> CGFloat {
        guard let maximumHeight else { return rawContentHeight }
        let maxScrollHeight = max(0, maximumHeight - resolvedHeaderHeight - IslandChromeMetrics.footerHeight - 10)
        return min(rawContentHeight, maxScrollHeight)
    }

    private var activeScrollHeight: CGFloat {
        // Retain the previous viewport until the new content is measured, within
        // the current page's budget even on the first layout after a switch.
        resolvedScrollHeight(for: measuredContentID == contentID ? contentHeight : committedScrollHeight)
    }

    private func commitHeight(for rawContentHeight: CGFloat) {
        let scrollHeight = resolvedScrollHeight(for: rawContentHeight)
        committedScrollHeight = scrollHeight
        onHeightChange(ceil(resolvedHeaderHeight + scrollHeight + IslandChromeMetrics.footerHeight + 10))
    }

    private var measuredHeader: some View {
        header.fixedSize(horizontal: false, vertical: true)
            .background { GeometryReader { proxy in
                Color.clear.preference(key: IslandPageHeaderHeightKey.self, value: proxy.size.height)
            } }
            .onPreferenceChange(IslandPageHeaderHeightKey.self) {
                if fixedHeaderHeight == nil, $0.isFinite, $0 >= 0 {
                    measuredHeaderHeight = ceil($0)
                    if measuredContentID == contentID {
                        commitHeight(for: contentHeight)
                    }
                }
            }
    }

    private var measuredContent: some View {
        content.fixedSize(horizontal: false, vertical: true)
            .background { GeometryReader { proxy in
                Color.clear.preference(
                    key: IslandPageContentHeightKey.self,
                    value: IslandPageMeasuredContent(id: contentID, height: proxy.size.height)
                )
            } }
            .onPreferenceChange(IslandPageContentHeightKey.self) { measured in
                guard let measured, measured.id == contentID, measured.height.isFinite, measured.height > 0 else { return }
                let height = ceil(measured.height)
                contentHeight = height
                measuredContentID = measured.id
                commitHeight(for: height)
            }
    }

    var body: some View {
        VStack(spacing: 0) {
            if Header.self != EmptyView.self {
                if fixedHeaderHeight != nil { header.fixedSize(horizontal: false, vertical: true) }
                else { measuredHeader }
            }
            if maximumHeight != nil {
                QuotaViewVerticalScrollView(
                    darkSurface: colorScheme == .dark,
                    trailingInset: IslandBoardLayout.pageScrollerTrailingInset,
                    topInset: 6,
                    bottomInset: 6,
                    edgeFadeHeight: verticalEdgeFadeHeight
                ) {
                    measuredContent
                }
                .frame(height: activeScrollHeight)
            } else { measuredContent }
            footer
                .padding(.top, 10)
        }.fixedSize(horizontal: false, vertical: true)
            .onChange(of: maximumHeight) { _, _ in
                if measuredContentID == contentID {
                    commitHeight(for: contentHeight)
                }
            }
    }
}

private struct IslandPageHeaderHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

enum QuotaViewScrollerMetrics {
    static let restingThickness: CGFloat = 6
    static let activeThickness: CGFloat = 7
    static let minimumThumbLength: CGFloat = 36
    static let verticalHitWidth: CGFloat = 14

    static func trackColor(darkSurface: Bool, active: Bool) -> Color {
        darkSurface
            ? Color.white.opacity(active ? 0.16 : 0.10)
            : Color.primary.opacity(active ? 0.14 : 0.08)
    }

    static func thumbColor(darkSurface: Bool, dragging: Bool, hovered: Bool) -> Color {
        if darkSurface {
            return Color.white.opacity(dragging ? 0.72 : hovered ? 0.56 : 0.40)
        }
        return Color.primary.opacity(dragging ? 0.54 : hovered ? 0.42 : 0.30)
    }
}

@MainActor
final class QuotaViewVerticalScrollState: ObservableObject {
    @Published private(set) var offset: CGFloat = 0
    @Published private(set) var maxOffset: CGFloat = 0
    @Published private(set) var viewportHeight: CGFloat = 0
    @Published private(set) var contentHeight: CGFloat = 0
    @Published private(set) var isLiveScrolling = false
    weak var scrollView: NSScrollView?
    private var hideTask: Task<Void, Never>?

    var overflows: Bool { maxOffset > 0.5 }

    func sync(offset: CGFloat, viewportHeight: CGFloat, contentHeight: CGFloat) {
        let clampedViewport = max(0, viewportHeight)
        let clampedContent = max(clampedViewport, contentHeight)
        let clampedMax = max(0, clampedContent - clampedViewport)
        let clampedOffset = min(clampedMax, max(0, offset))
        if abs(self.offset - clampedOffset) > 0.5 { self.offset = clampedOffset }
        if abs(self.maxOffset - clampedMax) > 0.5 { self.maxOffset = clampedMax }
        if abs(self.viewportHeight - clampedViewport) > 0.5 { self.viewportHeight = clampedViewport }
        if abs(self.contentHeight - clampedContent) > 0.5 { self.contentHeight = clampedContent }
    }

    func markLiveScrollActive() {
        hideTask?.cancel()
        if !isLiveScrolling { isLiveScrolling = true }
    }

    func scheduleLiveScrollEnd() {
        hideTask?.cancel()
        hideTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 900_000_000)
            guard !Task.isCancelled else { return }
            self?.isLiveScrolling = false
        }
    }

    func scroll(toFraction fraction: CGFloat) {
        guard let scrollView, maxOffset > 0 else { return }
        let clamped = min(1, max(0, fraction))
        let isFlipped = scrollView.documentView?.isFlipped ?? true
        let targetY = isFlipped ? (clamped * maxOffset) : ((1 - clamped) * maxOffset)
        let origin = NSPoint(x: scrollView.contentView.bounds.origin.x, y: targetY)
        scrollView.contentView.scroll(to: origin)
        scrollView.reflectScrolledClipView(scrollView.contentView)
        let logicalOffset = clamped * maxOffset
        if abs(self.offset - logicalOffset) > 0.5 { self.offset = logicalOffset }
    }

    deinit {
        hideTask?.cancel()
    }
}

struct QuotaViewVerticalScrollObserver: NSViewRepresentable {
    let state: QuotaViewVerticalScrollState

    final class Probe: NSView {
        weak var state: QuotaViewVerticalScrollState?
        private weak var scroll: NSScrollView?
        private var syncPending = false
        private var observers: [NSObjectProtocol] = []

        override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); attach() }
        override func viewDidMoveToSuperview() { super.viewDidMoveToSuperview(); attach() }
        override func layout() {
            super.layout()
            attach()
            scheduleSync()
        }

        func attach() {
            guard let found = enclosingScrollView else { return }
            if found === scroll {
                state?.scrollView = found
                if found.hasVerticalScroller { found.hasVerticalScroller = false }
                if found.hasHorizontalScroller { found.hasHorizontalScroller = false }
                return
            }
            detach()
            scroll = found
            found.hasVerticalScroller = false
            found.hasHorizontalScroller = false
            found.contentView.postsBoundsChangedNotifications = true
            found.contentView.postsFrameChangedNotifications = true
            found.documentView?.postsFrameChangedNotifications = true
            state?.scrollView = found

            let center = NotificationCenter.default
            observers.append(center.addObserver(
                forName: NSView.boundsDidChangeNotification,
                object: found.contentView,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.scheduleSync() }
            })
            observers.append(center.addObserver(
                forName: NSView.frameDidChangeNotification,
                object: found.contentView,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.scheduleSync() }
            })
            if let documentView = found.documentView {
                observers.append(center.addObserver(
                    forName: NSView.frameDidChangeNotification,
                    object: documentView,
                    queue: .main
                ) { [weak self] _ in
                    MainActor.assumeIsolated { self?.scheduleSync() }
                })
            }
            observers.append(center.addObserver(
                forName: NSScrollView.willStartLiveScrollNotification,
                object: found,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in self?.state?.markLiveScrollActive() }
            })
            observers.append(center.addObserver(
                forName: NSScrollView.didLiveScrollNotification,
                object: found,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.state?.markLiveScrollActive()
                    self?.syncNow()
                }
            })
            observers.append(center.addObserver(
                forName: NSScrollView.didEndLiveScrollNotification,
                object: found,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.syncNow()
                    self?.state?.scheduleLiveScrollEnd()
                }
            })
            scheduleSync()
        }

        func scheduleSync() {
            guard !syncPending else { return }
            syncPending = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                syncPending = false
                syncNow()
            }
        }

        @MainActor
        private func syncNow() {
            guard let scroll else { return }
            let viewportHeight = scroll.contentView.bounds.height
            let contentHeight = scroll.documentView?.bounds.height ?? viewportHeight
            let maxOffset = max(0, contentHeight - viewportHeight)
            let rawY = scroll.contentView.bounds.origin.y
            let isFlipped = scroll.documentView?.isFlipped ?? true
            let logicalOffset = isFlipped ? rawY : (maxOffset - rawY)
            state?.sync(offset: logicalOffset, viewportHeight: viewportHeight, contentHeight: contentHeight)
        }

        func detach() {
            observers.forEach(NotificationCenter.default.removeObserver)
            observers.removeAll()
            if state?.scrollView === scroll { state?.scrollView = nil }
            scroll = nil
        }

        deinit {
            observers.forEach(NotificationCenter.default.removeObserver)
        }
    }

    func makeNSView(context: Context) -> Probe {
        let probe = Probe()
        probe.state = state
        return probe
    }

    func updateNSView(_ view: Probe, context: Context) {
        view.state = state
        view.attach()
        view.scheduleSync()
    }

    static func dismantleNSView(_ view: Probe, coordinator: ()) {
        view.detach()
    }
}

struct QuotaViewOnDemandVerticalScroller: View {
    @ObservedObject var state: QuotaViewVerticalScrollState
    let visible: Bool
    let darkSurface: Bool
    @Binding var isDragging: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scrollerHovered = false
    @State private var dragStartOffset: CGFloat?

    var body: some View {
        GeometryReader { proxy in
            let trackHeight = max(1, proxy.size.height)
            let ratio = min(1, max(0.12, state.viewportHeight / max(1, state.contentHeight)))
            let thumbHeight = min(trackHeight, max(QuotaViewScrollerMetrics.minimumThumbLength, trackHeight * ratio))
            let travel = max(0, trackHeight - thumbHeight)
            let progress = state.maxOffset > 0 ? min(1, max(0, state.offset / state.maxOffset)) : 0
            let thumbY = travel * progress
            let active = isDragging || scrollerHovered
            let barWidth = active ? QuotaViewScrollerMetrics.activeThickness : QuotaViewScrollerMetrics.restingThickness

            ZStack(alignment: .top) {
                Capsule()
                    .fill(QuotaViewScrollerMetrics.trackColor(darkSurface: darkSurface, active: active))
                    .frame(width: barWidth)
                Capsule()
                    .fill(QuotaViewScrollerMetrics.thumbColor(darkSurface: darkSurface, dragging: isDragging, hovered: scrollerHovered))
                    .frame(width: barWidth, height: thumbHeight)
                    .offset(y: thumbY)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            .contentShape(Rectangle())
            .onHover { scrollerHovered = $0 }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard travel > 0, state.maxOffset > 0 else { return }
                        if dragStartOffset == nil {
                            isDragging = true
                            let startY = value.startLocation.y
                            if startY >= thumbY && startY <= thumbY + thumbHeight {
                                dragStartOffset = state.offset
                            } else {
                                let jumped = min(1, max(0, (startY - thumbHeight / 2) / travel))
                                state.scroll(toFraction: jumped)
                                dragStartOffset = jumped * state.maxOffset
                            }
                        }
                        if let base = dragStartOffset {
                            let deltaFraction = value.translation.height / travel
                            let nextFraction = min(1, max(0, base / state.maxOffset + deltaFraction))
                            state.scroll(toFraction: nextFraction)
                        }
                    }
                    .onEnded { _ in
                        dragStartOffset = nil
                        isDragging = false
                    }
            )
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: active)
        }
        .frame(width: QuotaViewScrollerMetrics.verticalHitWidth)
        .opacity(visible ? 1 : 0)
        .allowsHitTesting(visible)
        .animation(reduceMotion ? nil : .easeOut(duration: visible ? 0.16 : 0.30), value: visible)
        .accessibilityHidden(true)
    }
}

struct QuotaViewVerticalScrollView<Content: View>: View {
    let darkSurface: Bool
    var trailingInset: CGFloat = 4
    var topInset: CGFloat = 6
    var bottomInset: CGFloat = 6
    var scrollDisabled: Bool = false
    var edgeFadeHeight: CGFloat = 0
    @ViewBuilder let content: Content
    @StateObject private var scrollState = QuotaViewVerticalScrollState()
    @State private var containerHovered = false
    @State private var draggingScroller = false

    private var edgeFadeMask: some View {
        let maxOffset = scrollState.maxOffset
        let overflows = scrollState.overflows
        let clampedOffset = min(maxOffset, max(0, scrollState.offset))
        let topRemaining = max(0, clampedOffset)
        let bottomRemaining = max(0, maxOffset - clampedOffset)
        let ramp: CGFloat = 18
        let topStrength = overflows && edgeFadeHeight > 0 ? min(1, topRemaining / ramp) : 0
        let bottomStrength = overflows && edgeFadeHeight > 0 ? min(1, bottomRemaining / ramp) : 0
        let f = min(0.22, edgeFadeHeight / max(1, scrollState.viewportHeight))
        return LinearGradient(
            stops: [
                .init(color: .black.opacity(1 - topStrength), location: 0),
                .init(color: .black.opacity(1 - topStrength * 0.78), location: f * 0.34),
                .init(color: .black.opacity(1 - topStrength * 0.36), location: f * 0.68),
                .init(color: .black, location: f),
                .init(color: .black, location: 1 - f),
                .init(color: .black.opacity(1 - bottomStrength * 0.36), location: 1 - f * 0.68),
                .init(color: .black.opacity(1 - bottomStrength * 0.78), location: 1 - f * 0.34),
                .init(color: .black.opacity(1 - bottomStrength), location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    var body: some View {
        ScrollView(.vertical) {
            content
                .background(QuotaViewVerticalScrollObserver(state: scrollState))
        }
        .scrollIndicators(.never)
        .scrollDisabled(scrollDisabled)
        .mask {
            if edgeFadeHeight > 0 {
                edgeFadeMask
            } else {
                Color.black
            }
        }
        .overlay(alignment: .trailing) {
            if scrollState.overflows {
                QuotaViewOnDemandVerticalScroller(
                    state: scrollState,
                    visible: containerHovered || scrollState.isLiveScrolling || draggingScroller,
                    darkSurface: darkSurface,
                    isDragging: $draggingScroller
                )
                .padding(.top, topInset)
                .padding(.bottom, bottomInset)
                .padding(.trailing, trailingInset)
            }
        }
        .onHover { containerHovered = $0 }
        .onDisappear { containerHovered = false; draggingScroller = false }
    }
}
private struct IslandPageMeasuredContent: Equatable {
    let id: AnyHashable
    let height: CGFloat
}
private struct IslandPageContentHeightKey: PreferenceKey {
    static var defaultValue: IslandPageMeasuredContent? = nil
    static func reduce(value: inout IslandPageMeasuredContent?, nextValue: () -> IslandPageMeasuredContent?) {
        if let next = nextValue() { value = next }
    }
}

@MainActor
enum IslandProviderIcon {
    private static var bundle: Bundle {
        AppResources.bundle
    }
    static let image = bundle.url(forResource: "CodexProviderIcon", withExtension: "png").flatMap { NSImage(contentsOf: $0) }
    static let codexMark = bundle.image(forResource: NSImage.Name("CodexProviderMark"))
    static let claudeImage = bundle.image(forResource: NSImage.Name("ClaudeProviderIcon"))
    static let claudeApplicationIcon = bundle.image(forResource: NSImage.Name("ClaudeApplicationIcon"))
    private static let dshBrandMark = bundle.image(forResource: NSImage.Name("DSHProviderMark"))
    private static let kimiApplicationIcon = bundle.image(forResource: NSImage.Name("KimiCodeProviderIcon"))
    private static let antigravityIcon = bundle.image(forResource: NSImage.Name("AntigravityApplicationIcon"))
    static func settingsMark(for provider: IslandAgentProvider) -> NSImage? {
        switch provider {
        case .codex: image
        case .claudeCode: claudeApplicationIcon
        case .dsh: dshBrandMark
        case .kimiCode: kimiApplicationIcon
        case .cursor: bundle.image(forResource: NSImage.Name("CursorProviderMark"))
        case .geminiCLI: bundle.image(forResource: NSImage.Name("GeminiCLIProviderMark"))
        case .antigravity: antigravityIcon
        case .openCode: bundle.image(forResource: NSImage.Name("OpenCodeProviderMark"))
        case .copilotCLI: bundle.image(forResource: NSImage.Name("CopilotCLIProviderMark"))
        case .devinDesktop, .devinCLI: bundle.image(forResource: NSImage.Name("DevinProviderMark"))
        }
    }
    static let dshImage = NSImage(systemSymbolName: "terminal.fill", accessibilityDescription: "DSH")
    static let kimiImage = NSImage(systemSymbolName: "k.circle.fill", accessibilityDescription: "Kimi Code")
    static func image(for provider: IslandAgentProvider) -> NSImage? {
        switch provider { case .codex: image; case .claudeCode: claudeApplicationIcon; case .dsh: dshImage; case .kimiCode: kimiImage
        case .cursor, .geminiCLI, .openCode, .antigravity, .copilotCLI, .devinDesktop, .devinCLI: settingsMark(for: provider)
        }
    }
    static func usageMark(for provider: IslandAgentProvider) -> NSImage? {
        provider == .codex ? codexMark : claudeImage
    }
}

struct PanelSettingsButton: View {
    let copy: AppCopy
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "gearshape").font(IslandChromeMetrics.iconFont)
                .frame(width: IslandChromeMetrics.buttonSize, height: IslandChromeMetrics.buttonSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(IslandUtilityButtonStyle())
        .accessibilityLabel(copy.text("设置", "Settings"))
        .help(copy.text("打开 Headroom 设置", "Open Headroom settings"))
    }
}

struct IslandUtilityActions: View {
    let refreshing: Bool
    let copy: AppCopy
    let refresh: () -> Void

    var body: some View {
        Button(action: refresh) {
            Group {
                if refreshing { ProgressView().controlSize(.mini) }
                else { Image(systemName: "arrow.clockwise").font(IslandChromeMetrics.iconFont) }
            }.frame(width: IslandChromeMetrics.buttonSize, height: IslandChromeMetrics.buttonSize).contentShape(Rectangle())
        }
        .disabled(refreshing)
        .accessibilityLabel(refreshing ? copy.text("刷新中", "Refreshing") : copy.text("刷新用量", "Refresh usage"))
        .help(copy.text("刷新用量", "Refresh usage"))
        .buttonStyle(IslandUtilityButtonStyle())
    }
}

struct IslandUtilityButtonStyle: ButtonStyle {
    var clearSurface = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.quotaTheme) private var theme
    @State private var hovered = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Capsule())
            .foregroundStyle(theme.primaryText)
            .islandGlass(Capsule(), tint: theme.utilityTint(clearSurface: clearSurface),
                         solidTint: theme.utilitySolidTint, clearSurface: clearSurface)
            .overlay {
                if theme.increasedContrast {
                    Capsule().strokeBorder(theme.badgeHairlineBorder, lineWidth: 0.5).allowsHitTesting(false)
                }
            }
            .brightness(configuration.isPressed ? -0.08 : hovered ? 0.05 : 0)
            .opacity(isEnabled ? 1 : 0.4)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: hovered)
            .onHover { hovered = isEnabled && $0 }
            .onChange(of: isEnabled) { _, enabled in if !enabled { hovered = false } }
            .onDisappear { hovered = false }
    }
}

struct IslandNativeBackdropMaterial<Outline: Shape>: ViewModifier {
    var shape: Outline
    var solidTint: Color?
    @Environment(\.quotaTheme) private var theme
    var glassTintOpacity: Double = 0
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.islandLiquidGlassEnabled) private var liquidGlassEnabled

    func body(content: Content) -> some View {
        if reduceTransparency || !liquidGlassEnabled {
            content.background(solidTint ?? theme.noticeSolidTint, in: shape)
        } else if #available(macOS 26.0, *) {
            content
                .background {
                    if glassTintOpacity > 0 {
                        shape.fill(theme.frost.opacity(glassTintOpacity)).allowsHitTesting(false)
                    }
                }
                .glassEffect(theme.isDark ? .clear : .regular, in: shape)
        } else {
            content
                .background(.regularMaterial, in: shape)
                .background {
                    if glassTintOpacity > 0 {
                        shape.fill(theme.frost.opacity(glassTintOpacity)).allowsHitTesting(false)
                    }
                }
        }
    }
}

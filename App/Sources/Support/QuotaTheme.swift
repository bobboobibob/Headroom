import SwiftUI

extension EnvironmentValues {
    var quotaTheme: QuotaTheme {
        QuotaTheme(colorScheme: colorScheme, reduceTransparency: accessibilityReduceTransparency,
                   increasedContrast: colorSchemeContrast == .increased)
    }
}

struct QuotaTheme: Equatable {
    let colorScheme: ColorScheme
    let reduceTransparency: Bool
    let increasedContrast: Bool
    var isDark: Bool { colorScheme == .dark }
    var ink: Color { isDark ? .white : .black }
    var frost: Color { isDark ? .black : .white }

    var panelGlassTint: Color { frost.opacity(isDark ? 0.72 : 0.74) }
    var panelSolidBackground: Color { Color(white: isDark ? 0.09 : 0.96) }
    var panelBorder: Color { ink.opacity(isDark ? (increasedContrast ? 0.36 : 0.18) : (increasedContrast ? 0.28 : 0.07)) }
    var panelInnerTopHighlight: Color { isDark ? .clear : .white.opacity(0.65) }

    var primaryText: Color { isDark ? .white : Color(white: 0.10) }
    var emphasisText: Color { ink.opacity(isDark ? 0.92 : 0.86) }
    var sectionTitle: Color { ink.opacity(isDark ? 0.88 : 0.84) }
    var secondaryText: Color { ink.opacity(increasedContrast ? 0.82 : (isDark ? 0.68 : 0.65)) }
    var captionText: Color { ink.opacity(increasedContrast ? 0.78 : (isDark ? 0.62 : 0.59)) }
    var disabledText: Color { ink.opacity(isDark ? 0.45 : 0.38) }
    var divider: Color { ink.opacity(increasedContrast ? 0.28 : (isDark ? 0.10 : 0.09)) }

    var settingsGlassTint: Color { frost.opacity(isDark ? 0.78 : 0.82) }
    var settingsSolidBackground: Color { Color(white: isDark ? 0.10 : 0.96) }
    var settingsSidebarTint: Color { ink.opacity(isDark ? 0.045 : 0.035) }
    var settingsSidebarDivider: Color { ink.opacity(increasedContrast ? 0.28 : (isDark ? 0.08 : 0.07)) }
    var settingsSidebarSelectionFill: Color { Color.white.opacity(isDark ? 0.15 : 0.82) }
    var settingsSidebarSelectionStroke: Color { ink.opacity(increasedContrast ? 0.34 : (isDark ? 0.14 : 0.09)) }
    var settingsSidebarHoverFill: Color { ink.opacity(isDark ? 0.07 : 0.05) }
    var settingsSectionFill: Color {
        reduceTransparency ? Color(white: isDark ? 0.15 : 1) : Color.white.opacity(isDark ? 0.06 : 0.64)
    }
    var settingsSectionStroke: Color { ink.opacity(increasedContrast ? 0.32 : (isDark ? 0.10 : 0.05)) }

    func cardFill(hovered: Bool) -> Color {
        isDark ? Color(white: hovered ? 0.22 : 0.075).opacity(hovered ? 0.86 : 0.76)
               : Color.white.opacity(hovered ? 0.84 : 0.58)
    }
    func cardSolidFill(hovered: Bool) -> Color {
        Color(white: isDark ? (hovered ? 0.20 : 0.075) : (hovered ? 1 : 0.985))
    }
    func cardStrokeTop(hovered: Bool) -> Color {
        ink.opacity(increasedContrast ? 0.40 : (isDark ? (hovered ? 0.36 : 0.12) : (hovered ? 0.11 : 0.055)))
    }
    func cardStrokeBottom(hovered: Bool) -> Color {
        ink.opacity(increasedContrast ? 0.36 : (isDark ? (hovered ? 0.10 : 0.05) : (hovered ? 0.06 : 0.03)))
    }
    var cardHoverShadow: Color { .black.opacity(isDark ? 0.28 : 0.06) }
    var noticeGlassTint: Color { isDark ? Color(white: 0.075).opacity(0.75) : .white.opacity(0.58) }
    var noticeSolidTint: Color { cardSolidFill(hovered: false) }

    func tabFill(selected: Bool, hovered: Bool, pressed: Bool) -> Color {
        if reduceTransparency {
            if isDark { return Color(white: selected ? (pressed ? 0.18 : 0.22) : (pressed ? 0.20 : hovered ? 0.17 : 0.09)) }
            if selected { return Color(white: pressed ? 0.82 : 0.87) }
            return pressed ? Color(white: 0.88) : hovered ? Color(white: 0.92) : .clear
        }
        if isDark {
            return selected
                ? .white.opacity(pressed ? 0.18 : 0.22)
                : .white.opacity(pressed ? 0.20 : hovered ? 0.16 : 0.07)
        }
        if selected { return .black.opacity(pressed ? 0.14 : 0.10) }
        return pressed ? .black.opacity(0.08) : hovered ? .black.opacity(0.045) : .clear
    }
    func tabForeground(selected: Bool, hovered: Bool) -> Color {
        if isDark { return selected || hovered ? primaryText : Color(white: 0.74) }
        return selected ? primaryText : (hovered ? emphasisText : .black.opacity(0.55))
    }
    func tabStroke(selected: Bool) -> Color? {
        increasedContrast ? ink.opacity(selected ? 0.50 : 0.32) : nil
    }
    var badgeHairlineBorder: Color { isDark ? .clear : .black.opacity(increasedContrast ? 0.28 : 0.06) }
    var destructiveFill: Color { Color(red: 0.68, green: 0.10, blue: 0.12) }
    var utilitySolidTint: Color { Color(white: isDark ? 0.14 : 0.90) }
    func utilityTint(clearSurface: Bool) -> Color {
        if isDark { return clearSurface ? .white.opacity(0.04) : .black.opacity(0.28) }
        return .white.opacity(clearSurface ? 0.62 : 0.78)
    }

    var progressTrack: Color { isDark ? Color(white: 0.32) : .black.opacity(0.11) }
    func chartEmptyColor(translucent: Bool) -> Color {
        translucent ? ink.opacity(isDark ? 0.09 : 0.06) : Color(white: isDark ? 0.14 : 0.88)
    }
    func chartCumulativeEmptyColor(translucent: Bool) -> Color {
        translucent ? ink.opacity(isDark ? 0.06 : 0.05) : Color(white: isDark ? 0.11 : 0.90)
    }
    func chartCumulativeFilledColor(translucent: Bool, highlighted: Bool) -> Color {
        if highlighted { return chartHighlightColor }
        return translucent ? ink.opacity(isDark ? 0.66 : 0.60) : Color(white: isDark ? 0.68 : 0.34)
    }
    func chartLevelColor(level: Double, translucent: Bool) -> Color {
        let index = level < 0.25 ? 0 : level < 0.50 ? 1 : level < 0.75 ? 2 : 3
        if increasedContrast {
            return Color(white: (isDark ? [0.54, 0.68, 0.82, 1] : [0.46, 0.32, 0.18, 0.05])[index])
        }
        if translucent {
            return ink.opacity((isDark ? [0.24, 0.44, 0.68, 0.92] : [0.22, 0.42, 0.62, 0.84])[index])
        }
        return Color(white: (isDark ? [0.28, 0.48, 0.70, 0.90] : [0.72, 0.54, 0.36, 0.18])[index])
    }
    // Keep normal bars and cells flat; stroke only hovered/selected marks or Increased Contrast.
    func chartOutline(populated: Bool, highlighted: Bool) -> Color? {
        if highlighted { return chartHighlightColor }
        return increasedContrast && populated ? ink.opacity(isDark ? 0.50 : 0.45) : nil
    }
    var chartHighlightColor: Color { primaryText }
    var progressFillBorder: Color { !isDark && increasedContrast ? .black.opacity(0.32) : .clear }
    var tooltipBackground: Color { isDark ? Color(white: 0.17) : Color(white: 0.99).opacity(reduceTransparency ? 1 : 0.96) }
    var tooltipBorder: Color { isDark ? Color(white: 0.23) : .black.opacity(increasedContrast ? 0.32 : 0.11) }
    var tooltipText: Color { primaryText }
    var tooltipShadow: Color { .black.opacity(isDark ? 0.25 : 0.14) }
}

struct QuotaGlassBackdrop<Outline: InsettableShape>: ViewModifier {
    let shape: Outline
    let tint: Color
    let solidBackground: Color
    @Environment(\.quotaTheme) private var theme

    func body(content: Content) -> some View {
        if theme.reduceTransparency {
            content.background(solidBackground, in: shape)
        } else if #available(macOS 26, *) {
            content.background(tint, in: shape)
                .glassEffect(theme.isDark ? .clear : .regular, in: shape)
                .background {
                    // Keep clear glass highlights while diffusing text in windows behind it.
                    if theme.isDark { shape.fill(.ultraThinMaterial) }
                }
        } else {
            content.background(tint.opacity(0.65), in: shape)
                .background(.regularMaterial, in: shape)
        }
    }
}

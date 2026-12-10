import AppKit
import HeadroomCore

struct MenuBarHitRegion {
    let range: Range<CGFloat>
    let provider: QuotaProviderID
}

struct RenderedStatusBar {
    let image: NSImage
    let regions: [MenuBarHitRegion]
}

@MainActor
enum StatusBarRenderer {
    private static let numberStyle: [NSAttributedString.Key: Any] = [
        .font: NSFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .medium), .foregroundColor: NSColor.black
    ]
    private static let tagStyle: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 9.5, weight: .semibold), .foregroundColor: NSColor.black
    ]

    private static func mark(_ id: QuotaProviderID) -> NSImage? {
        let name: String = switch id {
        case .codex: "CodexProviderMark"
        case .claudeCode: "ClaudeProviderIcon"
        case .antigravity: "AntigravityMenuMark"
        case .kimiCode: "KimiMenuMark"
        case .geminiCLI: "GeminiCLIMenuMark"
        case .openCode: "OpenCodeMenuMark"
        case .dsh: "DSHProviderMark"
        case .copilotCLI: "CopilotCLIProviderMark"
        case .cursor: "CursorProviderMark"
        case .devinDesktop, .devinCLI: "DevinProviderMark"
        }
        return AppResources.bundle.image(forResource: NSImage.Name(name))
            ?? NSImage(named: name)
            ?? NSImage(named: "QuotaViewMenuIcon")
    }

    private static func drawAspectFit(_ image: NSImage?, in box: NSRect) {
        guard let image else { return }
        let size = image.size
        guard size.width > 0, size.height > 0 else { image.draw(in: box); return }
        let scale = min(box.width / size.width, box.height / size.height)
        let w = size.width * scale
        let h = size.height * scale
        let rect = NSRect(x: box.midX - w / 2, y: box.midY - h / 2, width: w, height: h)
        image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1)
    }

    static func render(_ summary: MenuBarSummary) -> RenderedStatusBar {
        let segments = summary.segments
        func needsWarning(_ segment: MenuBarSegment) -> Bool {
            [.warning, .critical, .exhausted].contains(segment.severity)
        }
        guard segments.first?.text != nil else {
            let icon = mark(segments.first?.provider ?? .codex)
            let warning = segments.contains(where: needsWarning)
            let image = NSImage(size: .init(width: 16, height: 22), flipped: false) { _ in
                drawAspectFit(icon, in: NSRect(x: 0, y: 3, width: 16, height: 16))
                if warning { NSColor.black.setFill(); NSBezierPath(ovalIn: NSRect(x: 13, y: 1, width: 3, height: 3)).fill() }
                return true
            }
            image.isTemplate = true
            return .init(image: image, regions: [])
        }

        var x: CGFloat = 0
        var regions: [MenuBarHitRegion] = []
        var draws: [() -> Void] = []
        let gap: CGFloat = 8
        for (index, segment) in segments.enumerated() {
            let start = x
            let icon = mark(segment.provider)
            draws.append { drawAspectFit(icon, in: NSRect(x: start, y: 4, width: 14, height: 14)) }
            x += 17
            func label(_ value: String, style: [NSAttributedString.Key: Any]) {
                let text = value as NSString
                let size = text.size(withAttributes: style)
                let point = NSPoint(x: x, y: (22 - size.height) / 2)
                draws.append { text.draw(at: point, withAttributes: style) }
                x += ceil(size.width)
            }
            if let tag = segment.compactTag { label(tag, style: tagStyle); x += 2 }
            label(segment.text ?? "--", style: numberStyle)
            if needsWarning(segment) { x += 1; label("!", style: tagStyle) }
            let last = index == segments.count - 1
            let lower = index == 0 ? 0 : start - gap / 2
            let upper = last ? x : x + gap / 2
            regions.append(.init(range: lower..<upper, provider: segment.provider))
            if !last { x += gap }
        }
        let drawing = draws
        let image = NSImage(size: .init(width: max(16, x), height: 22), flipped: false) { _ in
            drawing.forEach { $0() }
            return true
        }
        image.isTemplate = true
        return .init(image: image, regions: regions)
    }
}

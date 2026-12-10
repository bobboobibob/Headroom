import AppKit
enum QuotaRiskBand: Equatable {
    case unavailable
    case healthy
    case warning
    case critical
}

struct UsagePalette {
    static let trackOpacity: CGFloat = 0.22

    static func riskBand(
        for remainingPercent: Int?
    ) -> QuotaRiskBand {
        guard let remainingPercent else { return .unavailable }
        switch min(max(remainingPercent, 0), 100) {
        case 50...: return .healthy
        case 20..<50: return .warning
        default: return .critical
        }
    }

    static func color(for remainingPercent: Int?) -> NSColor {
        color(for: remainingPercent, isDark: true)
    }

    static func color(for remainingPercent: Int?, isDark: Bool) -> NSColor {
        let band = riskBand(for: remainingPercent)
        if !isDark {
            switch band {
            case .healthy: return NSColor(srgbRed: 20/255, green: 158/255, blue: 71/255, alpha: 1)
            case .warning: return NSColor(srgbRed: 214/255, green: 115/255, blue: 5/255, alpha: 1)
            case .critical: return NSColor(srgbRed: 214/255, green: 38/255, blue: 38/255, alpha: 1)
            case .unavailable: return NSColor.black.withAlphaComponent(0.22)
            }
        }
        return switch band {
        case .healthy:
            NSColor(
                srgbRed: 0,
                green: 1,
                blue: 17.0 / 255.0,
                alpha: 1
            )
        case .warning:
            NSColor.systemOrange
        case .critical:
            NSColor(
                srgbRed: 1,
                green: 69.0 / 255.0,
                blue: 58.0 / 255.0,
                alpha: 1
            )
        case .unavailable:
            NSColor.white.withAlphaComponent(0.34)
        }
    }
}

enum UsageTokenFormatter {
    static func string(for totalTokens: Int64) -> String {
        let tokens = max(totalTokens, 0)
        if tokens >= 1_000_000_000 {
            return compact(Double(tokens) / 1_000_000_000, suffix: "B")
        }
        if tokens >= 1_000_000 {
            return compact(
                Double(tokens) / 1_000_000,
                suffix: "M"
            )
        }
        if tokens >= 1_000 {
            return compact(Double(tokens) / 1_000, suffix: "K")
        }
        return String(tokens)
    }

    private static func compact(
        _ value: Double,
        suffix: String
    ) -> String {
        let rounded = (value * 10).rounded() / 10
        if rounded.rounded() == rounded {
            return "\(Int64(rounded))\(suffix)"
        }
        return String(
            format: "%.1f%@",
            locale: Locale(identifier: "en_US_POSIX"),
            rounded,
            suffix
        )
    }
}

extension AppCopy {
    func quotaCountdown(until reset: Date?, now: Date) -> String {
        guard let reset else { return "—" }
        let seconds = max(0, reset.timeIntervalSince(now))
        if seconds == 0 { return text("待刷新", "Due") }
        if seconds >= 86_400 { return text("\(Int(seconds / 86_400))天", "\(Int(seconds / 86_400))d") }
        if seconds >= 3_600 { return text("\(Int(seconds / 3_600))时", "\(Int(seconds / 3_600))h") }
        return text("\(max(1, Int(ceil(seconds / 60))))分", "\(max(1, Int(ceil(seconds / 60))))m")
    }

    func resetCountdown(until reset: Date?, now: Date = Date()) -> String {
        guard let reset, reset.timeIntervalSince1970 > 0 else { return "—" }
        let countdown = quotaCountdown(until: reset, now: now)
        if reset.timeIntervalSince(now) <= 0 { return countdown }
        return text("\(countdown)重置", "Resets \(countdown)")
    }

    func detailedResetCountdown(until reset: Date?, now: Date = Date()) -> String {
        guard let reset, reset.timeIntervalSince1970 > 0 else { return "—" }
        let seconds = max(0, reset.timeIntervalSince(now))
        if seconds == 0 { return text("待刷新", "Due") }
        if seconds < 3_600 {
            let minutes = max(1, Int(ceil(seconds / 60)))
            return text("\(minutes)分钟重置", "Resets \(minutes)m")
        }
        let hours = max(1, Int(ceil(seconds / 3_600)))
        let days = hours / 24
        let remainder = hours % 24
        if days > 0 {
            if remainder > 0 {
                return text("\(days)天\(remainder)时重置", "Resets \(days)d \(remainder)h")
            }
            return text("\(days)天重置", "Resets \(days)d")
        }
        return text("\(hours)小时重置", "Resets \(hours)h")
    }
}

public enum OpenAIPlanDisplayName {
    public static func resolve(_ rawValue: String?) -> String? {
        guard let rawValue else {
            return nil
        }

        let normalized = rawValue
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(with: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: "-", with: "_")
            .replacingOccurrences(of: " ", with: "_")

        switch normalized {
        case "free":
            return "Free"
        case "go":
            return "Go"
        case "plus":
            return "Plus"
        case "prolite", "pro_lite", "pro_5x", "pro100", "pro_100":
            return "Pro 100"
        case "pro", "pro_20x", "pro200", "pro_200":
            return "Pro 200"
        case "pro500", "pro_500", "promax", "pro_max", "proplus", "pro_plus":
            return "Pro 500"
        case "team", "self_serve_business_usage_based", "business":
            return "Business"
        case "enterprise_cbp_usage_based", "enterprise":
            return "Enterprise"
        case "edu", "education":
            return "Edu"
        case "api", "api_key":
            return "API Key"
        default:
            return nil
        }
    }
}

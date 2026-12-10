public enum AppAppearanceMode: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case system, light, dark

    public var id: String { rawValue }

    public static func resolve(rawValue: String?) -> Self {
        rawValue.flatMap(Self.init(rawValue:)) ?? .system
    }

    public func displayTitle(chinese: Bool) -> String {
        switch self {
        case .system: chinese ? "跟随系统" : "System"
        case .light: chinese ? "浅色" : "Light"
        case .dark: chinese ? "深色" : "Dark"
        }
    }
}

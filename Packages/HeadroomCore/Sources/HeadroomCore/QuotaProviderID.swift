import Foundation

public enum QuotaProviderID: String, CaseIterable, Codable, Identifiable, Sendable {
    public var id: Self { self }
    case codex, claudeCode, dsh, kimiCode, cursor, geminiCLI, openCode, antigravity, copilotCLI, devinDesktop, devinCLI
    public var usesApplicationArtwork: Bool { [.codex, .claudeCode, .antigravity].contains(self) }
    public var isDevin: Bool { self == .devinDesktop || self == .devinCLI }
    public var displayName: String {
        switch self { case .codex: "Codex"; case .claudeCode: "Claude Code"; case .dsh: "DSH"; case .kimiCode: "Kimi Code"; case .cursor: "Cursor"; case .geminiCLI: "Gemini CLI"; case .antigravity: "Antigravity"; case .openCode: "OpenCode"; case .copilotCLI: "GitHub Copilot CLI"; case .devinDesktop: "Devin Desktop"; case .devinCLI: "Devin CLI" }
    }
}

public extension QuotaProviderID {
    var quotaSource: String? {
        switch self {
        case .dsh: "deepseek"
        case .kimiCode: "kimi"
        case .openCode: "opencodego"
        case .geminiCLI: "gemini"
        case .copilotCLI: "copilot"
        case .cursor: "cursor"
        case .devinCLI, .devinDesktop: "devin"
        default: nil
        }
    }
    var quotaName: String {
        switch self {
        case .openCode: "OpenCode Go"
        case .dsh: "DeepSeek"
        case .devinDesktop, .devinCLI: "Devin"
        default: displayName
        }
    }
}

public struct AgentQuotaReport: Equatable, Sendable {
    public struct Window: Equatable, Sendable {
        public let title: String
        public let remaining: Int
        public let resetsAt: Date?
    }
    public let provider: String
    public let windows: [Window]
    public let balance: String?
    public let updatedAt: Date
}

public enum AgentQuotaState: Equatable, Sendable {
    case loading, unavailable, current(AgentQuotaReport)
    public var report: AgentQuotaReport? {
        if case let .current(value) = self { return value }; return nil
    }
}


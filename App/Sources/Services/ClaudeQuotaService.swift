import Foundation
import HeadroomCore

actor ClaudeQuotaService {
    private let home = FileManager.default.homeDirectoryForCurrentUser
    private let scanner = ClaudeCodeUsageScanner(projectsURL: FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/projects"))
    func read() async -> IslandClaudeUsage? {
        let profile = ClaudeCodeAccountProfile.read(from: home.appendingPathComponent(".claude.json"))
        let limits = ["Library/Application Support/Headroom/claude-rate-limits.json", ".claude/statusline-rate-limits.json"]
            .compactMap { path -> Data? in
                guard let file = try? FileHandle(forReadingFrom: home.appendingPathComponent(path)) else { return nil }
                defer { try? file.close() }
                guard let data = try? file.read(upToCount: 65_537), data.count <= 65_536 else { return nil }
                return data
            }
            .compactMap(ClaudeCodeRateLimits.decode(snapshot:)).max { $0.capturedAt < $1.capturedAt }
        let usage = await scanner.scan()
        return .presentation(rateLimits: limits, usage: usage, profile: profile, statusLineEnabled: limits != nil)
    }
}

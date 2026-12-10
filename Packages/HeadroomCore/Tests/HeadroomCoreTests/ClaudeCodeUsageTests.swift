import Foundation
import Testing
@testable import HeadroomCore

struct ClaudeCodeUsageTests {
    private func line(_ object: [String: Any]) -> Data {
        try! JSONSerialization.data(withJSONObject: object)
    }
    @Test func testUsageScannerDeduplicatesStreamedResponsesAndMarksUnpricedDays() async throws {
        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: temporary) }
        let project = temporary.appendingPathComponent("projects/demo", isDirectory: true)
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        func assistant(_ id: String, model: String, at timestamp: String, tokens: Int) -> String {
            String(decoding: line(["type": "assistant", "requestId": "r-" + id, "timestamp": timestamp,
                "message": ["id": id, "model": model, "content": [], "usage": ["input_tokens": tokens, "output_tokens": 0]]]), as: UTF8.self)
        }
        let first = [assistant("m1", model: "claude-sonnet-5", at: "2026-10-01T10:00:00Z", tokens: 1_000_000),
                     assistant("m1", model: "claude-sonnet-5", at: "2026-10-01T10:00:01Z", tokens: 1_000_000),
                     assistant("m2", model: "mystery-model", at: "2026-10-02T10:00:00Z", tokens: 5)].joined(separator: "\n") + "\n"
        try Data(first.utf8).write(to: project.appendingPathComponent("a.jsonl"))
        // A resumed session copies an earlier response into another file.
        try Data((assistant("m1", model: "claude-sonnet-5", at: "2026-10-01T10:00:00Z", tokens: 1_000_000) + "\n").utf8)
            .write(to: project.appendingPathComponent("b.jsonl"))
        var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(secondsFromGMT: 0)!
        let scanner = ClaudeCodeUsageScanner(projectsURL: temporary.appendingPathComponent("projects"))
        let summary = await scanner.scan()
        #expect(summary.lifetimeTokens == 1_000_005)
        #expect(summary.complete)
        #expect(summary.days.count == 2)
        #expect(abs((summary.days.first?.estimatedCost ?? -1) - 2) < 0.0001)
        #expect(summary.days.last?.estimatedCost == nil)
        for day in summary.days { #expect(utc.startOfDay(for: day.date) == day.date) }

        let handle = try FileHandle(forWritingTo: project.appendingPathComponent("b.jsonl")); try handle.seekToEnd()
        try handle.write(contentsOf: Data((assistant("m3", model: "claude-sonnet-5", at: "2026-10-01T11:00:00Z", tokens: 10) + "\n").utf8))
        try handle.close()
        let incremental = await scanner.scan()
        #expect(incremental.lifetimeTokens == 1_000_015)
    }


    @Test func cachedQuotaIsScopedToAccount() throws {
        func read(account: String) throws -> ClaudeCodeAccountProfile {
            let json: [String: Any] = ["oauthAccount": ["accountUuid": "current"],
                "cachedUsageUtilization": ["fetchedAtMs": 1_800_000_000_000, "accountUuid": account,
                    "utilization": ["five_hour": ["utilization": 24]]]]
            return try #require(ClaudeCodeAccountProfile.decode(JSONSerialization.data(withJSONObject: json)))
        }
        #expect(try read(account: "current").cachedRateLimits?.fiveHour?.remainingPercent == 76)
        #expect(try read(account: "previous").cachedRateLimits == nil)
    }
}

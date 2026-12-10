import Foundation
import Testing
@testable import HeadroomCore

struct NativeQuotaResponseTests {
    @Test func testNativeQuotaSourcesUseAccountEndpointsAndMeasuredValues() async throws {
        typealias Object = [String: Any]
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let directory = home.appendingPathComponent(".gemini")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: home) }
        try JSONSerialization.data(withJSONObject: ["access_token": "fixture"]).write(to: directory.appendingPathComponent("oauth_creds.json"))
        let cases: [(QuotaProviderID, String, Object, [Int])] = [
            (.dsh, "api.deepseek.com/user/balance", ["balance_infos": [["currency": "CNY", "total_balance": "1.23"]]], []),
            (.kimiCode, "api.kimi.com/coding/v1/usages", ["usages": ["limit_5h": ["used_ratio": 0], "limit_7d": ["used_ratio": 1]]], [100, 0]),
            (.openCode, "opencode.ai/zen/go/v1/usage", ["usage": ["rolling": ["usagePercent": 1], "monthly": ["usedMicroCents": 37, "limitMicroCents": 100]]], [99, 63]),
            (.copilotCLI, "api.github.com/copilot_internal/user", ["quota_snapshots": ["chat": ["entitlement": 80, "remaining": 20]]], [25]),
            (.cursor, "cursor.com/api/usage-summary", ["individualUsage": ["plan": ["totalPercentUsed": 42]]], [58]),
            (.geminiCLI, "cloudcode-pa.googleapis.com/v1internal:retrieveUserQuota", ["buckets": [["modelId": "gemini-pro", "remainingFraction": 0.5]]], [50]),
            (.devinDesktop, "app.devin.ai/api/org/test-org/billing/quota/usage", ["daily_percentage": 0.3, "weekly_percentage": 1], [70, 99])
        ]
        for (provider, endpoint, json, expected) in cases {
            let fixture = try JSONSerialization.data(withJSONObject: json)
            let client = NativeQuotaClient(home: home, environment: [:], load: { request in
                let url = try #require(request.url)
                #expect(url.scheme == "https")
                if url.path.hasSuffix("loadCodeAssist") {
                    return try JSONSerialization.data(withJSONObject: ["cloudaicompanionProject": "fixture-project"])
                }
                if provider == .cursor, url.path != "/api/usage-summary" { throw URLError(.resourceUnavailable) }
                #expect((url.host ?? "") + url.path == endpoint)
                if provider == .geminiCLI {
                    let body = try #require(JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: String])
                    #expect(body["project"] == "fixture-project")
                }
                return fixture
            })
            let input = try JSONEncoder().encode(["credential": "fixture", "organization": "test-org"])
            let report = try await client.fetch(provider, credentialData: input)
            #expect(report.windows.map(\.remaining) == expected)
            #expect(report.provider == provider.quotaSource)
            if provider == .dsh { #expect(report.balance == "1.23 CNY") }
            #expect(NativeQuotaResponse.report(for: provider, json: [:]) == nil)
        }
    }
}

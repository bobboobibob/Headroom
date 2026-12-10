import Foundation
import Testing
@testable import HeadroomCore

struct CodexModelsAndResetTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    @Test func testPreparationNeverConsumesOrWritesAnAttempt() async throws {
        let fake = FakeResetTransport(), url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let service = CodexRateLimitResetCoordinator(client: fake, journalURL: url)
        let ready = try await service.prepare(now: now)
        #expect(ready.availableCount == 2)
        #expect(!(ready.isRetry))
        #expect(!(FileManager.default.fileExists(atPath: url.path)))
        let calls = await fake.calls
        #expect(calls.isEmpty)
    }

    @Test func testConfirmedResetPinsCreditAndRejectsRepeatedConfirmation() async throws {
        let fake = FakeResetTransport(), url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let service = CodexRateLimitResetCoordinator(client: fake, journalURL: url)
        let ready = try await service.prepare(now: now)
        let result = try await service.execute(ready, now: now)
        #expect(result == .reset)
        let calls = await fake.calls
        #expect(calls.map(\.credit) == ["credit-A"])
        #expect(calls.map(\.key) == [ready.id.uuidString])
        #expect(!(FileManager.default.fileExists(atPath: url.path)))
        await #expect(throws: CodexResetError.confirmationExpired) { try await service.execute(ready, now: now) }
    }
    @Test func rateWindowAndExecutableOverride() throws {
        let body = Data(#"{"rateLimits":{"primary":{"usedPercent":94,"windowDurationMins":300}}}"#.utf8)
        let limits = try JSONDecoder().decode(AccountRateLimitsResponse.self, from: body)
        let result = try CodexProviderAdapter.makeResult(payload: .init(rateLimits: limits, usage: nil, capturedAt: now, optionalIssues: []))
        let window = try #require(result.snapshot.rateWindows.first)
        #expect(window.usedFraction == 0.94)
        #expect(CodexExecutableLocator.locate(environment: ["CODEX_EXECUTABLE": "/usr/bin/true"]) == "/usr/bin/true")
    }

    @Test func explicitProxyRouting() throws {
        let inherited = ["https_proxy": "http://old.invalid:3000", "PATH": "/usr/bin"]
        let direct = try ProxyConfiguration.default.applying(to: inherited)
        #expect(direct["https_proxy"] == nil)
        #expect(direct["NO_PROXY"] == "*")
        let proxy = ProxyConfiguration(isEnabled: true, scheme: .socks5, host: "::1", port: "7890")
        #expect(try proxy.applying(to: inherited)["https_proxy"] == "socks5h://[::1]:7890")
        #expect(throws: ProxyConfiguration.ValidationError.invalidPort) {
            try ProxyConfiguration(isEnabled: true, port: "99999").validated()
        }
    }
}
private actor FakeResetTransport: CodexResetTransport {
    enum Failure { case timeoutAfterConsumption, unsupported }
    struct Call { let credit: String; let key: String }
    struct Credit: Sendable {
        let id: String
        let expiresAt: Int?
        var status = "available"
        var resetType = "codexRateLimits"
    }
    private(set) var calls: [Call] = []
    private var suppliedCredits: [Credit]?
    private var email = "account@example.test", credit = "credit-A", status = "available", resetType = "codexRateLimits"
    private var count = 2, expiresAt = 2_000_000_000
    private var details = true, delay = false
    private var failure: Failure?
    private var outcome: CodexResetOutcome = .reset
    private var redeemed = Set<String>()

    func configure(count: Int? = nil, details: Bool? = nil, email: String? = nil, credit: String? = nil,
                   expiresAt: Int? = nil, status: String? = nil, resetType: String? = nil,
                   failure: Failure? = nil, outcome: CodexResetOutcome? = nil, delay: Bool? = nil) {
        if let count { self.count = count }; if let details { self.details = details }
        if let email { self.email = email }; if let credit { self.credit = credit }
        if let expiresAt { self.expiresAt = expiresAt }; if let status { self.status = status }
        if let resetType { self.resetType = resetType }; if let delay { self.delay = delay }
        if let failure { self.failure = failure }; if let outcome { self.outcome = outcome }
    }
    func readResetAccount() throws -> CodexResetAccountResponse {
        try decode(["account": ["type": "chatgpt", "email": email]])
    }
    func configureCredits(_ credits: [Credit]) {
        suppliedCredits = credits
        count = credits.count
    }
    func readResetLimits() throws -> AccountRateLimitsResponse {
        let credits: Any
        if !details {
            credits = NSNull()
        } else if let suppliedCredits {
            credits = suppliedCredits.map { item -> [String: Any] in
                ["id": item.id, "resetType": item.resetType, "status": item.status,
                 "grantedAt": 1, "expiresAt": item.expiresAt.map { $0 as Any } ?? NSNull()]
            }
        } else {
            credits = [["id": credit, "resetType": resetType, "status": status,
                        "grantedAt": 1, "expiresAt": expiresAt]]
        }
        return try decode(["rateLimits": ["primary": ["usedPercent": 30]],
            "rateLimitResetCredits": ["availableCount": count, "credits": credits]])
    }
    func consumeResetCredit(creditID: String, idempotencyKey: String) async throws -> CodexResetOutcome {
        calls.append(Call(credit: creditID, key: idempotencyKey))
        if delay { try await Task.sleep(nanoseconds: 50_000_000) }
        if failure == .unsupported { throw CodexAppServerClient.ClientError.server(code: -32601, message: "unknown method") }
        if redeemed.contains(idempotencyKey) { return .alreadyRedeemed }
        if outcome == .reset { redeemed.insert(idempotencyKey) }
        if failure == .timeoutAfterConsumption {
            failure = nil
            throw CodexAppServerClient.ClientError.requestTimedOut("account/rateLimitResetCredit/consume")
        }
        return outcome
    }
    func stopResetConnection() {}
    private func decode<T: Decodable>(_ value: [String: Any]) throws -> T {
        try JSONDecoder().decode(T.self, from: JSONSerialization.data(withJSONObject: value))
    }
}

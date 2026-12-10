import Foundation
import HeadroomCore

actor AgentQuotaStore {
    let keychain = QuotaKeychainStore()
    func read(_ provider: QuotaProviderID, manual: Bool) async throws -> AgentQuotaReport {
        guard let source = provider.quotaSource else { throw URLError(.unsupportedURL) }
        let data = try await keychain.read(account: source)
        return try await NativeQuotaClient(allowCredentialPrompt: manual).fetch(provider, credentialData: data)
    }
    func save(_ fields: [String: String], for provider: QuotaProviderID) async throws {
        guard let source = provider.quotaSource else { throw URLError(.unsupportedURL) }
        try await keychain.save(fields.isEmpty ? Data() : JSONEncoder().encode(fields), account: source)
    }
}

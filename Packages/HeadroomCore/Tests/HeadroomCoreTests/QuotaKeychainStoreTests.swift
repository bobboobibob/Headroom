import Testing
import Foundation
import Security
@testable import HeadroomCore

private struct FakeBackend: KeychainBackend {
    var locked = false
    func perform(_ op: KeychainOperation, account: String, protected: Bool) -> (OSStatus, Data?) {
        if locked { return (errSecInteractionNotAllowed, nil) }
        if protected { return (errSecMissingEntitlement, nil) }
        switch op {
        case .add: return (errSecDuplicateItem, nil)
        case .read: return (errSecSuccess, Data([8]))
        case .update(let data): return (data == Data([8]) ? errSecSuccess : errSecParam, nil)
        case .delete: return (errSecItemNotFound, nil)
        }
    }
}
struct QuotaKeychainStoreTests {
    @Test func protectedFallbackAndDuplicateUpdate() async throws {
        let store = QuotaKeychainStore(backend: FakeBackend())
        try await store.save(Data([8]), account: "test")
        #expect(try await store.read(account: "test") == Data([8]))
        await #expect(throws: QuotaKeychainError.unexpectedStatus(errSecParam)) { try await store.save(Data([1]), account: "test") }
        try await store.save(Data(), account: "test")
    }
    @Test func lockedStoreReportsError() async {
        let store = QuotaKeychainStore(backend: FakeBackend(locked: true))
        await #expect(throws: QuotaKeychainError.interactionNotAllowed) { try await store.read(account: "test") }
    }
}

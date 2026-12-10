import Foundation
import LocalAuthentication
import OSLog
import Security

public enum QuotaKeychainError: Error, Equatable {
    case interactionNotAllowed, payloadTooLarge, unexpectedStatus(OSStatus)
}

enum KeychainOperation { case read, add(Data), update(Data), delete }
protocol KeychainBackend: Sendable {
    func perform(_ operation: KeychainOperation, account: String, protected: Bool) -> (OSStatus, Data?)
}

private struct SystemKeychainBackend: KeychainBackend {
    func perform(_ operation: KeychainOperation, account: String, protected: Bool) -> (OSStatus, Data?) {
        let context = LAContext()
        context.interactionNotAllowed = true
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: QuotaKeychainStore.serviceName,
            kSecAttrAccount as String: account,
            kSecUseAuthenticationContext as String: context,
            kSecUseDataProtectionKeychain as String: protected
        ]
        switch operation {
        case .read:
            query[kSecReturnData as String] = true
            var result: CFTypeRef?
            let status = SecItemCopyMatching(query as CFDictionary, &result)
            return (status, result as? Data)
        case .add(let data):
            query[kSecValueData as String] = data
            if protected { query[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly }
            return (SecItemAdd(query as CFDictionary, nil), nil)
        case .update(let data):
            return (SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary), nil)
        case .delete:
            return (SecItemDelete(query as CFDictionary), nil)
        }
    }
}

public actor QuotaKeychainStore {
    public static let serviceName = "com.alcolife.headroom.agent-quota"

    private let backend: any KeychainBackend
    private var protected = true
    public init() { backend = SystemKeychainBackend() }
    init(backend: any KeychainBackend) { self.backend = backend }

    private func perform(_ operation: KeychainOperation, account: String) -> (OSStatus, Data?) {
        let result = backend.perform(operation, account: account, protected: protected)
        guard protected, result.0 == errSecMissingEntitlement else { return result }
        protected = false
        Logger(subsystem: "com.alcolife.headroom", category: "Keychain").notice("Using login keychain for this signing configuration")
        return backend.perform(operation, account: account, protected: false)
    }

    private func check(_ status: OSStatus) throws {
        if status == errSecInteractionNotAllowed { throw QuotaKeychainError.interactionNotAllowed }
        guard status == errSecSuccess else { throw QuotaKeychainError.unexpectedStatus(status) }
    }

    public func read(account: String) throws -> Data {
        let (status, value) = perform(.read, account: account)
        if status == errSecItemNotFound { return Data() }
        try check(status)
        guard let value else { throw QuotaKeychainError.unexpectedStatus(errSecDecode) }
        return value
    }

    public func save(_ data: Data, account: String) throws {
        guard data.count <= 65_536 else { throw QuotaKeychainError.payloadTooLarge }
        if data.isEmpty {
            let status = perform(.delete, account: account).0
            if status != errSecItemNotFound { try check(status) }
            return
        }
        let status = perform(.add(data), account: account).0
        try check(status == errSecDuplicateItem ? perform(.update(data), account: account).0 : status)
    }
}

import Foundation
import Security

protocol KeychainStoreProtocol: Sendable {
    func read(_ key: String) async throws -> String?
    func write(_ value: String, for key: String) async throws
    func delete(_ key: String) async throws
}

struct KeychainFailure: Error, LocalizedError, Sendable {
    let status: OSStatus
    var errorDescription: String? { L10n.text("ui.keychainError") }
}

// Matches expo-secure-store 57.0.4, including Data (not String) account attributes.
actor KeychainStore: KeychainStoreProtocol {
    static func query(_ key: String, service: String = "app:no-auth") -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrGeneric as String: Data(key.utf8),
         kSecAttrAccount as String: Data(key.utf8)]
    }

    func read(_ key: String) throws -> String? {
        for service in ["app:no-auth", "app:auth", "app"] {
            var query = Self.query(key, service: service)
            query[kSecMatchLimit as String] = kSecMatchLimitOne
            query[kSecReturnData as String] = true
            var result: CFTypeRef?
            let status = SecItemCopyMatching(query as CFDictionary, &result)
            if status == errSecItemNotFound { continue }
            guard status == errSecSuccess else { throw KeychainFailure(status: status) }
            guard let data = result as? Data, let value = String(data: data, encoding: .utf8) else {
                throw KeychainFailure(status: errSecDecode)
            }
            return value
        }
        return nil
    }

    func write(_ value: String, for key: String) throws {
        let query = Self.query(key)
        let changes = [kSecValueData as String: Data(value.utf8)]
        var status = SecItemUpdate(query as CFDictionary, changes as CFDictionary)
        if status == errSecItemNotFound {
            var insert = query
            insert[kSecValueData as String] = Data(value.utf8)
            insert[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlocked
            status = SecItemAdd(insert as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw KeychainFailure(status: status) }
        // The current app never requests biometrics. Remove legacy aliases only after saving successfully.
        for service in ["app", "app:auth"] {
            let status = SecItemDelete(Self.query(key, service: service) as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else { throw KeychainFailure(status: status) }
        }
    }

    func delete(_ key: String) throws {
        for service in ["app:no-auth", "app:auth", "app"] {
            let status = SecItemDelete(Self.query(key, service: service) as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else { throw KeychainFailure(status: status) }
        }
    }
}

actor CredentialStore {
    static let tokenKey = "automontage.token"
    static let deviceKey = "device_id"
    private let store: any KeychainStoreProtocol
    private var deviceTask: Task<String, any Error>?
    init(store: any KeychainStoreProtocol) { self.store = store }
    func token() async throws -> String? { try await store.read(Self.tokenKey) }
    func saveToken(_ token: String) async throws { try await store.write(token, for: Self.tokenKey) }
    func deviceID() async throws -> String {
        if let deviceTask { return try await deviceTask.value }
        let task = Task { [store] in
            if let value = try await store.read(Self.deviceKey), !value.isEmpty { return value }
            let value = UUID().uuidString.lowercased()
            // Fail visibly if Keychain is locked; never silently replace the existing identity.
            try await store.write(value, for: Self.deviceKey)
            return value
        }
        deviceTask = task
        defer { deviceTask = nil }
        return try await task.value
    }
    static func normalize(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let compact = trimmed.filter { !$0.isWhitespace && $0 != "-" }.uppercased()
        if compact.range(of: "^[A-Z0-9]{8}$", options: .regularExpression) != nil {
            return String(compact.prefix(4)) + "-" + String(compact.suffix(4))
        }
        return trimmed
    }
}

import Foundation
import Security

enum FuelAPIKeyStoreError: LocalizedError {
    case keychainFailure(OSStatus)
    var errorDescription: String? {
        switch self {
        case .keychainFailure(let status):
            return "Nie udało się odczytać lub zapisać klucza w Pęku kluczy (kod \(status))."
        }
    }
}

final class FuelAPIKeyStore {
    private let service = Bundle.main.bundleIdentifier ?? "app.vela.ios"
    private let account = "tankerkoenig-api-key"

    var hasKey: Bool { (try? load()) != nil }

    func load() throws -> String? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data,
              let value = String(data: data, encoding: .utf8) else {
            throw FuelAPIKeyStoreError.keychainFailure(status)
        }
        return value
    }

    func save(_ key: String) throws {
        let data = Data(key.utf8)
        let query = baseQuery
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess { return }
        guard updateStatus == errSecItemNotFound else {
            throw FuelAPIKeyStoreError.keychainFailure(updateStatus)
        }
        var insertQuery = query
        attributes.forEach { insertQuery[$0.key] = $0.value }
        let addStatus = SecItemAdd(insertQuery as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw FuelAPIKeyStoreError.keychainFailure(addStatus)
        }
    }

    func delete() throws {
        let status = SecItemDelete(baseQuery as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw FuelAPIKeyStoreError.keychainFailure(status)
        }
    }

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }
}

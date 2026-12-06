import Foundation
import Security

enum KeychainError: LocalizedError, Equatable {
    case emptyValue
    case encodingFailed
    case unexpectedStatus(OSStatus)

    var errorDescription: String? {
        switch self {
        case .emptyValue:
            return "API key cannot be empty."
        case .encodingFailed:
            return "Failed to encode credential for Keychain storage."
        case .unexpectedStatus(let status):
            return "Keychain operation failed (status \(status))."
        }
    }
}

protocol KeychainStoring {
    func saveAPIKey(_ apiKey: String) throws
    func readAPIKey() throws -> String?
    func deleteAPIKey() throws
    func hasAPIKey() -> Bool
}

/// Secure Apple Keychain storage for the user's Gemini API key.
/// Never logs keys and never falls back to UserDefaults or plain-text files.
final class KeychainService: KeychainStoring {
    static let shared = KeychainService()

    private let service: String
    private let account: String

    init(
        service: String = "com.nutriai.app.keychain",
        account: String = "gemini_api_key"
    ) {
        self.service = service
        self.account = account
    }

    func saveAPIKey(_ apiKey: String) throws {
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw KeychainError.emptyValue
        }
        guard let data = trimmed.data(using: .utf8) else {
            throw KeychainError.encodingFailed
        }

        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        let attributesToUpdate: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        let updateStatus = SecItemUpdate(baseQuery as CFDictionary, attributesToUpdate as CFDictionary)
        if updateStatus == errSecSuccess {
            return
        }

        if updateStatus == errSecItemNotFound {
            var addQuery = baseQuery
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw KeychainError.unexpectedStatus(addStatus)
            }
            return
        }

        throw KeychainError.unexpectedStatus(updateStatus)
    }

    func readAPIKey() throws -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        if status == errSecItemNotFound {
            return nil
        }

        guard status == errSecSuccess else {
            throw KeychainError.unexpectedStatus(status)
        }

        guard let data = item as? Data,
              let key = String(data: data, encoding: .utf8),
              !key.isEmpty else {
            return nil
        }

        return key
    }

    func deleteAPIKey() throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(status)
        }
    }

    func hasAPIKey() -> Bool {
        (try? readAPIKey()) != nil
    }
}

/// Helper strictly for unit tests and SwiftUI previews; never used in production storage.
final class InMemoryKeychainStore: KeychainStoring {
    private var storedKey: String?

    init(initialKey: String? = nil) {
        self.storedKey = initialKey
    }

    func saveAPIKey(_ apiKey: String) throws {
        let trimmed = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw KeychainError.emptyValue
        }
        storedKey = trimmed
    }

    func readAPIKey() throws -> String? {
        storedKey
    }

    func deleteAPIKey() throws {
        storedKey = nil
    }

    func hasAPIKey() -> Bool {
        storedKey != nil
    }
}

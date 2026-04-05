import Foundation
import Security

enum KeychainHelper {
    private static let account = "sk_key"

    private static func service(for provider: AIProvider) -> String {
        switch provider {
        case .openai: return "com.infoul.app.openai"
        case .groq: return "com.infoul.app.groq"
        }
    }

    @discardableResult
    static func saveKey(_ key: String, for provider: AIProvider) -> Bool {
        deleteKey(for: provider)
        guard let data = key.data(using: .utf8) else { return false }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service(for: provider),
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    static func readKey(for provider: AIProvider) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service(for: provider),
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var out: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &out)
        guard status == errSecSuccess, let data = out as? Data, let s = String(data: data, encoding: .utf8), !s.isEmpty else {
            return nil
        }
        return s
    }

    @discardableResult
    static func deleteKey(for provider: AIProvider) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service(for: provider),
            kSecAttrAccount as String: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        return status == errSecSuccess || status == errSecItemNotFound
    }

    static func hasKey(for provider: AIProvider) -> Bool {
        readKey(for: provider) != nil
    }

    /// Ключ для выбранного в настройках провайдера.
    static func readKeyForSelectedProvider() -> String? {
        readKey(for: AIProvider.selected)
    }

    static var hasKeyForSelectedProvider: Bool {
        hasKey(for: AIProvider.selected)
    }

    // MARK: - Совместимость со старым сохранением (тот же service + account)

    @discardableResult
    static func saveOpenAIKey(_ key: String) -> Bool {
        saveKey(key, for: .openai)
    }

    static func readOpenAIKey() -> String? {
        readKey(for: .openai)
    }

    @discardableResult
    static func deleteOpenAIKey() -> Bool {
        deleteKey(for: .openai)
    }

    static var hasOpenAIKey: Bool {
        hasKey(for: .openai)
    }
}

import Foundation
import Security

/// Hub URL and email live in UserDefaults; the password lives in the Keychain.
enum Settings {
    private static let urlKey = "hubURL"
    private static let emailKey = "email"
    private static let intervalKey = "refreshInterval"
    private static let service = Bundle.main.bundleIdentifier ?? "BeszelGlance"

    static var hubURL: String {
        get { UserDefaults.standard.string(forKey: urlKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: urlKey) }
    }

    static var email: String {
        get { UserDefaults.standard.string(forKey: emailKey) ?? "" }
        set { UserDefaults.standard.set(newValue, forKey: emailKey) }
    }

    static var refreshInterval: Int {
        get { UserDefaults.standard.object(forKey: intervalKey) as? Int ?? 30 }
        set { UserDefaults.standard.set(newValue, forKey: intervalKey) }
    }

    static var password: String {
        get {
            var item: CFTypeRef?
            let status = SecItemCopyMatching(query(returning: true) as CFDictionary, &item)
            guard status == errSecSuccess, let data = item as? Data else { return "" }
            return String(decoding: data, as: UTF8.self)
        }
        set {
            SecItemDelete(query() as CFDictionary)
            guard !newValue.isEmpty else { return }
            var add = query()
            add[kSecValueData as String] = Data(newValue.utf8)
            SecItemAdd(add as CFDictionary, nil)
        }
    }

    static var config: HubConfig? {
        let trimmed = hubURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), url.scheme?.hasPrefix("http") == true, url.host != nil,
              !email.isEmpty, !password.isEmpty else { return nil }
        return HubConfig(baseURL: url, email: email, password: password)
    }

    private static func query(returning: Bool = false) -> [String: Any] {
        var q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "hub-password",
        ]
        if returning {
            q[kSecReturnData as String] = true
            q[kSecMatchLimit as String] = kSecMatchLimitOne
        }
        return q
    }
}

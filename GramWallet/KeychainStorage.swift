import Foundation
import Security

struct StoredWallet: Codable, Identifiable, Equatable {
    let id: UUID
    var name: String
    let words: [String]
}

enum KeychainStorage {
    private static let service = "com.gllit.wallet"
    private static let walletsAccount = "stored_wallets_v1"
    private static let activeIdAccount = "active_wallet_id_v1"
    private static let legacyAccount = "mnemonic_v4r2"

    static func loadWallets() -> [StoredWallet] {
        if let data = readData(account: walletsAccount),
           let decoded = try? JSONDecoder().decode([StoredWallet].self, from: data),
           !decoded.isEmpty {
            return decoded
        }
        // Migrate legacy single-wallet storage if present
        if let data = readData(account: legacyAccount),
           let phrase = String(data: data, encoding: .utf8) {
            let words = phrase.split(separator: " ").map(String.init)
            if words.count == 24 {
                let migrated = [StoredWallet(id: UUID(), name: "Основной кошелёк", words: words)]
                try? saveWallets(migrated)
                return migrated
            }
        }
        return []
    }

    static func saveWallets(_ wallets: [StoredWallet]) throws {
        let data = try JSONEncoder().encode(wallets)
        try writeData(data, account: walletsAccount)
    }

    static func loadActiveWalletId() -> UUID? {
        guard let data = readData(account: activeIdAccount),
              let str = String(data: data, encoding: .utf8) else {
            return nil
        }
        return UUID(uuidString: str)
    }

    static func saveActiveWalletId(_ id: UUID) throws {
        try writeData(Data(id.uuidString.utf8), account: activeIdAccount)
    }

    static func deleteAll() {
        deleteData(account: walletsAccount)
        deleteData(account: activeIdAccount)
        deleteData(account: legacyAccount)
    }

    private static func readData(account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess else { return nil }
        return result as? Data
    }

    private static func writeData(_ data: Data, account: String) throws {
        deleteData(account: account)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
    }

    private static func deleteData(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}

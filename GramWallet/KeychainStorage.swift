import CryptoKit
import Foundation
import Security

struct StoredWallet: Codable, Identifiable, Equatable {
    let id: UUID
    var name: String
    let words: [String]
}

enum KeychainStorage {
    private static let service = "com.gllit.wallet"
    private static let masterKeyAccount = "vault_master_key_v1"
    private static let encryptedWalletsAccount = "stored_wallets_aes_v2"
    private static let legacyWalletsAccount = "stored_wallets_v1"
    private static let activeIdAccount = "active_wallet_id_v1"
    private static let legacyAccount = "mnemonic_v4r2"
    private static let encryptedSessionsAccount = "tonconnect_sessions_aes_v1"

    // MARK: - Wallets (AES-256-GCM Encrypted)

    static func loadWallets() -> [StoredWallet] {
        // 1. Primary: AES-256-GCM encrypted vault
        if let cipherData = readData(account: encryptedWalletsAccount),
           let plainData = try? decrypt(cipherData),
           let decoded = try? JSONDecoder().decode([StoredWallet].self, from: plainData),
           !decoded.isEmpty {
            return decoded
        }

        // 2. Migrate legacy unencrypted v1 JSON into AES-256-GCM vault
        if let legacyData = readData(account: legacyWalletsAccount),
           let decoded = try? JSONDecoder().decode([StoredWallet].self, from: legacyData),
           !decoded.isEmpty {
            try? saveWallets(decoded)
            deleteData(account: legacyWalletsAccount)
            return decoded
        }

        // 3. Migrate legacy single-wallet storage if present
        if let data = readData(account: legacyAccount),
           let phrase = String(data: data, encoding: .utf8) {
            let words = phrase.split(separator: " ").map(String.init)
            if words.count == 24 {
                let migrated = [StoredWallet(id: UUID(), name: "Основной кошелёк", words: words)]
                try? saveWallets(migrated)
                deleteData(account: legacyAccount)
                return migrated
            }
        }
        return []
    }

    static func saveWallets(_ wallets: [StoredWallet]) throws {
        let plainData = try JSONEncoder().encode(wallets)
        let sealed = try encrypt(plainData)
        try writeData(sealed, account: encryptedWalletsAccount)
        deleteData(account: legacyWalletsAccount)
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

    // MARK: - Encrypted Generic Blob (for TON Connect sessions, etc.)

    static func saveEncryptedBlob(_ data: Data, account: String) throws {
        let sealed = try encrypt(data)
        try writeData(sealed, account: account)
    }

    static func loadEncryptedBlob(account: String) -> Data? {
        guard let cipher = readData(account: account) else { return nil }
        return try? decrypt(cipher)
    }

    static func saveTonConnectSessions(_ data: Data) throws {
        try saveEncryptedBlob(data, account: encryptedSessionsAccount)
    }

    static func loadTonConnectSessions() -> Data? {
        loadEncryptedBlob(account: encryptedSessionsAccount)
    }

    static func deleteAll() {
        deleteData(account: encryptedWalletsAccount)
        deleteData(account: legacyWalletsAccount)
        deleteData(account: activeIdAccount)
        deleteData(account: legacyAccount)
        deleteData(account: encryptedSessionsAccount)
        deleteData(account: masterKeyAccount)
    }

    // MARK: - AES-256-GCM Vault Key

    private static func loadOrCreateMasterKey() throws -> SymmetricKey {
        if let raw = readData(account: masterKeyAccount), raw.count == 32 {
            return SymmetricKey(data: raw)
        }
        var bytes = Data(count: 32)
        let result = bytes.withUnsafeMutableBytes { ptr in
            SecRandomCopyBytes(kSecRandomDefault, 32, ptr.baseAddress!)
        }
        guard result == errSecSuccess else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(result))
        }
        try writeData(bytes, account: masterKeyAccount, accessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly)
        return SymmetricKey(data: bytes)
    }

    private static func encrypt(_ plaintext: Data) throws -> Data {
        let key = try loadOrCreateMasterKey()
        let sealed = try AES.GCM.seal(plaintext, using: key)
        guard let combined = sealed.combined else {
            throw NSError(domain: "com.gllit.wallet.crypto", code: -1)
        }
        return combined
    }

    private static func decrypt(_ combined: Data) throws -> Data {
        let key = try loadOrCreateMasterKey()
        let box = try AES.GCM.SealedBox(combined: combined)
        return try AES.GCM.open(box, using: key)
    }

    // MARK: - Keychain Primitives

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

    private static func writeData(
        _ data: Data,
        account: String,
        accessible: CFString = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    ) throws {
        deleteData(account: account)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: accessible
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

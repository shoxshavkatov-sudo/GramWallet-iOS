import CryptoKit
import Foundation
import LocalAuthentication
import Security
import SwiftUI

@MainActor
final class AppLockManager: ObservableObject {
    @Published var isUnlocked = true
    @Published var pinEnabled: Bool
    @Published var faceIDEnabled: Bool
    @Published var requireAuthForTransactions: Bool
    @Published var failedAttempts: Int = 0
    @Published var lockoutUntil: Date?

    private static let service = "com.gllit.wallet.lock"
    private static let pinHashAccount = "passcode_salted_sha256_v2"
    private static let legacyPinAccount = "passcode_4digit"
    private static let legacyFallbackKey = "gllit_pin_fallback_v1"

    init() {
        Self.migrateLegacyPinIfNeeded()
        let hasPin = Self.readPinHashRecord() != nil
        self.pinEnabled = hasPin
        self.faceIDEnabled = UserDefaults.standard.bool(forKey: "faceIDEnabled") && hasPin
        self.requireAuthForTransactions = UserDefaults.standard.bool(forKey: "requireAuthForTransactions")
        self.isUnlocked = !hasPin
    }

    var isLockedOut: Bool {
        if let until = lockoutUntil, until > Date() {
            return true
        }
        return false
    }

    func setPin(_ pin: String) {
        Self.savePinHash(pin)
        failedAttempts = 0
        lockoutUntil = nil
        pinEnabled = true
        isUnlocked = true
    }

    func disableLock() {
        Self.deletePin()
        failedAttempts = 0
        lockoutUntil = nil
        pinEnabled = false
        faceIDEnabled = false
        UserDefaults.standard.set(false, forKey: "faceIDEnabled")
        isUnlocked = true
    }

    func setFaceID(_ enabled: Bool) {
        faceIDEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "faceIDEnabled")
    }

    func setRequireAuthForTransactions(_ enabled: Bool) {
        requireAuthForTransactions = enabled
        UserDefaults.standard.set(enabled, forKey: "requireAuthForTransactions")
    }

    func authenticateTransaction(reason: String = "Подтвердите транзакцию") async -> Bool {
        guard requireAuthForTransactions else { return true }
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            return true
        }
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
        } catch {
            return false
        }
    }

    func verifyPin(_ pin: String) -> Bool {
        if isLockedOut {
            return false
        }
        guard let record = Self.readPinHashRecord() else {
            isUnlocked = true
            return true
        }
        let salt = record.prefix(16)
        let expectedDigest = record.dropFirst(16)
        let computed = Self.hashPin(pin, salt: Data(salt))

        if Self.constantTimeEqual(computed, Data(expectedDigest)) {
            failedAttempts = 0
            lockoutUntil = nil
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                isUnlocked = true
            }
            return true
        } else {
            failedAttempts += 1
            if failedAttempts >= 5 {
                lockoutUntil = Date().addingTimeInterval(30)
                failedAttempts = 0
            }
            return false
        }
    }

    func lockIfNeeded() {
        if pinEnabled {
            isUnlocked = false
        }
    }

    func authenticateWithBiometrics() async {
        guard faceIDEnabled else { return }
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return
        }
        do {
            let success = try await context.evaluatePolicy(
                .deviceOwnerAuthenticationWithBiometrics,
                localizedReason: "Разблокировать GLLIT WALLET"
            )
            if success {
                failedAttempts = 0
                lockoutUntil = nil
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    isUnlocked = true
                }
            }
        } catch {}
    }

    // MARK: - Salted SHA-256 PIN Hash in Keychain (no plaintext storage)

    private static func hashPin(_ pin: String, salt: Data) -> Data {
        var input = Data()
        input.append(salt)
        input.append(Data(pin.utf8))
        // Iterative stretching (10,000 rounds) for brute-force resistance on 4-digit PIN
        var digest = Data(SHA256.hash(data: input))
        for _ in 0..<10_000 {
            var roundInput = Data()
            roundInput.append(digest)
            roundInput.append(salt)
            digest = Data(SHA256.hash(data: roundInput))
        }
        return digest
    }

    private static func constantTimeEqual(_ a: Data, _ b: Data) -> Bool {
        guard a.count == b.count else { return false }
        var diff: UInt8 = 0
        for (x, y) in zip(a, b) {
            diff |= x ^ y
        }
        return diff == 0
    }

    private static func savePinHash(_ pin: String) {
        deletePin()
        var salt = Data(count: 16)
        _ = salt.withUnsafeMutableBytes { ptr in
            SecRandomCopyBytes(kSecRandomDefault, 16, ptr.baseAddress!)
        }
        let digest = hashPin(pin, salt: salt)
        var record = Data()
        record.append(salt)
        record.append(digest)

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: pinHashAccount,
            kSecValueData as String: record,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    private static func readPinHashRecord() -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: pinHashAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        if SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
           let data = result as? Data,
           data.count == 48 { // 16-byte salt + 32-byte SHA-256
            return data
        }
        return nil
    }

    private static func migrateLegacyPinIfNeeded() {
        guard readPinHashRecord() == nil else {
            UserDefaults.standard.removeObject(forKey: legacyFallbackKey)
            return
        }
        let legacyQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: legacyPinAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        if SecItemCopyMatching(legacyQuery as CFDictionary, &result) == errSecSuccess,
           let data = result as? Data,
           let str = String(data: data, encoding: .utf8),
           str.count == 4 {
            savePinHash(str)
        } else if let fallback = UserDefaults.standard.string(forKey: legacyFallbackKey), fallback.count == 4 {
            savePinHash(fallback)
        }
        UserDefaults.standard.removeObject(forKey: legacyFallbackKey)
    }

    private static func deletePin() {
        for account in [pinHashAccount, legacyPinAccount] {
            let query: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: account
            ]
            SecItemDelete(query as CFDictionary)
        }
        UserDefaults.standard.removeObject(forKey: legacyFallbackKey)
    }
}

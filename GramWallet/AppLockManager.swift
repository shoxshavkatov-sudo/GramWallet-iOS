import Foundation
import LocalAuthentication
import Security
import SwiftUI

@MainActor
final class AppLockManager: ObservableObject {
    @Published var isUnlocked = true
    @Published var pinEnabled: Bool
    @Published var faceIDEnabled: Bool

    private static let service = "com.gllit.wallet.lock"
    private static let pinAccount = "passcode_4digit"
    private static let fallbackKey = "gllit_pin_fallback_v1"

    init() {
        let hasPin = Self.readPin() != nil
        self.pinEnabled = hasPin
        self.faceIDEnabled = UserDefaults.standard.bool(forKey: "faceIDEnabled") && hasPin
        self.isUnlocked = !hasPin
    }

    func setPin(_ pin: String) {
        Self.savePin(pin)
        pinEnabled = true
        isUnlocked = true
    }

    func disableLock() {
        Self.deletePin()
        pinEnabled = false
        faceIDEnabled = false
        UserDefaults.standard.set(false, forKey: "faceIDEnabled")
        isUnlocked = true
    }

    func setFaceID(_ enabled: Bool) {
        faceIDEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: "faceIDEnabled")
    }

    func verifyPin(_ pin: String) -> Bool {
        guard let saved = Self.readPin() else {
            isUnlocked = true
            return true
        }
        if pin == saved {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                isUnlocked = true
            }
            return true
        }
        return false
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
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    isUnlocked = true
                }
            }
        } catch {}
    }

    private static func savePin(_ pin: String) {
        deletePin()
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: pinAccount,
            kSecValueData as String: Data(pin.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        let status = SecItemAdd(query as CFDictionary, nil)
        if status != errSecSuccess {
            UserDefaults.standard.set(pin, forKey: fallbackKey)
        } else {
            UserDefaults.standard.set(pin, forKey: fallbackKey)
        }
    }

    private static func readPin() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: pinAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        if SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
           let data = result as? Data,
           let str = String(data: data, encoding: .utf8),
           str.count == 4 {
            return str
        }
        if let fallback = UserDefaults.standard.string(forKey: fallbackKey), fallback.count == 4 {
            return fallback
        }
        return nil
    }

    private static func deletePin() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: pinAccount
        ]
        SecItemDelete(query as CFDictionary)
        UserDefaults.standard.removeObject(forKey: fallbackKey)
    }
}

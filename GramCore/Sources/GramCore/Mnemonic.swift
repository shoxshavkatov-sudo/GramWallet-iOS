import Foundation
import CryptoKit
import CommonCrypto

public enum MnemonicError: Error, LocalizedError {
    case invalidWordCount
    case invalidWord(String)
    case pbkdf2Failed
    case randomGenerationFailed

    public var errorDescription: String? {
        switch self {
        case .invalidWordCount:
            return "Сид-фраза должна содержать 24 слова."
        case .invalidWord(let word):
            return "Неизвестное слово в сид-фразе: «\(word)»."
        case .pbkdf2Failed:
            return "Ошибка генерации ключа из сид-фразы."
        case .randomGenerationFailed:
            return "Ошибка генератора случайных чисел."
        }
    }
}

public enum TonMnemonic {
    /// Generates a valid 24-word TON mnemonic (verified against TON seed version).
    public static func generate(wordCount: Int = 24) throws -> [String] {
        let wordlist = BIP39Wordlist.english
        while true {
            var words: [String] = []
            words.reserveCapacity(wordCount)
            var bytes = [UInt8](repeating: 0, count: wordCount * 2)
            let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
            guard status == errSecSuccess else {
                throw MnemonicError.randomGenerationFailed
            }
            for i in 0..<wordCount {
                let value = (Int(bytes[i * 2]) << 8) | Int(bytes[i * 2 + 1])
                words.append(wordlist[value % wordlist.count])
            }
            if isBasicSeed(words: words) {
                return words
            }
        }
    }

    public static func validate(words: [String]) throws -> [String] {
        let normalized = words
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .filter { !$0.isEmpty }
        guard normalized.count == 24 else {
            throw MnemonicError.invalidWordCount
        }
        let wordSet = Set(BIP39Wordlist.english)
        for word in normalized {
            guard wordSet.contains(word) else {
                throw MnemonicError.invalidWord(word)
            }
        }
        return normalized
    }

    public static func derivePrivateKey(from words: [String]) throws -> Curve25519.Signing.PrivateKey {
        let normalized = try validate(words: words)
        let phrase = normalized.joined(separator: " ")
        let entropy = hmacSHA512(key: Data(phrase.utf8), data: Data())
        let seed = try pbkdf2SHA512(
            password: entropy,
            salt: Data("TON default seed".utf8),
            iterations: 100_000,
            keyByteCount: 64
        )
        return try Curve25519.Signing.PrivateKey(rawRepresentation: seed.prefix(32))
    }

    private static func isBasicSeed(words: [String]) -> Bool {
        let phrase = words.joined(separator: " ")
        let entropy = hmacSHA512(key: Data(phrase.utf8), data: Data())
        guard let seed = try? pbkdf2SHA512(
            password: entropy,
            salt: Data("TON seed version".utf8),
            iterations: 390, // 100_000 / 256
            keyByteCount: 64
        ) else {
            return false
        }
        return seed.first == 0
    }

    private static func hmacSHA512(key: Data, data: Data) -> Data {
        let symmetricKey = SymmetricKey(data: key)
        let auth = HMAC<SHA512>.authenticationCode(for: data, using: symmetricKey)
        return Data(auth)
    }

    private static func pbkdf2SHA512(
        password: Data,
        salt: Data,
        iterations: Int,
        keyByteCount: Int
    ) throws -> Data {
        var derivedKey = Data(repeating: 0, count: keyByteCount)
        let status = derivedKey.withUnsafeMutableBytes { derivedBytes in
            password.withUnsafeBytes { passBytes in
                salt.withUnsafeBytes { saltBytes in
                    CCKeyDerivationPBKDF(
                        CCPBKDFAlgorithm(kCCPBKDF2),
                        passBytes.bindMemory(to: Int8.self).baseAddress,
                        password.count,
                        saltBytes.bindMemory(to: UInt8.self).baseAddress,
                        salt.count,
                        CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA512),
                        UInt32(iterations),
                        derivedBytes.bindMemory(to: UInt8.self).baseAddress,
                        keyByteCount
                    )
                }
            }
        }
        guard status == kCCSuccess else {
            throw MnemonicError.pbkdf2Failed
        }
        return derivedKey
    }
}

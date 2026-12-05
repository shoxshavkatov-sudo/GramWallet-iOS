import Foundation

public enum TonAddressError: Error, LocalizedError {
    case invalidFormat
    case invalidChecksum

    public var errorDescription: String? {
        switch self {
        case .invalidFormat:
            return "Неверный формат TON-адреса."
        case .invalidChecksum:
            return "Неверная контрольная сумма TON-адреса."
        }
    }
}

public struct TonAddress: Hashable, Sendable {
    public let workchain: Int8
    public let hash: Data // 32 bytes

    public init(workchain: Int8 = 0, hash: Data) throws {
        guard hash.count == 32 else { throw TonAddressError.invalidFormat }
        self.workchain = workchain
        self.hash = hash
    }

    public init(string: String) throws {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.contains(":") {
            let parts = trimmed.split(separator: ":")
            guard parts.count == 2,
                  let wc = Int8(parts[0]),
                  let data = Data(hexString: String(parts[1])),
                  data.count == 32 else {
                throw TonAddressError.invalidFormat
            }
            self.workchain = wc
            self.hash = data
            return
        }

        guard let raw = Data(base64URLOrStandard: trimmed), raw.count == 36 else {
            throw TonAddressError.invalidFormat
        }
        let body = raw.prefix(34)
        let crcBytes = raw.suffix(2)
        let expectedCRC = Self.crc16(body)
        let actualCRC = (UInt16(crcBytes[crcBytes.startIndex]) << 8) | UInt16(crcBytes[crcBytes.index(after: crcBytes.startIndex)])
        guard expectedCRC == actualCRC else {
            throw TonAddressError.invalidChecksum
        }
        self.workchain = Int8(bitPattern: body[1])
        self.hash = Data(body.dropFirst(2))
    }

    public var rawString: String {
        "\(workchain):\(hash.hexEncodedString())"
    }

    public func toString(bounceable: Bool = true, testOnly: Bool = false) -> String {
        var tag: UInt8 = bounceable ? 0x11 : 0x51
        if testOnly { tag |= 0x80 }
        var data = Data()
        data.append(tag)
        data.append(UInt8(bitPattern: workchain))
        data.append(hash)
        let crc = Self.crc16(data)
        data.append(UInt8(crc >> 8))
        data.append(UInt8(crc & 0xFF))
        return data.base64URLEncodedString()
    }

    public static func crc16(_ data: Data) -> UInt16 {
        let poly: UInt16 = 0x1021
        var reg: UInt32 = 0
        var padded = data
        padded.append(0)
        padded.append(0)
        for byte in padded {
            var mask: UInt8 = 0x80
            while mask > 0 {
                reg <<= 1
                if (byte & mask) != 0 {
                    reg |= 1
                }
                mask >>= 1
                if reg > 0xFFFF {
                    reg &= 0xFFFF
                    reg ^= UInt32(poly)
                }
            }
        }
        return UInt16(reg)
    }
}

public extension Data {
    init?(hexString: String) {
        let clean = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count % 2 == 0 else { return nil }
        var data = Data(capacity: clean.count / 2)
        var index = clean.startIndex
        while index < clean.endIndex {
            let nextIndex = clean.index(index, offsetBy: 2)
            guard let byte = UInt8(clean[index..<nextIndex], radix: 16) else { return nil }
            data.append(byte)
            index = nextIndex
        }
        self = data
    }

    func hexEncodedString() -> String {
        map { String(format: "%02x", $0) }.joined()
    }

    init?(base64URLOrStandard string: String) {
        var base64 = string
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = base64.count % 4
        if remainder > 0 {
            base64 += String(repeating: "=", count: 4 - remainder)
        }
        self.init(base64Encoded: base64)
    }

    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
    }
}

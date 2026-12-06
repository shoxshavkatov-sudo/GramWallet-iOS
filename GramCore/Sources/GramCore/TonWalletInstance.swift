import CryptoKit
import Foundation

public enum WalletVersion: String, CaseIterable, Codable, Identifiable, Sendable {
    case w5 = "w5"
    case v4r2 = "v4r2"
    case wallettg = "wallettg"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .w5: return "W5 (v5r1)"
        case .v4r2: return "v4R2"
        case .wallettg: return "Wallet TG (v3R2)"
        }
    }

    public var shortBadge: String {
        switch self {
        case .w5: return "W5"
        case .v4r2: return "v4R2"
        case .wallettg: return "TG"
        }
    }

    public var subtitle: String {
        switch self {
        case .w5: return "Современный стандарт · до 255 операций"
        case .v4r2: return "Классический контракт Tonkeeper"
        case .wallettg: return "Контракт Telegram Wallet (v3R2)"
        }
    }
}

/// Official TON Wallet v3R2 smart contract (used by Telegram Wallet / wallettg).
public struct WalletV3R2: Sendable {
    public static let defaultSubwalletId: UInt32 = 698_983_191 // 0x29A9A317

    /// Official TON Wallet v3R2 TVM code BOC (hex).
    public static let codeBOCHex = "B5EE9C724101010100710000DEFF0020DD2082014C97BA218201339CBAB19F71B0ED44D0D31FD31F31D70BFFE304E0A4F2608308D71820D31FD31FD31FF82313BBF263ED44D0D31FD31FD3FFD15132BAF2A15144BAF2A204F901541055F910F2A3F8009320D74A96D307D402FB00E8D101A4C8CB1FCB1FCBFFC9ED54D1A5D3"

    public let privateKey: Curve25519.Signing.PrivateKey
    public let publicKey: Data
    public let subwalletId: UInt32
    public let address: TonAddress

    public init(
        privateKey: Curve25519.Signing.PrivateKey,
        subwalletId: UInt32 = WalletV3R2.defaultSubwalletId
    ) throws {
        self.privateKey = privateKey
        self.publicKey = privateKey.publicKey.rawRepresentation
        self.subwalletId = subwalletId

        let stateInit = try Self.buildStateInit(publicKey: publicKey, subwalletId: subwalletId)
        self.address = try TonAddress(workchain: 0, hash: stateInit.hash())
    }

    public static func codeCell() throws -> Cell {
        guard let data = Data(hexString: codeBOCHex) else {
            throw CellError.invalidBOC
        }
        return try Cell.fromBOC(data)
    }

    public static func buildStateInit(publicKey: Data, subwalletId: UInt32 = defaultSubwalletId) throws -> Cell {
        let code = try codeCell()
        let data = try CellBuilder()
            .storeUInt(0, bits: 32)                   // seqno = 0
            .storeUInt(UInt64(subwalletId), bits: 32) // subwallet_id
            .storeBytes(publicKey)                    // 256-bit Ed25519 public key
            .endCell()

        return try CellBuilder()
            .storeBit(false)
            .storeBit(false)
            .storeBit(true)
            .storeRef(code)
            .storeBit(true)
            .storeRef(data)
            .storeBit(false)
            .endCell()
    }

    public func stateInitBOCBase64() throws -> String {
        let stateInit = try Self.buildStateInit(publicKey: publicKey, subwalletId: subwalletId)
        return stateInit.toBOC(hasIdx: false, hasCRC32: true).base64EncodedString()
    }

    public func sign(_ data: Data) throws -> Data {
        try privateKey.signature(for: data)
    }

    public func createTransferBOC(
        to destination: TonAddress,
        amountNanotons: UInt64,
        seqno: UInt32,
        comment: String = "",
        bounce: Bool = false,
        validForSeconds: UInt32 = 120
    ) throws -> Data {
        var payloadB64: String? = nil
        if !comment.isEmpty {
            let commentData = Data(comment.utf8).prefix(120)
            let cell = try CellBuilder()
                .storeUInt(0, bits: 32)
                .storeBytes(commentData)
                .endCell()
            payloadB64 = cell.toBOC(hasIdx: false, hasCRC32: true).base64EncodedString()
        }
        return try createDAppTransferBOC(
            messages: [(destination, amountNanotons, bounce, payloadB64, nil)],
            seqno: seqno,
            validUntil: UInt32(Date().timeIntervalSince1970) + validForSeconds
        )
    }

    public func createDAppTransferBOC(
        messages: [(destination: TonAddress, amountNanotons: UInt64, bounce: Bool, payloadBase64: String?, stateInitBase64: String?)],
        seqno: UInt32,
        validUntil: UInt32? = nil
    ) throws -> Data {
        let exp = validUntil ?? (UInt32(Date().timeIntervalSince1970) + 300)
        let bodyBuilder = try CellBuilder()
            .storeUInt(UInt64(subwalletId), bits: 32)
            .storeUInt(UInt64(exp), bits: 32)
            .storeUInt(UInt64(seqno), bits: 32)

        for msg in messages.prefix(4) {
            let internalMsg = try buildInternalMessageCell(msg)
            try bodyBuilder.storeUInt(3, bits: 8)
            try bodyBuilder.storeRef(internalMsg)
        }
        let signingBody = bodyBuilder.endCell()
        let signature = try privateKey.signature(for: signingBody.hash())

        let signedBuilder = try CellBuilder()
            .storeBytes(signature)
            .storeUInt(UInt64(subwalletId), bits: 32)
            .storeUInt(UInt64(exp), bits: 32)
            .storeUInt(UInt64(seqno), bits: 32)
        for msg in messages.prefix(4) {
            let internalMsg = try buildInternalMessageCell(msg)
            try signedBuilder.storeUInt(3, bits: 8)
            try signedBuilder.storeRef(internalMsg)
        }
        let signedBody = signedBuilder.endCell()

        let extMsgBuilder = try CellBuilder()
            .storeUInt(2, bits: 2)
            .storeAddress(nil)
            .storeAddress(address)
            .storeCoins(0)

        if seqno == 0 {
            let stateInit = try Self.buildStateInit(publicKey: publicKey, subwalletId: subwalletId)
            try extMsgBuilder
                .storeBit(true)
                .storeBit(true)
                .storeRef(stateInit)
        } else {
            try extMsgBuilder.storeBit(false)
        }

        try extMsgBuilder
            .storeBit(true)
            .storeRef(signedBody)

        return extMsgBuilder.endCell().toBOC(hasIdx: false, hasCRC32: true)
    }

    private func buildInternalMessageCell(
        _ msg: (destination: TonAddress, amountNanotons: UInt64, bounce: Bool, payloadBase64: String?, stateInitBase64: String?)
    ) throws -> Cell {
        let b = try CellBuilder()
            .storeBit(false)
            .storeBit(true)
            .storeBit(msg.bounce)
            .storeBit(false)
            .storeAddress(nil)
            .storeAddress(msg.destination)
            .storeCoins(msg.amountNanotons)
            .storeBit(false)
            .storeCoins(0)
            .storeCoins(0)
            .storeUInt(0, bits: 64)
            .storeUInt(0, bits: 32)

        if let siB64 = msg.stateInitBase64,
           let siData = Data(base64Encoded: siB64),
           let siCell = try? Cell.fromBOC(siData) {
            try b.storeBit(true).storeBit(true).storeRef(siCell)
        } else {
            try b.storeBit(false)
        }

        if let pB64 = msg.payloadBase64,
           let pData = Data(base64Encoded: pB64),
           let pCell = try? Cell.fromBOC(pData) {
            try b.storeBit(true).storeRef(pCell)
        } else {
            try b.storeBit(false)
        }
        return b.endCell()
    }
}

/// Unified wallet wrapper supporting W5 (v5r1), v4R2, and Wallet TG (v3R2).
public struct TonWalletInstance: Sendable {
    public let version: WalletVersion
    public let privateKey: Curve25519.Signing.PrivateKey
    public let publicKey: Data
    public let address: TonAddress

    private let w5: WalletV5R1?
    private let v4r2: WalletV4R2?
    private let v3r2: WalletV3R2?

    public init(privateKey: Curve25519.Signing.PrivateKey, version: WalletVersion = .w5) throws {
        self.version = version
        self.privateKey = privateKey
        self.publicKey = privateKey.publicKey.rawRepresentation
        switch version {
        case .w5:
            let w = try WalletV5R1(privateKey: privateKey)
            self.w5 = w
            self.v4r2 = nil
            self.v3r2 = nil
            self.address = w.address
        case .v4r2:
            let w = try WalletV4R2(privateKey: privateKey)
            self.w5 = nil
            self.v4r2 = w
            self.v3r2 = nil
            self.address = w.address
        case .wallettg:
            let w = try WalletV3R2(privateKey: privateKey)
            self.w5 = nil
            self.v4r2 = nil
            self.v3r2 = w
            self.address = w.address
        }
    }

    public func stateInitBOCBase64() throws -> String {
        switch version {
        case .w5:
            return try w5!.stateInitBOCBase64()
        case .v4r2:
            let si = try WalletV4R2.buildStateInit(publicKey: publicKey, subwalletId: WalletV4R2.defaultSubwalletId)
            return si.toBOC(hasIdx: false, hasCRC32: true).base64EncodedString()
        case .wallettg:
            return try v3r2!.stateInitBOCBase64()
        }
    }

    public func sign(_ data: Data) throws -> Data {
        try privateKey.signature(for: data)
    }

    public func createTransferBOC(
        to destination: TonAddress,
        amountNanotons: UInt64,
        seqno: UInt32,
        comment: String = "",
        bounce: Bool = false,
        validForSeconds: UInt32 = 120
    ) throws -> Data {
        switch version {
        case .w5:
            return try w5!.createTransferBOC(to: destination, amountNanotons: amountNanotons, seqno: seqno, comment: comment, bounce: bounce, validForSeconds: validForSeconds)
        case .v4r2:
            return try v4r2!.createTransferBOC(to: destination, amountNanotons: amountNanotons, seqno: seqno, comment: comment, bounce: bounce, validForSeconds: validForSeconds)
        case .wallettg:
            return try v3r2!.createTransferBOC(to: destination, amountNanotons: amountNanotons, seqno: seqno, comment: comment, bounce: bounce, validForSeconds: validForSeconds)
        }
    }

    public func createDAppTransferBOC(
        messages: [(destination: TonAddress, amountNanotons: UInt64, bounce: Bool, payloadBase64: String?, stateInitBase64: String?)],
        seqno: UInt32,
        validUntil: UInt32? = nil
    ) throws -> Data {
        switch version {
        case .w5:
            return try w5!.createDAppTransferBOC(messages: messages, seqno: seqno, validUntil: validUntil)
        case .v4r2:
            // Fallback to first message for v4R2 single-transfer BOC if no multi-msg helper
            guard let first = messages.first else { throw CellError.invalidBOC }
            return try v4r2!.createTransferBOC(
                to: first.destination,
                amountNanotons: first.amountNanotons,
                seqno: seqno,
                comment: "",
                bounce: first.bounce
            )
        case .wallettg:
            return try v3r2!.createDAppTransferBOC(messages: messages, seqno: seqno, validUntil: validUntil)
        }
    }

    /// Builds a standard TEP-74 Jetton transfer payload (op = 0x0f8a7ea5) as base64 BOC.
    public static func buildJettonTransferPayloadBase64(
        to destination: TonAddress,
        responseDestination: TonAddress,
        jettonAmountRaw: UInt64,
        forwardTonNanotons: UInt64 = 1,
        comment: String = ""
    ) throws -> String {
        let b = try CellBuilder()
            .storeUInt(0x0f8a7ea5, bits: 32) // op::transfer
            .storeUInt(0, bits: 64)          // query_id
            .storeCoins(jettonAmountRaw)
            .storeAddress(destination)
            .storeAddress(responseDestination)
            .storeBit(false)                 // custom_payload = null
            .storeCoins(forwardTonNanotons)

        if !comment.isEmpty {
            let commentCell = try CellBuilder()
                .storeUInt(0, bits: 32)
                .storeBytes(Data(comment.utf8).prefix(120))
                .endCell()
            try b.storeBit(true).storeRef(commentCell)
        } else {
            try b.storeBit(false)
        }
        return b.endCell().toBOC(hasIdx: false, hasCRC32: true).base64EncodedString()
    }
}

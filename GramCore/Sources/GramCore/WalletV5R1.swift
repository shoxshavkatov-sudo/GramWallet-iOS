import CryptoKit
import Foundation

/// Official TON Wallet v5r1 (W5) smart contract implementation.
public struct WalletV5R1: Sendable {
    /// Default Mainnet client-context wallet_id: global_id(-239) ^ 0x80000000 = 2147483409 (0x7FFFFF11).
    public static let defaultWalletId: UInt32 = 2_147_483_409
    public static let authSignedExternalOp: UInt32 = 0x7369676e // "sign"
    public static let actionSendMsgTag: UInt32 = 0x0ec3c86d

    /// Official TON Wallet v5r1 TVM code BOC (hex) from ton-blockchain/wallet-contract-v5.
    public static let codeBOCHex = "b5ee9c7241021401000281000114ff00f4a413f4bcf2c80b01020120020d020148030402dcd020d749c120915b8f6320d70b1f2082106578746ebd21821073696e74bdb0925f03e082106578746eba8eb48020d72101d074d721fa4030fa44f828fa443058bd915be0ed44d0810141d721f4058307f40e6fa1319130e18040d721707fdb3ce03120d749810280b99130e070e2100f020120050c020120060902016e07080019adce76a2684020eb90eb85ffc00019af1df6a2684010eb90eb858fc00201480a0b0017b325fb51341c75c875c2c7e00011b262fb513435c280200019be5f0f6a2684080a0eb90fa02c0102f20e011e20d70b1f82107369676ebaf2e08a7f0f01e68ef0eda2edfb218308d722028308d723208020d721d31fd31fd31fed44d0d200d31f20d31fd3ffd70a000af90140ccf9109a28945f0adb31e1f2c087df02b35007b0f2d0845125baf2e0855036baf2e086f823bbf2d0882292f800de01a47fc8ca00cb1f01cf16c9ed542092f80fde70db3cd81003f6eda2edfb02f404216e926c218e4c0221d73930709421c700b38e2d01d72820761e436c20d749c008f2e09320d74ac002f2e09320d71d06c712c2005230b0f2d089d74cd7393001a4e86c128407bbf2e093d74ac000f2e093ed55e2d20001c000915be0ebd72c08142091709601d72c081c12e25210b1e30f20d74a111213009601fa4001fa44f828fa443058baf2e091ed44d0810141d718f405049d7fc8ca0040048307f453f2e08b8e14038307f45bf2e08c22d70a00216e01b3b0f2d090e2c85003cf1612f400c9ed54007230d72c08248e2d21f2e092d200ed44d0d2005113baf2d08f54503091319c01810140d721d70a00f2e08ee2c8ca0058cf16c9ed5493f2c08de20010935bdb31e1d74cd0b4d6c35e"

    public let privateKey: Curve25519.Signing.PrivateKey
    public let publicKey: Data
    public let walletId: UInt32
    public let address: TonAddress

    public init(
        privateKey: Curve25519.Signing.PrivateKey,
        walletId: UInt32 = WalletV5R1.defaultWalletId
    ) throws {
        self.privateKey = privateKey
        self.publicKey = privateKey.publicKey.rawRepresentation
        self.walletId = walletId

        let stateInit = try Self.buildStateInit(publicKey: publicKey, walletId: walletId)
        self.address = try TonAddress(workchain: 0, hash: stateInit.hash())
    }

    public static func codeCell() throws -> Cell {
        guard let data = Data(hexString: codeBOCHex) else {
            throw CellError.invalidBOC
        }
        return try Cell.fromBOC(data)
    }

    public static func buildStateInit(publicKey: Data, walletId: UInt32 = defaultWalletId) throws -> Cell {
        let code = try codeCell()
        let data = try CellBuilder()
            .storeBit(true)                          // is_signature_allowed = 1
            .storeUInt(0, bits: 32)                  // seqno = 0
            .storeUInt(UInt64(walletId), bits: 32)   // wallet_id
            .storeBytes(publicKey)                   // 256-bit Ed25519 public key
            .storeBit(false)                         // extensions_dict empty
            .endCell()

        return try CellBuilder()
            .storeBit(false) // split_depth
            .storeBit(false) // special
            .storeBit(true)  // code present
            .storeRef(code)
            .storeBit(true)  // data present
            .storeRef(data)
            .storeBit(false) // library absent
            .endCell()
    }

    public func stateInitBOCBase64() throws -> String {
        let stateInit = try Self.buildStateInit(publicKey: publicKey, walletId: walletId)
        return stateInit.toBOC(hasIdx: false, hasCRC32: true).base64EncodedString()
    }

    public func sign(_ data: Data) throws -> Data {
        try privateKey.signature(for: data)
    }

    /// Creates a signed external-in BOC for transferring TON on Mainnet via Wallet W5 (v5r1).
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

    /// Creates a signed external-in BOC for up to 255 messages via Wallet W5 (v5r1).
    public func createDAppTransferBOC(
        messages: [(destination: TonAddress, amountNanotons: UInt64, bounce: Bool, payloadBase64: String?, stateInitBase64: String?)],
        seqno: UInt32,
        validUntil: UInt32? = nil
    ) throws -> Data {
        let exp = validUntil ?? (UInt32(Date().timeIntervalSince1970) + 300)

        // Build OutList: out_list$_ prev:^(OutList n) action:OutAction
        var outListCell = CellBuilder().endCell() // out_list_empty$
        for msg in messages.prefix(255) {
            let internalMsgBuilder = try CellBuilder()
                .storeBit(false) // int_msg_info$0
                .storeBit(true)  // ihr_disabled = 1
                .storeBit(msg.bounce)
                .storeBit(false) // bounced = 0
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
                try internalMsgBuilder.storeBit(true).storeBit(true).storeRef(siCell)
            } else {
                try internalMsgBuilder.storeBit(false)
            }

            if let pB64 = msg.payloadBase64,
               let pData = Data(base64Encoded: pB64),
               let pCell = try? Cell.fromBOC(pData) {
                try internalMsgBuilder.storeBit(true).storeRef(pCell)
            } else {
                try internalMsgBuilder.storeBit(false)
            }

            let internalMsg = internalMsgBuilder.endCell()
            outListCell = try CellBuilder()
                .storeRef(outListCell)
                .storeUInt(UInt64(Self.actionSendMsgTag), bits: 32)
                .storeUInt(3, bits: 8) // send_mode = 3
                .storeRef(internalMsg)
                .endCell()
        }

        // Signing body (before appending 512-bit signature at tail)
        let signingBuilder = try CellBuilder()
            .storeUInt(UInt64(Self.authSignedExternalOp), bits: 32)
            .storeUInt(UInt64(walletId), bits: 32)
            .storeUInt(UInt64(exp), bits: 32)
            .storeUInt(UInt64(seqno), bits: 32)
            .storeBit(true) // maybe out_list present
            .storeRef(outListCell)
            .storeBit(false) // no extended actions

        let signingHash = signingBuilder.endCell().hash()
        let signature = try privateKey.signature(for: signingHash)

        // W5R1 places the 512-bit Ed25519 signature at the TAIL of the body cell
        let signedBody = try CellBuilder()
            .storeUInt(UInt64(Self.authSignedExternalOp), bits: 32)
            .storeUInt(UInt64(walletId), bits: 32)
            .storeUInt(UInt64(exp), bits: 32)
            .storeUInt(UInt64(seqno), bits: 32)
            .storeBit(true)
            .storeRef(outListCell)
            .storeBit(false)
            .storeBytes(signature)
            .endCell()

        let extMsgBuilder = try CellBuilder()
            .storeUInt(2, bits: 2) // ext_in_msg_info$10
            .storeAddress(nil)
            .storeAddress(address)
            .storeCoins(0)

        if seqno == 0 {
            let stateInit = try Self.buildStateInit(publicKey: publicKey, walletId: walletId)
            try extMsgBuilder.storeBit(true).storeBit(true).storeRef(stateInit)
        } else {
            try extMsgBuilder.storeBit(false)
        }

        try extMsgBuilder.storeBit(true).storeRef(signedBody)
        return extMsgBuilder.endCell().toBOC(hasIdx: false, hasCRC32: true)
    }
}

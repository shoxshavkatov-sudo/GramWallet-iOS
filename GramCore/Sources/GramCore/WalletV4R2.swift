import Foundation
import CryptoKit

public struct WalletV4R2: Sendable {
    public static let defaultSubwalletId: UInt32 = 698_983_191 // 0x29A9A317

    /// Official TON Wallet v4R2 TVM code BOC (hex).
    public static let codeBOCHex = "B5EE9C72410214010002D4000114FF00F4A413F4BCF2C80B010201200203020148040504F8F28308D71820D31FD31FD31F02F823BBF264ED44D0D31FD31FD3FFF404D15143BAF2A15151BAF2A205F901541064F910F2A3F80024A4C8CB1F5240CB1F5230CBFF5210F400C9ED54F80F01D30721C0009F6C519320D74A96D307D402FB00E830E021C001E30021C002E30001C0039130E30D03A4C8CB1F12CB1FCBFF1011121302E6D001D0D3032171B0925F04E022D749C120925F04E002D31F218210706C7567BD22821064737472BDB0925F05E003FA403020FA4401C8CA07CBFFC9D0ED44D0810140D721F404305C810108F40A6FA131B3925F07E005D33FC8258210706C7567BA923830E30D03821064737472BA925F06E30D06070201200809007801FA00F40430F8276F2230500AA121BEF2E0508210706C7567831EB17080185004CB0526CF1658FA0219F400CB6917CB1F5260CB3F20C98040FB0006008A5004810108F45930ED44D0810140D720C801CF16F400C9ED540172B08E23821064737472831EB17080185005CB055003CF1623FA0213CB6ACB1FCB3FC98040FB00925F03E20201200A0B0059BD242B6F6A2684080A06B90FA0218470D4080847A4937D29910CE6903E9FF9837812801B7810148987159F31840201580C0D0011B8C97ED44D0D70B1F8003DB29DFB513420405035C87D010C00B23281F2FFF274006040423D029BE84C600201200F0F0019ADCE76A26840206B90EB85FFC00019AF1DF6A26840106B90EB858FC0006ED207FA00D4D422F90005C8CA0715CBFFC9D077748018C8CB05CB0222CF165005FA0214CB6B12CCCCC973FB00C84014810108F451F2A7020070810108D718FA00D33FC8542047810108F451F2A782106E6F746570748018C8CB05CB025006CF165004FA0214CB6A12CB1FCB3FC973FB0002006C810108D718FA00D33F305224810108F459F2A782106473747270748018C8CB05CB025005CF165003FA0213CB6ACB1F12CB3FC973FB00000AF400C9ED54696225E5"

    public let privateKey: Curve25519.Signing.PrivateKey
    public let publicKey: Data
    public let subwalletId: UInt32
    public let address: TonAddress

    public init(
        privateKey: Curve25519.Signing.PrivateKey,
        subwalletId: UInt32 = WalletV4R2.defaultSubwalletId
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

    public static func buildStateInit(publicKey: Data, subwalletId: UInt32) throws -> Cell {
        let code = try codeCell()
        let data = try CellBuilder()
            .storeUInt(0, bits: 32)                   // seqno = 0
            .storeUInt(UInt64(subwalletId), bits: 32) // subwallet_id
            .storeBytes(publicKey)                    // 256-bit Ed25519 public key
            .storeBit(false)                          // plugins dict empty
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

    /// Creates a signed external-in BOC for transferring TON on Mainnet.
    public func createTransferBOC(
        to destination: TonAddress,
        amountNanotons: UInt64,
        seqno: UInt32,
        comment: String = "",
        bounce: Bool = false,
        validForSeconds: UInt32 = 120
    ) throws -> Data {
        var payloadCell: Cell? = nil
        if !comment.isEmpty {
            let commentData = Data(comment.utf8).prefix(120)
            payloadCell = try CellBuilder()
                .storeUInt(0, bits: 32) // text comment op = 0
                .storeBytes(commentData)
                .endCell()
        }

        // Internal message: int_msg_info$0 ihr_disabled:1 bounce:1 bounced:0 src:addr_none$00 dst:addr_std value:Coins ...
        let internalMsgBuilder = try CellBuilder()
            .storeBit(false) // int_msg_info$0
            .storeBit(true)  // ihr_disabled = 1
            .storeBit(bounce)
            .storeBit(false) // bounced = 0
            .storeAddress(nil) // src = addr_none
            .storeAddress(destination)
            .storeCoins(amountNanotons)
            .storeBit(false) // extracurrency dict = 0
            .storeCoins(0)   // ihr_fee
            .storeCoins(0)   // fwd_fee
            .storeUInt(0, bits: 64) // created_lt
            .storeUInt(0, bits: 32) // created_at
            .storeBit(false) // init = 0

        if let payloadCell {
            try internalMsgBuilder
                .storeBit(true) // body in ref
                .storeRef(payloadCell)
        } else {
            try internalMsgBuilder.storeBit(false) // inline empty body
        }
        let internalMsg = internalMsgBuilder.endCell()

        let validUntil = UInt32(Date().timeIntervalSince1970) + validForSeconds
        let signingBody = try CellBuilder()
            .storeUInt(UInt64(subwalletId), bits: 32)
            .storeUInt(UInt64(validUntil), bits: 32)
            .storeUInt(UInt64(seqno), bits: 32)
            .storeUInt(0, bits: 8) // op = 0 (simple send)
            .storeUInt(3, bits: 8) // send_mode = 3 (pay fees separately + ignore errors)
            .storeRef(internalMsg)
            .endCell()

        let signature = try privateKey.signature(for: signingBody.hash())

        let signedBody = try CellBuilder()
            .storeBytes(signature)
            .storeUInt(UInt64(subwalletId), bits: 32)
            .storeUInt(UInt64(validUntil), bits: 32)
            .storeUInt(UInt64(seqno), bits: 32)
            .storeUInt(0, bits: 8)
            .storeUInt(3, bits: 8)
            .storeRef(internalMsg)
            .endCell()

        // External-in message: ext_in_msg_info$10 src:addr_none$00 dst:addr_std import_fee:0
        let extMsgBuilder = try CellBuilder()
            .storeUInt(2, bits: 2) // ext_in_msg_info$10
            .storeAddress(nil)     // src = addr_none
            .storeAddress(address) // dst = wallet address
            .storeCoins(0)         // import_fee = 0

        if seqno == 0 {
            let stateInit = try Self.buildStateInit(publicKey: publicKey, subwalletId: subwalletId)
            try extMsgBuilder
                .storeBit(true) // init present
                .storeBit(true) // init in ref
                .storeRef(stateInit)
        } else {
            try extMsgBuilder.storeBit(false) // no init
        }

        try extMsgBuilder
            .storeBit(true) // body in ref
            .storeRef(signedBody)

        return extMsgBuilder.endCell().toBOC(hasIdx: false, hasCRC32: true)
    }

    /// Returns base64-encoded StateInit BOC (used by TON Connect v2 ton_addr).
    public func stateInitBOCBase64() throws -> String {
        let stateInit = try Self.buildStateInit(publicKey: publicKey, subwalletId: subwalletId)
        return stateInit.toBOC(hasIdx: false, hasCRC32: true).base64EncodedString()
    }

    /// Signs arbitrary bytes using the wallet's Ed25519 private key (used for ton_proof).
    public func sign(_ data: Data) throws -> Data {
        try privateKey.signature(for: data)
    }

    /// Creates a signed external-in BOC for a TON Connect dApp transaction (up to 4 messages).
    public func createDAppTransferBOC(
        messages: [(destination: TonAddress, amountNanotons: UInt64, bounce: Bool, payloadBase64: String?, stateInitBase64: String?)],
        seqno: UInt32,
        validUntil: UInt32? = nil
    ) throws -> Data {
        let exp = validUntil ?? (UInt32(Date().timeIntervalSince1970) + 300)
        let signingBuilder = try CellBuilder()
            .storeUInt(UInt64(subwalletId), bits: 32)
            .storeUInt(UInt64(exp), bits: 32)
            .storeUInt(UInt64(seqno), bits: 32)
            .storeUInt(0, bits: 8) // op = 0

        var internalCells: [Cell] = []
        for msg in messages.prefix(4) {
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

            let cell = b.endCell()
            internalCells.append(cell)
            try signingBuilder.storeUInt(3, bits: 8).storeRef(cell)
        }

        let signingBody = signingBuilder.endCell()
        let signature = try privateKey.signature(for: signingBody.hash())

        let signedBuilder = try CellBuilder()
            .storeBytes(signature)
            .storeUInt(UInt64(subwalletId), bits: 32)
            .storeUInt(UInt64(exp), bits: 32)
            .storeUInt(UInt64(seqno), bits: 32)
            .storeUInt(0, bits: 8)

        for cell in internalCells {
            try signedBuilder.storeUInt(3, bits: 8).storeRef(cell)
        }
        let signedBody = signedBuilder.endCell()

        let extMsgBuilder = try CellBuilder()
            .storeUInt(2, bits: 2)
            .storeAddress(nil)
            .storeAddress(address)
            .storeCoins(0)

        if seqno == 0 {
            let stateInit = try Self.buildStateInit(publicKey: publicKey, subwalletId: subwalletId)
            try extMsgBuilder.storeBit(true).storeBit(true).storeRef(stateInit)
        } else {
            try extMsgBuilder.storeBit(false)
        }

        try extMsgBuilder.storeBit(true).storeRef(signedBody)
        return extMsgBuilder.endCell().toBOC(hasIdx: false, hasCRC32: true)
    }
}

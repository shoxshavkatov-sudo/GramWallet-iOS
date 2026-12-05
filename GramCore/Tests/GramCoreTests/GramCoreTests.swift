import Foundation
import Testing
@testable import GramCore

@Suite("GramCore TON Wallet Tests")
struct GramCoreTests {
    @Test("Mnemonic generation and Ed25519 key derivation")
    func mnemonicAndKeyDerivation() throws {
        let words = try TonMnemonic.generate()
        #expect(words.count == 24)
        let validated = try TonMnemonic.validate(words: words)
        #expect(validated == words)

        let key1 = try TonMnemonic.derivePrivateKey(from: words)
        let key2 = try TonMnemonic.derivePrivateKey(from: words)
        #expect(key1.rawRepresentation == key2.rawRepresentation)
        #expect(key1.publicKey.rawRepresentation.count == 32)
    }

    @Test("Wallet v4R2 address derivation and signed transfer BOC")
    func walletV4R2AndTransferBOC() throws {
        let words = try TonMnemonic.generate()
        let key = try TonMnemonic.derivePrivateKey(from: words)
        let wallet = try WalletV4R2(privateKey: key)

        let bounceable = wallet.address.toString(bounceable: true)
        let nonBounceable = wallet.address.toString(bounceable: false)
        #expect(bounceable.hasPrefix("EQ"))
        #expect(nonBounceable.hasPrefix("UQ"))

        let parsed = try TonAddress(string: bounceable)
        #expect(parsed == wallet.address)

        let dest = try TonAddress(string: "EQCD39VS5jcptHL8vMjEXrzGaRcCVYto7HUn4bpAOg8xqB2N")
        let boc = try wallet.createTransferBOC(
            to: dest,
            amountNanotons: 100_000_000,
            seqno: 0,
            comment: "Test GRAM"
        )
        #expect(boc.count > 100)
        #expect(Array(boc.prefix(4)) == [0xB5, 0xEE, 0x9C, 0x72])
    }
}

import Foundation
import SwiftUI
import GramCore

@MainActor
final class WalletViewModel: ObservableObject {
    @Published var wallet: WalletV4R2?
    @Published var mnemonic: [String] = []
    @Published var overview: WalletOverview?
    @Published var isLoading = false
    @Published var isSending = false
    @Published var errorMessage: String?
    @Published var statusBanner: String?

    private let client = TonMainnetClient()

    init() {
        if let saved = KeychainStorage.loadMnemonic() {
            Task { await restore(words: saved, saveToKeychain: false) }
        }
    }

    var friendlyAddress: String {
        wallet?.address.toString(bounceable: false) ?? ""
    }

    var bounceableAddress: String {
        wallet?.address.toString(bounceable: true) ?? ""
    }

    func createNewWallet() async {
        isLoading = true
        errorMessage = nil
        do {
            let words = try TonMnemonic.generate()
            try await activate(words: words, saveToKeychain: true)
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    func generatePendingMnemonic() -> [String]? {
        errorMessage = nil
        do {
            return try TonMnemonic.generate()
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func confirmCreatedWallet(words: [String]) async {
        isLoading = true
        errorMessage = nil
        await restore(words: words, saveToKeychain: true)
        isLoading = false
    }

    func importWallet(phrase: String) async {
        isLoading = true
        errorMessage = nil
        let words = phrase
            .lowercased()
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
        await restore(words: words, saveToKeychain: true)
        isLoading = false
    }

    private func restore(words: [String], saveToKeychain: Bool) async {
        do {
            let valid = try TonMnemonic.validate(words: words)
            try await activate(words: valid, saveToKeychain: saveToKeychain)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func activate(words: [String], saveToKeychain: Bool) async throws {
        let key = try TonMnemonic.derivePrivateKey(from: words)
        let v4 = try WalletV4R2(privateKey: key)
        if saveToKeychain {
            try KeychainStorage.saveMnemonic(words)
        }
        self.mnemonic = words
        self.wallet = v4
        await refresh()
    }

    func refresh() async {
        guard let wallet else { return }
        isLoading = true
        errorMessage = nil
        do {
            self.overview = try await client.fetchOverview(for: wallet.address)
        } catch {
            self.errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    func sendTON(to destinationText: String, amountText: String, comment: String) async -> Bool {
        guard let wallet else { return false }
        isSending = true
        errorMessage = nil
        statusBanner = nil
        defer { isSending = false }

        do {
            let dest = try TonAddress(string: destinationText)
            let normalizedAmount = amountText.replacingOccurrences(of: ",", with: ".")
            guard let amount = Double(normalizedAmount), amount > 0 else {
                errorMessage = "Введите корректную сумму TON."
                return false
            }
            let nanotons = UInt64((amount * 1_000_000_000.0).rounded())
            let seqno = overview?.seqno ?? 0
            let boc = try wallet.createTransferBOC(
                to: dest,
                amountNanotons: nanotons,
                seqno: seqno,
                comment: comment,
                bounce: destinationText.trimmingCharacters(in: .whitespaces).hasPrefix("EQ")
            )
            try await client.sendBOC(boc)
            statusBanner = "Транзакция отправлена в TON Mainnet!"
            await refresh()
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func logout() {
        KeychainStorage.deleteMnemonic()
        wallet = nil
        mnemonic = []
        overview = nil
        errorMessage = nil
        statusBanner = nil
    }
}

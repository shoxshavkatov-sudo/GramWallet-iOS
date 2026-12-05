import Foundation
import SwiftUI
import GramCore

@MainActor
final class WalletViewModel: ObservableObject {
    @Published var wallets: [StoredWallet] = []
    @Published var activeWalletId: UUID?
    @Published var wallet: WalletV4R2?
    @Published var mnemonic: [String] = []
    @Published var overview: WalletOverview?
    @Published var isLoading = false
    @Published var isSending = false
    @Published var showWalletReveal = false
    @Published var errorMessage: String?
    @Published var statusBanner: String?

    private let client = TonMainnetClient()

    init() {
        let saved = KeychainStorage.loadWallets()
        self.wallets = saved
        if let first = saved.first {
            let targetId = KeychainStorage.loadActiveWalletId() ?? first.id
            let active = saved.first(where: { $0.id == targetId }) ?? first
            self.activeWalletId = active.id
            Task { await restoreActive(stored: active) }
        }
    }

    var activeWalletName: String {
        wallets.first(where: { $0.id == activeWalletId })?.name ?? "GLLIT WALLET"
    }

    var friendlyAddress: String {
        wallet?.address.toString(bounceable: false) ?? ""
    }

    var bounceableAddress: String {
        wallet?.address.toString(bounceable: true) ?? ""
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

    func addWallet(words: [String], customName: String? = nil, animateReveal: Bool = false) async {
        isLoading = true
        errorMessage = nil
        do {
            let valid = try TonMnemonic.validate(words: words)
            let name = customName ?? (wallets.isEmpty ? "Основной кошелёк" : "Кошелёк \(wallets.count + 1)")
            let entry = StoredWallet(id: UUID(), name: name, words: valid)
            wallets.append(entry)
            try KeychainStorage.saveWallets(wallets)
            try KeychainStorage.saveActiveWalletId(entry.id)
            activeWalletId = entry.id
            if animateReveal {
                showWalletReveal = true
            }
            await restoreActive(stored: entry)
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    func importWallet(phrase: String, customName: String? = nil) async {
        let words = phrase
            .lowercased()
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
        await addWallet(words: words, customName: customName)
    }

    func switchWallet(to stored: StoredWallet) async {
        guard stored.id != activeWalletId else { return }
        activeWalletId = stored.id
        try? KeychainStorage.saveActiveWalletId(stored.id)
        overview = nil
        await restoreActive(stored: stored)
    }

    private func restoreActive(stored: StoredWallet) async {
        do {
            let key = try TonMnemonic.derivePrivateKey(from: stored.words)
            let v4 = try WalletV4R2(privateKey: key)
            self.mnemonic = stored.words
            self.wallet = v4
            await refresh()
        } catch {
            self.errorMessage = error.localizedDescription
        }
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

    /// Streams live asset prices every 15 seconds while the wallet is open.
    func runLivePriceLoop() async {
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: 15_000_000_000)
            guard !Task.isCancelled, let current = overview else { continue }
            if let rates = try? await client.fetchLiveRates() {
                self.overview = current.updatingRates(
                    ton: rates.0,
                    gram: rates.1,
                    usdt: rates.2,
                    not: rates.3
                )
            }
        }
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
        KeychainStorage.deleteAll()
        wallets = []
        activeWalletId = nil
        wallet = nil
        mnemonic = []
        overview = nil
        errorMessage = nil
        statusBanner = nil
    }
}

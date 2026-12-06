import Foundation
import SwiftUI
import GramCore

struct TonConnectRequest: Identifiable {
    let id: String
    let manifestURL: String
    var dAppName: String
    var dAppURL: String
    var tonProofPayload: String?
}

struct PendingTransferRequest: Identifiable {
    let id = UUID()
    let destination: String
    let amount: String
    let comment: String
}

@MainActor
final class WalletViewModel: ObservableObject {
    @Published var wallets: [StoredWallet] = []
    @Published var activeWalletId: UUID?
    @Published var wallet: TonWalletInstance?
    @Published var walletVersion: WalletVersion = WalletVersion(rawValue: UserDefaults.standard.string(forKey: "walletVersion") ?? "w5") ?? .w5
    @Published var mnemonic: [String] = []
    @Published var overview: WalletOverview?
    @Published var nfts: [TonNFTItem] = []
    @Published var isLoading = false
    @Published var isSending = false
    @Published var showWalletReveal = false
    @Published var pendingTonConnect: TonConnectRequest?
    @Published var pendingTransfer: PendingTransferRequest?
    @Published var pendingChatUsername: String?
    @Published var isBrowserOpen = false
    @Published var errorMessage: String?
    @Published var statusBanner: String?

    let tonConnect = TonConnectService()
    private let client = TonMainnetClient()

    init() {
        tonConnect.attach(viewModel: self)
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
            let trimmed = customName?.trimmingCharacters(in: .whitespacesAndNewlines)
            let name = (trimmed?.isEmpty == false) ? trimmed! : (wallets.isEmpty ? "Кошелёк" : "Кошелёк \(wallets.count + 1)")
            let entry = StoredWallet(id: UUID(), name: name, words: valid)
            wallets.append(entry)
            try KeychainStorage.saveWallets(wallets)
            try KeychainStorage.saveActiveWalletId(entry.id)
            activeWalletId = entry.id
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
        errorMessage = nil
        do {
            let key = try TonMnemonic.derivePrivateKey(from: stored.words)
            let instance = try TonWalletInstance(privateKey: key, version: walletVersion)
            self.mnemonic = stored.words
            self.wallet = instance
            await refresh()
        } catch {
            self.errorMessage = error.localizedDescription
        }
    }

    func setWalletVersion(_ newVersion: WalletVersion) {
        guard newVersion != walletVersion else { return }
        walletVersion = newVersion
        UserDefaults.standard.set(newVersion.rawValue, forKey: "walletVersion")
        if let active = wallets.first(where: { $0.id == activeWalletId }) {
            Task { await restoreActive(stored: active) }
        }
    }

    func renameWallet(id: UUID, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let idx = wallets.firstIndex(where: { $0.id == id }) else { return }
        let old = wallets[idx]
        wallets[idx] = StoredWallet(id: old.id, name: trimmed, words: old.words)
        try? KeychainStorage.saveWallets(wallets)
    }

    private func restoreActive(stored: StoredWallet) async {
        do {
            let key = try TonMnemonic.derivePrivateKey(from: stored.words)
            let instance = try TonWalletInstance(privateKey: key, version: walletVersion)
            self.mnemonic = stored.words
            self.wallet = instance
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
            let addr = friendlyAddress
            Task {
                let fetchedNFTs = await client.fetchNFTs(address: addr)
                await MainActor.run {
                    self.nfts = fetchedNFTs
                }
            }
        } catch {
            if self.overview == nil {
                self.errorMessage = error.localizedDescription
            }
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

    func resolveDomain(_ domain: String) async -> String? {
        await client.resolveDomain(domain)
    }

    func sendAsset(symbol: String, to destinationText: String, amountText: String, comment: String) async -> Bool {
        if symbol == "GRAM" || symbol == "TON" {
            return await sendTON(to: destinationText, amountText: amountText, comment: comment)
        }
        guard let wallet else { return false }
        isSending = true
        errorMessage = nil
        statusBanner = nil
        defer { isSending = false }

        do {
            var resolvedDestText = destinationText.trimmingCharacters(in: .whitespacesAndNewlines)
            if resolvedDestText.lowercased().hasSuffix(".ton") || resolvedDestText.lowercased().hasSuffix(".t.me") {
                guard let resolved = await client.resolveDomain(resolvedDestText) else {
                    errorMessage = "Не удалось найти адрес для домена \(resolvedDestText)."
                    return false
                }
                resolvedDestText = resolved
            }

            let dest = try TonAddress(string: resolvedDestText)
            let normalizedAmount = amountText.replacingOccurrences(of: ",", with: ".")
            guard let amount = Double(normalizedAmount), amount > 0 else {
                errorMessage = "Введите корректную сумму \(symbol)."
                return false
            }

            let master: String = (symbol == "USDT") ? TonMainnetClient.usdtJettonMaster : TonMainnetClient.notJettonMaster
            let decimals: Int = (symbol == "USDT") ? 6 : 9
            let rawAmount = UInt64((amount * pow(10.0, Double(decimals))).rounded())

            guard let jettonWalletStr = await client.fetchJettonWalletAddress(owner: friendlyAddress, jettonMaster: master),
                  let jettonWalletAddr = try? TonAddress(string: jettonWalletStr) else {
                errorMessage = "У вас нет \(symbol)-кошелька для отправки."
                return false
            }

            let payloadB64 = try TonWalletInstance.buildJettonTransferPayloadBase64(
                to: dest,
                responseDestination: wallet.address,
                jettonAmountRaw: rawAmount,
                forwardTonNanotons: 1,
                comment: comment
            )
            let freshSeqno = (try? await client.fetchSeqno(address: friendlyAddress)) ?? overview?.seqno ?? 0
            let boc = try wallet.createDAppTransferBOC(
                messages: [(jettonWalletAddr, 50_000_000, true, payloadB64, nil)],
                seqno: freshSeqno
            )
            try await client.sendBOC(boc)
            statusBanner = "Токены \(symbol) отправлены в TON Mainnet!"
            await refresh()
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func sendTON(to destinationText: String, amountText: String, comment: String) async -> Bool {
        guard let wallet else { return false }
        isSending = true
        errorMessage = nil
        statusBanner = nil
        defer { isSending = false }

        do {
            var resolvedDestText = destinationText.trimmingCharacters(in: .whitespacesAndNewlines)
            if resolvedDestText.lowercased().hasSuffix(".ton") || resolvedDestText.lowercased().hasSuffix(".t.me") {
                guard let resolved = await client.resolveDomain(resolvedDestText) else {
                    errorMessage = "Не удалось найти адрес для домена \(resolvedDestText)."
                    return false
                }
                resolvedDestText = resolved
            }
            let dest = try TonAddress(string: resolvedDestText)
            let normalizedAmount = amountText.replacingOccurrences(of: ",", with: ".")
            guard let amount = Double(normalizedAmount), amount > 0 else {
                errorMessage = "Введите корректную сумму TON."
                return false
            }
            let nanotons = UInt64((amount * 1_000_000_000.0).rounded())
            let freshSeqno = (try? await client.fetchSeqno(address: friendlyAddress)) ?? overview?.seqno ?? 0
            let boc = try wallet.createTransferBOC(
                to: dest,
                amountNanotons: nanotons,
                seqno: freshSeqno,
                comment: comment,
                bounce: resolvedDestText.hasPrefix("EQ")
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

    func handleIncomingURL(_ url: URL) {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return }
        let scheme = (components.scheme ?? "").lowercased()
        var items = components.queryItems ?? []

        // Also parse query parameters if they are placed inside the URL fragment (#?v=2&...)
        if items.isEmpty, let fragment = components.fragment,
           let fragComps = URLComponents(string: "https://dummy.local?\(fragment.trimmingCharacters(in: CharacterSet(charactersIn: "?")))"),
           let fragItems = fragComps.queryItems {
            items = fragItems
        }

        if scheme == "gllit" && (url.host?.lowercased() == "chat" || url.path.lowercased().hasPrefix("/chat")) {
            let candidate = url.lastPathComponent.replacingOccurrences(of: "@", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !candidate.isEmpty && candidate.lowercased() != "chat" {
                pendingChatUsername = candidate.lowercased()
                return
            }
        }

        if scheme == "ton" {
            // ton://transfer/<address>?amount=<nanotons>&text=<comment>
            let dest = url.lastPathComponent
            let rawAmount = items.first(where: { $0.name == "amount" })?.value.flatMap(UInt64.init)
            let amountStr = rawAmount.map { String(format: "%.4f", Double($0) / 1_000_000_000.0) } ?? ""
            let comment = items.first(where: { $0.name == "text" })?.value ?? ""
            pendingTransfer = PendingTransferRequest(destination: dest, amount: amountStr, comment: comment)
        } else if scheme == "tc"
                    || scheme == "tonconnect"
                    || scheme == "gllit"
                    || scheme.hasSuffix("-tc")
                    || scheme == "tonkeeper"
                    || scheme == "mytonwallet"
                    || scheme == "tonhub"
                    || url.absoluteString.lowercased().contains("ton-connect")
                    || (items.contains(where: { $0.name == "v" }) && items.contains(where: { $0.name == "id" })) {
            // tc://?v=2&id=<clientId>&r=<json>
            guard let clientId = items.first(where: { $0.name == "id" })?.value, !clientId.isEmpty else { return }
            var manifestURL = ""
            var proofPayload: String? = nil
            if let rStr = items.first(where: { $0.name == "r" })?.value,
               let rData = rStr.data(using: .utf8),
               let json = try? JSONSerialization.jsonObject(with: rData) as? [String: Any] {
                manifestURL = (json["manifestUrl"] as? String) ?? ""
                if let reqItems = json["items"] as? [[String: Any]] {
                    for item in reqItems where (item["name"] as? String) == "ton_proof" {
                        proofPayload = item["payload"] as? String
                    }
                }
            }
            var req = TonConnectRequest(
                id: clientId,
                manifestURL: manifestURL,
                dAppName: URL(string: manifestURL)?.host ?? "TON dApp",
                dAppURL: manifestURL,
                tonProofPayload: proofPayload
            )
            pendingTonConnect = req

            // Fetch dApp manifest metadata if available (fast 2.5s timeout)
            if let mURL = URL(string: manifestURL) {
                Task {
                    var mReq = URLRequest(url: mURL)
                    mReq.timeoutInterval = 2.5
                    if let (data, _) = try? await URLSession.shared.data(for: mReq),
                       let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                        req.dAppName = (json["name"] as? String) ?? req.dAppName
                        req.dAppURL = (json["url"] as? String) ?? req.dAppURL
                        if self.pendingTonConnect?.id == req.id {
                            self.pendingTonConnect = req
                        }
                    }
                }
            }
        }
    }

    func executeJSTransaction(messages: [TonConnectDAppTxMessage], validUntil: UInt32) async throws -> String {
        guard let wallet else {
            throw NSError(domain: "com.gllit.wallet", code: -1, userInfo: [NSLocalizedDescriptionKey: "Кошелёк не найден"])
        }
        isSending = true
        defer { isSending = false }
        let bocB64 = try await tonConnect.executeDAppTransaction(
            wallet: wallet,
            client: client,
            messages: messages,
            validUntil: validUntil
        )
        Task { await refresh() }
        return bocB64
    }

    func approveTonConnect(_ request: TonConnectRequest) {
        guard let wallet else {
            errorMessage = "Сначала создайте или импортируйте кошелёк"
            pendingTonConnect = nil
            return
        }
        pendingTonConnect = nil
        Task {
            do {
                try await tonConnect.connect(wallet: wallet, request: request)
            } catch {
                errorMessage = "Не удалось подключиться к dApp: \(error.localizedDescription)"
            }
        }
    }

    func approveDAppTransaction() {
        guard let wallet else { return }
        Task {
            isSending = true
            defer { isSending = false }
            do {
                try await tonConnect.approvePendingTransaction(wallet: wallet, client: client)
                await refresh()
            } catch {
                errorMessage = "Ошибка dApp транзакции: \(error.localizedDescription)"
            }
        }
    }

    func rejectDAppTransaction() {
        Task {
            await tonConnect.rejectPendingTransaction()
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

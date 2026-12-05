import Foundation

public struct WalletOverview: Sendable {
    public let tonBalanceNanotons: UInt64
    public let gramBalanceRaw: UInt64
    public let gramDecimals: Int
    public let seqno: UInt32
    public let isActive: Bool
    public let isConnected: Bool
    public let masterchainSeqno: Int?
    public let tonUSDPrice: Double
    public let gramUSDPrice: Double
    public let transactions: [TonTransaction]

    public var tonBalance: Double {
        Double(tonBalanceNanotons) / 1_000_000_000.0
    }

    public var gramBalance: Double {
        Double(gramBalanceRaw) / pow(10.0, Double(gramDecimals))
    }

    public var totalUSDValue: Double {
        (tonBalance * tonUSDPrice) + (gramBalance * gramUSDPrice)
    }
}

public struct TonTransaction: Identifiable, Sendable {
    public let id: String
    public let timestamp: Date
    public let isIncoming: Bool
    public let amountNanotons: UInt64
    public let counterparty: String
    public let comment: String?

    public var amountTON: Double {
        Double(amountNanotons) / 1_000_000_000.0
    }
}

public enum TonAPIError: Error, LocalizedError {
    case networkError(String)
    case invalidResponse
    case rpcError(String)

    public var errorDescription: String? {
        switch self {
        case .networkError(let msg): return "Ошибка сети TON Mainnet: \(msg)"
        case .invalidResponse: return "Некорректный ответ от узла TON Mainnet."
        case .rpcError(let msg): return "Ошибка TON RPC: \(msg)"
        }
    }
}

/// Live TON Mainnet client (connected immediately to TonAPI v2 + TonCenter v2).
public final class TonMainnetClient: Sendable {
    /// Official GRAM PoW Jetton Master on TON Mainnet.
    public static let gramJettonMaster = "EQC47093oX5Xhb0xuk2lCr2RhS8rj-vul61u4W2UH5ORmG_O"

    private let session: URLSession
    private let tonAPIBase = URL(string: "https://tonapi.io/v2")!
    private let tonCenterBase = URL(string: "https://toncenter.com/api/v2")!

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func fetchOverview(for address: TonAddress) async throws -> WalletOverview {
        let friendly = address.toString(bounceable: false)

        async let masterchainTask = fetchMasterchainSeqno()
        async let accountTask = fetchAccountInfo(address: friendly)
        async let jettonsTask = fetchGramBalance(address: friendly)
        async let seqnoTask = fetchSeqno(address: friendly)
        async let ratesTask = fetchUSDRates()
        async let txsTask = fetchTransactions(address: friendly)

        let blockSeqno = try? await masterchainTask
        let (balance, isActive, accountReachable) = await accountTask
        let (gramRaw, gramDecimals) = (try? await jettonsTask) ?? (0, 9)
        let seqno = (try? await seqnoTask) ?? 0
        let (tonPrice, gramPrice) = (try? await ratesTask) ?? (0, 0)
        let txs = (try? await txsTask) ?? []

        let connected = (blockSeqno != nil) || accountReachable
        if !connected {
            throw TonAPIError.networkError("Нет ответа от узлов TON Mainnet")
        }

        return WalletOverview(
            tonBalanceNanotons: balance,
            gramBalanceRaw: gramRaw,
            gramDecimals: gramDecimals,
            seqno: seqno,
            isActive: isActive,
            isConnected: connected,
            masterchainSeqno: blockSeqno,
            tonUSDPrice: tonPrice,
            gramUSDPrice: gramPrice,
            transactions: txs
        )
    }

    public func sendBOC(_ bocData: Data) async throws {
        let url = tonCenterBase.appendingPathComponent("sendBoc")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let body = ["boc": bocData.base64EncodedString()]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw TonAPIError.invalidResponse
        }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw TonAPIError.invalidResponse
        }
        if let ok = json["ok"] as? Bool, ok {
            return
        }
        let errMsg = (json["error"] as? String) ?? "HTTP \(http.statusCode)"
        throw TonAPIError.rpcError(errMsg)
    }

    private func fetchMasterchainSeqno() async throws -> Int? {
        let url = tonCenterBase.appendingPathComponent("getMasterchainInfo")
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let result = json["result"] as? [String: Any],
              let last = result["last"] as? [String: Any],
              let seqno = last["seqno"] as? Int else {
            return nil
        }
        return seqno
    }

    private func fetchAccountInfo(address: String) async -> (UInt64, Bool, Bool) {
        let url = tonAPIBase.appendingPathComponent("blockchain/accounts/\(address)")
        if let (data, response) = try? await session.data(from: url),
           let http = response as? HTTPURLResponse {
            if http.statusCode == 404 {
                // Brand-new wallet on TON Mainnet (never funded yet) -> 0 TON, uninit, connected!
                return (0, false, true)
            }
            if (200...299).contains(http.statusCode),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                let balance = (json["balance"] as? NSNumber)?.uint64Value ?? 0
                let status = (json["status"] as? String) ?? "uninit"
                return (balance, status == "active", true)
            }
        }

        // Fallback to TonCenter getAddressBalance
        var components = URLComponents(url: tonCenterBase.appendingPathComponent("getAddressBalance"), resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "address", value: address)]
        if let (data, response) = try? await session.data(from: components.url!),
           let http = response as? HTTPURLResponse,
           (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let ok = json["ok"] as? Bool, ok,
           let balStr = json["result"] as? String,
           let bal = UInt64(balStr) {
            return (bal, bal > 0, true)
        }

        return (0, false, false)
    }

    private func fetchUSDRates() async throws -> (Double, Double) {
        var components = URLComponents(url: tonAPIBase.appendingPathComponent("rates"), resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "tokens", value: "ton,\(Self.gramJettonMaster)"),
            URLQueryItem(name: "currencies", value: "usd")
        ]
        let (data, response) = try await session.data(from: components.url!)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rates = json["rates"] as? [String: Any] else {
            return (0, 0)
        }
        let tonPrices = (rates["TON"] as? [String: Any])?["prices"] as? [String: Any]
        let tonUSD = (tonPrices?["USD"] as? NSNumber)?.doubleValue ?? 0

        let gramKey = (try? TonAddress(string: Self.gramJettonMaster).rawString) ?? Self.gramJettonMaster
        let gramPrices = ((rates[gramKey] ?? rates[Self.gramJettonMaster]) as? [String: Any])?["prices"] as? [String: Any]
        let gramUSD = (gramPrices?["USD"] as? NSNumber)?.doubleValue ?? 0

        return (tonUSD, gramUSD)
    }

    private func fetchGramBalance(address: String) async throws -> (UInt64, Int) {
        let url = tonAPIBase.appendingPathComponent("accounts/\(address)/jettons")
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            return (0, 9)
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let balances = json["balances"] as? [[String: Any]] else {
            return (0, 9)
        }
        let gramRawMaster = try? TonAddress(string: Self.gramJettonMaster).rawString
        for item in balances {
            guard let jetton = item["jetton"] as? [String: Any],
                  let masterAddr = jetton["address"] as? String else { continue }
            let symbol = (jetton["symbol"] as? String)?.uppercased()
            if masterAddr == gramRawMaster || masterAddr == Self.gramJettonMaster || symbol == "GRAM" || symbol == "GRM" {
                let rawStr = (item["balance"] as? String) ?? "0"
                let decimals = (jetton["decimals"] as? Int) ?? 9
                return (UInt64(rawStr) ?? 0, decimals)
            }
        }
        return (0, 9)
    }

    private func fetchSeqno(address: String) async throws -> UInt32 {
        let url = tonAPIBase.appendingPathComponent("wallet/\(address)/seqno")
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            return 0
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let seqno = json["seqno"] as? Int else {
            return 0
        }
        return UInt32(max(0, seqno))
    }

    private func fetchTransactions(address: String) async throws -> [TonTransaction] {
        var components = URLComponents(url: tonAPIBase.appendingPathComponent("blockchain/accounts/\(address)/transactions"), resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "limit", value: "20")]
        let (data, response) = try await session.data(from: components.url!)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            return []
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let txs = json["transactions"] as? [[String: Any]] else {
            return []
        }

        var result: [TonTransaction] = []
        for tx in txs {
            let hash = (tx["hash"] as? String) ?? UUID().uuidString
            let utime = (tx["utime"] as? TimeInterval) ?? 0
            let date = Date(timeIntervalSince1970: utime)

            if let inMsg = tx["in_msg"] as? [String: Any],
               let value = (inMsg["value"] as? NSNumber)?.uint64Value, value > 0 {
                let src = ((inMsg["source"] as? [String: Any])?["address"] as? String) ?? "Внешний"
                let comment = inMsg["decoded_body"] as? [String: Any]
                let text = comment?["text"] as? String
                result.append(TonTransaction(
                    id: hash,
                    timestamp: date,
                    isIncoming: true,
                    amountNanotons: value,
                    counterparty: src,
                    comment: text
                ))
            } else if let outMsgs = tx["out_msgs"] as? [[String: Any]], let first = outMsgs.first {
                let value = (first["value"] as? NSNumber)?.uint64Value ?? 0
                let dst = ((first["destination"] as? [String: Any])?["address"] as? String) ?? "Получатель"
                let comment = first["decoded_body"] as? [String: Any]
                let text = comment?["text"] as? String
                result.append(TonTransaction(
                    id: hash,
                    timestamp: date,
                    isIncoming: false,
                    amountNanotons: value,
                    counterparty: dst,
                    comment: text
                ))
            }
        }
        return result
    }
}

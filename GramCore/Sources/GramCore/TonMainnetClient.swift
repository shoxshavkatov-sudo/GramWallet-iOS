import Foundation

public struct AssetRate: Sendable {
    public let usdPrice: Double
    public let diff24h: String?

    public init(usdPrice: Double = 0, diff24h: String? = nil) {
        self.usdPrice = usdPrice
        self.diff24h = diff24h
    }
}

public struct WalletOverview: Sendable {
    public let tonBalanceNanotons: UInt64
    public let gramBalanceRaw: UInt64
    public let gramDecimals: Int
    public let usdtBalanceRaw: UInt64
    public let usdtDecimals: Int
    public let notBalanceRaw: UInt64
    public let notDecimals: Int
    public let seqno: UInt32
    public let isActive: Bool
    public let isConnected: Bool
    public let masterchainSeqno: Int?
    public let tonRate: AssetRate
    public let gramRate: AssetRate
    public let usdtRate: AssetRate
    public let notRate: AssetRate
    public let transactions: [TonTransaction]

    public var tonBalance: Double {
        Double(tonBalanceNanotons) / 1_000_000_000.0
    }

    public var gramBalance: Double {
        Double(gramBalanceRaw) / pow(10.0, Double(gramDecimals))
    }

    public var usdtBalance: Double {
        Double(usdtBalanceRaw) / pow(10.0, Double(usdtDecimals))
    }

    public var notBalance: Double {
        Double(notBalanceRaw) / pow(10.0, Double(notDecimals))
    }

    public var tonUSDPrice: Double { tonRate.usdPrice }
    public var gramUSDPrice: Double { gramRate.usdPrice }

    public var totalUSDValue: Double {
        (tonBalance * tonRate.usdPrice)
            + (gramBalance * gramRate.usdPrice)
            + (usdtBalance * usdtRate.usdPrice)
            + (notBalance * notRate.usdPrice)
    }

    public func updatingRates(
        ton: AssetRate,
        gram: AssetRate,
        usdt: AssetRate,
        not: AssetRate
    ) -> WalletOverview {
        WalletOverview(
            tonBalanceNanotons: tonBalanceNanotons,
            gramBalanceRaw: gramBalanceRaw,
            gramDecimals: gramDecimals,
            usdtBalanceRaw: usdtBalanceRaw,
            usdtDecimals: usdtDecimals,
            notBalanceRaw: notBalanceRaw,
            notDecimals: notDecimals,
            seqno: seqno,
            isActive: isActive,
            isConnected: isConnected,
            masterchainSeqno: masterchainSeqno,
            tonRate: ton,
            gramRate: gram,
            usdtRate: usdt,
            notRate: not,
            transactions: transactions
        )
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
    public static let usdtJettonMaster = "EQCxE6mUtQJKFnGfaROTKOt1lZbDiiX1kCixRv7Nw2Id_sDs"
    public static let notJettonMaster  = "EQAvlWFDxGF2lXm67y4yzC17wYKD9A0guwPkMs1gOsM__NOT"

    private let session: URLSession
    private let tonAPIBase = URL(string: "https://tonapi.io/v2")!
    private let tonCenterBase = URL(string: "https://toncenter.com/api/v2")!

    public init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = 10
            config.timeoutIntervalForResource = 15
            self.session = URLSession(configuration: config)
        }
    }

    public func fetchOverview(for address: TonAddress) async throws -> WalletOverview {
        let friendly = address.toString(bounceable: false)

        async let masterchainTask = fetchMasterchainSeqno()
        async let accountTask = fetchAccountInfo(address: friendly)
        async let jettonsTask = fetchJettonBalances(address: friendly)
        async let seqnoTask = fetchSeqno(address: friendly)
        async let ratesTask = fetchLiveRates()
        async let txsTask = fetchTransactions(address: friendly)

        let blockSeqno = try? await masterchainTask
        let (balance, isActive, accountReachable) = await accountTask
        let jettons = (try? await jettonsTask) ?? (0, 9, 0, 6, 0, 9)
        let seqno = (try? await seqnoTask) ?? 0
        let rates = (try? await ratesTask) ?? (AssetRate(), AssetRate(), AssetRate(usdPrice: 1.0), AssetRate())
        let txs = (try? await txsTask) ?? []

        let connected = (blockSeqno != nil) || accountReachable
        if !connected {
            throw TonAPIError.networkError("Нет ответа от узлов TON Mainnet")
        }

        return WalletOverview(
            tonBalanceNanotons: balance,
            gramBalanceRaw: jettons.0,
            gramDecimals: jettons.1,
            usdtBalanceRaw: jettons.2,
            usdtDecimals: jettons.3,
            notBalanceRaw: jettons.4,
            notDecimals: jettons.5,
            seqno: seqno,
            isActive: isActive,
            isConnected: connected,
            masterchainSeqno: blockSeqno,
            tonRate: rates.0,
            gramRate: rates.1,
            usdtRate: rates.2,
            notRate: rates.3,
            transactions: txs
        )
    }

    public func fetchLiveRates() async throws -> (AssetRate, AssetRate, AssetRate, AssetRate) {
        var components = URLComponents(url: tonAPIBase.appendingPathComponent("rates"), resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "tokens", value: "ton,\(Self.gramJettonMaster),\(Self.usdtJettonMaster),\(Self.notJettonMaster)"),
            URLQueryItem(name: "currencies", value: "usd")
        ]
        let (data, response) = try await session.data(from: components.url!)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rates = json["rates"] as? [String: Any] else {
            return (AssetRate(), AssetRate(), AssetRate(usdPrice: 1.0), AssetRate())
        }

        func parseRate(keys: [String]) -> AssetRate {
            for key in keys {
                if let entry = rates[key] as? [String: Any] {
                    let price = ((entry["prices"] as? [String: Any])?["USD"] as? NSNumber)?.doubleValue ?? 0
                    let diff = (entry["diff_24h"] as? [String: Any])?["USD"] as? String
                    return AssetRate(usdPrice: price, diff24h: diff)
                }
            }
            return AssetRate()
        }

        let ton = parseRate(keys: ["TON", "ton"])
        let gramRaw = (try? TonAddress(string: Self.gramJettonMaster).rawString) ?? ""
        let gram = parseRate(keys: [Self.gramJettonMaster, gramRaw])
        let usdtRaw = (try? TonAddress(string: Self.usdtJettonMaster).rawString) ?? ""
        let usdt = parseRate(keys: [Self.usdtJettonMaster, usdtRaw])
        let notRaw = (try? TonAddress(string: Self.notJettonMaster).rawString) ?? ""
        let not = parseRate(keys: [Self.notJettonMaster, notRaw])

        return (ton, gram, usdt.usdPrice > 0 ? usdt : AssetRate(usdPrice: 1.0), not)
    }

    public func sendBOC(_ bocData: Data) async throws {
        let base64 = bocData.base64EncodedString()

        // 1. Primary: TonAPI v2 /blockchain/message
        let tonAPIURL = tonAPIBase.appendingPathComponent("blockchain/message")
        var req1 = URLRequest(url: tonAPIURL)
        req1.httpMethod = "POST"
        req1.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req1.httpBody = try JSONSerialization.data(withJSONObject: ["boc": base64])

        if let (data, response) = try? await session.data(for: req1),
           let http = response as? HTTPURLResponse {
            if (200...299).contains(http.statusCode) {
                return
            }
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let err = json["error"] as? String {
                // If TonAPI explicitly rejected the BOC (e.g. insufficient funds / seqno), surface it
                if http.statusCode == 400 {
                    throw TonAPIError.rpcError(err)
                }
            }
        }

        // 2. Fallback: TonCenter v2 /sendBoc
        let url = tonCenterBase.appendingPathComponent("sendBoc")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["boc": base64])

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
                return (0, false, true)
            }
            if (200...299).contains(http.statusCode),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                let balance = (json["balance"] as? NSNumber)?.uint64Value ?? 0
                let status = (json["status"] as? String) ?? "uninit"
                return (balance, status == "active", true)
            }
        }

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

    private func fetchJettonBalances(address: String) async throws -> (UInt64, Int, UInt64, Int, UInt64, Int) {
        let url = tonAPIBase.appendingPathComponent("accounts/\(address)/jettons")
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let balances = json["balances"] as? [[String: Any]] else {
            return (0, 9, 0, 6, 0, 9)
        }

        let gramRawMaster = try? TonAddress(string: Self.gramJettonMaster).rawString
        let usdtRawMaster = try? TonAddress(string: Self.usdtJettonMaster).rawString
        let notRawMaster = try? TonAddress(string: Self.notJettonMaster).rawString

        var gram: (UInt64, Int) = (0, 9)
        var usdt: (UInt64, Int) = (0, 6)
        var not: (UInt64, Int) = (0, 9)

        for item in balances {
            guard let jetton = item["jetton"] as? [String: Any],
                  let masterAddr = jetton["address"] as? String else { continue }
            let symbol = (jetton["symbol"] as? String)?.uppercased()
            let rawVal = UInt64((item["balance"] as? String) ?? "0") ?? 0
            let decimals = (jetton["decimals"] as? Int) ?? 9

            if masterAddr == gramRawMaster || masterAddr == Self.gramJettonMaster || symbol == "GRAM" || symbol == "GRM" {
                gram = (rawVal, decimals)
            } else if masterAddr == usdtRawMaster || masterAddr == Self.usdtJettonMaster || symbol == "USDT" || symbol == "USD₮" {
                usdt = (rawVal, decimals)
            } else if masterAddr == notRawMaster || masterAddr == Self.notJettonMaster || symbol == "NOT" {
                not = (rawVal, decimals)
            }
        }
        return (gram.0, gram.1, usdt.0, usdt.1, not.0, not.1)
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

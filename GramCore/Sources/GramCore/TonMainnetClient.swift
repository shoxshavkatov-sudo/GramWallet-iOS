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
    public let lt: UInt64
    public let timestamp: Date
    public let isIncoming: Bool
    public let amountNanotons: UInt64
    public let feeNanotons: UInt64
    public let counterparty: String
    public let rawCounterparty: String
    public let comment: String?
    public let opcode: String?
    public let decodedOpName: String?
    public let isSuccess: Bool
    public let exitCode: Int
    public let isEncryptedComment: Bool
    public let rawPayloadHex: String?
    public let msgType: String

    public init(
        id: String,
        lt: UInt64 = 0,
        timestamp: Date,
        isIncoming: Bool,
        amountNanotons: UInt64,
        feeNanotons: UInt64 = 0,
        counterparty: String,
        rawCounterparty: String? = nil,
        comment: String? = nil,
        opcode: String? = nil,
        decodedOpName: String? = nil,
        isSuccess: Bool = true,
        exitCode: Int = 0,
        isEncryptedComment: Bool = false,
        rawPayloadHex: String? = nil,
        msgType: String = "Internal Message"
    ) {
        self.id = id
        self.lt = lt
        self.timestamp = timestamp
        self.isIncoming = isIncoming
        self.amountNanotons = amountNanotons
        self.feeNanotons = feeNanotons
        self.counterparty = counterparty
        self.rawCounterparty = rawCounterparty ?? counterparty
        self.comment = comment
        self.opcode = opcode
        self.decodedOpName = decodedOpName
        self.isSuccess = isSuccess
        self.exitCode = exitCode
        self.isEncryptedComment = isEncryptedComment
        self.rawPayloadHex = rawPayloadHex
        self.msgType = msgType
    }

    public var amountTON: Double {
        Double(amountNanotons) / 1_000_000_000.0
    }

    public var feeTON: Double {
        Double(feeNanotons) / 1_000_000_000.0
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

/// Live TON Mainnet client (connected immediately to TonAPI v2 + TonCenter v2 with automatic fallbacks).
public final class TonMainnetClient: Sendable {
    /// Official GRAM PoW Jetton Master on TON Mainnet.
    public static let gramJettonMaster = "EQC47093oX5Xhb0xuk2lCr2RhS8rj-vul61u4W2UH5ORmG_O"
    public static let usdtJettonMaster = "EQCxE6mUtQJKFnGfaROTKOt1lZbDiiX1kCixRv7Nw2Id_sDs"
    public static let notJettonMaster  = "EQAvlWFDxGF2lXm67y4yzC17wYKD9A0guwPkMs1gOsM__NOT"

    private let session: URLSession
    private let tonAPIBase = URL(string: "https://tonapi.io/v2")!
    private let tonCenterBase = URL(string: "https://toncenter.com/api/v2")!
    private let tonCenterV3Base = URL(string: "https://toncenter.com/api/v3")!

    public init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = 10
            config.timeoutIntervalForResource = 18
            config.waitsForConnectivity = false
            self.session = URLSession(configuration: config)
        }
    }

    private func dataWithRetry(for request: URLRequest, retries: Int = 1) async throws -> (Data, HTTPURLResponse) {
        var lastError: Error = TonAPIError.invalidResponse
        for attempt in 0...retries {
            do {
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse else {
                    throw TonAPIError.invalidResponse
                }
                if http.statusCode == 429 && attempt < retries {
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    continue
                }
                return (data, http)
            } catch {
                lastError = error
                if attempt < retries {
                    try? await Task.sleep(nanoseconds: 200_000_000)
                }
            }
        }
        throw lastError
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
        var ton = AssetRate()
        var gram = AssetRate()
        var usdt = AssetRate(usdPrice: 1.0)
        var not = AssetRate()

        // 1. Primary: CoinGecko (no TonAPI 1-req/s rate-limit collision)
        if let cgURL = URL(string: "https://api.coingecko.com/api/v3/simple/price?ids=the-open-network,tether,notcoin&vs_currencies=usd&include_24hr_change=true"),
           let (data, http) = try? await dataWithRetry(for: URLRequest(url: cgURL), retries: 0),
           (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            func cgRate(_ key: String) -> AssetRate {
                guard let entry = json[key] as? [String: Any],
                      let price = (entry["usd"] as? NSNumber)?.doubleValue else {
                    return AssetRate()
                }
                let chg = (entry["usd_24h_change"] as? NSNumber)?.doubleValue
                let diffStr = chg.map { String(format: "%+.2f%%", $0) }
                return AssetRate(usdPrice: price, diff24h: diffStr)
            }
            ton = cgRate("the-open-network")
            let cgUsdt = cgRate("tether")
            if cgUsdt.usdPrice > 0 { usdt = cgUsdt }
            not = cgRate("notcoin")
        }

        if ton.usdPrice > 0 && not.usdPrice > 0 {
            return (ton, gram, usdt, not)
        }

        // 2. Fallback: TonAPI v2 /rates
        var components = URLComponents(url: tonAPIBase.appendingPathComponent("rates"), resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "tokens", value: "ton,\(Self.gramJettonMaster),\(Self.usdtJettonMaster),\(Self.notJettonMaster)"),
            URLQueryItem(name: "currencies", value: "usd")
        ]
        let req = URLRequest(url: components.url!)
        if let (data, http) = try? await dataWithRetry(for: req),
           (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let rates = json["rates"] as? [String: Any] {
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

            if ton.usdPrice <= 0 { ton = parseRate(keys: ["TON", "ton", "GRAM"]) }
            let gramRaw = (try? TonAddress(string: Self.gramJettonMaster).rawString) ?? ""
            gram = parseRate(keys: [Self.gramJettonMaster, gramRaw])
            let usdtRaw = (try? TonAddress(string: Self.usdtJettonMaster).rawString) ?? ""
            let apiUsdt = parseRate(keys: [Self.usdtJettonMaster, usdtRaw])
            if apiUsdt.usdPrice > 0 { usdt = apiUsdt }
            let notRaw = (try? TonAddress(string: Self.notJettonMaster).rawString) ?? ""
            if not.usdPrice <= 0 { not = parseRate(keys: [Self.notJettonMaster, notRaw]) }
        }

        return (ton, gram, usdt, not)
    }

    public func sendBOC(_ bocData: Data) async throws {
        let base64 = bocData.base64EncodedString()

        // 1. Primary: TonAPI v2 /blockchain/message
        let tonAPIURL = tonAPIBase.appendingPathComponent("blockchain/message")
        var req1 = URLRequest(url: tonAPIURL)
        req1.httpMethod = "POST"
        req1.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req1.httpBody = try JSONSerialization.data(withJSONObject: ["boc": base64])

        if let (data, http) = try? await dataWithRetry(for: req1) {
            if (200...299).contains(http.statusCode) {
                return
            }
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let err = json["error"] as? String,
               http.statusCode == 400 {
                throw TonAPIError.rpcError(err)
            }
        }

        // 2. Fallback: TonCenter v2 /sendBoc
        let url = tonCenterBase.appendingPathComponent("sendBoc")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: ["boc": base64])

        let (data, http) = try await dataWithRetry(for: request)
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
        // 1. Primary: Tonhub v4 /block/latest (fast, avoids TonAPI rate limit)
        if let tonhubURL = URL(string: "https://mainnet-v4.tonhubapi.com/block/latest"),
           let (data, http) = try? await dataWithRetry(for: URLRequest(url: tonhubURL), retries: 0),
           (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let last = json["last"] as? [String: Any],
           let seqno = last["seqno"] as? Int {
            return seqno
        }

        // 2. Fallback: TonCenter v2 /getMasterchainInfo
        let url = tonCenterBase.appendingPathComponent("getMasterchainInfo")
        if let (data, http) = try? await dataWithRetry(for: URLRequest(url: url), retries: 0),
           (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let result = json["result"] as? [String: Any],
           let last = result["last"] as? [String: Any],
           let seqno = last["seqno"] as? Int {
            return seqno
        }

        // 3. Fallback: TonAPI v2 /blockchain/masterchain-head
        let apiURL = tonAPIBase.appendingPathComponent("blockchain/masterchain-head")
        if let (data, http) = try? await dataWithRetry(for: URLRequest(url: apiURL), retries: 0),
           (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let seqno = json["seqno"] as? Int {
            return seqno
        }
        return nil
    }

    private func fetchAccountInfo(address: String) async -> (UInt64, Bool, Bool) {
        let url = tonAPIBase.appendingPathComponent("blockchain/accounts/\(address)")
        if let (data, http) = try? await dataWithRetry(for: URLRequest(url: url)) {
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

        // Fallback: TonCenter getAddressInformation
        var components = URLComponents(url: tonCenterBase.appendingPathComponent("getAddressInformation"), resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "address", value: address)]
        if let (data, http) = try? await dataWithRetry(for: URLRequest(url: components.url!)),
           (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let ok = json["ok"] as? Bool, ok,
           let result = json["result"] as? [String: Any] {
            let bal = UInt64((result["balance"] as? String) ?? "0") ?? 0
            let state = (result["state"] as? String) ?? "uninitialized"
            return (bal, state == "active", true)
        }

        // Fallback 2: TonCenter v3 account
        var v3Comp = URLComponents(url: tonCenterV3Base.appendingPathComponent("account"), resolvingAgainstBaseURL: false)!
        v3Comp.queryItems = [URLQueryItem(name: "address", value: address)]
        if let (data, http) = try? await dataWithRetry(for: URLRequest(url: v3Comp.url!)),
           (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            let bal = UInt64((json["balance"] as? String) ?? "0") ?? 0
            let status = (json["status"] as? String) ?? "uninit"
            return (bal, status == "active", true)
        }

        return (0, false, false)
    }

    private func fetchJettonBalances(address: String) async throws -> (UInt64, Int, UInt64, Int, UInt64, Int) {
        let gramRawMaster = try? TonAddress(string: Self.gramJettonMaster).rawString
        let usdtRawMaster = try? TonAddress(string: Self.usdtJettonMaster).rawString
        let notRawMaster = try? TonAddress(string: Self.notJettonMaster).rawString

        var gram: (UInt64, Int) = (0, 9)
        var usdt: (UInt64, Int) = (0, 6)
        var not: (UInt64, Int) = (0, 9)

        let url = tonAPIBase.appendingPathComponent("accounts/\(address)/jettons")
        if let (data, http) = try? await dataWithRetry(for: URLRequest(url: url)),
           (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let balances = json["balances"] as? [[String: Any]] {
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

        // Fallback: TonCenter v3 /jetton/wallets
        var v3Comp = URLComponents(url: tonCenterV3Base.appendingPathComponent("jetton/wallets"), resolvingAgainstBaseURL: false)!
        v3Comp.queryItems = [
            URLQueryItem(name: "owner_address", value: address),
            URLQueryItem(name: "limit", value: "50")
        ]
        if let (data, http) = try? await dataWithRetry(for: URLRequest(url: v3Comp.url!)),
           (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let wallets = json["jetton_wallets"] as? [[String: Any]] {
            for w in wallets {
                guard let masterAddr = w["jetton"] as? String else { continue }
                let rawVal = UInt64((w["balance"] as? String) ?? "0") ?? 0
                if masterAddr == gramRawMaster || masterAddr == Self.gramJettonMaster {
                    gram = (rawVal, 9)
                } else if masterAddr == usdtRawMaster || masterAddr == Self.usdtJettonMaster {
                    usdt = (rawVal, 6)
                } else if masterAddr == notRawMaster || masterAddr == Self.notJettonMaster {
                    not = (rawVal, 9)
                }
            }
        }
        return (gram.0, gram.1, usdt.0, usdt.1, not.0, not.1)
    }

    public func fetchSeqno(address: String) async throws -> UInt32 {
        // 1. Primary: TonAPI v2
        let url = tonAPIBase.appendingPathComponent("wallet/\(address)/seqno")
        if let (data, http) = try? await dataWithRetry(for: URLRequest(url: url)),
           (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let seqno = json["seqno"] as? Int {
            return UInt32(max(0, seqno))
        }

        // 2. Fallback: TonCenter v2 runGetMethod seqno
        let tcURL = tonCenterBase.appendingPathComponent("runGetMethod")
        var req = URLRequest(url: tcURL)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: [
            "address": address,
            "method": "seqno",
            "stack": []
        ])
        if let (data, http) = try? await dataWithRetry(for: req),
           (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let result = json["result"] as? [String: Any],
           let stack = result["stack"] as? [[Any]],
           let first = stack.first, first.count >= 2,
           let hexStr = first[1] as? String {
            let cleaned = hexStr.replacingOccurrences(of: "0x", with: "")
            if let val = UInt32(cleaned, radix: 16) {
                return val
            }
        }
        return 0
    }

    private func fetchTransactions(address: String) async throws -> [TonTransaction] {
        var components = URLComponents(url: tonAPIBase.appendingPathComponent("blockchain/accounts/\(address)/transactions"), resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "limit", value: "25")]
        if let (data, http) = try? await dataWithRetry(for: URLRequest(url: components.url!)),
           (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let txs = json["transactions"] as? [[String: Any]] {
            return parseTonAPITransactions(txs)
        }

        // Fallback: TonCenter v2 getTransactions
        var tcComp = URLComponents(url: tonCenterBase.appendingPathComponent("getTransactions"), resolvingAgainstBaseURL: false)!
        tcComp.queryItems = [
            URLQueryItem(name: "address", value: address),
            URLQueryItem(name: "limit", value: "25")
        ]
        if let (data, http) = try? await dataWithRetry(for: URLRequest(url: tcComp.url!)),
           (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let txs = json["result"] as? [[String: Any]] {
            return parseTonCenterTransactions(txs)
        }

        return []
    }

    private func parseTonAPITransactions(_ txs: [[String: Any]]) -> [TonTransaction] {
        var result: [TonTransaction] = []
        for tx in txs {
            let hash = (tx["hash"] as? String) ?? UUID().uuidString
            let lt = (tx["lt"] as? NSNumber)?.uint64Value ?? UInt64((tx["lt"] as? String) ?? "0") ?? 0
            let utime = (tx["utime"] as? TimeInterval) ?? 0
            let date = Date(timeIntervalSince1970: utime)
            let fee = (tx["total_fees"] as? NSNumber)?.uint64Value ?? 0
            let success = (tx["success"] as? Bool) ?? true
            let computePhase = tx["compute_phase"] as? [String: Any]
            let exitCode = (computePhase?["exit_code"] as? Int) ?? 0

            if let inMsg = tx["in_msg"] as? [String: Any],
               let value = (inMsg["value"] as? NSNumber)?.uint64Value, value > 0 {
                let rawSrc = ((inMsg["source"] as? [String: Any])?["address"] as? String) ?? "Внешний"
                let decodedBody = inMsg["decoded_body"] as? [String: Any]
                let text = decodedBody?["text"] as? String
                let opcode = inMsg["op_code"] as? String
                let opName = inMsg["decoded_op_name"] as? String
                let isEncrypted = (opName?.lowercased().contains("encrypted") == true) || (opcode == "0x2167da4b")
                let rawBody = inMsg["raw_body"] as? String
                let msgType = (inMsg["msg_type"] as? String) ?? "Internal Message"

                result.append(TonTransaction(
                    id: hash,
                    lt: lt,
                    timestamp: date,
                    isIncoming: true,
                    amountNanotons: value,
                    feeNanotons: fee,
                    counterparty: rawSrc,
                    rawCounterparty: rawSrc,
                    comment: text,
                    opcode: opcode,
                    decodedOpName: opName,
                    isSuccess: success,
                    exitCode: exitCode,
                    isEncryptedComment: isEncrypted,
                    rawPayloadHex: rawBody,
                    msgType: msgType
                ))
            } else if let outMsgs = tx["out_msgs"] as? [[String: Any]], let first = outMsgs.first {
                let value = (first["value"] as? NSNumber)?.uint64Value ?? 0
                let rawDst = ((first["destination"] as? [String: Any])?["address"] as? String) ?? "Получатель"
                let decodedBody = first["decoded_body"] as? [String: Any]
                let text = decodedBody?["text"] as? String
                let opcode = first["op_code"] as? String
                let opName = first["decoded_op_name"] as? String
                let isEncrypted = (opName?.lowercased().contains("encrypted") == true) || (opcode == "0x2167da4b")
                let rawBody = first["raw_body"] as? String
                let msgType = (first["msg_type"] as? String) ?? "Internal Message"

                result.append(TonTransaction(
                    id: hash,
                    lt: lt,
                    timestamp: date,
                    isIncoming: false,
                    amountNanotons: value,
                    feeNanotons: fee,
                    counterparty: rawDst,
                    rawCounterparty: rawDst,
                    comment: text,
                    opcode: opcode,
                    decodedOpName: opName,
                    isSuccess: success,
                    exitCode: exitCode,
                    isEncryptedComment: isEncrypted,
                    rawPayloadHex: rawBody,
                    msgType: msgType
                ))
            }
        }
        return result
    }

    private func parseTonCenterTransactions(_ txs: [[String: Any]]) -> [TonTransaction] {
        var result: [TonTransaction] = []
        for tx in txs {
            let txId = tx["transaction_id"] as? [String: Any]
            let hash = (txId?["hash"] as? String) ?? UUID().uuidString
            let lt = UInt64((txId?["lt"] as? String) ?? "0") ?? 0
            let utime = (tx["utime"] as? TimeInterval) ?? 0
            let date = Date(timeIntervalSince1970: utime)
            let fee = UInt64((tx["fee"] as? String) ?? "0") ?? 0

            if let inMsg = tx["in_msg"] as? [String: Any],
               let valStr = inMsg["value"] as? String,
               let value = UInt64(valStr), value > 0 {
                let src = (inMsg["source"] as? String) ?? "Внешний"
                let msg = (inMsg["message"] as? String)
                result.append(TonTransaction(
                    id: hash,
                    lt: lt,
                    timestamp: date,
                    isIncoming: true,
                    amountNanotons: value,
                    feeNanotons: fee,
                    counterparty: src,
                    rawCounterparty: src,
                    comment: (msg?.isEmpty == false) ? msg : nil,
                    opcode: nil,
                    decodedOpName: "TON Transfer",
                    isSuccess: true,
                    exitCode: 0,
                    isEncryptedComment: false,
                    rawPayloadHex: nil,
                    msgType: "Internal Message (TonCenter)"
                ))
            } else if let outMsgs = tx["out_msgs"] as? [[String: Any]], let first = outMsgs.first {
                let value = UInt64((first["value"] as? String) ?? "0") ?? 0
                let dst = (first["destination"] as? String) ?? "Получатель"
                let msg = (first["message"] as? String)
                result.append(TonTransaction(
                    id: hash,
                    lt: lt,
                    timestamp: date,
                    isIncoming: false,
                    amountNanotons: value,
                    feeNanotons: fee,
                    counterparty: dst,
                    rawCounterparty: dst,
                    comment: (msg?.isEmpty == false) ? msg : nil,
                    opcode: nil,
                    decodedOpName: "TON Transfer",
                    isSuccess: true,
                    exitCode: 0,
                    isEncryptedComment: false,
                    rawPayloadHex: nil,
                    msgType: "Internal Message (TonCenter)"
                ))
            }
        }
        return result
    }

    // MARK: - NFTs, TON DNS (.ton), and Jetton Wallet Lookup

    public func fetchNFTs(address: String) async -> [TonNFTItem] {
        var comps = URLComponents(url: tonAPIBase.appendingPathComponent("accounts/\(address)/nfts"), resolvingAgainstBaseURL: false)!
        comps.queryItems = [
            URLQueryItem(name: "limit", value: "20"),
            URLQueryItem(name: "indirect_ownership", value: "true")
        ]
        guard let url = comps.url,
              let (data, http) = try? await dataWithRetry(for: URLRequest(url: url), retries: 0),
              (200...299).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let items = json["nft_items"] as? [[String: Any]] else {
            return []
        }

        return items.compactMap { item in
            guard let addr = item["address"] as? String else { return nil }
            let meta = item["metadata"] as? [String: Any]
            let col = item["collection"] as? [String: Any]
            let dns = item["dns"] as? String
            let name = (dns?.isEmpty == false ? dns : (meta?["name"] as? String)) ?? "TON NFT"
            let colName = (col?["name"] as? String) ?? (dns != nil ? "TON DNS" : "Коллекция")
            var imageURL: String? = nil
            if let previews = item["previews"] as? [[String: Any]],
               let best = previews.last(where: { ($0["resolution"] as? String) == "500x500" }) ?? previews.last {
                imageURL = best["url"] as? String
            } else {
                imageURL = meta?["image"] as? String
            }
            return TonNFTItem(
                id: addr,
                address: addr,
                name: name,
                collectionName: colName,
                imageURL: imageURL,
                isDNS: dns != nil || name.hasSuffix(".ton") || name.hasSuffix(".t.me")
            )
        }
    }

    public func resolveDomain(_ domain: String) async -> String? {
        let clean = domain.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard clean.hasSuffix(".ton") || clean.hasSuffix(".t.me") else { return nil }
        let url = tonAPIBase.appendingPathComponent("dns/\(clean)/resolve")
        guard let (data, http) = try? await dataWithRetry(for: URLRequest(url: url), retries: 0),
              (200...299).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let wallet = json["wallet"] as? [String: Any],
              let addr = wallet["address"] as? String else {
            return nil
        }
        return addr
    }

    public func fetchJettonWalletAddress(owner: String, jettonMaster: String) async -> String? {
        let url = tonAPIBase.appendingPathComponent("accounts/\(owner)/jettons")
        let masterRaw = try? TonAddress(string: jettonMaster).rawString
        if let (data, http) = try? await dataWithRetry(for: URLRequest(url: url), retries: 0),
           (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let balances = json["balances"] as? [[String: Any]] {
            for item in balances {
                if let jetton = item["jetton"] as? [String: Any],
                   let mAddr = jetton["address"] as? String,
                   (mAddr == jettonMaster || mAddr == masterRaw),
                   let wa = item["wallet_address"] as? [String: Any],
                   let jwAddr = wa["address"] as? String {
                    return jwAddr
                }
            }
        }
        return nil
    }
}

public struct TonNFTItem: Identifiable, Sendable {
    public let id: String
    public let address: String
    public let name: String
    public let collectionName: String
    public let imageURL: String?
    public let isDNS: Bool
}

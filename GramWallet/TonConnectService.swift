import CryptoKit
import Foundation
import GramCore
import Security

struct TonConnectSession: Codable, Identifiable, Equatable {
    let id: String // dApp client_id (hex)
    let sessionPrivateKeyHex: String
    let sessionPublicKeyHex: String
    let dAppName: String
    let dAppURL: String
    let createdAt: Date
}

struct TonConnectDAppTxMessage: Identifiable, Sendable {
    let id = UUID()
    let address: String
    let amountNanotons: UInt64
    let payloadBase64: String?
    let stateInitBase64: String?
}

struct TonConnectPendingTx: Identifiable {
    let id: String // JSON-RPC id
    let session: TonConnectSession
    let validUntil: UInt32
    let messages: [TonConnectDAppTxMessage]
    var totalNanotons: UInt64 {
        messages.reduce(0) { $0 + $1.amountNanotons }
    }
}

/// Real TON Connect v2 HTTP Bridge + NaCl (Curve25519 + XSalsa20-Poly1305) service.
@MainActor
final class TonConnectService: ObservableObject {
    @Published var sessions: [TonConnectSession] = []
    @Published var pendingDAppTx: TonConnectPendingTx?

    private let bridgeBase = "https://bridge.tonapi.io/bridge"
    private var sseTasks: [String: Task<Void, Never>] = [:]
    private weak var viewModel: WalletViewModel?
    private lazy var sseSession: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 300
        config.timeoutIntervalForResource = 3600
        return URLSession(configuration: config)
    }()
    private lazy var bridgeSession: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 5
        config.timeoutIntervalForResource = 8
        config.waitsForConnectivity = false
        return URLSession(configuration: config)
    }()

    init() {
        loadSessions()
    }

    func attach(viewModel: WalletViewModel) {
        self.viewModel = viewModel
        startListeners()
    }

    func loadSessions() {
        guard let data = KeychainStorage.loadTonConnectSessions(),
              let decoded = try? JSONDecoder().decode([TonConnectSession].self, from: data) else {
            return
        }
        sessions = decoded
    }

    private func saveSessions() {
        if let data = try? JSONEncoder().encode(sessions) {
            try? KeychainStorage.saveTonConnectSessions(data)
        }
    }

    func buildConnectResponse(
        wallet: TonWalletInstance,
        domain: String,
        tonProofPayload: String?
    ) throws -> [String: Any] {
        let stateInitB64 = try wallet.stateInitBOCBase64()
        let pubKeyHex = wallet.publicKey.map { String(format: "%02x", $0) }.joined()

        var items: [[String: Any]] = [
            [
                "name": "ton_addr",
                "address": wallet.address.rawString,
                "network": "-239",
                "walletStateInit": stateInitB64,
                "publicKey": pubKeyHex
            ]
        ]

        if let proofPayload = tonProofPayload {
            let cleanDomain = domain.isEmpty ? "ton.org" : domain
            let domainBytes = Data(cleanDomain.utf8)
            let timestamp = UInt64(Date().timeIntervalSince1970)
            var message = Data("ton-proof-item-v2/".utf8)
            var wc = Int32(0).bigEndian
            message.append(Data(bytes: &wc, count: 4))
            message.append(wallet.address.hash)
            var domLen = UInt32(domainBytes.count).littleEndian
            message.append(Data(bytes: &domLen, count: 4))
            message.append(domainBytes)
            var tsLE = timestamp.littleEndian
            message.append(Data(bytes: &tsLE, count: 8))
            message.append(Data(proofPayload.utf8))

            let msgHash = Data(SHA256.hash(data: message))
            var fullMsg = Data([0xff, 0xff])
            fullMsg.append(Data("ton-connect".utf8))
            fullMsg.append(msgHash)
            let finalHash = Data(SHA256.hash(data: fullMsg))
            let sig = try wallet.sign(finalHash)

            items.append([
                "name": "ton_proof",
                "proof": [
                    "timestamp": timestamp,
                    "domain": [
                        "lengthBytes": domainBytes.count,
                        "value": cleanDomain
                    ],
                    "signature": sig.base64EncodedString(),
                    "payload": proofPayload
                ]
            ])
        }

        return [
            "event": "connect",
            "id": Int64(Date().timeIntervalSince1970 * 1000),
            "payload": [
                "device": [
                    "platform": "iphone",
                    "appName": "GLLIT WALLET",
                    "appVersion": "1.1",
                    "maxProtocolVersion": 2,
                    "features": [
                        "SendTransaction",
                        ["name": "SendTransaction", "maxMessages": 4]
                    ]
                ],
                "items": items
            ]
        ]
    }

    func registerLocalSession(id: String, dAppName: String, dAppURL: String) {
        let session = TonConnectSession(
            id: id,
            sessionPrivateKeyHex: "",
            sessionPublicKeyHex: "",
            dAppName: dAppName,
            dAppURL: dAppURL,
            createdAt: Date()
        )
        sessions.removeAll { $0.dAppURL == dAppURL || $0.id == id }
        sessions.append(session)
        saveSessions()
    }

    func executeDAppTransaction(
        wallet: TonWalletInstance,
        client: TonMainnetClient,
        messages: [TonConnectDAppTxMessage],
        validUntil: UInt32
    ) async throws -> String {
        let seqno = (try? await client.fetchSeqno(address: wallet.address.toString(bounceable: false))) ?? 0
        let mapped: [(TonAddress, UInt64, Bool, String?, String?)] = try messages.map { msg in
            let addr = try TonAddress(string: msg.address)
            return (addr, msg.amountNanotons, !msg.address.hasPrefix("UQ"), msg.payloadBase64, msg.stateInitBase64)
        }
        let boc = try wallet.createDAppTransferBOC(messages: mapped, seqno: seqno, validUntil: validUntil)
        try await client.sendBOC(boc)
        return boc.base64EncodedString()
    }

    func connect(wallet: TonWalletInstance, request: TonConnectRequest) async throws {
        let priv = Curve25519.KeyAgreement.PrivateKey()
        let privHex = priv.rawRepresentation.map { String(format: "%02x", $0) }.joined()
        let pubHex = priv.publicKey.rawRepresentation.map { String(format: "%02x", $0) }.joined()

        let domain = URL(string: request.dAppURL)?.host ?? URL(string: request.manifestURL)?.host ?? "ton.org"
        let responseObj = try buildConnectResponse(
            wallet: wallet,
            domain: domain,
            tonProofPayload: request.tonProofPayload
        )

        let jsonData = try JSONSerialization.data(withJSONObject: responseObj)
        try await sendEncryptedBridgeMessage(
            plainData: jsonData,
            fromPrivateKeyHex: privHex,
            fromPublicKeyHex: pubHex,
            toClientIdHex: request.id
        )

        let session = TonConnectSession(
            id: request.id,
            sessionPrivateKeyHex: privHex,
            sessionPublicKeyHex: pubHex,
            dAppName: request.dAppName,
            dAppURL: request.dAppURL,
            createdAt: Date()
        )
        sessions.removeAll { $0.id == session.id }
        sessions.append(session)
        saveSessions()
        startListener(for: session)
    }

    func approvePendingTransaction(wallet: TonWalletInstance, client: TonMainnetClient) async throws {
        guard let tx = pendingDAppTx else { return }
        let seqno = (try? await client.fetchSeqno(address: wallet.address.toString(bounceable: false))) ?? 0
        let mapped: [(TonAddress, UInt64, Bool, String?, String?)] = try tx.messages.map { msg in
            let addr = try TonAddress(string: msg.address)
            return (addr, msg.amountNanotons, !msg.address.hasPrefix("UQ"), msg.payloadBase64, msg.stateInitBase64)
        }
        let boc = try wallet.createDAppTransferBOC(messages: mapped, seqno: seqno, validUntil: tx.validUntil)
        try await client.sendBOC(boc)

        let reply: [String: Any] = [
            "id": tx.id,
            "result": boc.base64EncodedString()
        ]
        let replyData = try JSONSerialization.data(withJSONObject: reply)
        try await sendEncryptedBridgeMessage(
            plainData: replyData,
            fromPrivateKeyHex: tx.session.sessionPrivateKeyHex,
            fromPublicKeyHex: tx.session.sessionPublicKeyHex,
            toClientIdHex: tx.session.id
        )
        pendingDAppTx = nil
    }

    func rejectPendingTransaction() async {
        guard let tx = pendingDAppTx else { return }
        let reply: [String: Any] = [
            "id": tx.id,
            "error": ["code": 300, "message": "User rejected the transaction"]
        ]
        if let replyData = try? JSONSerialization.data(withJSONObject: reply) {
            try? await sendEncryptedBridgeMessage(
                plainData: replyData,
                fromPrivateKeyHex: tx.session.sessionPrivateKeyHex,
                fromPublicKeyHex: tx.session.sessionPublicKeyHex,
                toClientIdHex: tx.session.id
            )
        }
        pendingDAppTx = nil
    }

    func disconnectSession(_ session: TonConnectSession) {
        sseTasks[session.id]?.cancel()
        sseTasks[session.id] = nil
        sessions.removeAll { $0.id == session.id }
        saveSessions()
    }

    func startListeners() {
        for session in sessions {
            startListener(for: session)
        }
    }

    private func startListener(for session: TonConnectSession) {
        guard !session.sessionPublicKeyHex.isEmpty, !session.sessionPrivateKeyHex.isEmpty else { return }
        sseTasks[session.id]?.cancel()
        let bridge = self.bridgeBase
        let urlSession = self.sseSession
        sseTasks[session.id] = Task { [weak self] in
            guard let url = URL(string: "\(bridge)/events?client_id=\(session.sessionPublicKeyHex)") else { return }
            while !Task.isCancelled {
                do {
                    let (bytes, _) = try await urlSession.bytes(from: url)
                    for try await line in bytes.lines {
                        if Task.isCancelled { break }
                        guard line.hasPrefix("data:") else { continue }
                        let rawJSON = String(line.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                        guard let data = rawJSON.data(using: .utf8),
                              let envelope = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                              let fromHex = envelope["from"] as? String,
                              let msgB64 = envelope["message"] as? String,
                              let msgData = Data(base64Encoded: msgB64),
                              let privData = Data(tcHex: session.sessionPrivateKeyHex),
                              let peerPubData = Data(tcHex: fromHex),
                              let decrypted = try? NaClBox.open(combined: msgData, ourPrivateKey: privData, theirPublicKey: peerPubData),
                              let rpc = try? JSONSerialization.jsonObject(with: decrypted) as? [String: Any] else {
                            continue
                        }
                        self?.handleRPC(rpc, session: session)
                    }
                } catch {
                    try? await Task.sleep(nanoseconds: 3_000_000_000)
                }
            }
        }
    }

    private func handleRPC(_ rpc: [String: Any], session: TonConnectSession) {
        let method = rpc["method"] as? String ?? ""
        let rpcId = (rpc["id"] as? String) ?? String((rpc["id"] as? Int) ?? 0)
        if method == "disconnect" {
            disconnectSession(session)
            return
        }
        if method == "sendTransaction",
           let paramsArr = rpc["params"] as? [String],
           let firstParam = paramsArr.first,
           let pData = firstParam.data(using: .utf8),
           let txJson = try? JSONSerialization.jsonObject(with: pData) as? [String: Any],
           let rawMsgs = txJson["messages"] as? [[String: Any]] {
            let validUntil = UInt32((txJson["valid_until"] as? Int) ?? Int(Date().timeIntervalSince1970) + 300)
            let parsed: [TonConnectDAppTxMessage] = rawMsgs.compactMap { m in
                guard let addr = m["address"] as? String,
                      let amtStr = m["amount"] as? String,
                      let amt = UInt64(amtStr) else { return nil }
                return TonConnectDAppTxMessage(
                    address: addr,
                    amountNanotons: amt,
                    payloadBase64: m["payload"] as? String,
                    stateInitBase64: m["stateInit"] as? String
                )
            }
            if !parsed.isEmpty {
                pendingDAppTx = TonConnectPendingTx(
                    id: rpcId,
                    session: session,
                    validUntil: validUntil,
                    messages: parsed
                )
            }
        }
    }

    private func sendEncryptedBridgeMessage(
        plainData: Data,
        fromPrivateKeyHex: String,
        fromPublicKeyHex: String,
        toClientIdHex: String
    ) async throws {
        guard let privData = Data(tcHex: fromPrivateKeyHex),
              let peerPubData = Data(tcHex: toClientIdHex) else {
            throw NSError(domain: "com.gllit.tonconnect", code: -1)
        }
        let sealed = try NaClBox.seal(plaintext: plainData, ourPrivateKey: privData, theirPublicKey: peerPubData)
        guard let url = URL(string: "\(bridgeBase)/message?client_id=\(fromPublicKeyHex)&to=\(toClientIdHex)&ttl=300") else {
            throw NSError(domain: "com.gllit.tonconnect", code: -2)
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.httpBody = sealed.base64EncodedData()
        let (_, response) = try await bridgeSession.data(for: req)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(domain: "com.gllit.tonconnect", code: -3)
        }
    }
}

// MARK: - Pure Swift NaCl crypto_box (X25519 + HSalsa20 + XSalsa20 + Poly1305)

private enum NaClBox {
    static func seal(plaintext: Data, ourPrivateKey: Data, theirPublicKey: Data) throws -> Data {
        let shared = try x25519SharedSecret(ourPrivateKey: ourPrivateKey, theirPublicKey: theirPublicKey)
        let beforenm = hsalsa20(key: shared, nonce16: Data(repeating: 0, count: 16))
        var nonce = Data(count: 24)
        _ = nonce.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 24, $0.baseAddress!) }
        let subkey = hsalsa20(key: beforenm, nonce16: Data(nonce.prefix(16)))
        let cipher = xsalsa20Poly1305Seal(plaintext: plaintext, key: subkey, nonce24: nonce)
        return nonce + cipher
    }

    static func open(combined: Data, ourPrivateKey: Data, theirPublicKey: Data) throws -> Data {
        guard combined.count > 40 else { throw NSError(domain: "NaClBox", code: -1) }
        let nonce = Data(combined.prefix(24))
        let ciphertext = Data(combined.dropFirst(24))
        let shared = try x25519SharedSecret(ourPrivateKey: ourPrivateKey, theirPublicKey: theirPublicKey)
        let beforenm = hsalsa20(key: shared, nonce16: Data(repeating: 0, count: 16))
        let subkey = hsalsa20(key: beforenm, nonce16: Data(nonce.prefix(16)))
        return try xsalsa20Poly1305Open(ciphertext: ciphertext, key: subkey, nonce24: nonce)
    }

    private static func x25519SharedSecret(ourPrivateKey: Data, theirPublicKey: Data) throws -> Data {
        let priv = try Curve25519.KeyAgreement.PrivateKey(rawRepresentation: ourPrivateKey)
        let pub = try Curve25519.KeyAgreement.PublicKey(rawRepresentation: theirPublicKey)
        let secret = try priv.sharedSecretFromKeyAgreement(with: pub)
        return secret.withUnsafeBytes { Data($0) }
    }

    private static func rotl32(_ v: UInt32, _ c: UInt32) -> UInt32 {
        (v << c) | (v >> (32 - c))
    }

    private static func loadLE32(_ data: Data, _ offset: Int) -> UInt32 {
        UInt32(data[offset])
            | (UInt32(data[offset + 1]) << 8)
            | (UInt32(data[offset + 2]) << 16)
            | (UInt32(data[offset + 3]) << 24)
    }

    private static func storeLE32(_ v: UInt32) -> [UInt8] {
        [UInt8(v & 0xff), UInt8((v >> 8) & 0xff), UInt8((v >> 16) & 0xff), UInt8((v >> 24) & 0xff)]
    }

    private static func salsa20Core(_ input: [UInt32], addInput: Bool) -> [UInt32] {
        var x = input
        for _ in 0..<10 {
            x[4]  ^= rotl32(x[0] &+ x[12], 7);  x[8]  ^= rotl32(x[4] &+ x[0], 9);  x[12] ^= rotl32(x[8] &+ x[4], 13); x[0]  ^= rotl32(x[12] &+ x[8], 18)
            x[9]  ^= rotl32(x[5] &+ x[1], 7);   x[13] ^= rotl32(x[9] &+ x[5], 9);  x[1]  ^= rotl32(x[13] &+ x[9], 13); x[5]  ^= rotl32(x[1] &+ x[13], 18)
            x[14] ^= rotl32(x[10] &+ x[6], 7);  x[2]  ^= rotl32(x[14] &+ x[10], 9);x[6]  ^= rotl32(x[2] &+ x[14], 13); x[10] ^= rotl32(x[6] &+ x[2], 18)
            x[3]  ^= rotl32(x[15] &+ x[11], 7); x[7]  ^= rotl32(x[3] &+ x[15], 9); x[11] ^= rotl32(x[7] &+ x[3], 13); x[15] ^= rotl32(x[11] &+ x[7], 18)

            x[1]  ^= rotl32(x[0] &+ x[3], 7);   x[2]  ^= rotl32(x[1] &+ x[0], 9);  x[3]  ^= rotl32(x[2] &+ x[1], 13); x[0]  ^= rotl32(x[3] &+ x[2], 18)
            x[6]  ^= rotl32(x[5] &+ x[4], 7);   x[7]  ^= rotl32(x[6] &+ x[5], 9);  x[4]  ^= rotl32(x[7] &+ x[6], 13); x[5]  ^= rotl32(x[4] &+ x[7], 18)
            x[11] ^= rotl32(x[10] &+ x[9], 7);  x[8]  ^= rotl32(x[11] &+ x[10], 9);x[9]  ^= rotl32(x[8] &+ x[11], 13); x[10] ^= rotl32(x[9] &+ x[8], 18)
            x[12] ^= rotl32(x[15] &+ x[14], 7); x[13] ^= rotl32(x[12] &+ x[15], 9);x[14] ^= rotl32(x[13] &+ x[12], 13);x[15] ^= rotl32(x[14] &+ x[13], 18)
        }
        if addInput {
            for i in 0..<16 { x[i] = x[i] &+ input[i] }
        }
        return x
    }

    private static func hsalsa20(key: Data, nonce16: Data) -> Data {
        let sigma: [UInt32] = [0x61707865, 0x3320646e, 0x79622d32, 0x6b206574]
        let state: [UInt32] = [
            sigma[0],
            loadLE32(key, 0), loadLE32(key, 4), loadLE32(key, 8), loadLE32(key, 12),
            sigma[1],
            loadLE32(nonce16, 0), loadLE32(nonce16, 4), loadLE32(nonce16, 8), loadLE32(nonce16, 12),
            sigma[2],
            loadLE32(key, 16), loadLE32(key, 20), loadLE32(key, 24), loadLE32(key, 28),
            sigma[3]
        ]
        let out = salsa20Core(state, addInput: false)
        var bytes: [UInt8] = []
        for idx in [0, 5, 10, 15, 6, 7, 8, 9] {
            bytes.append(contentsOf: storeLE32(out[idx]))
        }
        return Data(bytes)
    }

    private static func salsa20Keystream(key: Data, nonce8: Data, length: Int) -> Data {
        let sigma: [UInt32] = [0x61707865, 0x3320646e, 0x79622d32, 0x6b206574]
        var result = Data()
        result.reserveCapacity(length)
        var counter: UInt64 = 0
        while result.count < length {
            let state: [UInt32] = [
                sigma[0],
                loadLE32(key, 0), loadLE32(key, 4), loadLE32(key, 8), loadLE32(key, 12),
                sigma[1],
                loadLE32(nonce8, 0), loadLE32(nonce8, 4),
                UInt32(counter & 0xffffffff), UInt32((counter >> 32) & 0xffffffff),
                sigma[2],
                loadLE32(key, 16), loadLE32(key, 20), loadLE32(key, 24), loadLE32(key, 28),
                sigma[3]
            ]
            let block = salsa20Core(state, addInput: true)
            for w in block {
                result.append(contentsOf: storeLE32(w))
            }
            counter += 1
        }
        return Data(result.prefix(length))
    }

    private static func xsalsa20Poly1305Seal(plaintext: Data, key: Data, nonce24: Data) -> Data {
        let nonce8 = Data(nonce24.suffix(8))
        let stream = salsa20Keystream(key: key, nonce8: nonce8, length: 32 + plaintext.count)
        let polyKey = Data(stream.prefix(32))
        var ciphertext = Data(count: plaintext.count)
        for i in 0..<plaintext.count {
            ciphertext[i] = plaintext[i] ^ stream[32 + i]
        }
        let tag = poly1305(message: ciphertext, key: polyKey)
        return tag + ciphertext
    }

    private static func xsalsa20Poly1305Open(ciphertext: Data, key: Data, nonce24: Data) throws -> Data {
        guard ciphertext.count >= 16 else { throw NSError(domain: "NaClBox", code: -2) }
        let tag = Data(ciphertext.prefix(16))
        let body = Data(ciphertext.dropFirst(16))
        let nonce8 = Data(nonce24.suffix(8))
        let stream = salsa20Keystream(key: key, nonce8: nonce8, length: 32 + body.count)
        let polyKey = Data(stream.prefix(32))
        let expectedTag = poly1305(message: body, key: polyKey)
        guard tag == expectedTag else { throw NSError(domain: "NaClBox", code: -3) }
        var plain = Data(count: body.count)
        for i in 0..<body.count {
            plain[i] = body[i] ^ stream[32 + i]
        }
        return plain
    }

    private static func poly1305(message: Data, key: Data) -> Data {
        var r = [UInt32](repeating: 0, count: 17)
        var h = [UInt32](repeating: 0, count: 17)
        var c = [UInt32](repeating: 0, count: 17)
        for j in 0..<16 { r[j] = UInt32(key[j]) }
        r[3] &= 15; r[7] &= 15; r[11] &= 15; r[15] &= 15
        r[4] &= 252; r[8] &= 252; r[12] &= 252

        var offset = 0
        while offset < message.count {
            let chunkLen = min(16, message.count - offset)
            for j in 0..<17 { c[j] = 0 }
            for j in 0..<chunkLen { c[j] = UInt32(message[offset + j]) }
            c[chunkLen] = 1
            for j in 0..<17 { h[j] += c[j] }

            var d = [UInt32](repeating: 0, count: 17)
            for i in 0..<17 {
                var sum: UInt32 = 0
                for j in 0...i { sum += h[j] * r[i - j] }
                for j in (i + 1)..<17 { sum += 320 * h[j] * r[i + 17 - j] }
                d[i] = sum
            }
            h = d
            var carry: UInt32 = 0
            for j in 0..<16 {
                h[j] += carry
                carry = h[j] >> 8
                h[j] &= 255
            }
            h[16] += carry
            carry = 5 * (h[16] >> 2)
            h[16] &= 3
            for j in 0..<16 {
                h[j] += carry
                carry = h[j] >> 8
                h[j] &= 255
            }
            h[16] += carry
            offset += chunkLen
        }

        // Freeze mod 2^130 - 5
        var g = h
        var carry: UInt32 = 5
        for j in 0..<16 {
            g[j] += carry
            carry = g[j] >> 8
            g[j] &= 255
        }
        g[16] += carry
        let negative = (g[16] >> 2) == 0
        if !negative {
            g[16] &= 3
            h = g
        }

        var out = Data(count: 16)
        var addCarry: UInt32 = 0
        for j in 0..<16 {
            let sum = h[j] + UInt32(key[16 + j]) + addCarry
            out[j] = UInt8(sum & 0xff)
            addCarry = sum >> 8
        }
        return out
    }
}

private extension Data {
    init?(tcHex: String) {
        let clean = tcHex.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count % 2 == 0 else { return nil }
        var data = Data(capacity: clean.count / 2)
        var idx = clean.startIndex
        while idx < clean.endIndex {
            let next = clean.index(idx, offsetBy: 2)
            guard let byte = UInt8(clean[idx..<next], radix: 16) else { return nil }
            data.append(byte)
            idx = next
        }
        self = data
    }
}

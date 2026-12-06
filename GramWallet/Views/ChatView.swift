import AVFoundation
import CryptoKit
import GramCore
import SwiftUI
import UserNotifications

struct ChatMessage: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let senderUsername: String
    let senderName: String
    let senderAddress: String?
    let senderPubKeyHex: String?
    let signatureHex: String?
    let text: String
    let audioBase64: String?
    let audioDuration: Double?
    let timestamp: TimeInterval
    var isOnChain: Bool? = nil
}

struct ChatConversation: Codable, Identifiable, Equatable, Sendable {
    let id: String
    var peerUsername: String
    var peerDisplayName: String
    var peerAddress: String?
    var messages: [ChatMessage]

    var lastMessageText: String {
        guard let last = messages.last else { return "Начните переписку" }
        if last.audioBase64 != nil { return "🎤 Голосовое сообщение" }
        return last.text
    }

    var lastTimestamp: Date {
        if let ts = messages.last?.timestamp {
            return Date(timeIntervalSince1970: ts)
        }
        return Date()
    }
}

// MARK: - Voice Recorder & Player Manager

@MainActor
final class VoiceAudioManager: NSObject, ObservableObject, AVAudioPlayerDelegate {
    static let shared = VoiceAudioManager()

    @Published var isRecording = false
    @Published var recordingSeconds: TimeInterval = 0
    @Published var playingMessageId: String?
    @Published var recordingError: String?

    private var recorder: AVAudioRecorder?
    private var player: AVAudioPlayer?
    private var recordingURL: URL?
    private var timer: Timer?

    func startRecording() {
        recordingError = nil
        Task { @MainActor [weak self] in
            guard let self else { return }
            let granted = await AVAudioApplication.requestRecordPermission()
            guard granted else {
                self.recordingError = "Нет доступа к микрофону. Разрешите в Настройках."
                return
            }
            do {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
                try session.setActive(true)
                let url = FileManager.default.temporaryDirectory
                    .appendingPathComponent("voice_\(UUID().uuidString).m4a")
                let settings: [String: Any] = [
                    AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                    AVSampleRateKey: 44100,
                    AVNumberOfChannelsKey: 1,
                    AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue,
                    AVEncoderBitRateKey: 32000
                ]
                let rec = try AVAudioRecorder(url: url, settings: settings)
                guard rec.prepareToRecord(), rec.record() else {
                    self.recordingError = "Не удалось запустить запись."
                    return
                }
                self.recorder = rec
                self.recordingURL = url
                self.recordingSeconds = 0
                self.isRecording = true
                self.timer?.invalidate()
                self.timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
                    Task { @MainActor in
                        self?.recordingSeconds += 0.25
                    }
                }
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            } catch {
                self.recordingError = error.localizedDescription
            }
        }
    }

    func stopRecording() -> (Data, Double)? {
        timer?.invalidate()
        timer = nil
        recorder?.stop()
        recorder = nil
        isRecording = false
        let duration = max(1.0, recordingSeconds)
        recordingSeconds = 0
        guard let url = recordingURL,
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        try? FileManager.default.removeItem(at: url)
        recordingURL = nil
        return (data, duration)
    }

    func cancelRecording() {
        timer?.invalidate()
        timer = nil
        recorder?.stop()
        recorder = nil
        isRecording = false
        recordingSeconds = 0
        if let url = recordingURL {
            try? FileManager.default.removeItem(at: url)
        }
        recordingURL = nil
    }

    func togglePlayback(messageId: String, audioBase64: String) {
        if playingMessageId == messageId {
            player?.stop()
            player = nil
            playingMessageId = nil
            return
        }
        guard let data = Data(base64Encoded: audioBase64) else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
            let p = try AVAudioPlayer(data: data)
            p.delegate = self
            p.play()
            player = p
            playingMessageId = messageId
        } catch {}
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.playingMessageId = nil
            self.player = nil
        }
    }
}

// MARK: - Decentralized TON-Signed Chat Service

@MainActor
final class ChatService: ObservableObject {
    static let shared = ChatService()
    static let adminWalletAddress = "UQCNsf50vAm1auU7vYbjZgATEinCDbLrAApMHKTPgX1tRCl8"

    @Published var conversations: [ChatConversation] = []
    @Published var isSending = false
    @Published var verifiedUsernames: Set<String> = []

    private let storageKey = "gllit_chat_conversations_v3"
    private let verifiedStorageKey = "gllit_verified_usernames_v1"
    private let verifiedRegistryTopic = "gllit_ton_verified_registry_v1"
    private let relayBase = "https://ntfy.sh"
    private var pollTask: Task<Void, Never>?

    init() {
        load()
        loadVerified()
    }

    static func isAdmin(address: String) -> Bool {
        address.trimmingCharacters(in: .whitespacesAndNewlines) == adminWalletAddress
    }

    func isVerified(_ username: String) -> Bool {
        verifiedUsernames.contains(Self.cleanUsername(username))
    }

    private func loadVerified() {
        if let arr = UserDefaults.standard.array(forKey: verifiedStorageKey) as? [String] {
            verifiedUsernames = Set(arr.map { Self.cleanUsername($0) }.filter { !$0.isEmpty })
        }
    }

    private func saveVerified() {
        UserDefaults.standard.set(Array(verifiedUsernames).sorted(), forKey: verifiedStorageKey)
    }

    func setVerified(username: String, verified: Bool, adminAddress: String) async {
        guard Self.isAdmin(address: adminAddress) else { return }
        let clean = Self.cleanUsername(username)
        guard !clean.isEmpty else { return }
        if verified {
            verifiedUsernames.insert(clean)
        } else {
            verifiedUsernames.remove(clean)
        }
        saveVerified()

        guard let url = URL(string: "\(relayBase)/\(verifiedRegistryTopic)") else { return }
        let payload: [String: Any] = [
            "username": clean,
            "verified": verified,
            "admin": adminAddress,
            "ts": Date().timeIntervalSince1970
        ]
        guard let body = try? JSONSerialization.data(withJSONObject: payload) else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.httpBody = body
        req.timeoutInterval = 5
        _ = try? await URLSession.shared.data(for: req)
    }

    func refreshVerifiedRegistry() async {
        guard let url = URL(string: "\(relayBase)/\(verifiedRegistryTopic)/json?poll=1&since=all") else { return }
        var req = URLRequest(url: url)
        req.timeoutInterval = 5
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let raw = String(data: data, encoding: .utf8) else { return }
        var state: [String: (Bool, Double)] = [:]
        for line in raw.split(separator: "\n") {
            guard let lineData = line.data(using: .utf8),
                  let env = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                  let msgStr = env["message"] as? String,
                  let msgData = msgStr.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: msgData) as? [String: Any],
                  let admin = obj["admin"] as? String,
                  Self.isAdmin(address: admin),
                  let uname = obj["username"] as? String,
                  let verified = obj["verified"] as? Bool else {
                continue
            }
            let clean = Self.cleanUsername(uname)
            let ts = obj["ts"] as? Double ?? 0
            if let prev = state[clean], prev.1 > ts { continue }
            state[clean] = (verified, ts)
        }
        if !state.isEmpty {
            var next = verifiedUsernames
            for (uname, (isVer, _)) in state {
                if isVer { next.insert(uname) } else { next.remove(uname) }
            }
            verifiedUsernames = next
            saveVerified()
        }
    }

    static func cleanUsername(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "@", with: "")
            .filter { $0.isLetter || $0.isNumber || $0 == "_" }
    }

    static func shareLink(for username: String) -> String {
        let clean = cleanUsername(username)
        return "gllit://chat/@\(clean)"
    }

    private func sha256Hex(_ input: String) -> String {
        let digest = SHA256.hash(data: Data(input.utf8))
        return digest.prefix(16).map { String(format: "%02x", $0) }.joined()
    }

    func roomTopic(userA: String, userB: String) -> String {
        let a = Self.cleanUsername(userA)
        let b = Self.cleanUsername(userB)
        let pair = a < b ? "\(a):\(b)" : "\(b):\(a)"
        return "gllit_ton_dm_\(sha256Hex(pair))"
    }

    func directoryTopic(for username: String) -> String {
        "gllit_ton_dir_\(sha256Hex(Self.cleanUsername(username)))"
    }

    func publishProfile(username: String, displayName: String, address: String) async {
        let clean = Self.cleanUsername(username)
        guard !clean.isEmpty else { return }
        let topic = directoryTopic(for: clean)
        guard let url = URL(string: "\(relayBase)/\(topic)") else { return }
        let payload: [String: Any] = [
            "username": clean,
            "displayName": displayName,
            "address": address,
            "ts": Date().timeIntervalSince1970
        ]
        guard let body = try? JSONSerialization.data(withJSONObject: payload) else { return }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.httpBody = body
        req.timeoutInterval = 5
        _ = try? await URLSession.shared.data(for: req)
    }

    func lookupUser(_ username: String) async -> (displayName: String, address: String?) {
        let clean = Self.cleanUsername(username)
        guard !clean.isEmpty else { return ("@\(username)", nil) }
        let topic = directoryTopic(for: clean)
        guard let url = URL(string: "\(relayBase)/\(topic)/json?poll=1&since=all") else {
            return ("@\(clean)", nil)
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 5
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let raw = String(data: data, encoding: .utf8) else {
            return ("@\(clean)", nil)
        }
        var foundName = "@\(clean)"
        var foundAddr: String? = nil
        for line in raw.split(separator: "\n") {
            guard let lineData = line.data(using: .utf8),
                  let env = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                  let msgStr = env["message"] as? String,
                  let msgData = msgStr.data(using: .utf8),
                  let profile = try? JSONSerialization.jsonObject(with: msgData) as? [String: Any] else {
                continue
            }
            if let dn = profile["displayName"] as? String, !dn.isEmpty {
                foundName = dn
            }
            if let addr = profile["address"] as? String, !addr.isEmpty {
                foundAddr = addr
            }
        }
        return (foundName, foundAddr)
    }

    func openOrCreateConversation(peerUsername: String, peerDisplayName: String? = nil, peerAddress: String? = nil) -> ChatConversation {
        let clean = Self.cleanUsername(peerUsername)
        if let idx = conversations.firstIndex(where: { $0.peerUsername == clean }) {
            if let dn = peerDisplayName, !dn.isEmpty {
                conversations[idx].peerDisplayName = dn
            }
            if let addr = peerAddress, !addr.isEmpty {
                conversations[idx].peerAddress = addr
            }
            save()
            return conversations[idx]
        }
        let conv = ChatConversation(
            id: clean,
            peerUsername: clean,
            peerDisplayName: peerDisplayName ?? "@\(clean)",
            peerAddress: peerAddress,
            messages: []
        )
        conversations.insert(conv, at: 0)
        save()
        return conv
    }

    func sendMessage(
        text: String,
        audioBase64: String? = nil,
        audioDuration: Double? = nil,
        myUsername: String,
        myName: String,
        wallet: TonWalletInstance?,
        to peerUsername: String
    ) async {
        let cleanText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let me = Self.cleanUsername(myUsername)
        let peer = Self.cleanUsername(peerUsername)
        guard (!cleanText.isEmpty || audioBase64 != nil), !me.isEmpty, !peer.isEmpty else { return }

        let ts = Date().timeIntervalSince1970
        let id = UUID().uuidString

        var sigHex: String? = nil
        var pubHex: String? = nil
        let myAddr = wallet?.address.toString(bounceable: false)
        if let wallet {
            let digest = Data(SHA256.hash(data: Data("\(id):\(me):\(cleanText):\(Int(ts))".utf8)))
            if let sig = try? wallet.sign(digest) {
                sigHex = sig.map { String(format: "%02x", $0) }.joined()
                pubHex = wallet.publicKey.map { String(format: "%02x", $0) }.joined()
            }
        }

        let msg = ChatMessage(
            id: id,
            senderUsername: me,
            senderName: myName,
            senderAddress: myAddr,
            senderPubKeyHex: pubHex,
            signatureHex: sigHex,
            text: cleanText,
            audioBase64: audioBase64,
            audioDuration: audioDuration,
            timestamp: ts
        )

        appendMessage(msg, peerUsername: peer)

        let topic = roomTopic(userA: me, userB: peer)
        guard let url = URL(string: "\(relayBase)/\(topic)"),
              let body = try? JSONEncoder().encode(msg) else { return }

        isSending = true
        defer { isSending = false }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.httpBody = body
        req.timeoutInterval = 8
        _ = try? await URLSession.shared.data(for: req)
    }

    func startPolling(myUsername: String, peerUsername: String) {
        stopPolling()
        let me = Self.cleanUsername(myUsername)
        let peer = Self.cleanUsername(peerUsername)
        guard !me.isEmpty, !peer.isEmpty else { return }

        pollTask = Task {
            while !Task.isCancelled {
                await fetchMessages(myUsername: me, peerUsername: peer)
                try? await Task.sleep(nanoseconds: 2_200_000_000)
            }
        }
    }

    func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    func fetchMessages(myUsername: String, peerUsername: String) async {
        let topic = roomTopic(userA: myUsername, userB: peerUsername)
        guard let url = URL(string: "\(relayBase)/\(topic)/json?poll=1&since=all") else { return }
        var req = URLRequest(url: url)
        req.timeoutInterval = 6
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let raw = String(data: data, encoding: .utf8) else {
            return
        }

        var fetched: [ChatMessage] = []
        for line in raw.split(separator: "\n") {
            guard let lineData = line.data(using: .utf8),
                  let env = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                  let msgStr = env["message"] as? String,
                  let msgData = msgStr.data(using: .utf8),
                  let chatMsg = try? JSONDecoder().decode(ChatMessage.self, from: msgData) else {
                continue
            }
            fetched.append(chatMsg)
        }

        if !fetched.isEmpty {
            let cleanPeer = Self.cleanUsername(peerUsername)
            for m in fetched {
                appendMessage(m, peerUsername: cleanPeer)
            }
        }
    }

    func syncOnChainMessages(transactions: [TonTransaction], myUsername: String, peerUsername: String) {
        let cleanPeer = Self.cleanUsername(peerUsername)
        let cleanMe = Self.cleanUsername(myUsername)
        let conv = conversations.first(where: { $0.peerUsername == cleanPeer })
        let peerAddr = (conv?.peerAddress ?? (peerUsername.count >= 48 ? peerUsername : "")).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !peerAddr.isEmpty else { return }

        let peerAddrNorm = (try? TonAddress(string: peerAddr).toString(bounceable: false)) ?? peerAddr

        for tx in transactions {
            guard let comment = tx.comment?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !comment.isEmpty else { continue }
            let cpNorm = (try? TonAddress(string: tx.counterparty).toString(bounceable: false)) ?? tx.counterparty
            let cpRawNorm = (try? TonAddress(string: tx.rawCounterparty).toString(bounceable: false)) ?? tx.rawCounterparty
            let matches = (cpNorm == peerAddrNorm) || (cpRawNorm == peerAddrNorm)
            guard matches else { continue }

            let senderU = tx.isIncoming ? cleanPeer : cleanMe
            let msg = ChatMessage(
                id: "ton_\(tx.id)",
                senderUsername: senderU,
                senderName: tx.isIncoming ? (conv?.peerDisplayName ?? "@\(cleanPeer)") : "Вы",
                senderAddress: tx.isIncoming ? peerAddrNorm : nil,
                senderPubKeyHex: nil,
                signatureHex: "onchain",
                text: comment,
                audioBase64: nil,
                audioDuration: nil,
                timestamp: tx.timestamp.timeIntervalSince1970,
                isOnChain: true
            )
            appendMessage(msg, peerUsername: cleanPeer)
        }
    }

    func recordLocalOnChainMessage(text: String, myUsername: String, myName: String, peerUsername: String) {
        let me = Self.cleanUsername(myUsername)
        let cleanPeer = Self.cleanUsername(peerUsername)
        let msg = ChatMessage(
            id: "ton_local_\(UUID().uuidString)",
            senderUsername: me,
            senderName: myName,
            senderAddress: nil,
            senderPubKeyHex: nil,
            signatureHex: "onchain",
            text: text,
            audioBase64: nil,
            audioDuration: nil,
            timestamp: Date().timeIntervalSince1970,
            isOnChain: true
        )
        appendMessage(msg, peerUsername: cleanPeer)
    }

    func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    private func schedulePushIfNeeded(for msg: ChatMessage, peerUsername: String) {
        let myU = Self.cleanUsername(UserDefaults.standard.string(forKey: "chatUsername") ?? "")
        guard msg.senderUsername != myU,
              Date().timeIntervalSince1970 - msg.timestamp < 180 else { return }

        let content = UNMutableNotificationContent()
        content.title = msg.senderName.isEmpty ? "@\(msg.senderUsername)" : msg.senderName
        content.body = msg.audioBase64 != nil ? "🎤 Голосовое сообщение" : msg.text
        content.sound = .default

        let req = UNNotificationRequest(identifier: "gllit_msg_\(msg.id)", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(req)
    }

    private func appendMessage(_ msg: ChatMessage, peerUsername: String) {
        if let idx = conversations.firstIndex(where: { $0.peerUsername == peerUsername }) {
            if !conversations[idx].messages.contains(where: { $0.id == msg.id }) {
                conversations[idx].messages.append(msg)
                conversations[idx].messages.sort { $0.timestamp < $1.timestamp }
                if msg.senderUsername == peerUsername, let addr = msg.senderAddress, !addr.isEmpty {
                    conversations[idx].peerAddress = addr
                }
                let updated = conversations.remove(at: idx)
                conversations.insert(updated, at: 0)
                save()
                schedulePushIfNeeded(for: msg, peerUsername: peerUsername)
            }
        } else {
            let conv = ChatConversation(
                id: peerUsername,
                peerUsername: peerUsername,
                peerDisplayName: msg.senderUsername == peerUsername ? msg.senderName : "@\(peerUsername)",
                peerAddress: msg.senderUsername == peerUsername ? msg.senderAddress : nil,
                messages: [msg]
            )
            conversations.insert(conv, at: 0)
            save()
            schedulePushIfNeeded(for: msg, peerUsername: peerUsername)
        }
    }

    func deleteConversation(at offsets: IndexSet) {
        conversations.remove(atOffsets: offsets)
        save()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([ChatConversation].self, from: data) else {
            return
        }
        conversations = decoded
    }

    private func save() {
        if let data = try? JSONEncoder().encode(conversations) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}

// MARK: - Chat List View (Redesigned Cover)

struct ChatView: View {
    var initialPeerUsername: String? = nil

    @EnvironmentObject var viewModel: WalletViewModel
    @ObservedObject private var chatService = ChatService.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @AppStorage("chatUsername") private var chatUsername = ""
    @AppStorage("profileName") private var profileName = "GLLIT User"
    @State private var searchText = ""
    @State private var activePeerUsername: String?
    @State private var usernameDraft = ""
    @State private var showSetUsername = false
    @State private var isSearchingUser = false

    private var screenBg: Color {
        colorScheme == .dark ? .black : Color(.systemGroupedBackground)
    }

    private var filteredConversations: [ChatConversation] {
        let q = ChatService.cleanUsername(searchText)
        if q.isEmpty { return chatService.conversations }
        return chatService.conversations.filter {
            $0.peerUsername.contains(q) || $0.peerDisplayName.lowercased().contains(q)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if chatUsername.isEmpty {
                    Section {
                        VStack(spacing: 14) {
                            ZStack {
                                RadialGradient(
                                    colors: [Color.blue.opacity(0.28), Color.cyan.opacity(0.10), .clear],
                                    center: .center,
                                    startRadius: 8,
                                    endRadius: 70
                                )
                                .frame(width: 120, height: 86)

                                Image(systemName: "bubble.left.and.text.bubble.right.fill")
                                    .font(.system(size: 32, weight: .semibold))
                                    .foregroundStyle(.blue)
                                    .frame(width: 64, height: 64)
                                    .background(
                                        Circle()
                                            .fill(Color.blue.opacity(colorScheme == .dark ? 0.16 : 0.10))
                                    )
                                    .overlay(
                                        Circle()
                                            .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.18 : 0.7), lineWidth: 0.8)
                                    )
                            }

                            VStack(spacing: 5) {
                                Text("TON Мессенджер")
                                    .font(.system(size: 20, weight: .bold, design: .rounded))
                                Text("Задайте @username — сообщения подписываются ключом вашего кошелька и отправляются бесплатно.")
                                    .font(.system(.subheadline, design: .rounded))
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }

                            Button {
                                usernameDraft = ""
                                showSetUsername = true
                            } label: {
                                Label("Выбрать @username", systemImage: "at")
                                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                    .foregroundStyle(.primary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 46)
                            }
                            .buttonStyle(TrueGlassCapsuleButtonStyle(tint: .blue))
                        }
                        .padding(.vertical, 10)
                    }
                    .listRowBackground(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(.ultraThinMaterial)
                            .overlay(
                                RoundedRectangle(cornerRadius: 24, style: .continuous)
                                    .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.7), lineWidth: 0.8)
                            )
                    )
                }

                let cleanedSearch = ChatService.cleanUsername(searchText)
                if !cleanedSearch.isEmpty && cleanedSearch != ChatService.cleanUsername(chatUsername) {
                    Section("Глобальный поиск") {
                        Button {
                            startChatWith(username: cleanedSearch)
                        } label: {
                            HStack(spacing: 12) {
                                Circle()
                                    .fill(Color.blue.gradient)
                                    .frame(width: 44, height: 44)
                                    .overlay(
                                        Text(String(cleanedSearch.prefix(1)).uppercased())
                                            .font(.headline.bold())
                                            .foregroundStyle(.white)
                                    )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Написать @\(cleanedSearch)")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Text("Нажмите, чтобы открыть чат")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if isSearchingUser {
                                    ProgressView()
                                } else {
                                    Image(systemName: "arrow.right.circle.fill")
                                        .foregroundStyle(.blue)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                        .listRowBackground(glassListRowBackground)
                    }
                }

                if filteredConversations.isEmpty && cleanedSearch.isEmpty {
                    ContentUnavailableView(
                        "Чатов пока нет",
                        systemImage: "bubble.left.and.bubble.right",
                        description: Text("Введите @username собеседника в поиске сверху или отправьте другу свою ссылку.")
                    )
                    .listRowBackground(Color.clear)
                } else if !filteredConversations.isEmpty {
                    Section {
                        ForEach(filteredConversations) { conv in
                            Button {
                                activePeerUsername = conv.peerUsername
                            } label: {
                                HStack(spacing: 14) {
                                    Circle()
                                        .fill(LinearGradient(colors: [.blue, .cyan], startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(width: 48, height: 48)
                                        .overlay(
                                            Text(String(conv.peerDisplayName.replacingOccurrences(of: "@", with: "").prefix(1)).uppercased())
                                                .font(.title3.bold())
                                                .foregroundStyle(.white)
                                        )
                                        .liquidGlassAvatarRing(lineWidth: 2.5)

                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 4) {
                                            Text(conv.peerDisplayName)
                                                .font(.system(.body, design: .rounded, weight: .semibold))
                                                .foregroundStyle(.primary)
                                            if chatService.isVerified(conv.peerUsername) {
                                                VerifiedBadge()
                                            }
                                            Spacer()
                                            Text(conv.lastTimestamp.formatted(date: .omitted, time: .shortened))
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                        Text(conv.lastMessageText)
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                            .listRowBackground(glassListRowBackground)
                        }
                        .onDelete { offsets in
                            chatService.deleteConversation(at: offsets)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(screenBg.ignoresSafeArea())
            .searchable(text: $searchText, prompt: "Поиск по @username")
            .navigationTitle("Чаты")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    if !chatUsername.isEmpty {
                        ShareLink(item: ChatService.shareLink(for: chatUsername)) {
                            Image(systemName: "square.and.arrow.up")
                        }
                    }
                }
            }
            .navigationDestination(item: $activePeerUsername) { peer in
                ChatThreadView(peerUsername: peer)
                    .environmentObject(viewModel)
            }
            .onAppear {
                chatService.requestNotificationPermission()
                Task { await chatService.refreshVerifiedRegistry() }
                if let initial = initialPeerUsername {
                    let clean = ChatService.cleanUsername(initial)
                    if !clean.isEmpty {
                        startChatWith(username: clean)
                    }
                }
            }
            .alert("Ваш @username", isPresented: $showSetUsername) {
                TextField("например: shox", text: $usernameDraft)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button("Сохранить") {
                    let clean = ChatService.cleanUsername(usernameDraft)
                    if !clean.isEmpty {
                        chatUsername = clean
                        Task {
                            await chatService.publishProfile(
                                username: clean,
                                displayName: profileName,
                                address: viewModel.friendlyAddress
                            )
                        }
                    }
                }
                Button("Отмена", role: .cancel) {}
            }
        }
    }

    @ViewBuilder
    private var glassListRowBackground: some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.clear)
                .glassEffect(.clear, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.7), lineWidth: 0.7)
                )
        }
        #else
        RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(.ultraThinMaterial)
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.7), lineWidth: 0.7)
            )
        #endif
    }

    private func startChatWith(username: String) {
        if chatUsername.isEmpty {
            usernameDraft = ""
            showSetUsername = true
            return
        }
        isSearchingUser = true
        Task {
            let info = await chatService.lookupUser(username)
            _ = chatService.openOrCreateConversation(
                peerUsername: username,
                peerDisplayName: info.displayName,
                peerAddress: info.address
            )
            isSearchingUser = false
            searchText = ""
            activePeerUsername = ChatService.cleanUsername(username)
        }
    }
}

// MARK: - Telegram iOS 26 Chat Thread (No Frosted Bars, Glass Bubbles, Voice Messages)

private struct ChatThreadView: View {
    let peerUsername: String

    @EnvironmentObject var viewModel: WalletViewModel
    @ObservedObject private var chatService = ChatService.shared
    @ObservedObject private var voice = VoiceAudioManager.shared
    @AppStorage("chatUsername") private var chatUsername = ""
    @AppStorage("profileName") private var profileName = "GLLIT User"
    @AppStorage("chatOnChainMode") private var onChainMode = true
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @State private var messageText = ""
    @State private var showSendTON = false
    @State private var onChainError: String?

    private var conversation: ChatConversation? {
        chatService.conversations.first(where: { $0.peerUsername == peerUsername })
    }

    private var messages: [ChatMessage] {
        conversation?.messages ?? []
    }

    private var myCleanUsername: String {
        ChatService.cleanUsername(chatUsername)
    }

    private var peerName: String {
        conversation?.peerDisplayName ?? "@\(peerUsername)"
    }

    var body: some View {
        ZStack {
            (colorScheme == .dark ? Color.black : Color(.systemGroupedBackground))
                .ignoresSafeArea()

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(messages) { msg in
                            let isMine = msg.senderUsername == myCleanUsername
                            messageBubble(msg: msg, isMine: isMine)
                                .id(msg.id)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 12)
                    .padding(.bottom, 16)
                }
                .onChange(of: messages.count) { _, _ in
                    if let lastId = messages.last?.id {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                            proxy.scrollTo(lastId, anchor: .bottom)
                        }
                    }
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        // Floating Telegram iOS 26 Top Bar (NO frosted background bar behind it)
        .safeAreaInset(edge: .top) {
            HStack(spacing: 12) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.primary)
                }
                .buttonStyle(TrueGlassCircleButtonStyle(size: 38))

                Spacer()

                VStack(spacing: 3) {
                    HStack(spacing: 4) {
                        Text(peerName)
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        if chatService.isVerified(peerUsername) {
                            VerifiedBadge()
                        }
                    }
                    Button {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            onChainMode.toggle()
                        }
                    } label: {
                        Text(onChainMode ? "⛓ TON Блокчейн (~0.004 TON)" : "⚡️ Бесплатно (0 TON)")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(onChainMode ? .blue : .secondary)
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                Circle()
                    .fill(LinearGradient(colors: [.blue, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 38, height: 38)
                    .overlay(
                        Text(String(peerName.replacingOccurrences(of: "@", with: "").prefix(1)).uppercased())
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                    )
                    .liquidGlassAvatarRing(lineWidth: 2)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
        }
        // Floating Telegram iOS 26 Bottom Toolbar (NO frosted background bar behind it)
        .safeAreaInset(edge: .bottom) {
            if voice.isRecording {
                HStack(spacing: 10) {
                    Button {
                        voice.cancelRecording()
                    } label: {
                        Image(systemName: "trash.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.red)
                    }
                    .buttonStyle(TrueGlassCircleButtonStyle(size: 40))

                    inputPill {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(Color.red)
                                .frame(width: 8, height: 8)
                            Text(String(format: "0:%02d", Int(voice.recordingSeconds)))
                                .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                            Text("Запись голоса...")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                    }

                    Button {
                        sendRecordedVoice()
                    } label: {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.blue)
                    }
                    .buttonStyle(TrueGlassCircleButtonStyle(size: 40))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            } else {
                HStack(alignment: .bottom, spacing: 8) {
                    Button {
                        showSendTON = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(TrueGlassCircleButtonStyle(size: 40))

                    inputPill {
                        TextField("сообщение", text: $messageText, axis: .vertical)
                            .lineLimit(1...5)
                            .font(.system(size: 16, design: .rounded))
                            .padding(.horizontal, 15)
                            .padding(.vertical, 9)
                    }

                    if messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button {
                            voice.startRecording()
                        } label: {
                            Image(systemName: "mic")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.primary)
                        }
                        .buttonStyle(TrueGlassCircleButtonStyle(size: 40))
                    } else {
                        Button {
                            sendCurrentMessage()
                        } label: {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.blue)
                        }
                        .buttonStyle(TrueGlassCircleButtonStyle(size: 40))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
        }
        .sheet(isPresented: $showSendTON) {
            SendView(initialDestination: conversation?.peerAddress ?? "")
        }
        .alert("Микрофон", isPresented: Binding(
            get: { voice.recordingError != nil },
            set: { if !$0 { voice.recordingError = nil } }
        )) {
            Button("ОК", role: .cancel) { voice.recordingError = nil }
        } message: {
            Text(voice.recordingError ?? "")
        }
        .alert("TON Блокчейн", isPresented: Binding(
            get: { onChainError != nil },
            set: { if !$0 { onChainError = nil } }
        )) {
            Button("ОК", role: .cancel) { onChainError = nil }
            Button("Переключить на 0 TON") {
                onChainMode = false
                onChainError = nil
            }
        } message: {
            Text(onChainError ?? "")
        }
        .onAppear {
            chatService.startPolling(myUsername: chatUsername, peerUsername: peerUsername)
            Task {
                await viewModel.refresh()
                chatService.syncOnChainMessages(
                    transactions: viewModel.overview?.transactions ?? [],
                    myUsername: chatUsername,
                    peerUsername: peerUsername
                )
            }
        }
        .onDisappear {
            chatService.stopPolling()
            if voice.isRecording {
                voice.cancelRecording()
            }
        }
    }

    @ViewBuilder
    private func messageBubble(msg: ChatMessage, isMine: Bool) -> some View {
        let timeStr = Date(timeIntervalSince1970: msg.timestamp).formatted(date: .omitted, time: .shortened)
        HStack {
            if isMine { Spacer(minLength: 56) }

            bubbleGlass(isMine: isMine) {
                if let audioB64 = msg.audioBase64 {
                    voiceBubbleContent(msg: msg, audioB64: audioB64, timeStr: timeStr, isMine: isMine)
                } else {
                    HStack(alignment: .bottom, spacing: 6) {
                        Text(msg.text)
                            .font(.system(size: 16, design: .rounded))
                            .foregroundStyle(.primary)

                        HStack(spacing: 2) {
                            if msg.isOnChain == true {
                                Image(systemName: "link")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundStyle(.blue)
                            }
                            Text(timeStr)
                                .font(.system(size: 11, design: .rounded).monospacedDigit())
                                .foregroundStyle(.secondary)
                            if isMine {
                                Image(systemName: msg.signatureHex != nil ? "checkmark.seal.fill" : "checkmark")
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                }
            }

            if !isMine { Spacer(minLength: 56) }
        }
    }

    private func voiceBubbleContent(msg: ChatMessage, audioB64: String, timeStr: String, isMine: Bool) -> some View {
        let isPlaying = voice.playingMessageId == msg.id
        let dur = Int((msg.audioDuration ?? 1).rounded())
        return HStack(spacing: 10) {
            Button {
                voice.togglePlayback(messageId: msg.id, audioBase64: audioB64)
            } label: {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(isMine ? Color.blue : Color.primary.opacity(0.65))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)

            HStack(spacing: 2.5) {
                ForEach(0..<14, id: \.self) { idx in
                    let heights: [CGFloat] = [8, 14, 20, 12, 18, 24, 15, 10, 22, 16, 12, 19, 14, 9]
                    Capsule()
                        .fill(isPlaying ? Color.blue : Color.primary.opacity(0.45))
                        .frame(width: 2.5, height: heights[idx % heights.count])
                }
            }

            VStack(alignment: .trailing, spacing: 2) {
                Text(String(format: "0:%02d", dur))
                    .font(.system(size: 11, design: .monospaced).weight(.semibold))
                    .foregroundStyle(.primary)
                Text(timeStr)
                    .font(.system(size: 10, design: .rounded).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private func bubbleGlass<Content: View>(isMine: Bool, @ViewBuilder content: () -> Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            content()
                .glassEffect(
                    isMine ? .clear.tint(.blue.opacity(0.28)) : .clear,
                    in: .rect(cornerRadius: 20)
                )
        } else {
            legacyBubble(isMine: isMine, content: content)
        }
        #else
        legacyBubble(isMine: isMine, content: content)
        #endif
    }

    @ViewBuilder
    private func legacyBubble<Content: View>(isMine: Bool, @ViewBuilder content: () -> Content) -> some View {
        content()
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(isMine ? Color.blue.opacity(0.16) : Color.clear)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.65), lineWidth: 0.6)
                    )
            )
    }

    @ViewBuilder
    private func inputPill<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            content()
                .glassEffect(.clear.interactive(), in: .capsule)
        } else {
            content()
                .background(.ultraThinMaterial, in: Capsule())
        }
        #else
        content()
            .background(.ultraThinMaterial, in: Capsule())
        #endif
    }

    private func sendCurrentMessage() {
        let textToSend = messageText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !textToSend.isEmpty else { return }
        messageText = ""
        UIImpactFeedbackGenerator(style: .light).impactOccurred()

        if onChainMode {
            let destAddr = (conversation?.peerAddress ?? (peerUsername.count >= 48 ? peerUsername : ""))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !destAddr.isEmpty else {
                onChainError = "У собеседника @\(peerUsername) ещё не привязан TON-адрес. Попросите его указать @username в профиле или переключитесь в бесплатный режим 0 TON."
                return
            }
            Task {
                let ok = await viewModel.sendTON(to: destAddr, amountText: "0.000000001", comment: String(textToSend.prefix(120)))
                if ok {
                    chatService.recordLocalOnChainMessage(
                        text: textToSend,
                        myUsername: chatUsername,
                        myName: profileName,
                        peerUsername: peerUsername
                    )
                } else {
                    onChainError = viewModel.errorMessage ?? "Не удалось отправить сообщение в блокчейн TON. Проверьте баланс (~0.004 TON)."
                }
            }
            return
        }

        Task {
            await chatService.sendMessage(
                text: textToSend,
                myUsername: chatUsername,
                myName: profileName,
                wallet: viewModel.wallet,
                to: peerUsername
            )
        }
    }

    private func sendRecordedVoice() {
        guard let (data, duration) = voice.stopRecording() else { return }
        let b64 = data.base64EncodedString()
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        Task {
            await chatService.sendMessage(
                text: "",
                audioBase64: b64,
                audioDuration: duration,
                myUsername: chatUsername,
                myName: profileName,
                wallet: viewModel.wallet,
                to: peerUsername
            )
        }
    }
}

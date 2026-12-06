import CryptoKit
import GramCore
import SwiftUI

struct ChatMessage: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let senderUsername: String
    let senderName: String
    let senderAddress: String?
    let senderPubKeyHex: String?
    let signatureHex: String?
    let text: String
    let timestamp: TimeInterval
}

struct ChatConversation: Codable, Identifiable, Equatable, Sendable {
    let id: String // peer username (lowercase)
    var peerUsername: String
    var peerDisplayName: String
    var peerAddress: String?
    var messages: [ChatMessage]

    var lastMessageText: String {
        messages.last?.text ?? "Начните переписку"
    }

    var lastTimestamp: Date {
        if let ts = messages.last?.timestamp {
            return Date(timeIntervalSince1970: ts)
        }
        return Date()
    }
}

@MainActor
final class ChatService: ObservableObject {
    static let shared = ChatService()

    @Published var conversations: [ChatConversation] = []
    @Published var isSending = false

    private let storageKey = "gllit_chat_conversations_v2"
    private let relayBase = "https://ntfy.sh"
    private var pollTask: Task<Void, Never>?

    init() {
        load()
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
        myUsername: String,
        myName: String,
        wallet: TonWalletInstance?,
        to peerUsername: String
    ) async {
        let cleanText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let me = Self.cleanUsername(myUsername)
        let peer = Self.cleanUsername(peerUsername)
        guard !cleanText.isEmpty, !me.isEmpty, !peer.isEmpty else { return }

        let ts = Date().timeIntervalSince1970
        let id = UUID().uuidString

        // Sign message with TON wallet Ed25519 key (100% free, zero gas)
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
        req.timeoutInterval = 6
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
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Задайте @username для общения")
                                .font(.headline)
                            Text("Регистрация не нужна — сообщения подписываются ключом вашего TON-кошелька и отправляются бесплатно.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Button("Выбрать @username") {
                                usernameDraft = ""
                                showSetUsername = true
                            }
                            .buttonStyle(.borderedProminent)
                            .buttonBorderShape(.capsule)
                            .tint(.blue)
                        }
                        .padding(.vertical, 6)
                    }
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
                    Section("Чаты") {
                        ForEach(filteredConversations) { conv in
                            Button {
                                activePeerUsername = conv.peerUsername
                            } label: {
                                HStack(spacing: 12) {
                                    Circle()
                                        .fill(LinearGradient(colors: [.blue, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(width: 48, height: 48)
                                        .overlay(
                                            Text(String(conv.peerDisplayName.replacingOccurrences(of: "@", with: "").prefix(1)).uppercased())
                                                .font(.title3.bold())
                                                .foregroundStyle(.white)
                                        )

                                    VStack(alignment: .leading, spacing: 3) {
                                        HStack {
                                            Text(conv.peerDisplayName)
                                                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                                .foregroundStyle(.primary)
                                            Spacer()
                                            Text(conv.lastTimestamp.formatted(date: .omitted, time: .shortened))
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }
                                        Text(conv.lastMessageText)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                .padding(.vertical, 2)
                            }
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

private struct ChatThreadView: View {
    let peerUsername: String

    @EnvironmentObject var viewModel: WalletViewModel
    @ObservedObject private var chatService = ChatService.shared
    @AppStorage("chatUsername") private var chatUsername = ""
    @AppStorage("profileName") private var profileName = "GLLIT User"
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @State private var messageText = ""
    @State private var showSendTON = false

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
        // Telegram iOS 26 Glass Top Bar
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

                VStack(spacing: 1) {
                    Text(peerName)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text("в сети · TON")
                        .font(.system(size: 11, design: .rounded))
                        .foregroundStyle(.secondary)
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
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)
        }
        // Telegram iOS 26 Glass Bottom Input Toolbar
        .safeAreaInset(edge: .bottom) {
            HStack(alignment: .bottom, spacing: 8) {
                Button {
                    showSendTON = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.primary)
                }
                .buttonStyle(TrueGlassCircleButtonStyle(size: 38))

                inputPill {
                    TextField("сообщение", text: $messageText, axis: .vertical)
                        .lineLimit(1...5)
                        .font(.system(size: 16, design: .rounded))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                }

                Button {
                    sendCurrentMessage()
                } label: {
                    Image(systemName: messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "mic" : "arrow.up")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.primary : Color.blue)
                }
                .buttonStyle(TrueGlassCircleButtonStyle(size: 38))
                .disabled(messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)
        }
        .sheet(isPresented: $showSendTON) {
            SendView(initialDestination: conversation?.peerAddress ?? "")
        }
        .onAppear {
            chatService.startPolling(myUsername: chatUsername, peerUsername: peerUsername)
        }
        .onDisappear {
            chatService.stopPolling()
        }
    }

    @ViewBuilder
    private func messageBubble(msg: ChatMessage, isMine: Bool) -> some View {
        let timeStr = Date(timeIntervalSince1970: msg.timestamp).formatted(date: .omitted, time: .shortened)
        HStack {
            if isMine { Spacer(minLength: 56) }

            HStack(alignment: .bottom, spacing: 6) {
                Text(msg.text)
                    .font(.system(size: 16, design: .rounded))
                    .foregroundStyle(.primary)

                HStack(spacing: 2) {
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
            .background {
                if isMine {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(colorScheme == .dark ? Color.white.opacity(0.16) : Color.blue.opacity(0.14))
                } else {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(.ultraThinMaterial)
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.12 : 0.6), lineWidth: 0.5)
                        )
                }
            }

            if !isMine { Spacer(minLength: 56) }
        }
    }

    @ViewBuilder
    private func inputPill<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            content()
                .glassEffect(.clear.interactive(), in: .capsule)
        } else {
            content()
                .background(Color.primary.opacity(0.08), in: Capsule())
        }
        #else
        content()
            .background(Color.primary.opacity(0.08), in: Capsule())
        #endif
    }

    private func sendCurrentMessage() {
        let textToSend = messageText
        guard !textToSend.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        messageText = ""
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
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
}

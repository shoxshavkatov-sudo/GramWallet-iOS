import CryptoKit
import SwiftUI

struct ChatMessage: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let senderUsername: String
    let senderName: String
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

    private let storageKey = "gllit_chat_conversations_v1"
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
        return "gllit_dm_\(sha256Hex(pair))"
    }

    func directoryTopic(for username: String) -> String {
        "gllit_dir_\(sha256Hex(Self.cleanUsername(username)))"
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

    func sendMessage(text: String, myUsername: String, myName: String, to peerUsername: String) async {
        let cleanText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let me = Self.cleanUsername(myUsername)
        let peer = Self.cleanUsername(peerUsername)
        guard !cleanText.isEmpty, !me.isEmpty, !peer.isEmpty else { return }

        let msg = ChatMessage(
            id: UUID().uuidString,
            senderUsername: me,
            senderName: myName,
            text: cleanText,
            timestamp: Date().timeIntervalSince1970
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
                try? await Task.sleep(nanoseconds: 2_500_000_000)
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
                let updated = conversations.remove(at: idx)
                conversations.insert(updated, at: 0)
                save()
            }
        } else {
            let conv = ChatConversation(
                id: peerUsername,
                peerUsername: peerUsername,
                peerDisplayName: msg.senderUsername == peerUsername ? msg.senderName : "@\(peerUsername)",
                peerAddress: nil,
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
    @State private var copiedLink = false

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
                            Text("Регистрация не нужна — ваш чат привязан к кошельку. Другие пользователи смогут найти вас по @username или ссылке.")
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

                // Direct @username search result row (Telegram style)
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

    @ObservedObject private var chatService = ChatService.shared
    @AppStorage("chatUsername") private var chatUsername = ""
    @AppStorage("profileName") private var profileName = "GLLIT User"
    @Environment(\.colorScheme) private var colorScheme
    @State private var messageText = ""

    private var conversation: ChatConversation? {
        chatService.conversations.first(where: { $0.peerUsername == peerUsername })
    }

    private var messages: [ChatMessage] {
        conversation?.messages ?? []
    }

    private var myCleanUsername: String {
        ChatService.cleanUsername(chatUsername)
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(messages) { msg in
                        let isMine = msg.senderUsername == myCleanUsername
                        HStack {
                            if isMine { Spacer(minLength: 52) }

                            VStack(alignment: isMine ? .trailing : .leading, spacing: 3) {
                                Text(msg.text)
                                    .font(.system(.body, design: .rounded))
                                    .foregroundStyle(isMine ? .white : .primary)

                                Text(Date(timeIntervalSince1970: msg.timestamp).formatted(date: .omitted, time: .shortened))
                                    .font(.system(size: 10, design: .rounded))
                                    .foregroundStyle(isMine ? Color.white.opacity(0.75) : .secondary)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background {
                                if isMine {
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .fill(LinearGradient(colors: [.blue, Color(red: 0.12, green: 0.48, blue: 0.96)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                } else {
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .fill(.ultraThinMaterial)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.65), lineWidth: 0.6)
                                        )
                                }
                            }

                            if !isMine { Spacer(minLength: 52) }
                        }
                        .id(msg.id)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
            .onChange(of: messages.count) { _, _ in
                if let lastId = messages.last?.id {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                        proxy.scrollTo(lastId, anchor: .bottom)
                    }
                }
            }
        }
        .background((colorScheme == .dark ? Color.black : Color(.systemGroupedBackground)).ignoresSafeArea())
        // Telegram iOS-style bottom input toolbar
        .safeAreaInset(edge: .bottom) {
            HStack(alignment: .bottom, spacing: 10) {
                TextField("Сообщение...", text: $messageText, axis: .vertical)
                    .lineLimit(1...5)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                Button {
                    let textToSend = messageText
                    messageText = ""
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    Task {
                        await chatService.sendMessage(
                            text: textToSend,
                            myUsername: chatUsername,
                            myName: profileName,
                            to: peerUsername
                        )
                    }
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.gray.opacity(0.35) : Color.blue)
                        .clipShape(Circle())
                }
                .disabled(messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial)
        }
        .navigationTitle(conversation?.peerDisplayName ?? "@\(peerUsername)")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            chatService.startPolling(myUsername: chatUsername, peerUsername: peerUsername)
        }
        .onDisappear {
            chatService.stopPolling()
        }
    }
}

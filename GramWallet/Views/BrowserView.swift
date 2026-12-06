import GramCore
import SwiftUI
import WebKit

struct DAppDirectoryItem: Identifiable {
    let id: String
    let name: String
    let urlString: String
    let imageName: String
}

struct BrowserView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @Environment(\.colorScheme) private var colorScheme
    @State private var urlInput = ""
    @State private var activeURL: URL?
    @State private var appsAppeared = false
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    private let apps: [DAppDirectoryItem] = [
        DAppDirectoryItem(
            id: "gllit",
            name: "GLLIT",
            urlString: "https://t.me/GllitApp?startapp",
            imageName: "gllit_app_logo"
        ),
        DAppDirectoryItem(
            id: "fragment",
            name: "Fragment",
            urlString: "https://fragment.com",
            imageName: "fragment_logo"
        ),
        DAppDirectoryItem(
            id: "getgems",
            name: "Getgems",
            urlString: "https://getgems.io",
            imageName: "getgems_logo"
        ),
        DAppDirectoryItem(
            id: "tonviewer",
            name: "Tonviewer",
            urlString: "https://tonviewer.com",
            imageName: "tonviewer_logo"
        )
    ]

    private let columns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16)
    ]

    private var screenBg: Color {
        colorScheme == .dark ? .black : Color(.systemGroupedBackground)
    }

    private var cardBg: Color {
        colorScheme == .dark ? Color(white: 0.08) : .white
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    // Search / URL bar
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("Поиск или URL сайта", text: $urlInput)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                            .submitLabel(.go)
                            .onSubmit {
                                openTypedURL()
                            }
                        if !urlInput.isEmpty {
                            Button {
                                openTypedURL()
                            } label: {
                                Image(systemName: "arrow.right.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(.primary)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(cardBg)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    // iPhone Home-Screen Style App Icons Grid with staggered spring entrance
                    LazyVGrid(columns: columns, spacing: 20) {
                        ForEach(Array(apps.enumerated()), id: \.element.id) { idx, app in
                            Button {
                                if hapticsEnabled {
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                }
                                guard let url = URL(string: app.urlString) else { return }
                                if url.host == "t.me" {
                                    UIApplication.shared.open(url) { success in
                                        if !success {
                                            activeURL = url
                                        }
                                    }
                                } else {
                                    activeURL = url
                                }
                            } label: {
                                VStack(spacing: 7) {
                                    Image(app.imageName)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 64, height: 64)
                                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
                                        )
                                        .shadow(color: .black.opacity(colorScheme == .dark ? 0.35 : 0.10), radius: 8, y: 4)

                                    Text(app.name)
                                        .font(.system(size: 12, weight: .medium, design: .rounded))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                }
                            }
                            .buttonStyle(AppIconPressStyle())
                            .scaleEffect(appsAppeared ? 1.0 : 0.78)
                            .opacity(appsAppeared ? 1.0 : 0.0)
                            .offset(y: appsAppeared ? 0 : 14)
                            .animation(
                                .spring(response: 0.34, dampingFraction: 0.78).delay(Double(idx) * 0.035),
                                value: appsAppeared
                            )
                        }
                    }
                    .padding(.top, 4)
                    .onAppear {
                        appsAppeared = true
                    }

                    // Active TON Connect sessions
                    if !viewModel.tonConnect.sessions.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("ПОДКЛЮЧЁННЫЕ DAPP")
                                .font(.system(.footnote, design: .rounded, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 4)

                            VStack(spacing: 8) {
                                ForEach(viewModel.tonConnect.sessions) { session in
                                    HStack(spacing: 12) {
                                        Circle()
                                            .fill(Color.green)
                                            .frame(width: 8, height: 8)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(session.dAppName)
                                                .font(.subheadline.weight(.semibold))
                                            Text(session.dAppURL)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                        Spacer()
                                        Button("Отключить") {
                                            viewModel.tonConnect.disconnectSession(session)
                                        }
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.red)
                                    }
                                    .padding(14)
                                    .background(cardBg)
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(screenBg.ignoresSafeArea())
            .navigationTitle("Браузер")
            .navigationBarTitleDisplayMode(.large)
            .fullScreenCover(item: $activeURL) { url in
                DAppWebViewContainer(initialURL: url)
                    .environmentObject(viewModel)
            }
        }
    }

    private func openTypedURL() {
        var text = urlInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        if !text.hasPrefix("http://") && !text.hasPrefix("https://") {
            text = "https://" + text
        }
        if let url = URL(string: text) {
            activeURL = url
        }
    }
}

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}

private struct AppIconPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1.0)
            .brightness(configuration.isPressed ? -0.05 : 0)
            .animation(.spring(response: 0.25, dampingFraction: 0.65), value: configuration.isPressed)
    }
}

// MARK: - Rock-solid In-App dApp WebView with TON Connect JS Bridge

private struct JSConnectRequest: Identifiable, Sendable {
    let id: String // reqId
    let dAppName: String
    let dAppURL: String
    let domain: String
    let tonProofPayload: String?
}

private struct JSTxRequest: Identifiable, Sendable {
    let id: String // reqId
    let dAppName: String
    let validUntil: UInt32
    let messages: [TonConnectDAppTxMessage]
}

private struct DAppWebViewContainer: View {
    let initialURL: URL
    @EnvironmentObject var viewModel: WalletViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var currentURL: URL
    @State private var pageTitle = ""
    @State private var canGoBack = false
    @State private var loadProgress: Double = 0
    @State private var webViewRef: WKWebView?
    @State private var pendingJSConnect: JSConnectRequest?
    @State private var pendingJSTx: JSTxRequest?
    @State private var isExecutingJSTx = false
    @State private var jsErrorText: String?
    @State private var isAppeared = false

    init(initialURL: URL) {
        self.initialURL = initialURL
        _currentURL = State(initialValue: initialURL)
    }

    private var screenBg: Color {
        colorScheme == .dark ? Color.black : Color(.systemGroupedBackground)
    }

    private var rowBg: Color {
        colorScheme == .dark ? Color(white: 0.08) : Color.white
    }

    private func closeWithAnimation() {
        withAnimation(.spring(response: 0.24, dampingFraction: 0.88)) {
            isAppeared = false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            dismiss()
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Translucent top bar
            HStack(spacing: 12) {
                Button {
                    closeWithAnimation()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.primary)
                        .frame(width: 32, height: 32)
                        .background(Color.primary.opacity(0.08))
                        .clipShape(Circle())
                }

                if canGoBack {
                    Button {
                        webViewRef?.goBack()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 30, height: 30)
                    }
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(pageTitle.isEmpty ? (currentURL.host ?? "dApp") : pageTitle)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .lineLimit(1)
                    Text(currentURL.host ?? currentURL.absoluteString)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                Text("W5")
                    .font(.caption2.weight(.bold).monospaced())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.green.opacity(0.16))
                    .foregroundStyle(.green)
                    .clipShape(Capsule())

                Button {
                    webViewRef?.reload()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 32, height: 32)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial)

            if loadProgress > 0.01 && loadProgress < 0.99 {
                ProgressView(value: loadProgress)
                    .progressViewStyle(.linear)
                    .tint(.blue)
                    .frame(height: 2)
            } else {
                Divider()
            }

            TONWebView(
                url: initialURL,
                wallet: viewModel.wallet,
                onWebViewReady: { webViewRef = $0 },
                onURLChange: {
                    currentURL = $0
                    canGoBack = webViewRef?.canGoBack ?? false
                },
                onTitleChange: { pageTitle = $0 },
                onProgressChange: { loadProgress = $0 },
                onTonConnectURL: { tcURL in
                    viewModel.handleIncomingURL(tcURL)
                },
                onJSConnect: { req in
                    pendingJSConnect = req
                },
                onJSSendTransaction: { tx in
                    pendingJSTx = tx
                }
            )
            .ignoresSafeArea(edges: .bottom)
        }
        .background(colorScheme == .dark ? Color.black : Color(.systemBackground))
        .scaleEffect(isAppeared ? 1.0 : 0.94)
        .opacity(isAppeared ? 1.0 : 0.0)
        .onAppear {
            viewModel.isBrowserOpen = true
            withAnimation(.spring(response: 0.30, dampingFraction: 0.85)) {
                isAppeared = true
            }
        }
        .onDisappear {
            viewModel.isBrowserOpen = false
        }
        // In-page JS Bridge Connect sheet (Fragment, Getgems, etc.)
        .sheet(item: $pendingJSConnect) { req in
            NavigationStack {
                VStack(spacing: 22) {
                    Spacer()
                    Image("gllit_symbol")
                        .resizable()
                        .renderingMode(.template)
                        .scaledToFit()
                        .foregroundStyle(.primary)
                        .frame(width: 68, height: 68)

                    VStack(spacing: 6) {
                        Text("Подключить к \(req.dAppName)?")
                            .font(.system(.title2, design: .rounded, weight: .bold))
                            .multilineTextAlignment(.center)
                        Text(req.dAppURL)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }

                    VStack(spacing: 6) {
                        Text("Кошелёк: \(viewModel.activeWalletName)")
                            .font(.subheadline.weight(.semibold))
                        Text(viewModel.friendlyAddress)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity)
                    .background(rowBg)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(.horizontal, 24)

                    Spacer()

                    Button {
                        approveJSConnect(req)
                    } label: {
                        Text("Подключить кошелёк")
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(colorScheme == .dark ? .black : .white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                    }
                    .buttonStyle(LiquidGlassPillButtonStyle(prominent: true))
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                }
                .background(screenBg.ignoresSafeArea())
                .navigationTitle("TON Connect")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Отмена") {
                            rejectJSConnect(req)
                        }
                    }
                }
            }
        }
        // In-page JS Bridge SendTransaction sheet
        .sheet(item: $pendingJSTx) { tx in
            NavigationStack {
                VStack(spacing: 18) {
                    Image(systemName: "signature")
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundStyle(.blue)
                        .padding(.top, 24)

                    Text("Подтвердить транзакцию")
                        .font(.system(.title2, design: .rounded, weight: .bold))
                    Text("Запрос от \(tx.dAppName)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(tx.messages) { msg in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(String(format: "%.4f TON", Double(msg.amountNanotons) / 1_000_000_000.0))
                                    .font(.headline.monospacedDigit())
                                Text(msg.address)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(rowBg)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                    .padding(.horizontal, 20)

                    if let jsErrorText {
                        Text(jsErrorText)
                            .font(.caption)
                            .foregroundStyle(.red)
                            .padding(.horizontal, 20)
                    }

                    Spacer()

                    Button {
                        approveJSTx(tx)
                    } label: {
                        HStack(spacing: 8) {
                            if isExecutingJSTx {
                                ProgressView()
                                    .tint(colorScheme == .dark ? .black : .white)
                            }
                            Text(isExecutingJSTx ? "Отправка..." : "Подписать и отправить")
                        }
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(colorScheme == .dark ? .black : .white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                    }
                    .disabled(isExecutingJSTx)
                    .buttonStyle(LiquidGlassPillButtonStyle(prominent: true))
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                }
                .background(screenBg.ignoresSafeArea())
                .navigationTitle("dApp Запрос")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Отклонить") {
                            rejectJSTx(tx)
                        }
                    }
                }
            }
        }
        // Deep-link / Universal-link TON Connect & Transfer sheets when triggered inside Browser
        .sheet(item: $viewModel.pendingTonConnect) { req in
            NavigationStack {
                VStack(spacing: 22) {
                    Spacer()
                    Image("gllit_symbol")
                        .resizable()
                        .renderingMode(.template)
                        .scaledToFit()
                        .foregroundStyle(.primary)
                        .frame(width: 68, height: 68)

                    VStack(spacing: 6) {
                        Text("Подключить к \(req.dAppName)?")
                            .font(.system(.title2, design: .rounded, weight: .bold))
                            .multilineTextAlignment(.center)
                        Text(req.dAppURL)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }

                    VStack(spacing: 6) {
                        Text("Кошелёк: \(viewModel.activeWalletName)")
                            .font(.subheadline.weight(.semibold))
                        Text(viewModel.friendlyAddress)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity)
                    .background(rowBg)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(.horizontal, 24)

                    Spacer()

                    Button {
                        viewModel.approveTonConnect(req)
                    } label: {
                        Text("Подключить кошелёк")
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(colorScheme == .dark ? .black : .white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                    }
                    .buttonStyle(LiquidGlassPillButtonStyle(prominent: true))
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                }
                .background(screenBg.ignoresSafeArea())
                .navigationTitle("TON Connect")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Отмена") { viewModel.pendingTonConnect = nil }
                    }
                }
            }
        }
        .sheet(item: Binding(
            get: { viewModel.tonConnect.pendingDAppTx },
            set: { viewModel.tonConnect.pendingDAppTx = $0 }
        )) { dappTx in
            NavigationStack {
                VStack(spacing: 18) {
                    Image(systemName: "signature")
                        .font(.system(size: 40, weight: .semibold))
                        .foregroundStyle(.blue)
                        .padding(.top, 24)

                    Text("Подтвердить транзакцию")
                        .font(.system(.title2, design: .rounded, weight: .bold))
                    Text("Запрос от \(dappTx.session.dAppName)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(dappTx.messages) { msg in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(String(format: "%.4f TON", Double(msg.amountNanotons) / 1_000_000_000.0))
                                    .font(.headline.monospacedDigit())
                                Text(msg.address)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(rowBg)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                    .padding(.horizontal, 20)

                    Spacer()

                    Button {
                        viewModel.approveDAppTransaction()
                    } label: {
                        Text("Подписать и отправить")
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(colorScheme == .dark ? .black : .white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                    }
                    .buttonStyle(LiquidGlassPillButtonStyle(prominent: true))
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                }
                .background(screenBg.ignoresSafeArea())
                .navigationTitle("dApp Запрос")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Отклонить") { viewModel.rejectDAppTransaction() }
                    }
                }
            }
        }
        .sheet(item: $viewModel.pendingTransfer) { req in
            SendView(
                initialDestination: req.destination,
                initialAmount: req.amount,
                initialComment: req.comment
            )
        }
    }

    private func approveJSConnect(_ req: JSConnectRequest) {
        guard let wallet = viewModel.wallet else {
            rejectJSConnect(req)
            return
        }
        do {
            let responseObj = try viewModel.tonConnect.buildConnectResponse(
                wallet: wallet,
                domain: req.domain,
                tonProofPayload: req.tonProofPayload
            )
            let data = try JSONSerialization.data(withJSONObject: responseObj)
            let jsonString = String(data: data, encoding: .utf8) ?? "{}"
            viewModel.tonConnect.registerLocalSession(
                id: "js-\(req.domain)",
                dAppName: req.dAppName,
                dAppURL: req.dAppURL
            )
            pendingJSConnect = nil
            webViewRef?.evaluateJavaScript("window.__gllitTCResolve(\(jsLiteral(req.id)), \(jsonString));")
        } catch {
            rejectJSConnect(req)
        }
    }

    private func rejectJSConnect(_ req: JSConnectRequest) {
        pendingJSConnect = nil
        let errObj: [String: Any] = [
            "event": "connect_error",
            "id": Int64(Date().timeIntervalSince1970 * 1000),
            "payload": ["code": 300, "message": "User declined the connection"]
        ]
        if let data = try? JSONSerialization.data(withJSONObject: errObj),
           let jsonStr = String(data: data, encoding: .utf8) {
            webViewRef?.evaluateJavaScript("window.__gllitTCResolve(\(jsLiteral(req.id)), \(jsonStr));")
        }
    }

    private func approveJSTx(_ tx: JSTxRequest) {
        jsErrorText = nil
        isExecutingJSTx = true
        Task {
            do {
                let bocB64 = try await viewModel.executeJSTransaction(messages: tx.messages, validUntil: tx.validUntil)
                let reply: [String: Any] = ["id": tx.id, "result": bocB64]
                let data = try JSONSerialization.data(withJSONObject: reply)
                let jsonStr = String(data: data, encoding: .utf8) ?? "{}"
                isExecutingJSTx = false
                pendingJSTx = nil
                _ = try? await webViewRef?.evaluateJavaScript("window.__gllitTCResolve(\(jsLiteral(tx.id)), \(jsonStr));")
            } catch {
                isExecutingJSTx = false
                jsErrorText = error.localizedDescription
            }
        }
    }

    private func rejectJSTx(_ tx: JSTxRequest) {
        pendingJSTx = nil
        jsErrorText = nil
        let reply: [String: Any] = [
            "id": tx.id,
            "error": ["code": 300, "message": "User rejected the transaction"]
        ]
        if let data = try? JSONSerialization.data(withJSONObject: reply),
           let jsonStr = String(data: data, encoding: .utf8) {
            webViewRef?.evaluateJavaScript("window.__gllitTCResolve(\(jsLiteral(tx.id)), \(jsonStr));")
        }
    }

    private func jsLiteral(_ s: String) -> String {
        let escaped = s
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "'", with: "\\'")
        return "'\(escaped)'"
    }
}

private struct TONWebView: UIViewRepresentable {
    let url: URL
    let wallet: WalletV5R1?
    let onWebViewReady: (WKWebView) -> Void
    let onURLChange: (URL) -> Void
    let onTitleChange: (String) -> Void
    let onProgressChange: (Double) -> Void
    let onTonConnectURL: (URL) -> Void
    let onJSConnect: (JSConnectRequest) -> Void
    let onJSSendTransaction: (JSTxRequest) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.websiteDataStore = .default()

        let ucc = WKUserContentController()
        ucc.add(context.coordinator, name: "gllitTonConnect")

        if let script = makeTonConnectBridgeScript() {
            let userScript = WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: false)
            ucc.addUserScript(userScript)
        }
        config.userContentController = ucc

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        context.coordinator.webView = webView
        DispatchQueue.main.async {
            onWebViewReady(webView)
        }
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    private func makeTonConnectBridgeScript() -> String? {
        guard let wallet else { return nil }
        let rawAddr = wallet.address.rawString
        let stateInit = (try? wallet.stateInitBOCBase64()) ?? ""
        let pubKey = wallet.publicKey.map { String(format: "%02x", $0) }.joined()

        return """
        (function() {
          const walletInfo = {
            name: "GLLIT Wallet",
            app_name: "gllitwallet",
            version: "1.1",
            maxProtocolVersion: 2
          };
          const deviceInfo = {
            platform: "iphone",
            appName: "GLLIT Wallet",
            appVersion: "1.1",
            maxProtocolVersion: 2,
            features: ["SendTransaction", { name: "SendTransaction", maxMessages: 255 }]
          };
          const tonAddrItem = {
            name: "ton_addr",
            address: "\(rawAddr)",
            network: "-239",
            walletStateInit: "\(stateInit)",
            publicKey: "\(pubKey)"
          };
          const listeners = new Set();
          window.__gllitPending = window.__gllitPending || {};
          window.__gllitTCResolve = function(reqId, resultObj) {
            if (window.__gllitPending && window.__gllitPending[reqId]) {
              const resolver = window.__gllitPending[reqId];
              delete window.__gllitPending[reqId];
              resolver(resultObj);
            }
          };
          const bridge = {
            deviceInfo: deviceInfo,
            walletInfo: walletInfo,
            protocolVersion: 2,
            isWalletBrowser: true,
            connect: function(protocolVersion, message) {
              const reqId = "conn_" + Date.now() + "_" + Math.random().toString(36).slice(2);
              return new Promise((resolve) => {
                window.__gllitPending[reqId] = resolve;
                window.webkit.messageHandlers.gllitTonConnect.postMessage({
                  type: "connect",
                  id: reqId,
                  origin: window.location.origin || "",
                  host: window.location.host || "",
                  title: document.title || "",
                  payload: message || {}
                });
              });
            },
            restoreConnection: async function() {
              return {
                event: "connect",
                id: Date.now(),
                payload: {
                  device: deviceInfo,
                  items: [tonAddrItem]
                }
              };
            },
            send: function(message) {
              const reqId = String(message && message.id ? message.id : Date.now());
              return new Promise((resolve) => {
                window.__gllitPending[reqId] = resolve;
                window.webkit.messageHandlers.gllitTonConnect.postMessage({
                  type: "send",
                  id: reqId,
                  host: window.location.host || "",
                  title: document.title || "",
                  payload: message
                });
              });
            },
            listen: function(cb) {
              listeners.add(cb);
              return function() { listeners.delete(cb); };
            }
          };
          window.gllitwallet = { tonconnect: bridge };
          window.gllitWallet = { tonconnect: bridge };
          if (!window.tonkeeper) window.tonkeeper = { tonconnect: bridge };
          if (!window.mytonwallet) window.mytonwallet = { tonconnect: bridge };
          if (!window.tonhub) window.tonhub = { tonconnect: bridge };
          if (!window.openmask) window.openmask = { tonconnect: bridge };
        })();
        """
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        let parent: TONWebView
        weak var webView: WKWebView?

        init(_ parent: TONWebView) {
            self.parent = parent
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any],
                  let type = body["type"] as? String,
                  let reqId = body["id"] as? String else { return }

            let host = (body["host"] as? String) ?? webView?.url?.host ?? "ton.org"
            let origin = (body["origin"] as? String) ?? webView?.url?.absoluteString ?? "https://\(host)"
            let pageTitle = (body["title"] as? String) ?? ""

            if type == "connect" {
                let payload = body["payload"] as? [String: Any]
                let manifestURL = (payload?["manifestUrl"] as? String) ?? origin
                var proofPayload: String? = nil
                if let items = payload?["items"] as? [[String: Any]] {
                    for item in items where (item["name"] as? String) == "ton_proof" {
                        proofPayload = item["payload"] as? String
                    }
                }
                let dAppName = pageTitle.isEmpty ? (host.isEmpty ? "TON dApp" : host) : pageTitle
                let req = JSConnectRequest(
                    id: reqId,
                    dAppName: dAppName,
                    dAppURL: manifestURL.isEmpty ? origin : manifestURL,
                    domain: host,
                    tonProofPayload: proofPayload
                )
                DispatchQueue.main.async {
                    self.parent.onJSConnect(req)
                }
                return
            }

            guard type == "send",
                  let payload = body["payload"] as? [String: Any],
                  let method = payload["method"] as? String else { return }

            if method == "disconnect" {
                let js = "window.__gllitTCResolve('\(reqId)', { id: '\(reqId)', result: {} });"
                webView?.evaluateJavaScript(js)
                return
            }

            if method == "sendTransaction",
               let params = payload["params"] as? [String],
               let first = params.first,
               let pData = first.data(using: .utf8),
               let txJson = try? JSONSerialization.jsonObject(with: pData) as? [String: Any],
               let msgs = txJson["messages"] as? [[String: Any]] {
                let validUntil = UInt32((txJson["valid_until"] as? Int) ?? Int(Date().timeIntervalSince1970) + 300)
                let parsed: [TonConnectDAppTxMessage] = msgs.compactMap { m in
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
                    let dAppName = pageTitle.isEmpty ? host : pageTitle
                    let txReq = JSTxRequest(
                        id: reqId,
                        dAppName: dAppName,
                        validUntil: validUntil,
                        messages: parsed
                    )
                    DispatchQueue.main.async {
                        self.parent.onJSSendTransaction(txReq)
                    }
                }
            }
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            parent.onProgressChange(0.25)
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            parent.onProgressChange(0.65)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            parent.onProgressChange(1.0)
            if let url = webView.url {
                parent.onURLChange(url)
            }
            if let title = webView.title, !title.isEmpty {
                parent.onTitleChange(title)
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            parent.onProgressChange(1.0)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            parent.onProgressChange(1.0)
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }
            if handleSpecialURL(url) {
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if let url = navigationAction.request.url {
                if !handleSpecialURL(url) {
                    webView.load(URLRequest(url: url))
                }
            }
            return nil
        }

        private func handleSpecialURL(_ url: URL) -> Bool {
            let scheme = (url.scheme ?? "").lowercased()
            let abs = url.absoluteString.lowercased()
            if scheme == "tc"
                || scheme == "tonconnect"
                || scheme == "gllit"
                || scheme == "ton"
                || scheme.hasSuffix("-tc")
                || scheme == "tonkeeper"
                || scheme == "mytonwallet"
                || scheme == "tonhub"
                || abs.contains("ton-connect") {
                DispatchQueue.main.async {
                    self.parent.onTonConnectURL(url)
                }
                return true
            }
            return false
        }
    }
}

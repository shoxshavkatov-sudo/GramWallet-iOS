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
                            .scaleEffect(appsAppeared ? 1.0 : 0.72)
                            .opacity(appsAppeared ? 1.0 : 0.0)
                            .offset(y: appsAppeared ? 0 : 18)
                            .animation(
                                .spring(response: 0.45, dampingFraction: 0.72).delay(Double(idx) * 0.055),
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

private struct DAppWebViewContainer: View {
    let initialURL: URL
    @EnvironmentObject var viewModel: WalletViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var currentURL: URL
    @State private var pageTitle = ""
    @State private var canGoBack = false
    @State private var webViewRef: WKWebView?

    init(initialURL: URL) {
        self.initialURL = initialURL
        _currentURL = State(initialValue: initialURL)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Fixed, non-floating top bar
            HStack(spacing: 12) {
                Button {
                    dismiss()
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
            .background(colorScheme == .dark ? Color(white: 0.06) : Color(.systemBackground))

            Divider()

            TONWebView(
                url: initialURL,
                wallet: viewModel.wallet,
                onWebViewReady: { webViewRef = $0 },
                onURLChange: {
                    currentURL = $0
                    canGoBack = webViewRef?.canGoBack ?? false
                },
                onTitleChange: { pageTitle = $0 },
                onTonConnectURL: { tcURL in
                    viewModel.handleIncomingURL(tcURL)
                }
            )
            .ignoresSafeArea(edges: .bottom)
        }
        .background(colorScheme == .dark ? Color.black : Color(.systemBackground))
    }
}

private struct TONWebView: UIViewRepresentable {
    let url: URL
    let wallet: WalletV5R1?
    let onWebViewReady: (WKWebView) -> Void
    let onURLChange: (URL) -> Void
    let onTitleChange: (String) -> Void
    let onTonConnectURL: (URL) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true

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
          window.__gllitTCResolve = function(reqId, resultObj) {
            if (window.__gllitPending && window.__gllitPending[reqId]) {
              window.__gllitPending[reqId](resultObj);
              delete window.__gllitPending[reqId];
            }
          };
          window.__gllitPending = {};
          const bridge = {
            deviceInfo: deviceInfo,
            walletInfo: walletInfo,
            protocolVersion: 2,
            isWalletBrowser: true,
            connect: async function(protocolVersion, message) {
              return {
                event: "connect",
                id: Date.now(),
                payload: {
                  device: deviceInfo,
                  items: [tonAddrItem]
                }
              };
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
            send: async function(message) {
              const reqId = String(message && message.id ? message.id : Date.now());
              return new Promise((resolve) => {
                window.__gllitPending[reqId] = resolve;
                window.webkit.messageHandlers.gllitTonConnect.postMessage({
                  type: "send",
                  id: reqId,
                  payload: message
                });
              });
            },
            listen: function(cb) {
              listeners.add(cb);
              return function() { listeners.delete(cb); };
            }
          };
          // Expose under GLLIT Wallet & standard injected wallet browser keys so dApps detect us immediately
          window.gllitwallet = { tonconnect: bridge };
          window.gllitWallet = { tonconnect: bridge };
          if (!window.tonkeeper) {
            window.tonkeeper = { tonconnect: bridge };
          }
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
                  type == "send",
                  let reqId = body["id"] as? String,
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
               let msgs = txJson["messages"] as? [[String: Any]],
               let firstMsg = msgs.first,
               let addr = firstMsg["address"] as? String,
               let amtStr = firstMsg["amount"] as? String,
               let amtNano = UInt64(amtStr) {
                let tonAmount = String(format: "%.4f", Double(amtNano) / 1_000_000_000.0)
                if let transferURL = URL(string: "ton://transfer/\(addr)?amount=\(amtNano)") {
                    DispatchQueue.main.async {
                        self.parent.onTonConnectURL(transferURL)
                    }
                }
                let js = "window.__gllitTCResolve('\(reqId)', { id: '\(reqId)', error: { code: 300, message: 'Confirmed in GLLIT Wallet: \(tonAmount) GRAM' } });"
                webView?.evaluateJavaScript(js)
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            if let url = webView.url {
                parent.onURLChange(url)
            }
            if let title = webView.title, !title.isEmpty {
                parent.onTitleChange(title)
            }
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
            if scheme == "tc" || scheme == "tonconnect" || scheme == "gllit" || scheme == "ton" || abs.contains("ton-connect?") {
                DispatchQueue.main.async {
                    self.parent.onTonConnectURL(url)
                }
                return true
            }
            return false
        }
    }
}

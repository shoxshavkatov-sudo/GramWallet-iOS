import SwiftUI
import WebKit

struct DAppDirectoryItem: Identifiable {
    let id: String
    let name: String
    let subtitle: String
    let urlString: String
    let iconName: String
    let accentColor: Color
}

struct BrowserView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @Environment(\.colorScheme) private var colorScheme
    @State private var urlInput = ""
    @State private var activeURL: URL?
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    private let featuredApps: [DAppDirectoryItem] = [
        DAppDirectoryItem(
            id: "fragment",
            name: "Fragment",
            subtitle: "Telegram юзернеймы, +888 номера и Stars",
            urlString: "https://fragment.com",
            iconName: "at.circle.fill",
            accentColor: .blue
        ),
        DAppDirectoryItem(
            id: "getgems",
            name: "Getgems",
            subtitle: "Главный NFT-маркетплейс сети TON",
            urlString: "https://getgems.io",
            iconName: "diamond.fill",
            accentColor: .cyan
        ),
        DAppDirectoryItem(
            id: "tonviewer",
            name: "Tonviewer",
            subtitle: "Обозреватель блоков и транзакций TON",
            urlString: "https://tonviewer.com",
            iconName: "magnifyingglass.circle.fill",
            accentColor: .indigo
        )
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
                VStack(alignment: .leading, spacing: 18) {
                    // Address bar
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("Введите URL сайта или dApp...", text: $urlInput)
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

                    // Featured TON Apps
                    VStack(alignment: .leading, spacing: 10) {
                        Text("ПРИЛОЖЕНИЯ TON")
                            .font(.system(.footnote, design: .rounded, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 4)

                        VStack(spacing: 10) {
                            ForEach(featuredApps) { app in
                                Button {
                                    if hapticsEnabled {
                                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                    }
                                    if let url = URL(string: app.urlString) {
                                        activeURL = url
                                    }
                                } label: {
                                    HStack(spacing: 14) {
                                        ZStack {
                                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                .fill(app.accentColor.opacity(0.15))
                                                .frame(width: 48, height: 48)
                                            Image(systemName: app.iconName)
                                                .font(.system(size: 22, weight: .semibold))
                                                .foregroundStyle(app.accentColor)
                                        }

                                        VStack(alignment: .leading, spacing: 3) {
                                            Text(app.name)
                                                .font(.system(.headline, design: .rounded))
                                                .foregroundStyle(.primary)
                                            Text(app.subtitle)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(2)
                                        }

                                        Spacer()

                                        Text("Открыть")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.primary)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(Color.primary.opacity(0.07))
                                            .clipShape(Capsule())
                                    }
                                    .padding(14)
                                    .background(cardBg)
                                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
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

private struct DAppWebViewContainer: View {
    let initialURL: URL
    @EnvironmentObject var viewModel: WalletViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var currentURL: URL
    @State private var pageTitle = "dApp"

    init(initialURL: URL) {
        self.initialURL = initialURL
        _currentURL = State(initialValue: initialURL)
    }

    var body: some View {
        NavigationStack {
            TONWebView(
                url: initialURL,
                onURLChange: { currentURL = $0 },
                onTitleChange: { pageTitle = $0 },
                onTonConnectURL: { tcURL in
                    viewModel.handleIncomingURL(tcURL)
                }
            )
            .ignoresSafeArea(edges: .bottom)
            .navigationTitle(pageTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Text("W5")
                        .font(.caption2.weight(.bold).monospaced())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.green.opacity(0.18))
                        .foregroundStyle(.green)
                        .clipShape(Capsule())
                }
            }
        }
    }
}

private struct TONWebView: UIViewRepresentable {
    let url: URL
    let onURLChange: (URL) -> Void
    let onTitleChange: (String) -> Void
    let onTonConnectURL: (URL) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.load(URLRequest(url: url))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        let parent: TONWebView

        init(_ parent: TONWebView) {
            self.parent = parent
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
            let scheme = (url.scheme ?? "").lowercased()
            let abs = url.absoluteString.lowercased()
            if scheme == "tc" || scheme == "tonconnect" || scheme == "gllit" || scheme == "ton" || abs.contains("ton-connect?") {
                DispatchQueue.main.async {
                    self.parent.onTonConnectURL(url)
                }
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
    }
}

import GramCore
import SwiftUI

enum SwapToken: String, CaseIterable, Identifiable {
    case ton = "TON"
    case usdt = "USDT"
    case gram = "GRAM"
    case not = "NOT"

    var id: String { rawValue }

    var symbol: String { rawValue }

    var name: String {
        switch self {
        case .ton: return "Toncoin"
        case .usdt: return "Tether USD"
        case .gram: return "Gram"
        case .not: return "Notcoin"
        }
    }

    var imageName: String {
        switch self {
        case .ton: return "ton_logo"
        case .usdt: return "usdt_logo"
        case .gram: return "gram_logo"
        case .not: return "not_logo"
        }
    }

    var decimals: Int {
        self == .usdt ? 6 : 9
    }

    /// STON.fi router address (pTON proxy for native TON).
    var stonfiAddress: String {
        switch self {
        case .ton: return "EQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAM9c"
        case .usdt: return TonMainnetClient.usdtJettonMaster
        case .gram: return TonMainnetClient.gramJettonMaster
        case .not: return TonMainnetClient.notJettonMaster
        }
    }

    var stonfiQueryParam: String {
        switch self {
        case .ton: return "TON"
        case .usdt: return TonMainnetClient.usdtJettonMaster
        case .gram: return TonMainnetClient.gramJettonMaster
        case .not: return TonMainnetClient.notJettonMaster
        }
    }

    func balance(from overview: WalletOverview?) -> Double {
        guard let overview else { return 0 }
        switch self {
        case .ton: return overview.tonBalance
        case .usdt: return overview.usdtBalance
        case .gram: return overview.gramBalance
        case .not: return overview.notBalance
        }
    }

    func usdRate(from overview: WalletOverview?) -> Double {
        guard let overview else { return self == .usdt ? 1.0 : 0 }
        switch self {
        case .ton: return overview.tonRate.usdPrice
        case .usdt: return overview.usdtRate.usdPrice > 0 ? overview.usdtRate.usdPrice : 1.0
        case .gram: return overview.gramRate.usdPrice
        case .not: return overview.notRate.usdPrice
        }
    }
}

struct SwapQuote: Sendable {
    let askAmount: Double
    let minReceived: Double
    let swapRate: Double
    let priceImpact: String
    let isLiveDEX: Bool
}

struct SwapView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var fromToken: SwapToken
    @State private var toToken: SwapToken
    @State private var amountText = ""
    @State private var quote: SwapQuote?
    @State private var isSimulating = false
    @State private var flipRotation: Double = 0
    @State private var appeared = false
    @State private var stonfiBrowserURL: URL?
    @State private var quoteTask: Task<Void, Never>?
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    init(initialFrom: SwapToken = .ton, initialTo: SwapToken = .usdt) {
        _fromToken = State(initialValue: initialFrom)
        _toToken = State(initialValue: initialTo)
    }

    private var screenBg: Color {
        colorScheme == .dark ? Color.black : Color(.systemGroupedBackground)
    }

    private var parsedAmount: Double {
        Double(amountText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    private var fromBalance: Double {
        fromToken.balance(from: viewModel.overview)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                screenBg.ignoresSafeArea()

                // Soft ambient glass glow
                RadialGradient(
                    colors: [
                        Color.blue.opacity(colorScheme == .dark ? 0.16 : 0.08),
                        Color.cyan.opacity(colorScheme == .dark ? 0.06 : 0.03),
                        Color.clear
                    ],
                    center: .top,
                    startRadius: 10,
                    endRadius: 360
                )
                .ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        // FROM Card (Frosted Glass)
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("Отдаёте")
                                    .font(.system(.caption, design: .rounded, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text("Баланс: \(String(format: "%.4f", fromBalance)) \(fromToken.symbol)")
                                    .font(.system(.caption, design: .rounded).monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }

                            HStack(spacing: 12) {
                                Menu {
                                    ForEach(SwapToken.allCases) { token in
                                        Button {
                                            selectFromToken(token)
                                        } label: {
                                            Label(token.name, systemImage: token == fromToken ? "checkmark" : "circle")
                                        }
                                    }
                                } label: {
                                    tokenPill(fromToken)
                                }

                                Spacer()

                                TextField("0.00", text: $amountText)
                                    .keyboardType(.decimalPad)
                                    .multilineTextAlignment(.trailing)
                                    .font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
                                    .foregroundStyle(.primary)
                                    .onChange(of: amountText) { _, _ in
                                        scheduleQuote()
                                    }
                            }

                            // Quick percentage chips
                            HStack(spacing: 8) {
                                ForEach([25, 50, 75, 100], id: \.self) { pct in
                                    Button {
                                        if hapticsEnabled {
                                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                        }
                                        let val = fromBalance * Double(pct) / 100.0
                                        amountText = val > 0 ? String(format: "%.4f", val) : ""
                                    } label: {
                                        Text(pct == 100 ? "MAX" : "\(pct)%")
                                            .font(.system(size: 11, weight: .bold, design: .rounded))
                                            .foregroundStyle(.primary)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(Color.primary.opacity(0.07))
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                                Spacer()
                            }
                        }
                        .padding(18)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.65), lineWidth: 0.7)
                        )
                        .offset(y: appeared ? 0 : 12)
                        .opacity(appeared ? 1 : 0)

                        // Flip Button
                        Button {
                            if hapticsEnabled {
                                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            }
                            withAnimation(.spring(response: 0.42, dampingFraction: 0.68)) {
                                flipRotation += 180
                                let oldFrom = fromToken
                                fromToken = toToken
                                toToken = oldFrom
                            }
                            scheduleQuote()
                        } label: {
                            Image(systemName: "arrow.up.arrow.down")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.primary)
                                .frame(width: 44, height: 44)
                                .background(.ultraThinMaterial, in: Circle())
                                .overlay(
                                    Circle()
                                        .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.18 : 0.7), lineWidth: 0.8)
                                )
                                .rotationEffect(.degrees(flipRotation))
                                .shadow(color: .black.opacity(0.12), radius: 8, y: 4)
                        }
                        .buttonStyle(.plain)
                        .padding(.vertical, -22)
                        .zIndex(2)

                        // TO Card (Frosted Glass)
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("Получаете")
                                    .font(.system(.caption, design: .rounded, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text("Баланс: \(String(format: "%.4f", toToken.balance(from: viewModel.overview))) \(toToken.symbol)")
                                    .font(.system(.caption, design: .rounded).monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }

                            HStack(spacing: 12) {
                                Menu {
                                    ForEach(SwapToken.allCases) { token in
                                        Button {
                                            selectToToken(token)
                                        } label: {
                                            Label(token.name, systemImage: token == toToken ? "checkmark" : "circle")
                                        }
                                    }
                                } label: {
                                    tokenPill(toToken)
                                }

                                Spacer()

                                if isSimulating {
                                    ProgressView()
                                        .padding(.trailing, 6)
                                } else {
                                    Text(quote.map { String(format: "%.4f", $0.askAmount) } ?? "0.00")
                                        .font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
                                        .foregroundStyle(quote != nil ? .primary : .secondary)
                                        .contentTransition(.numericText())
                                }
                            }
                        }
                        .padding(18)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.65), lineWidth: 0.7)
                        )
                        .offset(y: appeared ? 0 : 16)
                        .opacity(appeared ? 1 : 0)

                        // Live Route & Quote Details
                        if let quote {
                            VStack(spacing: 10) {
                                quoteRow(
                                    title: "Курс",
                                    value: "1 \(fromToken.symbol) ≈ \(String(format: "%.4f", quote.swapRate)) \(toToken.symbol)"
                                )
                                quoteRow(
                                    title: "Минимум к получению (1%)",
                                    value: "\(String(format: "%.4f", quote.minReceived)) \(toToken.symbol)"
                                )
                                quoteRow(
                                    title: "Влияние на цену",
                                    value: quote.priceImpact
                                )
                                quoteRow(
                                    title: "Провайдер",
                                    value: quote.isLiveDEX ? "STON.fi DEX (Live)" : "Рыночный курс"
                                )
                            }
                            .padding(16)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.12 : 0.6), lineWidth: 0.6)
                            )
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .padding(16)
                }
                .safeAreaInset(edge: .bottom) {
                    VStack(spacing: 8) {
                        Button {
                            if hapticsEnabled {
                                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            }
                            openStonfiSwap()
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 16, weight: .semibold))
                                Text("Обменять \(fromToken.symbol) → \(toToken.symbol)")
                                    .font(.system(.headline, design: .rounded))
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                        }
                        .buttonStyle(.borderedProminent)
                        .buttonBorderShape(.capsule)
                        .tint(.blue)
                        .disabled(parsedAmount <= 0 && quote == nil)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 14)
                    .background(.ultraThinMaterial)
                }
            }
            .navigationTitle("Обмен (Swap)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
            .onAppear {
                withAnimation(.spring(response: 0.42, dampingFraction: 0.80)) {
                    appeared = true
                }
                if parsedAmount > 0 {
                    scheduleQuote()
                }
            }
            .fullScreenCover(item: $stonfiBrowserURL) { url in
                DAppWebViewContainer(initialURL: url)
                    .environmentObject(viewModel)
            }
        }
    }

    private func tokenPill(_ token: SwapToken) -> some View {
        HStack(spacing: 8) {
            Image(token.imageName)
                .resizable()
                .scaledToFit()
                .frame(width: 28, height: 28)
                .clipShape(Circle())
            Text(token.symbol)
                .font(.system(.headline, design: .rounded, weight: .bold))
                .foregroundStyle(.primary)
            Image(systemName: "chevron.down")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.primary.opacity(0.08))
        .clipShape(Capsule())
    }

    private func quoteRow(title: String, value: String) -> some View {
        HStack {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.primary)
        }
    }

    private func selectFromToken(_ token: SwapToken) {
        if token == toToken {
            toToken = fromToken
        }
        fromToken = token
        scheduleQuote()
    }

    private func selectToToken(_ token: SwapToken) {
        if token == fromToken {
            fromToken = toToken
        }
        toToken = token
        scheduleQuote()
    }

    private func scheduleQuote() {
        quoteTask?.cancel()
        let amt = parsedAmount
        guard amt > 0 else {
            withAnimation(.easeOut(duration: 0.15)) {
                quote = nil
                isSimulating = false
            }
            return
        }

        let from = fromToken
        let to = toToken
        isSimulating = true

        quoteTask = Task {
            try? await Task.sleep(nanoseconds: 260_000_000)
            guard !Task.isCancelled else { return }

            if let live = await fetchStonfiQuote(from: from, to: to, amount: amt) {
                await MainActor.run {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        self.quote = live
                        self.isSimulating = false
                    }
                }
                return
            }

            // Graceful fallback via live USD rates
            let rFrom = from.usdRate(from: viewModel.overview)
            let rTo = to.usdRate(from: viewModel.overview)
            let rate = (rFrom > 0 && rTo > 0) ? (rFrom / rTo) : 0
            let out = amt * rate
            await MainActor.run {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                    if out > 0 {
                        self.quote = SwapQuote(
                            askAmount: out,
                            minReceived: out * 0.99,
                            swapRate: rate,
                            priceImpact: "< 0.1%",
                            isLiveDEX: false
                        )
                    } else {
                        self.quote = nil
                    }
                    self.isSimulating = false
                }
            }
        }
    }

    private func fetchStonfiQuote(from: SwapToken, to: SwapToken, amount: Double) async -> SwapQuote? {
        let unitsInt = UInt64((amount * pow(10.0, Double(from.decimals))).rounded())
        guard unitsInt > 0 else { return nil }
        var comps = URLComponents(string: "https://api.ston.fi/v1/swap/simulate")!
        comps.queryItems = [
            URLQueryItem(name: "offer_address", value: from.stonfiAddress),
            URLQueryItem(name: "ask_address", value: to.stonfiAddress),
            URLQueryItem(name: "units", value: String(unitsInt)),
            URLQueryItem(name: "slippage_tolerance", value: "0.01")
        ]
        var req = URLRequest(url: comps.url!)
        req.httpMethod = "POST"
        req.timeoutInterval = 5

        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let askUnitsStr = json["ask_units"] as? String,
              let askUnits = Double(askUnitsStr) else {
            return nil
        }

        let askAmount = askUnits / pow(10.0, Double(to.decimals))
        let minUnits = Double((json["min_ask_units"] as? String) ?? "0") ?? (askUnits * 0.99)
        let minAmount = minUnits / pow(10.0, Double(to.decimals))
        let rate = amount > 0 ? (askAmount / amount) : 0
        let impactRaw = (json["price_impact"] as? String) ?? "0.001"
        let impactPct = (Double(impactRaw) ?? 0.001) * 100.0

        return SwapQuote(
            askAmount: askAmount,
            minReceived: minAmount,
            swapRate: rate,
            priceImpact: String(format: "%.2f%%", impactPct),
            isLiveDEX: true
        )
    }

    private func openStonfiSwap() {
        var comps = URLComponents(string: "https://app.ston.fi/swap")!
        var items = [
            URLQueryItem(name: "chartVisible", value: "false"),
            URLQueryItem(name: "ft", value: fromToken.stonfiQueryParam),
            URLQueryItem(name: "tt", value: toToken.stonfiQueryParam)
        ]
        if parsedAmount > 0 {
            items.append(URLQueryItem(name: "fa", value: String(parsedAmount)))
        }
        comps.queryItems = items
        stonfiBrowserURL = comps.url
    }
}

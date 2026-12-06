import GramCore
import SwiftUI

struct WalletAssetItem: Identifiable {
    let id: String
    let imageName: String
    let name: String
    let symbol: String
    let amount: Double
    let decimals: Int
    let rate: AssetRate
    let contractAddress: String?
}

struct AssetDetailView: View {
    let asset: WalletAssetItem
    let onSend: () -> Void
    let onReceive: () -> Void
    var onSwap: (() -> Void)? = nil

    @EnvironmentObject var viewModel: WalletViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var copiedContract = false
    @State private var chartPoints: [Double] = []
    @State private var chartProgress: CGFloat = 0
    @State private var selectedRange = 0 // 0 = 24Ч, 1 = 7Д, 2 = 30Д
    @State private var scrubbedIndex: Int?
    @State private var showBuyOptions = false
    @State private var buyBrowserURL: URL?
    @State private var appeared = false
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    private var screenBg: Color {
        colorScheme == .dark ? .black : Color(.systemGroupedBackground)
    }

    private var isPositiveTrend: Bool {
        if let first = chartPoints.first, let last = chartPoints.last, chartPoints.count >= 2 {
            return last >= first
        }
        return !(asset.rate.diff24h?.hasPrefix("-") ?? false)
    }

    private var trendColor: Color {
        isPositiveTrend ? .green : .red
    }

    private var displayedPrice: Double {
        if let idx = scrubbedIndex, idx >= 0, idx < chartPoints.count {
            return chartPoints[idx]
        }
        return asset.rate.usdPrice
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    // Asset Hero Glass Card + Live Price Chart (iOS 26 Liquid Glass)
                    assetGlassCard(cornerRadius: 26) {
                        VStack(spacing: 14) {
                            HStack(spacing: 12) {
                                Image(asset.imageName)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 48, height: 48)
                                    .clipShape(Circle())
                                    .shadow(color: .black.opacity(0.15), radius: 8, y: 4)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(asset.name)
                                        .font(.system(.title3, design: .rounded, weight: .bold))
                                    Text("\(String(format: "%.\(asset.decimals)f", asset.amount)) \(asset.symbol)  ·  \(String(format: "$%.2f", asset.amount * asset.rate.usdPrice))")
                                        .font(.system(.caption, design: .rounded).monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                if let diff = asset.rate.diff24h, !diff.isEmpty {
                                    HStack(spacing: 3) {
                                        Image(systemName: diff.hasPrefix("-") ? "arrow.down.right" : "arrow.up.right")
                                            .font(.system(size: 10, weight: .bold))
                                        Text(diff)
                                            .font(.caption2.weight(.bold).monospacedDigit())
                                    }
                                    .foregroundStyle(trendColor)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 5)
                                    .background(trendColor.opacity(0.14))
                                    .clipShape(Capsule())
                                }
                            }

                            // Current / Scrubbed Price
                            HStack(alignment: .firstTextBaseline) {
                                Text(displayedPrice < 0.01 ? String(format: "$%.5f", displayedPrice) : String(format: "$%.3f", displayedPrice))
                                    .font(.system(size: 32, weight: .bold, design: .rounded).monospacedDigit())
                                    .contentTransition(.numericText())
                                Spacer()
                                // Timeframe Picker
                                HStack(spacing: 4) {
                                    ForEach(["24Ч", "7Д", "30Д"].indices, id: \.self) { idx in
                                        let label = ["24Ч", "7Д", "30Д"][idx]
                                        Button {
                                            if hapticsEnabled {
                                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                            }
                                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                                selectedRange = idx
                                            }
                                            Task { await loadChart() }
                                        } label: {
                                            Text(label)
                                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                                .foregroundStyle(selectedRange == idx ? .primary : .secondary)
                                                .padding(.horizontal, 10)
                                                .padding(.vertical, 5)
                                                .background(selectedRange == idx ? Color.primary.opacity(0.10) : Color.clear)
                                                .clipShape(Capsule())
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }

                            // Interactive Sparkline Chart
                            InteractiveSparklineChart(
                                points: chartPoints,
                                lineColor: trendColor,
                                progress: chartProgress,
                                scrubbedIndex: $scrubbedIndex
                            )
                            .frame(height: 140)
                            .padding(.top, 4)
                        }
                        .padding(18)
                    }

                    // Stretched-Oval Liquid Glass Action Buttons (Отправить, Получить, Купить)
                    HStack(spacing: 16) {
                        assetActionButton(title: "Отправить", icon: "arrow.up") {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                                onSend()
                            }
                        }

                        assetActionButton(title: "Получить", icon: "arrow.down") {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                                onReceive()
                            }
                        }

                        assetActionButton(title: "Купить", icon: "plus", prominent: true) {
                            showBuyOptions = true
                        }
                    }
                    .padding(.vertical, 4)
                    .offset(y: appeared ? 0 : 12)
                    .opacity(appeared ? 1.0 : 0.0)

                    // Network & Contract Info (iOS 26 Liquid Glass)
                    assetGlassCard(cornerRadius: 22) {
                        VStack(spacing: 0) {
                            HStack {
                                Text("Сеть")
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text("TON Mainnet")
                                    .fontWeight(.medium)
                            }
                            .font(.subheadline)
                            .padding(16)

                            if let contract = asset.contractAddress {
                                Divider()
                                Button {
                                    UIPasteboard.general.string = contract
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                                        copiedContract = true
                                    }
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                        copiedContract = false
                                    }
                                } label: {
                                    HStack {
                                        Text("Смарт-контракт")
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                        Text(copiedContract ? "Скопировано!" : "\(contract.prefix(6))...\(contract.suffix(6))")
                                            .font(.caption.monospaced())
                                            .foregroundStyle(copiedContract ? .green : .primary)
                                        Image(systemName: copiedContract ? "checkmark" : "doc.on.doc")
                                            .font(.caption)
                                            .foregroundStyle(copiedContract ? .green : .secondary)
                                    }
                                    .font(.subheadline)
                                    .padding(16)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding()
            }
            .background(screenBg.ignoresSafeArea())
            .navigationTitle(asset.name)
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
                Task { await loadChart() }
            }
            .confirmationDialog("Купить \(asset.symbol)", isPresented: $showBuyOptions, titleVisibility: .visible) {
                Button("Картой / Apple Pay (Mercuryo)") {
                    let currency = asset.symbol == "USDT" ? "USDT" : "TON"
                    if let url = URL(string: "https://exchange.mercuryo.io/?currency=\(currency)&address=\(viewModel.friendlyAddress)") {
                        buyBrowserURL = url
                    }
                }
                Button("Обменять на STON.fi (DEX)") {
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                        onSwap?()
                    }
                }
                Button("Telegram Wallet / P2P") {
                    if let url = URL(string: "https://t.me/wallet") {
                        UIApplication.shared.open(url)
                    }
                }
                Button("Отмена", role: .cancel) {}
            } message: {
                Text("Выберите удобный способ покупки или обмена \(asset.name)")
            }
            .fullScreenCover(item: $buyBrowserURL) { url in
                DAppWebViewContainer(initialURL: url)
                    .environmentObject(viewModel)
            }
        }
    }

    @ViewBuilder
    private func assetGlassCard<Content: View>(cornerRadius: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            content()
                .glassEffect(.clear, in: .rect(cornerRadius: cornerRadius))
        } else {
            content()
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.65), lineWidth: 0.75)
                )
        }
        #else
        content()
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.65), lineWidth: 0.75)
            )
        #endif
    }

    private func assetActionButton(title: String, icon: String, prominent: Bool = false, action: @escaping () -> Void) -> some View {
        VStack(spacing: 7) {
            Button {
                action()
            } label: {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(prominent ? .blue : .primary)
            }
            .buttonStyle(TrueGlassOvalButtonStyle(width: 82, height: 48))

            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
        .fixedSize()
    }

    private func loadChart() async {
        chartProgress = 0
        scrubbedIndex = nil

        let tokenParam = asset.contractAddress ?? "ton"
        let now = Int(Date().timeIntervalSince1970)
        let span: Int = selectedRange == 0 ? 86_400 : (selectedRange == 1 ? 604_800 : 2_592_000)
        let start = now - span

        var comps = URLComponents(string: "https://tonapi.io/v2/rates/chart")!
        comps.queryItems = [
            URLQueryItem(name: "token", value: tokenParam),
            URLQueryItem(name: "currency", value: "usd"),
            URLQueryItem(name: "start_date", value: String(start)),
            URLQueryItem(name: "end_date", value: String(now))
        ]
        var req = URLRequest(url: comps.url!)
        req.timeoutInterval = 6

        var pts: [Double] = []
        if let (data, resp) = try? await URLSession.shared.data(for: req),
           let http = resp as? HTTPURLResponse,
           (200...299).contains(http.statusCode),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let rawPoints = json["points"] as? [[Any]] {
            pts = rawPoints.compactMap { pair -> Double? in
                guard pair.count >= 2 else { return nil }
                return (pair[1] as? NSNumber)?.doubleValue
            }
        }

        if pts.count < 4 {
            // Smooth fallback curve anchored to current live price
            let base = max(asset.rate.usdPrice, 1.0)
            let isNeg = asset.rate.diff24h?.hasPrefix("-") ?? false
            let dir: Double = isNeg ? -1.0 : 1.0
            pts = (0..<24).map { i in
                let t = Double(i) / 23.0
                let wave = sin(t * .pi * 3.0) * 0.015 + cos(t * .pi * 5.0) * 0.008
                return base * (1.0 - dir * 0.03 * (1.0 - t) + wave)
            }
        }

        await MainActor.run {
            self.chartPoints = pts
            withAnimation(.easeInOut(duration: 0.75)) {
                self.chartProgress = 1.0
            }
        }
    }
}

private struct InteractiveSparklineChart: View {
    let points: [Double]
    let lineColor: Color
    let progress: CGFloat
    @Binding var scrubbedIndex: Int?
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let minVal = points.min() ?? 0
            let maxVal = points.max() ?? 1
            let range = max(maxVal - minVal, 0.000001)

            let coords: [CGPoint] = points.enumerated().map { idx, val in
                let x = points.count > 1 ? w * CGFloat(idx) / CGFloat(points.count - 1) : w / 2
                let y = h - ((CGFloat(val - minVal) / CGFloat(range)) * (h - 16) + 8)
                return CGPoint(x: x, y: y)
            }

            ZStack {
                if coords.count >= 2 {
                    // Area gradient under curve
                    Path { path in
                        path.move(to: CGPoint(x: coords[0].x, y: h))
                        for pt in coords { path.addLine(to: pt) }
                        path.addLine(to: CGPoint(x: coords.last!.x, y: h))
                        path.closeSubpath()
                    }
                    .fill(
                        LinearGradient(
                            colors: [lineColor.opacity(0.28), lineColor.opacity(0.0)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .opacity(Double(progress))

                    // Animated stroke
                    Path { path in
                        path.move(to: coords[0])
                        for pt in coords.dropFirst() { path.addLine(to: pt) }
                    }
                    .trim(from: 0, to: progress)
                    .stroke(lineColor, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

                    // Scrub indicator
                    if let idx = scrubbedIndex, idx >= 0, idx < coords.count {
                        let pt = coords[idx]
                        Path { p in
                            p.move(to: CGPoint(x: pt.x, y: 0))
                            p.addLine(to: CGPoint(x: pt.x, y: h))
                        }
                        .stroke(Color.primary.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))

                        Circle()
                            .fill(lineColor)
                            .frame(width: 10, height: 10)
                            .overlay(Circle().stroke(Color.white, lineWidth: 2))
                            .position(pt)
                    }
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard points.count > 1 else { return }
                        let ratio = max(0, min(1, value.location.x / max(w, 1)))
                        let idx = Int((ratio * CGFloat(points.count - 1)).rounded())
                        if idx != scrubbedIndex {
                            scrubbedIndex = idx
                            if hapticsEnabled {
                                UISelectionFeedbackGenerator().selectionChanged()
                            }
                        }
                    }
                    .onEnded { _ in
                        scrubbedIndex = nil
                    }
            )
        }
    }
}

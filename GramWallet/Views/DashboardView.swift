import SwiftUI
import GramCore

struct DashboardView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @State private var selectedTab = 0
    @State private var showSend = false
    @State private var showReceive = false
    @State private var showSeed = false
    @State private var copiedAddress = false
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.ignoresSafeArea()

            Circle()
                .fill(Color.white.opacity(0.06))
                .frame(width: 280, height: 280)
                .blur(radius: 80)
                .offset(y: -260)
                .allowsHitTesting(false)

            Group {
                switch selectedTab {
                case 0:
                    walletTab
                case 1:
                    historyTab
                default:
                    settingsTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            LiquidGlassTabBar(selectedTab: $selectedTab)
        }
        .sheet(isPresented: $showSend) {
            SendView()
        }
        .sheet(isPresented: $showReceive) {
            ReceiveView()
        }
        .sheet(isPresented: $showSeed) {
            SeedPhraseView()
        }
    }

    // MARK: - Tab 0: Wallet
    private var walletTab: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    networkBadge

                    // Interactive 3D Tiltable Card (Telegram Wallet / Liquid Glass style)
                    LiquidGlass3DCard {
                        VStack(alignment: .leading, spacing: 18) {
                            HStack {
                                HStack(spacing: 8) {
                                    Image("gllit_logo")
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 28, height: 28)
                                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                    Text("GLLIT WALLET")
                                        .font(.caption.weight(.bold))
                                        .tracking(1.1)
                                        .foregroundStyle(Color.white.opacity(0.85))
                                }
                                Spacer()
                                Text("TON v4R2")
                                    .font(.caption2.weight(.semibold).monospaced())
                                    .foregroundStyle(Color.white.opacity(0.55))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.white.opacity(0.08))
                                    .clipShape(Capsule())
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text(String(format: "$%.2f", viewModel.overview?.totalUSDValue ?? 0))
                                    .font(.system(size: 40, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                Text(String(format: "%.4f TON  ·  %.2f GRAM", viewModel.overview?.tonBalance ?? 0, viewModel.overview?.gramBalance ?? 0))
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(Color.white.opacity(0.65))
                            }

                            HStack {
                                Button {
                                    UIPasteboard.general.string = viewModel.friendlyAddress
                                    copiedAddress = true
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                        copiedAddress = false
                                    }
                                } label: {
                                    HStack(spacing: 6) {
                                        Text(copiedAddress ? "Скопировано!" : shortAddress(viewModel.friendlyAddress))
                                            .font(.caption.monospaced())
                                        Image(systemName: copiedAddress ? "checkmark" : "doc.on.doc")
                                            .font(.caption2)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .foregroundStyle(copiedAddress ? .green : Color.white.opacity(0.85))
                                }
                                .buttonStyle(LiquidGlassPillButtonStyle(prominent: false))

                                Spacer()

                                Image(systemName: "wave.3.right")
                                    .font(.title3)
                                    .foregroundStyle(Color.white.opacity(0.35))
                            }
                        }
                        .padding(20)
                    }

                    // Circular Liquid Glass Action Buttons
                    HStack(spacing: 22) {
                        glassActionButton(title: "Отправить", icon: "arrow.up") {
                            showSend = true
                        }
                        glassActionButton(title: "Получить", icon: "arrow.down") {
                            showReceive = true
                        }
                        glassActionButton(title: "QR-код", icon: "qrcode") {
                            showReceive = true
                        }
                        glassActionButton(title: "Обновить", icon: "arrow.clockwise") {
                            Task { await viewModel.refresh() }
                        }
                    }
                    .padding(.vertical, 4)

                    if let banner = viewModel.statusBanner {
                        Text(banner)
                            .font(.footnote)
                            .foregroundStyle(.green)
                            .padding(12)
                            .frame(maxWidth: .infinity)
                            .liquidGlassCard(cornerRadius: 14)
                    }

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .padding(12)
                            .frame(maxWidth: .infinity)
                            .liquidGlassCard(cornerRadius: 14)
                    }

                    // Assets Section
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Активы")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.white.opacity(0.55))
                            .padding(.horizontal, 4)

                        VStack(spacing: 0) {
                            assetRow(
                                imageName: "ton_logo",
                                name: "Toncoin",
                                symbol: "TON",
                                amount: viewModel.overview?.tonBalance ?? 0,
                                decimals: 4,
                                usdPrice: viewModel.overview?.tonUSDPrice ?? 0
                            )
                            Divider().background(Color.white.opacity(0.08)).padding(.leading, 66)
                            assetRow(
                                imageName: "gram_logo",
                                name: "Gram",
                                symbol: "GRAM",
                                amount: viewModel.overview?.gramBalance ?? 0,
                                decimals: 2,
                                usdPrice: viewModel.overview?.gramUSDPrice ?? 0
                            )
                        }
                        .liquidGlassCard(cornerRadius: 22)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 96)
            }
            .background(Color.black.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 8) {
                        Image("gllit_logo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 28, height: 28)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        Text("GLLIT WALLET")
                            .font(.headline.weight(.bold))
                            .tracking(0.6)
                            .foregroundStyle(.white)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSeed = true
                    } label: {
                        Image(systemName: "key.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(LiquidGlassCircleButtonStyle())
                }
            }
            .refreshable {
                await viewModel.refresh()
            }
        }
    }

    // MARK: - Tab 1: History
    private var historyTab: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    let txs = viewModel.overview?.transactions ?? []
                    if txs.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "tray")
                                .font(.largeTitle)
                                .foregroundStyle(Color.white.opacity(0.3))
                            Text("Транзакций пока нет")
                                .font(.headline)
                                .foregroundStyle(Color.white.opacity(0.8))
                            Text("Пополните кошелёк на ваш адрес UQ... в сети TON Mainnet")
                                .font(.caption)
                                .multilineTextAlignment(.center)
                                .foregroundStyle(Color.white.opacity(0.45))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 48)
                        .liquidGlassCard(cornerRadius: 22)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(txs.enumerated()), id: \.element.id) { idx, tx in
                                HStack(spacing: 12) {
                                    ZStack {
                                        Circle()
                                            .fill((tx.isIncoming ? Color.green : Color.white).opacity(0.14))
                                            .frame(width: 40, height: 40)
                                        Image(systemName: tx.isIncoming ? "arrow.down.left" : "arrow.up.right")
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(tx.isIncoming ? .green : .white)
                                    }

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(tx.isIncoming ? "Получено" : "Отправлено")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.white)
                                        Text(shortAddress(tx.counterparty))
                                            .font(.caption.monospaced())
                                            .foregroundStyle(Color.white.opacity(0.5))
                                        if let comment = tx.comment, !comment.isEmpty {
                                            Text(comment)
                                                .font(.caption)
                                                .foregroundStyle(Color.white.opacity(0.75))
                                        }
                                    }

                                    Spacer()

                                    Text("\(tx.isIncoming ? "+" : "-")\(String(format: "%.4f", tx.amountTON)) TON")
                                        .font(.subheadline.weight(.semibold).monospacedDigit())
                                        .foregroundStyle(tx.isIncoming ? .green : .white)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 12)

                                if idx < txs.count - 1 {
                                    Divider().background(Color.white.opacity(0.08)).padding(.leading, 66)
                                }
                            }
                        }
                        .liquidGlassCard(cornerRadius: 22)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 96)
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("История")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable {
                await viewModel.refresh()
            }
        }
    }

    // MARK: - Tab 2: Settings (iPhone Settings style)
    private var settingsTab: some View {
        NavigationStack {
            List {
                // Header Profile Cell (like Apple ID in iPhone Settings)
                Section {
                    HStack(spacing: 14) {
                        Image("gllit_logo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 54, height: 54)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(LiquidGlassRim(cornerRadius: 14))

                        VStack(alignment: .leading, spacing: 3) {
                            Text("GLLIT WALLET")
                                .font(.headline.weight(.semibold))
                                .foregroundStyle(.white)
                            Text(shortAddress(viewModel.friendlyAddress))
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "doc.on.doc")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        UIPasteboard.general.string = viewModel.friendlyAddress
                        copiedAddress = true
                    }
                }
                .listRowBackground(Color(white: 0.11))

                Section("Блокчейн и сеть") {
                    iosSettingsRow(
                        icon: "globe",
                        color: .green,
                        title: "Сеть",
                        detail: "TON Mainnet"
                    )
                    iosSettingsRow(
                        icon: "antenna.radiowaves.left.and.right",
                        color: .blue,
                        title: "Статус узла",
                        detail: viewModel.overview?.masterchainSeqno.map { "#\($0)" }
                            ?? (viewModel.overview?.isConnected == true ? "Онлайн" : "...")
                    )
                    iosSettingsRow(
                        icon: "cpu",
                        color: .indigo,
                        title: "Смарт-контракт",
                        detail: "Wallet v4R2"
                    )
                }
                .listRowBackground(Color(white: 0.11))

                Section("Безопасность и интерфейс") {
                    Button {
                        showSeed = true
                    } label: {
                        HStack(spacing: 12) {
                            iosIconBadge(icon: "key.fill", color: .orange)
                            Text("Секретная фраза (24 слова)")
                                .foregroundStyle(.white)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }

                    Toggle(isOn: $hapticsEnabled) {
                        HStack(spacing: 12) {
                            iosIconBadge(icon: "iphone.radiowaves.left.and.right", color: .purple)
                            Text("Тактильный отклик")
                                .foregroundStyle(.white)
                        }
                    }
                    .tint(.green)
                }
                .listRowBackground(Color(white: 0.11))

                Section {
                    Button(role: .destructive) {
                        viewModel.logout()
                    } label: {
                        HStack(spacing: 12) {
                            iosIconBadge(icon: "rectangle.portrait.and.arrow.right", color: .red)
                            Text("Выйти из кошелька")
                                .foregroundStyle(.red)
                        }
                    }
                }
                .listRowBackground(Color(white: 0.11))
            }
            .scrollContentBackground(.hidden)
            .background(Color.black.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                Color.clear.frame(height: 84)
            }
            .navigationTitle("Настройки")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    // MARK: - Helpers
    private var networkBadge: some View {
        HStack(spacing: 6) {
            if viewModel.isLoading {
                ProgressView().scaleEffect(0.65).tint(.white)
                Text("Синхронизация с TON Mainnet...")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white)
            } else if viewModel.overview?.isConnected == true {
                Circle().fill(Color.green).frame(width: 7, height: 7)
                if let seq = viewModel.overview?.masterchainSeqno {
                    Text("TON Mainnet · Блок #\(seq)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.green)
                } else {
                    Text("TON Mainnet · Подключено")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.green)
                }
            } else {
                Circle().fill(Color.orange).frame(width: 7, height: 7)
                Text("Нет связи с TON Mainnet")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.orange)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .liquidGlassCard(cornerRadius: 999)
    }

    private func glassActionButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        VStack(spacing: 8) {
            Button(action: action) {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
            }
            .buttonStyle(LiquidGlassCircleButtonStyle())

            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.white.opacity(0.8))
        }
    }

    private func assetRow(imageName: String, name: String, symbol: String, amount: Double, decimals: Int, usdPrice: Double) -> some View {
        HStack(spacing: 12) {
            Image(imageName)
                .resizable()
                .scaledToFit()
                .frame(width: 40, height: 40)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                if usdPrice > 0 {
                    Text(String(format: "$%.4f", usdPrice))
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.5))
                } else {
                    Text(symbol)
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.5))
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(String(format: "%.\(decimals)f", amount)) \(symbol)")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.white)
                if usdPrice > 0 {
                    Text(String(format: "$%.2f", amount * usdPrice))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(Color.white.opacity(0.5))
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private func iosIconBadge(icon: String, color: Color) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(color)
                .frame(width: 29, height: 29)
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
        }
    }

    private func iosSettingsRow(icon: String, color: Color, title: String, detail: String) -> some View {
        HStack(spacing: 12) {
            iosIconBadge(icon: icon, color: color)
            Text(title)
                .foregroundStyle(.white)
            Spacer()
            Text(detail)
                .foregroundStyle(.secondary)
        }
    }

    private func shortAddress(_ addr: String) -> String {
        guard addr.count > 12 else { return addr }
        return "\(addr.prefix(6))...\(addr.suffix(6))"
    }
}

import SwiftUI
import GramCore

struct DashboardView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @State private var selectedTab = 0
    @State private var showSend = false
    @State private var showReceive = false
    @State private var showSeed = false
    @State private var copiedAddress = false

    private let tgBg = Color(red: 0.055, green: 0.086, blue: 0.129)      // #0E1621
    private let tgCard = Color(red: 0.090, green: 0.129, blue: 0.169)    // #17212B
    private let tgBlue = Color(red: 0.165, green: 0.671, blue: 0.933)    // #2AABEE

    var body: some View {
        TabView(selection: $selectedTab) {
            walletTab
                .tabItem {
                    Label("Кошелёк", systemImage: "wallet.pass.fill")
                }
                .tag(0)

            historyTab
                .tabItem {
                    Label("История", systemImage: "clock.arrow.circlepath")
                }
                .tag(1)

            settingsTab
                .tabItem {
                    Label("Настройки", systemImage: "gearshape.fill")
                }
                .tag(2)
        }
        .tint(tgBlue)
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

    // MARK: - Tab 1: Wallet
    private var walletTab: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    networkBadge

                    // Hero Balance
                    VStack(spacing: 8) {
                        Text("Общий баланс")
                            .font(.subheadline)
                            .foregroundStyle(Color.white.opacity(0.55))

                        Text(String(format: "$%.2f", viewModel.overview?.totalUSDValue ?? 0))
                            .font(.system(size: 40, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)

                        Text(String(format: "%.4f TON", viewModel.overview?.tonBalance ?? 0))
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(tgBlue)

                        Button {
                            UIPasteboard.general.string = viewModel.friendlyAddress
                            copiedAddress = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                copiedAddress = false
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text(copiedAddress ? "Адрес скопирован!" : shortAddress(viewModel.friendlyAddress))
                                    .font(.caption.monospaced())
                                Image(systemName: copiedAddress ? "checkmark" : "doc.on.doc")
                                    .font(.caption2)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(tgCard)
                            .foregroundStyle(copiedAddress ? .green : Color.white.opacity(0.75))
                            .clipShape(Capsule())
                        }
                        .padding(.top, 2)
                    }

                    // Circular Action Buttons (Telegram @wallet style)
                    HStack(spacing: 22) {
                        tgActionButton(title: "Отправить", icon: "arrow.up") {
                            showSend = true
                        }
                        tgActionButton(title: "Получить", icon: "arrow.down") {
                            showReceive = true
                        }
                        tgActionButton(title: "QR-код", icon: "qrcode") {
                            showReceive = true
                        }
                        tgActionButton(title: "Обновить", icon: "arrow.clockwise") {
                            Task { await viewModel.refresh() }
                        }
                    }
                    .padding(.vertical, 6)

                    if let banner = viewModel.statusBanner {
                        Text(banner)
                            .font(.footnote)
                            .foregroundStyle(.green)
                            .padding(12)
                            .frame(maxWidth: .infinity)
                            .background(Color.green.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .padding(12)
                            .frame(maxWidth: .infinity)
                            .background(Color.red.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }

                    // Assets Section with real downloaded logos
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Активы")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.white.opacity(0.6))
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
                            Divider().background(Color.white.opacity(0.07)).padding(.leading, 66)
                            assetRow(
                                imageName: "gram_logo",
                                name: "Gram",
                                symbol: "GRAM",
                                amount: viewModel.overview?.gramBalance ?? 0,
                                decimals: 2,
                                usdPrice: viewModel.overview?.gramUSDPrice ?? 0
                            )
                        }
                        .background(tgCard)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(tgBg.ignoresSafeArea())
            .navigationTitle("TonNova")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Image("gram_logo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 26, height: 26)
                        .clipShape(Circle())
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSeed = true
                    } label: {
                        Image(systemName: "key.fill")
                            .foregroundStyle(tgBlue)
                    }
                }
            }
            .refreshable {
                await viewModel.refresh()
            }
        }
    }

    // MARK: - Tab 2: History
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
                                .foregroundStyle(Color.white.opacity(0.75))
                            Text("Пополните кошелёк на ваш адрес UQ... в сети TON Mainnet")
                                .font(.caption)
                                .multilineTextAlignment(.center)
                                .foregroundStyle(Color.white.opacity(0.45))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 48)
                        .background(tgCard)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(txs.enumerated()), id: \.element.id) { idx, tx in
                                HStack(spacing: 12) {
                                    ZStack {
                                        Circle()
                                            .fill((tx.isIncoming ? Color.green : tgBlue).opacity(0.16))
                                            .frame(width: 40, height: 40)
                                        Image(systemName: tx.isIncoming ? "arrow.down.left" : "arrow.up.right")
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(tx.isIncoming ? .green : tgBlue)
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
                                                .foregroundStyle(tgBlue)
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
                                    Divider().background(Color.white.opacity(0.07)).padding(.leading, 66)
                                }
                            }
                        }
                        .background(tgCard)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                }
                .padding()
            }
            .background(tgBg.ignoresSafeArea())
            .navigationTitle("История")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable {
                await viewModel.refresh()
            }
        }
    }

    // MARK: - Tab 3: Settings
    private var settingsTab: some View {
        NavigationStack {
            List {
                Section("Сеть TON") {
                    HStack {
                        Text("Сеть")
                        Spacer()
                        Text("TON Mainnet")
                            .foregroundStyle(.green)
                    }
                    HStack {
                        Text("Статус узла")
                        Spacer()
                        if let seqno = viewModel.overview?.masterchainSeqno {
                            Text("Подключено · #\(seqno)")
                                .foregroundStyle(.green)
                        } else if viewModel.overview?.isConnected == true {
                            Text("Подключено")
                                .foregroundStyle(.green)
                        } else {
                            Text("Проверка...")
                                .foregroundStyle(.secondary)
                        }
                    }
                    HStack {
                        Text("Версия контракта")
                        Spacer()
                        Text("Wallet v4R2")
                            .foregroundStyle(.secondary)
                    }
                }
                .listRowBackground(tgCard)

                Section("Адреса") {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Основной (UQ...)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(viewModel.friendlyAddress)
                            .font(.caption2.monospaced())
                    }
                    .onTapGesture {
                        UIPasteboard.general.string = viewModel.friendlyAddress
                    }
                }
                .listRowBackground(tgCard)

                Section("Безопасность") {
                    Button {
                        showSeed = true
                    } label: {
                        Label("Показать 24 слова", systemImage: "key.fill")
                            .foregroundStyle(tgBlue)
                    }

                    Button(role: .destructive) {
                        viewModel.logout()
                    } label: {
                        Label("Выйти из кошелька", systemImage: "rectangle.portrait.and.arrow.right")
                    }
                }
                .listRowBackground(tgCard)
            }
            .scrollContentBackground(.hidden)
            .background(tgBg.ignoresSafeArea())
            .navigationTitle("Настройки")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    // MARK: - Components
    private var networkBadge: some View {
        HStack(spacing: 6) {
            if viewModel.isLoading {
                ProgressView().scaleEffect(0.65)
                Text("Синхронизация с TON Mainnet...")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(tgBlue)
            } else if viewModel.overview?.isConnected == true {
                Circle()
                    .fill(Color.green)
                    .frame(width: 7, height: 7)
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
                Circle()
                    .fill(Color.orange)
                    .frame(width: 7, height: 7)
                Text("Нет связи с TON Mainnet")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.orange)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background((viewModel.overview?.isConnected == true ? Color.green : tgBlue).opacity(0.12))
        .clipShape(Capsule())
    }

    private func tgActionButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(tgBlue)
                        .frame(width: 52, height: 52)
                    Image(systemName: icon)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)
                }
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.white.opacity(0.85))
            }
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

    private func shortAddress(_ addr: String) -> String {
        guard addr.count > 12 else { return addr }
        return "\(addr.prefix(6))...\(addr.suffix(6))"
    }
}

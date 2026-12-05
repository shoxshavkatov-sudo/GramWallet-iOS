import SwiftUI
import GramCore

struct DashboardView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @State private var selectedTab = 0
    @State private var showSend = false
    @State private var showReceive = false
    @State private var showSeed = false
    @State private var showAddSeedBackup = false
    @State private var showImportWallet = false
    @State private var newWalletWords: [String] = []
    @State private var importSeedText = ""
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
        .sheet(isPresented: $showAddSeedBackup) {
            addWalletSeedSheet
        }
        .sheet(isPresented: $showImportWallet) {
            importWalletSheet
        }
    }

    // MARK: - Tab 0: Wallet
    private var walletTab: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    // Animated Interactive 3D Card (no green label above)
                    LiquidGlass3DCard {
                        VStack(alignment: .leading, spacing: 18) {
                            HStack {
                                HStack(spacing: 8) {
                                    Image("gllit_logo")
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 28, height: 28)
                                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                                    Text(viewModel.activeWalletName.uppercased())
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

                    // 3 Liquid Glass Action Buttons (no Refresh button)
                    HStack(spacing: 28) {
                        glassActionButton(title: "Отправить", icon: "arrow.up") {
                            showSend = true
                        }
                        glassActionButton(title: "Получить", icon: "arrow.down") {
                            showReceive = true
                        }
                        glassActionButton(title: "QR-код", icon: "qrcode") {
                            showReceive = true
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
                .padding(.top, 14)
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

    // MARK: - Tab 2: Settings (iPhone Settings style + Multi-Wallet)
    private var settingsTab: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Image("gllit_logo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 54, height: 54)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(LiquidGlassRim(cornerRadius: 14))

                        VStack(alignment: .leading, spacing: 3) {
                            Text(viewModel.activeWalletName)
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

                // Multi-Wallet Management
                Section("Мои кошельки") {
                    ForEach(viewModel.wallets) { item in
                        Button {
                            Task { await viewModel.switchWallet(to: item) }
                        } label: {
                            HStack(spacing: 12) {
                                iosIconBadge(icon: "wallet.pass.fill", color: item.id == viewModel.activeWalletId ? .blue : .gray)
                                Text(item.name)
                                    .foregroundStyle(.white)
                                Spacer()
                                if item.id == viewModel.activeWalletId {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.blue)
                                }
                            }
                        }
                    }

                    Button {
                        if let words = viewModel.generatePendingMnemonic() {
                            newWalletWords = words
                            showAddSeedBackup = true
                        }
                    } label: {
                        HStack(spacing: 12) {
                            iosIconBadge(icon: "plus", color: .green)
                            Text("Создать ещё кошелёк")
                                .foregroundStyle(.white)
                        }
                    }

                    Button {
                        importSeedText = ""
                        showImportWallet = true
                    } label: {
                        HStack(spacing: 12) {
                            iosIconBadge(icon: "square.and.arrow.down.fill", color: .teal)
                            Text("Импортировать кошелёк")
                                .foregroundStyle(.white)
                        }
                    }
                }
                .listRowBackground(Color(white: 0.11))

                Section("Блокчейн и сеть") {
                    iosSettingsRow(icon: "globe", color: .green, title: "Сеть", detail: "TON Mainnet")
                    iosSettingsRow(
                        icon: "antenna.radiowaves.left.and.right",
                        color: .blue,
                        title: "Статус узла",
                        detail: viewModel.overview?.masterchainSeqno.map { "#\($0)" }
                            ?? (viewModel.overview?.isConnected == true ? "Онлайн" : "...")
                    )
                    iosSettingsRow(icon: "cpu", color: .indigo, title: "Смарт-контракт", detail: "Wallet v4R2")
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
                            Text("Выйти из всех кошельков")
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

    // MARK: - Add / Import Wallet Sheets
    private var addWalletSeedSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Text("Запишите 24 слова для нового кошелька:")
                        .font(.subheadline)
                        .foregroundStyle(Color.white.opacity(0.65))

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(Array(newWalletWords.enumerated()), id: \.offset) { index, word in
                            HStack(spacing: 6) {
                                Text("\(index + 1).")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(Color.white.opacity(0.45))
                                    .frame(width: 24, alignment: .trailing)
                                Text(word)
                                    .font(.subheadline.monospaced())
                                    .foregroundStyle(.white)
                                Spacer()
                            }
                            .padding(.vertical, 8)
                            .padding(.horizontal, 10)
                            .liquidGlassCard(cornerRadius: 12)
                        }
                    }

                    Button {
                        UIPasteboard.general.string = newWalletWords.joined(separator: " ")
                    } label: {
                        Label("Скопировать 24 слова", systemImage: "doc.on.doc")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(LiquidGlassPillButtonStyle(prominent: false))

                    Button {
                        Task {
                            await viewModel.addWallet(words: newWalletWords)
                            showAddSeedBackup = false
                            selectedTab = 0
                        }
                    } label: {
                        Text("Создать и переключиться")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .foregroundStyle(.black)
                    }
                    .buttonStyle(LiquidGlassPillButtonStyle(prominent: true))
                }
                .padding()
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("Новый кошелёк")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { showAddSeedBackup = false }
                        .foregroundStyle(.white)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var importWalletSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Введите 24 слова сид-фразы через пробел:")
                    .font(.subheadline)
                    .foregroundStyle(Color.white.opacity(0.6))

                TextEditor(text: $importSeedText)
                    .font(.system(.body, design: .monospaced))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .scrollContentBackground(.hidden)
                    .padding(12)
                    .frame(height: 160)
                    .liquidGlassCard(cornerRadius: 16)

                Button {
                    Task {
                        await viewModel.importWallet(phrase: importSeedText)
                        showImportWallet = false
                        selectedTab = 0
                    }
                } label: {
                    Text("Добавить кошелёк")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .foregroundStyle(.black)
                }
                .buttonStyle(LiquidGlassPillButtonStyle(prominent: true))

                Spacer()
            }
            .padding()
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("Импорт кошелька")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { showImportWallet = false }
                        .foregroundStyle(.white)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Helpers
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

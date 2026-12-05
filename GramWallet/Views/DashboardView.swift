import SwiftUI
import GramCore

enum AppTab: Hashable, CaseIterable {
    case wallet
    case history
    case settings

    var title: String {
        switch self {
        case .wallet: return "Кошелёк"
        case .history: return "История"
        case .settings: return "Настройки"
        }
    }

    var icon: String {
        switch self {
        case .wallet: return "wallet.pass.fill"
        case .history: return "clock.arrow.circlepath"
        case .settings: return "gearshape.fill"
        }
    }
}

struct DashboardView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @State private var selectedTab: AppTab = .wallet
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
        UnionTabView(selection: $selectedTab, tabs: AppTab.allCases) {
            walletTab
                .unionTab(AppTab.wallet)
            historyTab
                .unionTab(AppTab.history)
            settingsTab
                .unionTab(AppTab.settings)
        } item: { tab, isSelected in
            VStack(spacing: 3) {
                if tab == .wallet {
                    Image("gllit_logo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 22, height: 22)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .opacity(isSelected ? 1.0 : 0.55)
                        .scaleEffect(isSelected ? 1.06 : 1.0)
                } else {
                    Image(systemName: tab.icon)
                        .font(.system(size: 18, weight: isSelected ? .semibold : .regular))
                        .scaleEffect(isSelected ? 1.06 : 1.0)
                }
                Text(tab.title)
                    .font(.system(size: 10, weight: isSelected ? .semibold : .medium))
            }
            .foregroundStyle(isSelected ? .white : .secondary)
            .animation(.spring(response: 0.3, dampingFraction: 0.72), value: isSelected)
        }
        .animation(.spring(response: 0.36, dampingFraction: 0.84), value: selectedTab)
        .onChange(of: selectedTab) { _, _ in
            if hapticsEnabled {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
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

    // MARK: - Tab 0: Wallet (Apple Wallet + native insetGrouped List)
    private var walletTab: some View {
        NavigationStack {
            List {
                // Header with GLLIT logo next to title + key button
                Section {
                    HStack(spacing: 12) {
                        Image("gllit_logo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 36, height: 36)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(LiquidGlassRim(cornerRadius: 10))

                        Text("GLLIT WALLET")
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)

                        Spacer()

                        Button {
                            showSeed = true
                        } label: {
                            Image(systemName: "key.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 38, height: 38)
                        }
                        .buttonStyle(LiquidGlassCircleButtonStyle())
                    }
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                    .listRowBackground(Color.clear)
                }

                // Interactive 3D Card section
                Section {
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
                                        .tracking(1.0)
                                        .foregroundStyle(.white.opacity(0.85))
                                }
                                Spacer()
                                Text("TON v4R2")
                                    .font(.caption2.weight(.semibold).monospaced())
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(.ultraThinMaterial)
                                    .clipShape(Capsule())
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text(String(format: "$%.2f", viewModel.overview?.totalUSDValue ?? 0))
                                    .font(.system(size: 40, weight: .bold, design: .rounded))
                                    .foregroundStyle(.white)
                                Text(String(format: "%.4f TON  ·  %.2f GRAM", viewModel.overview?.tonBalance ?? 0, viewModel.overview?.gramBalance ?? 0))
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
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
                                        Image(systemName: copiedAddress ? "checkmark" : "doc.on.doc")
                                            .font(.caption2)
                                        Text(copiedAddress ? "Скопировано!" : shortAddress(viewModel.friendlyAddress))
                                            .font(.caption.monospaced())
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .foregroundStyle(copiedAddress ? .green : Color.white.opacity(0.9))
                                }
                                .buttonStyle(LiquidGlassPillButtonStyle(prominent: false))

                                Spacer()

                                Image(systemName: "wave.3.right")
                                    .font(.title3)
                                    .foregroundStyle(.tertiary)
                            }
                        }
                        .padding(20)
                    }
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 6, trailing: 0))
                    .listRowBackground(Color.clear)
                }

                // Liquid Glass circular action buttons
                Section {
                    HStack(spacing: 0) {
                        Spacer()
                        appleActionButton(title: "Отправить", icon: "arrow.up") {
                            showSend = true
                        }
                        Spacer()
                        appleActionButton(title: "Получить", icon: "arrow.down") {
                            showReceive = true
                        }
                        Spacer()
                        appleActionButton(title: "QR-код", icon: "qrcode") {
                            showReceive = true
                        }
                        Spacer()
                    }
                    .padding(.vertical, 6)
                    .listRowBackground(Color.clear)
                }

                if let banner = viewModel.statusBanner {
                    Section {
                        Text(banner)
                            .font(.footnote)
                            .foregroundStyle(.green)
                    }
                }

                if let error = viewModel.errorMessage {
                    Section {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }

                // Native iOS InsetGrouped Assets
                Section("Активы") {
                    assetRow(
                        imageName: "ton_logo",
                        name: "Toncoin",
                        symbol: "TON",
                        amount: viewModel.overview?.tonBalance ?? 0,
                        decimals: 4,
                        usdPrice: viewModel.overview?.tonUSDPrice ?? 0
                    )
                    assetRow(
                        imageName: "gram_logo",
                        name: "Gram",
                        symbol: "GRAM",
                        amount: viewModel.overview?.gramBalance ?? 0,
                        decimals: 2,
                        usdPrice: viewModel.overview?.gramUSDPrice ?? 0
                    )
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.black.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .refreshable {
                await viewModel.refresh()
            }
        }
    }

    // MARK: - Tab 1: History
    private var historyTab: some View {
        NavigationStack {
            List {
                let txs = viewModel.overview?.transactions ?? []
                if txs.isEmpty {
                    ContentUnavailableView(
                        "Транзакций пока нет",
                        systemImage: "tray",
                        description: Text("Пополните кошелёк на ваш адрес UQ... в сети TON Mainnet")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    Section("Последние операции") {
                        ForEach(txs) { tx in
                            HStack(spacing: 12) {
                                Image(systemName: tx.isIncoming ? "arrow.down.left.circle.fill" : "arrow.up.right.circle.fill")
                                    .font(.title2)
                                    .foregroundStyle(tx.isIncoming ? .green : .white)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(tx.isIncoming ? "Получено" : "Отправлено")
                                        .font(.subheadline.weight(.semibold))
                                    Text(shortAddress(tx.counterparty))
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                    if let comment = tx.comment, !comment.isEmpty {
                                        Text(comment)
                                            .font(.caption)
                                            .foregroundStyle(.blue)
                                    }
                                }

                                Spacer()

                                Text("\(tx.isIncoming ? "+" : "-")\(String(format: "%.4f", tx.amountTON)) TON")
                                    .font(.subheadline.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(tx.isIncoming ? .green : .white)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("История")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                await viewModel.refresh()
            }
        }
    }

    // MARK: - Tab 2: Settings (100% Apple iPhone Settings.app style)
    private var settingsTab: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Image("gllit_logo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 54, height: 54)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                        VStack(alignment: .leading, spacing: 3) {
                            Text(viewModel.activeWalletName)
                                .font(.headline)
                            Text(shortAddress(viewModel.friendlyAddress))
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "doc.on.doc")
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        UIPasteboard.general.string = viewModel.friendlyAddress
                        copiedAddress = true
                    }
                }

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
                                    Image(systemName: "checkmark")
                                        .font(.subheadline.weight(.semibold))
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
                        }
                    }
                }

                Section {
                    Button(role: .destructive) {
                        viewModel.logout()
                    } label: {
                        HStack(spacing: 12) {
                            iosIconBadge(icon: "rectangle.portrait.and.arrow.right", color: .red)
                            Text("Выйти из всех кошельков")
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.black.ignoresSafeArea())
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
                        .foregroundStyle(.secondary)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(Array(newWalletWords.enumerated()), id: \.offset) { index, word in
                            HStack(spacing: 6) {
                                Text("\(index + 1).")
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .frame(width: 24, alignment: .trailing)
                                Text(word)
                                    .font(.subheadline.monospaced())
                                Spacer()
                            }
                            .padding(.vertical, 9)
                            .padding(.horizontal, 10)
                            .background(Color(white: 0.11))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }

                    Button {
                        UIPasteboard.general.string = newWalletWords.joined(separator: " ")
                    } label: {
                        Label("Скопировать 24 слова", systemImage: "doc.on.doc")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .tint(.white)

                    Button {
                        Task {
                            await viewModel.addWallet(words: newWalletWords)
                            showAddSeedBackup = false
                            selectedTab = .wallet
                        }
                    } label: {
                        Text("Создать и переключиться")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .tint(.white)
                    .foregroundStyle(.black)
                }
                .padding()
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle("Новый кошелёк")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { showAddSeedBackup = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var importWalletSheet: some View {
        NavigationStack {
            Form {
                Section("Сид-фраза (24 слова)") {
                    TextEditor(text: $importSeedText)
                        .font(.system(.body, design: .monospaced))
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .frame(height: 150)
                }

                Section {
                    Button {
                        Task {
                            await viewModel.importWallet(phrase: importSeedText)
                            showImportWallet = false
                            selectedTab = .wallet
                        }
                    } label: {
                        Text("Добавить кошелёк")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .navigationTitle("Импорт кошелька")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { showImportWallet = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Helpers
    private func appleActionButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        VStack(spacing: 8) {
            Button(action: action) {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 58, height: 58)
            }
            .buttonStyle(LiquidGlassCircleButtonStyle())

            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.white)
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
                    .font(.body.weight(.semibold))
                if usdPrice > 0 {
                    Text(String(format: "$%.4f", usdPrice))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text(symbol)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(String(format: "%.\(decimals)f", amount)) \(symbol)")
                    .font(.body.weight(.semibold).monospacedDigit())
                if usdPrice > 0 {
                    Text(String(format: "$%.2f", amount * usdPrice))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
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

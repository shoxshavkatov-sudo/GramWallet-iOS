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
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedTab: AppTab = .wallet
    @State private var showSend = false
    @State private var showReceive = false
    @State private var showSeed = false
    @State private var showAddSeedBackup = false
    @State private var showImportWallet = false
    @State private var newWalletWords: [String] = []
    @State private var importSeedText = ""
    @State private var copiedAddress = false
    @State private var hideBalance = false
    @State private var displayCurrency = 0 // 0 = USD, 1 = TON, 2 = GRAM
    @State private var sparkleTrigger = 0
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.light.rawValue

    private var screenBg: Color {
        colorScheme == .dark ? Color.black : Color(.systemGroupedBackground)
    }

    private var rowBg: Color {
        colorScheme == .dark ? Color(white: 0.07) : Color.white
    }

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
                Image(systemName: tab.icon)
                    .font(.system(size: 18, weight: isSelected ? .semibold : .regular))
                    .scaleEffect(isSelected ? 1.06 : 1.0)
                Text(tab.title)
                    .font(.system(size: 10, weight: isSelected ? .semibold : .medium))
            }
            .foregroundStyle(isSelected ? Color.primary : Color.secondary)
            .animation(.spring(response: 0.3, dampingFraction: 0.72), value: isSelected)
        }
        .animation(.spring(response: 0.36, dampingFraction: 0.84), value: selectedTab)
        .onChange(of: selectedTab) { _, _ in
            if hapticsEnabled {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
        }
        .task {
            await viewModel.runLivePriceLoop()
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
        .overlay {
            if viewModel.showWalletReveal {
                WalletRevealOverlay(
                    walletName: viewModel.activeWalletName,
                    address: viewModel.friendlyAddress
                ) {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                        viewModel.showWalletReveal = false
                    }
                }
                .transition(.opacity)
            }
        }
    }

    // MARK: - Tab 0: Wallet (Light White Theme + Static Card + Live Prices)
    private var walletTab: some View {
        NavigationStack {
            List {
                // Header with GLLIT logo (tap for sparkle burst!) + Theme toggle + Key button
                Section {
                    HStack(spacing: 12) {
                        Button {
                            sparkleTrigger += 1
                            if hapticsEnabled {
                                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            }
                        } label: {
                            ZStack {
                                Image("gllit_logo")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 36, height: 36)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
                                SparkleBurstView(trigger: sparkleTrigger)
                            }
                        }
                        .buttonStyle(.plain)

                        Text("GLLIT WALLET")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)

                        Spacer()

                        Button {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                let isCurrentlyDark = appThemeRaw == AppTheme.dark.rawValue
                                appThemeRaw = isCurrentlyDark ? AppTheme.light.rawValue : AppTheme.dark.rawValue
                            }
                        } label: {
                            Image(systemName: appThemeRaw == AppTheme.dark.rawValue ? "sun.max.fill" : "moon.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .frame(width: 24, height: 24)
                        }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.circle)
                        .tint(.primary)

                        Button {
                            showSeed = true
                        } label: {
                            Image(systemName: "key.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .frame(width: 24, height: 24)
                        }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.circle)
                        .tint(.primary)
                    }
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                    .listRowBackground(Color.clear)
                }

                // Clean Static Wallet Card with Prominent GLLIT Logo & Animated Balance
                Section {
                    StaticWalletCard {
                        ZStack(alignment: .bottomTrailing) {
                            Image("gllit_logo")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 110, height: 110)
                                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                                .opacity(colorScheme == .dark ? 0.14 : 0.08)
                                .offset(x: 10, y: 12)
                                .allowsHitTesting(false)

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
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button {
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                                        displayCurrency = (displayCurrency + 1) % 3
                                    }
                                    if hapticsEnabled {
                                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                    }
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(currencyLabel)
                                        Image(systemName: "arrow.triangle.2.circlepath")
                                            .font(.system(size: 9, weight: .bold))
                                    }
                                    .font(.caption2.weight(.semibold).monospaced())
                                    .foregroundStyle(.primary)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(Color(.systemGray6))
                                    .clipShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                HStack(alignment: .firstTextBaseline, spacing: 10) {
                                    Text(formattedHeroBalance)
                                        .font(.system(size: 40, weight: .bold, design: .rounded))
                                        .foregroundStyle(.primary)
                                        .contentTransition(.numericText())
                                        .blur(radius: hideBalance ? 14 : 0)
                                        .scaleEffect(hideBalance ? 0.96 : 1.0)
                                        .animation(.spring(response: 0.36, dampingFraction: 0.78), value: formattedHeroBalance)
                                        .animation(.spring(response: 0.3, dampingFraction: 0.75), value: hideBalance)

                                    Button {
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                                            hideBalance.toggle()
                                        }
                                    } label: {
                                        Image(systemName: hideBalance ? "eye.slash.fill" : "eye.fill")
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                    }
                                    .buttonStyle(.plain)
                                }

                                Text(String(format: "%.4f TON  ·  %.2f GRAM  ·  %.2f USDT", viewModel.overview?.tonBalance ?? 0, viewModel.overview?.gramBalance ?? 0, viewModel.overview?.usdtBalance ?? 0))
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                                    .blur(radius: hideBalance ? 8 : 0)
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
                                    .foregroundStyle(copiedAddress ? .green : .primary)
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
                    }
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 6, trailing: 0))
                    .listRowBackground(Color.clear)
                }

                // Clear Transparent Glass Circular Action Buttons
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

                // Real TON Assets with Live Streaming Prices & 24h Change
                Section {
                    assetRow(
                        imageName: "ton_logo",
                        name: "Toncoin",
                        symbol: "TON",
                        amount: viewModel.overview?.tonBalance ?? 0,
                        decimals: 4,
                        rate: viewModel.overview?.tonRate ?? AssetRate()
                    )
                    assetRow(
                        imageName: "gram_logo",
                        name: "Gram",
                        symbol: "GRAM",
                        amount: viewModel.overview?.gramBalance ?? 0,
                        decimals: 2,
                        rate: viewModel.overview?.gramRate ?? AssetRate()
                    )
                    assetRow(
                        imageName: "usdt_logo",
                        name: "Tether USD",
                        symbol: "USDT",
                        amount: viewModel.overview?.usdtBalance ?? 0,
                        decimals: 2,
                        rate: viewModel.overview?.usdtRate ?? AssetRate(usdPrice: 1.0)
                    )
                    assetRow(
                        imageName: "not_logo",
                        name: "Notcoin",
                        symbol: "NOT",
                        amount: viewModel.overview?.notBalance ?? 0,
                        decimals: 2,
                        rate: viewModel.overview?.notRate ?? AssetRate()
                    )
                } header: {
                    HStack {
                        Text("Активы")
                        Spacer()
                        HStack(spacing: 4) {
                            Circle().fill(Color.green).frame(width: 6, height: 6)
                            Text("LIVE")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .listRowBackground(rowBg)
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(screenBg.ignoresSafeArea())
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
                                    .foregroundStyle(tx.isIncoming ? .green : .primary)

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
                                    .foregroundStyle(tx.isIncoming ? .green : .primary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(screenBg.ignoresSafeArea())
            .navigationTitle("История")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                await viewModel.refresh()
            }
        }
    }

    // MARK: - Tab 2: Settings (iPhone Settings.app Light Theme)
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
                                    .foregroundStyle(.primary)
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
                                .foregroundStyle(.primary)
                        }
                    }

                    Button {
                        importSeedText = ""
                        showImportWallet = true
                    } label: {
                        HStack(spacing: 12) {
                            iosIconBadge(icon: "square.and.arrow.down.fill", color: .teal)
                            Text("Импортировать кошелёк")
                                .foregroundStyle(.primary)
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

                Section("Оформление и безопасность") {
                    Picker(selection: $appThemeRaw) {
                        ForEach(AppTheme.allCases) { theme in
                            Text(theme.rawValue).tag(theme.rawValue)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            iosIconBadge(icon: "circle.lefthalf.filled", color: .indigo)
                            Text("Тема")
                        }
                    }

                    Button {
                        showSeed = true
                    } label: {
                        HStack(spacing: 12) {
                            iosIconBadge(icon: "key.fill", color: .orange)
                            Text("Секретная фраза (24 слова)")
                                .foregroundStyle(.primary)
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
            .background(screenBg.ignoresSafeArea())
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
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                    }

                    Button {
                        UIPasteboard.general.string = newWalletWords.joined(separator: " ")
                    } label: {
                        Label("Скопировать 24 слова", systemImage: "doc.on.doc")
                            .font(.headline)
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                    }
                    .buttonStyle(LiquidGlassPillButtonStyle(prominent: false))

                    Button {
                        Task {
                            await viewModel.addWallet(words: newWalletWords, animateReveal: true)
                            showAddSeedBackup = false
                            selectedTab = .wallet
                        }
                    } label: {
                        Text("Создать и переключиться")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                    }
                    .buttonStyle(LiquidGlassPillButtonStyle(prominent: true))
                }
                .padding()
            }
            .background(screenBg.ignoresSafeArea())
            .navigationTitle("Новый кошелёк")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { showAddSeedBackup = false }
                }
            }
        }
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
    }

    // MARK: - Helpers
    private func appleActionButton(title: String, icon: String, action: @escaping () -> Void) -> some View {
        VStack(spacing: 8) {
            Button(action: action) {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)
            .controlSize(.large)
            .tint(.primary)

            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
        }
    }

    private func assetRow(imageName: String, name: String, symbol: String, amount: Double, decimals: Int, rate: AssetRate) -> some View {
        HStack(spacing: 12) {
            Image(imageName)
                .resizable()
                .scaledToFit()
                .frame(width: 40, height: 40)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)

                HStack(spacing: 6) {
                    if rate.usdPrice > 0 {
                        Text(rate.usdPrice < 0.01 ? String(format: "$%.5f", rate.usdPrice) : String(format: "$%.3f", rate.usdPrice))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text(symbol)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if let diff = rate.diff24h, !diff.isEmpty {
                        let isPositive = diff.hasPrefix("+")
                        Text(diff)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(isPositive ? .green : .red)
                    }
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(String(format: "%.\(decimals)f", amount)) \(symbol)")
                    .font(.body.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.primary)
                if rate.usdPrice > 0 {
                    Text(String(format: "$%.2f", amount * rate.usdPrice))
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

    private var currencyLabel: String {
        switch displayCurrency {
        case 1: return "TON"
        case 2: return "GRAM"
        default: return "USD"
        }
    }

    private var formattedHeroBalance: String {
        switch displayCurrency {
        case 1:
            return String(format: "%.4f TON", viewModel.overview?.tonBalance ?? 0)
        case 2:
            return String(format: "%.2f GRAM", viewModel.overview?.gramBalance ?? 0)
        default:
            return String(format: "$%.2f", viewModel.overview?.totalUSDValue ?? 0)
        }
    }

    private func shortAddress(_ addr: String) -> String {
        guard addr.count > 12 else { return addr }
        return "\(addr.prefix(6))...\(addr.suffix(6))"
    }
}

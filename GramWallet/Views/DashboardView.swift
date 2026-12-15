import PhotosUI
import SwiftUI
import GramCore

enum AppTab: Hashable, CaseIterable {
    case wallet
    case browser
    case history
    case settings

    var title: String {
        switch self {
        case .wallet: return "Кошелёк"
        case .browser: return "Браузер"
        case .history: return "История"
        case .settings: return "Настройки"
        }
    }

    var icon: String {
        switch self {
        case .wallet: return "wallet.pass.fill"
        case .browser: return "safari.fill"
        case .history: return "clock.arrow.circlepath"
        case .settings: return "gearshape.fill"
        }
    }
}

struct LegalSheetItem: Identifiable {
    let id = UUID()
    let title: String
    let icon: String
    let iconColor: Color
    let items: [(String, String)]
}

struct DashboardView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @EnvironmentObject var lockManager: AppLockManager
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedTab: AppTab = .wallet
    @State private var showSend = false
    @State private var showReceive = false
    @State private var showSwap = false
    @State private var showSeed = false
    @State private var showSetPin = false
    @State private var selectedLegal: LegalSheetItem?
    @State private var showAddSeedBackup = false
    @State private var showImportWallet = false
    @State private var selectedAsset: WalletAssetItem?
    @State private var selectedTransaction: TonTransaction?
    @State private var newWalletWords: [String] = []
    @State private var importSeedText = ""
    @State private var copiedAddress = false
    @State private var hideBalance = false
    @AppStorage("cardDisplayCurrency") private var cardDisplayCurrency = "GRAM"
    @State private var cardPage: Int = 0
    @State private var renameTargetWallet: StoredWallet?
    @State private var renameText = ""
    @State private var sparkleTrigger = 0
    @State private var logoSpinAngle: Double = 0
    @State private var appeared = false
    @State private var livePulse = false
    @AppStorage("profileName") private var profileName = "Мой профиль"
    @State private var showEditProfileName = false
    @State private var profileNameDraft = ""
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var avatarImage: UIImage?
    @State private var historyFilter = 0 // 0 = Все, 1 = Входящие, 2 = Исходящие
    @AppStorage("shakeToHideEnabled") private var shakeToHideEnabled = true
    @AppStorage("alternateAppIcon") private var alternateAppIcon = "Classic"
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
            BrowserView()
                .unionTab(AppTab.browser)
            historyTab
                .unionTab(AppTab.history)
            settingsTab
                .unionTab(AppTab.settings)
        } item: { tab, isSelected in
            VStack(spacing: 3) {
                Image(systemName: tab.icon)
                    .font(.system(size: 18, weight: isSelected ? .semibold : .regular))
                    .symbolEffect(.bounce.up, value: isSelected)
                    .scaleEffect(isSelected ? 1.08 : 1.0)
                Text(tab.title)
                    .font(.system(size: 10, weight: isSelected ? .semibold : .medium))
            }
            .foregroundStyle(
                isSelected
                    ? (colorScheme == .dark ? Color.white : Color.primary)
                    : (colorScheme == .dark ? Color.white.opacity(0.76) : Color.primary.opacity(0.62))
            )
            .animation(.spring(response: 0.24, dampingFraction: 0.72), value: isSelected)
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: selectedTab)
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
        .sheet(isPresented: $showSwap) {
            SwapView()
        }
        .sheet(isPresented: $showSeed) {
            SeedPhraseView()
        }
        .sheet(item: $selectedLegal) { legal in
            NavigationStack {
                LegalInfoView(
                    title: legal.title,
                    icon: legal.icon,
                    iconColor: legal.iconColor,
                    items: legal.items
                )
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Закрыть") { selectedLegal = nil }
                    }
                }
            }
        }
        .sheet(isPresented: $showAddSeedBackup) {
            addWalletSeedSheet
        }
        .sheet(isPresented: $showImportWallet) {
            importWalletSheet
        }
        .sheet(isPresented: $showSetPin) {
            LockScreenView(lockManager: lockManager, isSettingNewPin: true) { pin in
                lockManager.setPin(pin)
            }
        }
        .sheet(item: $selectedAsset) { asset in
            AssetDetailView(
                asset: asset,
                onSend: { showSend = true },
                onReceive: { showReceive = true },
                onSwap: { showSwap = true }
            )
        }
        .sheet(item: Binding(
            get: { viewModel.isBrowserOpen ? nil : viewModel.pendingTransfer },
            set: { viewModel.pendingTransfer = $0 }
        )) { req in
            SendView(
                initialDestination: req.destination,
                initialAmount: req.amount,
                initialComment: req.comment
            )
        }
        .sheet(item: Binding(
            get: { viewModel.isBrowserOpen ? nil : viewModel.pendingTonConnect },
            set: { viewModel.pendingTonConnect = $0 }
        )) { req in
            TonConnectApprovalSheet(
                dAppName: req.dAppName,
                dAppURL: req.dAppURL,
                hasTonProof: req.tonProofPayload != nil,
                walletName: viewModel.activeWalletName,
                walletAddress: viewModel.friendlyAddress,
                tonBalance: viewModel.overview?.tonBalance ?? 0,
                onApprove: { viewModel.approveTonConnect(req) },
                onCancel: { viewModel.pendingTonConnect = nil }
            )
        }
        .sheet(item: Binding(
            get: { viewModel.isBrowserOpen ? nil : viewModel.tonConnect.pendingDAppTx },
            set: { viewModel.tonConnect.pendingDAppTx = $0 }
        )) { dappTx in
            TonConnectTxApprovalSheet(
                dAppName: dappTx.session.dAppName,
                messages: dappTx.messages,
                isSending: viewModel.isSending,
                errorText: viewModel.errorMessage,
                onApprove: { viewModel.approveDAppTransaction() },
                onReject: { viewModel.rejectDAppTransaction() }
            )
        }
        .alert("Переименовать кошелёк", isPresented: Binding(
            get: { renameTargetWallet != nil },
            set: { if !$0 { renameTargetWallet = nil } }
        )) {
            TextField("Название кошелька", text: $renameText)
            Button("Сохранить") {
                if let target = renameTargetWallet {
                    viewModel.renameWallet(id: target.id, to: renameText)
                }
                renameTargetWallet = nil
            }
            Button("Отмена", role: .cancel) {
                renameTargetWallet = nil
            }
        }
        .alert("Имя профиля", isPresented: $showEditProfileName) {
            TextField("Ваше имя", text: $profileNameDraft)
            Button("Сохранить") {
                let clean = profileNameDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                if !clean.isEmpty { profileName = clean }
            }
            Button("Отмена", role: .cancel) {}
        }
        .onAppear {
            loadAvatarFromDisk()
        }
        .onReceive(NotificationCenter.default.publisher(for: .deviceDidShakeNotification)) { _ in
            guard shakeToHideEnabled else { return }
            if hapticsEnabled {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            }
            withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                hideBalance.toggle()
            }
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    saveAvatarToDisk(img)
                    await MainActor.run {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                            avatarImage = img
                        }
                    }
                }
            }
        }
    }

    // MARK: - Tab 0: Wallet (ScrollView for tight spacing & zero card clipping)
    private var walletTab: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    // Header with transparent SVG GLLIT logo + Sleek Title + Theme toggle
                    HStack(spacing: 10) {
                        Button {
                            sparkleTrigger += 1
                            withAnimation(.spring(response: 0.6, dampingFraction: 0.65)) {
                                logoSpinAngle += 360
                            }
                            if hapticsEnabled {
                                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                            }
                        } label: {
                            ZStack {
                                Image("gllit_symbol")
                                    .resizable()
                                    .renderingMode(.template)
                                    .scaledToFit()
                                    .foregroundStyle(.primary)
                                    .frame(width: 28, height: 28)
                                    .rotationEffect(.degrees(logoSpinAngle))
                                SparkleBurstView(trigger: sparkleTrigger)
                            }
                        }
                        .buttonStyle(.plain)

                        HStack(spacing: 5) {
                            Text("GLLIT")
                                .font(.system(size: 22, weight: .heavy, design: .rounded))
                                .foregroundStyle(.primary)
                            Text("Wallet")
                                .font(.system(size: 22, weight: .regular, design: .rounded))
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Button {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                let isCurrentlyDark = appThemeRaw == AppTheme.dark.rawValue
                                appThemeRaw = isCurrentlyDark ? AppTheme.light.rawValue : AppTheme.dark.rawValue
                            }
                        } label: {
                            Image(systemName: appThemeRaw == AppTheme.dark.rawValue ? "sun.max.fill" : "moon.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.primary)
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .buttonStyle(TrueGlassCircleButtonStyle(size: 40))
                    }
                    .padding(.top, 4)

                    // Native Paging Horizontal Card Carousel (zero lag, zero shadow clipping)
                    VStack(spacing: 10) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(spacing: 0) {
                                ForEach(Array(viewModel.wallets.enumerated()), id: \.element.id) { idx, w in
                                    FlippingBlackWalletCard(
                                        walletId: w.id,
                                        cardIndex: idx,
                                        walletName: w.name,
                                        versionBadge: viewModel.walletVersion.shortBadge,
                                        heroBalance: w.id == viewModel.activeWalletId ? formattedHeroBalance : "—",
                                        address: w.id == viewModel.activeWalletId ? viewModel.friendlyAddress : "",
                                        shortAddress: w.id == viewModel.activeWalletId ? shortAddress(viewModel.friendlyAddress) : "Выбрать кошелёк",
                                        hideBalance: $hideBalance,
                                        onRename: {
                                            renameTargetWallet = w
                                            renameText = w.name
                                        }
                                    )
                                    .padding(.horizontal, 16)
                                    .containerRelativeFrame(.horizontal)
                                    .id(idx)
                                }

                                AddWalletCarouselCard(
                                    onCreate: {
                                        if let words = viewModel.generatePendingMnemonic() {
                                            newWalletWords = words
                                            showAddSeedBackup = true
                                        }
                                    },
                                    onImport: {
                                        importSeedText = ""
                                        showImportWallet = true
                                    }
                                )
                                .padding(.horizontal, 16)
                                .containerRelativeFrame(.horizontal)
                                .id(viewModel.wallets.count)
                            }
                            .scrollTargetLayout()
                        }
                        .scrollTargetBehavior(.paging)
                        .scrollPosition(id: Binding(
                            get: { Optional(cardPage) },
                            set: { if let v = $0 { cardPage = v } }
                        ))
                        .frame(height: 210)
                        .padding(.horizontal, -16)

                        // Sleek minimal pill dots
                        HStack(spacing: 6) {
                            ForEach(0...viewModel.wallets.count, id: \.self) { idx in
                                Capsule()
                                    .fill(idx == cardPage ? Color.primary : Color.primary.opacity(0.2))
                                    .frame(width: idx == cardPage ? 16 : 6, height: 5)
                            }
                        }
                        .animation(.spring(response: 0.28, dampingFraction: 0.8), value: cardPage)
                    }
                    .onChange(of: cardPage) { _, newIdx in
                        if newIdx < viewModel.wallets.count {
                            let target = viewModel.wallets[newIdx]
                            if target.id != viewModel.activeWalletId {
                                if hapticsEnabled {
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                }
                                Task { await viewModel.switchWallet(to: target) }
                            }
                        }
                    }
                    .onChange(of: viewModel.activeWalletId) { _, activeId in
                        if let idx = viewModel.wallets.firstIndex(where: { $0.id == activeId }), idx != cardPage {
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.85)) {
                                cardPage = idx
                            }
                        }
                    }
                    .offset(y: appeared ? 0 : 14)
                    .opacity(appeared ? 1 : 0)

                    // 4 Stretched-Oval Liquid Glass Action Buttons (Отправить, Получить, Swap, QR-код)
                    HStack(spacing: 12) {
                        appleActionButton(title: "Отправить", icon: "arrow.up") {
                            showSend = true
                        }
                        appleActionButton(title: "Получить", icon: "arrow.down") {
                            showReceive = true
                        }
                        appleActionButton(title: "Swap", icon: "arrow.triangle.2.circlepath") {
                            showSwap = true
                        }
                        appleActionButton(title: "QR-код", icon: "qrcode") {
                            showReceive = true
                        }
                    }
                    .padding(.vertical, 2)
                    .offset(y: appeared ? 0 : 18)
                    .opacity(appeared ? 1 : 0)

                    if let error = viewModel.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(rowBg)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }

                    // Real TON Assets (unified sleek card with halo logos & Telegram-style fluid animations)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Активы")
                                .font(.system(.footnote, design: .rounded, weight: .semibold))
                                .foregroundStyle(.secondary)
                                .textCase(.uppercase)
                            Spacer()
                        }
                        .padding(.horizontal, 4)

                        assetsGlassContainer {
                            VStack(spacing: 0) {
                                ForEach(Array(assetItems.enumerated()), id: \.element.id) { idx, item in
                                    Button {
                                        if hapticsEnabled {
                                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                        }
                                        selectedAsset = item
                                    } label: {
                                        assetCardRow(item)
                                            .offset(y: appeared ? 0 : 12)
                                            .opacity(appeared ? 1 : 0)
                                            .animation(
                                                .spring(response: 0.42, dampingFraction: 0.78).delay(Double(idx) * 0.045),
                                                value: appeared
                                            )
                                    }
                                    .buttonStyle(TelegramRowPressStyle())

                                    if idx < assetItems.count - 1 {
                                        Divider()
                                            .opacity(0.45)
                                            .padding(.leading, 68)
                                    }
                                }
                            }
                        }
                    }
                    .offset(y: appeared ? 0 : 22)
                    .opacity(appeared ? 1 : 0)

                    // NFT & .ton Domains Collection (shown when user has NFTs / Fragment usernames)
                    if !viewModel.nfts.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Коллекция NFT")
                                    .font(.system(.footnote, design: .rounded, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .textCase(.uppercase)
                                Spacer()
                                Text("\(viewModel.nfts.count)")
                                    .font(.caption.weight(.bold).monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 4)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(viewModel.nfts) { nft in
                                        VStack(alignment: .leading, spacing: 8) {
                                            ZStack {
                                                if let imgStr = nft.imageURL, let imgURL = URL(string: imgStr) {
                                                    AsyncImage(url: imgURL) { phase in
                                                        if let image = phase.image {
                                                            image
                                                                .resizable()
                                                                .scaledToFill()
                                                        } else {
                                                            Color.primary.opacity(0.06)
                                                        }
                                                    }
                                                } else {
                                                    Image(systemName: nft.isDNS ? "at.circle.fill" : "sparkles")
                                                        .font(.title2)
                                                        .foregroundStyle(.blue)
                                                }
                                            }
                                            .frame(width: 118, height: 118)
                                            .background(Color.primary.opacity(0.05))
                                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(nft.name)
                                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                                    .lineLimit(1)
                                                Text(nft.collectionName)
                                                    .font(.system(size: 11, design: .rounded))
                                                    .foregroundStyle(.secondary)
                                                    .lineLimit(1)
                                            }
                                            .padding(.horizontal, 4)
                                        }
                                        .padding(8)
                                        .frame(width: 134)
                                        .sdkGlassCard(cornerRadius: 20)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            .background(screenBg.ignoresSafeArea())
            .contentMargins(.bottom, 96, for: .scrollContent)
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.82)) {
                    appeared = true
                }
                withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                    livePulse = true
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
            List {
                let allTxs = viewModel.overview?.transactions ?? []
                let txs = allTxs.filter { tx in
                    if historyFilter == 1 { return tx.isIncoming }
                    if historyFilter == 2 { return !tx.isIncoming }
                    return true
                }

                if !allTxs.isEmpty {
                    Section {
                        Picker("Фильтр", selection: $historyFilter) {
                            Text("Все").tag(0)
                            Text("Входящие").tag(1)
                            Text("Исходящие").tag(2)
                        }
                        .pickerStyle(.segmented)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                    }
                }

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
                            Button {
                                selectedTransaction = tx
                                if hapticsEnabled {
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: tx.isIncoming ? "arrow.down.left.circle.fill" : "arrow.up.right.circle.fill")
                                        .font(.title2)
                                        .foregroundStyle(tx.isIncoming ? .green : .primary)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(tx.isIncoming ? "Получено" : "Отправлено")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                        Text(shortAddress(tx.counterparty))
                                            .font(.caption.monospaced())
                                            .foregroundStyle(.secondary)
                                        if let comment = tx.comment, !comment.isEmpty {
                                            Text(comment)
                                                .font(.caption)
                                                .foregroundStyle(.blue)
                                                .lineLimit(1)
                                        }
                                    }

                                    Spacer()

                                    VStack(alignment: .trailing, spacing: 2) {
                                        Text("\(tx.isIncoming ? "+" : "-")\(String(format: "%.4f", tx.amountTON)) GRAM")
                                            .font(.subheadline.weight(.semibold).monospacedDigit())
                                            .foregroundStyle(tx.isIncoming ? .green : .primary)
                                        Text(tx.timestamp.formatted(date: .abbreviated, time: .shortened))
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .listSectionSpacing(10)
            .scrollContentBackground(.hidden)
            .contentMargins(.bottom, 96, for: .scrollContent)
            .background(screenBg.ignoresSafeArea())
            .navigationTitle("История")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                await viewModel.refresh()
            }
            .sheet(item: $selectedTransaction) { tx in
                TransactionDetailSheet(tx: tx)
            }
        }
    }

    // MARK: - Tab 2: Settings (Uniform iOS 26 SDK Liquid Glass)
    private var settingsTab: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    // Profile Glass Card
                    NavigationLink {
                        ProfileView(avatarImage: $avatarImage) { img in
                            saveAvatarToDisk(img)
                        }
                    } label: {
                        HStack(spacing: 14) {
                            if let avatarImage {
                                Image(uiImage: avatarImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 54, height: 54)
                                    .clipShape(Circle())
                                    .liquidGlassAvatarRing(lineWidth: 2.5)
                            } else {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: [Color(red: 0.14, green: 0.15, blue: 0.19), Color.black],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 54, height: 54)
                                    .overlay(
                                        Text(String(profileName.prefix(1)).uppercased())
                                            .font(.system(size: 21, weight: .bold, design: .rounded))
                                            .foregroundStyle(.white)
                                    )
                                    .liquidGlassAvatarRing(lineWidth: 2.5)
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                Text(profileName)
                                    .font(.system(.headline, design: .rounded, weight: .bold))
                                    .foregroundStyle(.primary)
                                Text(viewModel.friendlyAddress.isEmpty ? "Настроить профиль" : shortAddress(viewModel.friendlyAddress))
                                    .font(.system(.caption, design: .monospaced, weight: .medium))
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .sdkGlassCard(cornerRadius: 22)
                    }
                    .buttonStyle(.plain)

                    // Wallets & dApps Glass Group
                    VStack(spacing: 0) {
                        NavigationLink {
                            WalletsManagementView(
                                onCreateWallet: {
                                    if let words = viewModel.generatePendingMnemonic() {
                                        newWalletWords = words
                                        showAddSeedBackup = true
                                    }
                                },
                                onImportWallet: {
                                    importSeedText = ""
                                    showImportWallet = true
                                }
                            )
                        } label: {
                            settingsNavRow(
                                icon: "wallet.pass.fill",
                                color: .indigo,
                                title: "Кошельки",
                                detail: viewModel.activeWalletName
                            )
                        }
                        .buttonStyle(.plain)

                        Divider().padding(.leading, 58)

                        NavigationLink {
                            ConnectedDAppsView()
                        } label: {
                            HStack(spacing: 12) {
                                iosIconBadge(icon: "link.circle.fill", color: .blue)
                                Text("Подключенные dApp")
                                    .font(.system(.body, design: .rounded))
                                    .foregroundStyle(.primary)
                                Spacer()
                                if !viewModel.tonConnect.sessions.isEmpty {
                                    Text("\(viewModel.tonConnect.sessions.count)")
                                        .font(.caption.weight(.bold).monospacedDigit())
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Color.green, in: Capsule())
                                }
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.horizontal, 16)
                            .frame(height: 52)
                        }
                        .buttonStyle(.plain)

                        Divider().padding(.leading, 58)

                        NavigationLink {
                            WalletVersionSettingsView()
                        } label: {
                            settingsNavRow(
                                icon: "cpu.fill",
                                color: .purple,
                                title: "Версия контракта",
                                detail: viewModel.walletVersion.shortBadge
                            )
                        }
                        .buttonStyle(.plain)

                        Divider().padding(.leading, 58)

                        NavigationLink {
                            AddressBookSettingsView()
                        } label: {
                            settingsNavRow(
                                icon: "person.2.fill",
                                color: .orange,
                                title: "Адресная книга",
                                detail: nil
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .sdkGlassCard(cornerRadius: 22)

                    // Appearance & Security Glass Group
                    VStack(alignment: .leading, spacing: 6) {
                        Text("ОФОРМЛЕНИЕ И БЕЗОПАСНОСТЬ")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 12)

                        VStack(spacing: 0) {
                            settingsPickerRow(icon: "creditcard.fill", color: .teal, title: "Валюта на карте") {
                                Picker("", selection: $cardDisplayCurrency) {
                                    Text("GRAM").tag("GRAM")
                                    Text("TON").tag("TON")
                                    Text("USD").tag("USD")
                                }
                                .labelsHidden()
                                .tint(.secondary)
                            }

                            Divider().padding(.leading, 58)

                            settingsPickerRow(icon: "circle.lefthalf.filled", color: .indigo, title: "Тема") {
                                Picker("", selection: $appThemeRaw) {
                                    ForEach(AppTheme.allCases) { theme in
                                        Text(theme.rawValue).tag(theme.rawValue)
                                    }
                                }
                                .labelsHidden()
                                .tint(.secondary)
                            }

                            Divider().padding(.leading, 58)

                            settingsPickerRow(icon: "app.badge.fill", color: .pink, title: "Иконка приложения") {
                                Picker("", selection: $alternateAppIcon) {
                                    Text("Классика").tag("Classic")
                                    Text("Тёмная").tag("DarkIcon")
                                    Text("Неон").tag("NeonIcon")
                                }
                                .labelsHidden()
                                .tint(.secondary)
                            }
                            .onChange(of: alternateAppIcon) { _, newIcon in
                                let iconName: String? = (newIcon == "Classic") ? nil : newIcon
                                if UIApplication.shared.supportsAlternateIcons {
                                    UIApplication.shared.setAlternateIconName(iconName)
                                }
                            }

                            Divider().padding(.leading, 58)

                            settingsToggleRow(
                                icon: "iphone.radiowaves.left.and.right",
                                color: .cyan,
                                title: "Встряхнуть для скрытия",
                                isOn: $shakeToHideEnabled
                            )

                            Divider().padding(.leading, 58)

                            settingsToggleRow(
                                icon: "checkmark.shield.fill",
                                color: .mint,
                                title: "Face ID для транзакций",
                                isOn: Binding(
                                    get: { lockManager.requireAuthForTransactions },
                                    set: { lockManager.setRequireAuthForTransactions($0) }
                                )
                            )

                            Divider().padding(.leading, 58)

                            settingsToggleRow(
                                icon: "lock.fill",
                                color: .blue,
                                title: "PIN-код (4 цифры)",
                                isOn: Binding(
                                    get: { lockManager.pinEnabled },
                                    set: { newValue in
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                            if newValue {
                                                showSetPin = true
                                            } else {
                                                lockManager.disableLock()
                                            }
                                        }
                                    }
                                )
                            )

                            if lockManager.pinEnabled {
                                Divider().padding(.leading, 58)

                                settingsToggleRow(
                                    icon: "faceid",
                                    color: .green,
                                    title: "Вход по Face ID",
                                    isOn: Binding(
                                        get: { lockManager.faceIDEnabled },
                                        set: { lockManager.setFaceID($0) }
                                    )
                                )
                            }

                            Divider().padding(.leading, 58)

                            Button {
                                showSeed = true
                            } label: {
                                settingsNavRow(
                                    icon: "key.fill",
                                    color: .orange,
                                    title: "Секретная фраза (24 слова)",
                                    detail: nil
                                )
                            }
                            .buttonStyle(.plain)

                            Divider().padding(.leading, 58)

                            settingsToggleRow(
                                icon: "hand.tap.fill",
                                color: .purple,
                                title: "Тактильный отклик",
                                isOn: $hapticsEnabled
                            )
                        }
                        .sdkGlassCard(cornerRadius: 22)
                    }

                    // Legal Glass Group
                    VStack(alignment: .leading, spacing: 6) {
                        Text("ПРАВОВАЯ ИНФОРМАЦИЯ")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 12)

                        VStack(spacing: 0) {
                            Button {
                                selectedLegal = LegalSheetItem(
                                    title: "Используйте ответственно",
                                    icon: "exclamationmark.shield.fill",
                                    iconColor: .orange,
                                    items: LegalContent.useResponsibly
                                )
                            } label: {
                                settingsNavRow(
                                    icon: "exclamationmark.shield.fill",
                                    color: .orange,
                                    title: "Используйте ответственно",
                                    detail: nil
                                )
                            }
                            .buttonStyle(.plain)

                            Divider().padding(.leading, 58)

                            Button {
                                selectedLegal = LegalSheetItem(
                                    title: "Условия использования",
                                    icon: "doc.text.fill",
                                    iconColor: .blue,
                                    items: LegalContent.termsOfUse
                                )
                            } label: {
                                settingsNavRow(
                                    icon: "doc.text.fill",
                                    color: .blue,
                                    title: "Условия использования",
                                    detail: nil
                                )
                            }
                            .buttonStyle(.plain)

                            Divider().padding(.leading, 58)

                            Button {
                                selectedLegal = LegalSheetItem(
                                    title: "Политика конфиденциальности",
                                    icon: "hand.raised.fill",
                                    iconColor: .purple,
                                    items: LegalContent.privacyPolicy
                                )
                            } label: {
                                settingsNavRow(
                                    icon: "hand.raised.fill",
                                    color: .purple,
                                    title: "Политика конфиденциальности",
                                    detail: nil
                                )
                            }
                            .buttonStyle(.plain)
                        }
                        .sdkGlassCard(cornerRadius: 22)
                    }

                    // Logout Glass Card
                    Button(role: .destructive) {
                        viewModel.logout()
                    } label: {
                        HStack(spacing: 12) {
                            iosIconBadge(icon: "rectangle.portrait.and.arrow.right", color: .red)
                            Text("Выйти из всех кошельков")
                                .font(.system(.body, design: .rounded, weight: .medium))
                                .foregroundStyle(.red)
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .frame(height: 52)
                        .sdkGlassCard(cornerRadius: 22)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 16)
            }
            .contentMargins(.bottom, 104, for: .scrollContent)
            .background(screenBg.ignoresSafeArea())
            .navigationTitle("Настройки")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private func settingsNavRow(icon: String, color: Color, title: String, detail: String?) -> some View {
        HStack(spacing: 12) {
            iosIconBadge(icon: icon, color: color)
            Text(title)
                .font(.system(.body, design: .rounded))
                .foregroundStyle(.primary)
                .lineLimit(1)
            Spacer()
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .contentShape(Rectangle())
    }

    private func settingsToggleRow(icon: String, color: Color, title: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            iosIconBadge(icon: icon, color: color)
            Text(title)
                .font(.system(.body, design: .rounded))
                .foregroundStyle(.primary)
                .lineLimit(1)
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
    }

    private func settingsPickerRow<Content: View>(icon: String, color: Color, title: String, @ViewBuilder picker: () -> Content) -> some View {
        HStack(spacing: 12) {
            iosIconBadge(icon: icon, color: color)
            Text(title)
                .font(.system(.body, design: .rounded))
                .foregroundStyle(.primary)
                .lineLimit(1)
            Spacer()
            picker()
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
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
        VStack(spacing: 7) {
            Button {
                action()
            } label: {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.primary)
            }
            .buttonStyle(TrueGlassOvalButtonStyle(width: 72, height: 46))

            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private func assetsGlassContainer<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            content()
                .glassEffect(.clear, in: .rect(cornerRadius: 26))
        } else {
            content()
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.65), lineWidth: 0.75)
                )
        }
        #else
        content()
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.65), lineWidth: 0.75)
            )
        #endif
    }

    private var assetItems: [WalletAssetItem] {
        [
            WalletAssetItem(
                id: "ton",
                imageName: "ton_logo",
                name: "Gram",
                symbol: "GRAM",
                amount: viewModel.overview?.tonBalance ?? 0,
                decimals: 4,
                rate: viewModel.overview?.tonRate ?? AssetRate(),
                contractAddress: nil
            ),
            WalletAssetItem(
                id: "usdt",
                imageName: "usdt_logo",
                name: "Tether USD",
                symbol: "USDT",
                amount: viewModel.overview?.usdtBalance ?? 0,
                decimals: 2,
                rate: viewModel.overview?.usdtRate ?? AssetRate(usdPrice: 1.0),
                contractAddress: TonMainnetClient.usdtJettonMaster
            ),
            WalletAssetItem(
                id: "not",
                imageName: "not_logo",
                name: "Notcoin",
                symbol: "NOT",
                amount: viewModel.overview?.notBalance ?? 0,
                decimals: 2,
                rate: viewModel.overview?.notRate ?? AssetRate(),
                contractAddress: TonMainnetClient.notJettonMaster
            )
        ]
    }

    private func assetCardRow(_ item: WalletAssetItem) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color.primary.opacity(0.05))
                    .frame(width: 44, height: 44)
                Image(item.imageName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 36, height: 36)
                    .clipShape(Circle())
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(.system(.body, design: .rounded, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .layoutPriority(1)

                HStack(spacing: 6) {
                    if item.rate.usdPrice > 0 {
                        Text(item.rate.usdPrice < 0.01 ? String(format: "$%.5f", item.rate.usdPrice) : String(format: "$%.3f", item.rate.usdPrice))
                            .font(.system(.caption, design: .rounded).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    } else {
                        Text(item.symbol)
                            .font(.system(.caption, design: .rounded))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    if let diff = item.rate.diff24h, !diff.isEmpty {
                        let isPositive = diff.hasPrefix("+")
                        Text(diff)
                            .font(.system(.caption2, design: .rounded, weight: .bold).monospacedDigit())
                            .foregroundStyle(isPositive ? .green : .red)
                            .lineLimit(1)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background((isPositive ? Color.green : Color.red).opacity(0.12))
                            .clipShape(Capsule())
                    }
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 3) {
                Text("\(String(format: "%.\(item.decimals)f", item.amount)) \(item.symbol)")
                    .font(.system(.subheadline, design: .rounded, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                if item.rate.usdPrice > 0 {
                    Text(String(format: "$%.2f", item.amount * item.rate.usdPrice))
                        .font(.system(.caption, design: .rounded).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Image(systemName: "chevron.right")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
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
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [color.opacity(0.88), color],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 30, height: 30)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.28), lineWidth: 0.6)
                )
                .shadow(color: color.opacity(0.28), radius: 4, y: 2)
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

    private var formattedHeroBalance: String {
        switch cardDisplayCurrency {
        case "TON":
            return String(format: "%.4f TON", viewModel.overview?.tonBalance ?? 0)
        case "USD":
            return String(format: "$%.2f", viewModel.overview?.totalUSDValue ?? 0)
        default:
            return String(format: "%.2f GRAM", viewModel.overview?.tonBalance ?? 0)
        }
    }

    private func avatarFileURL() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("profile_avatar.jpg")
    }

    private func saveAvatarToDisk(_ image: UIImage) {
        if let data = image.jpegData(compressionQuality: 0.85) {
            try? data.write(to: avatarFileURL(), options: .atomic)
        }
    }

    private func loadAvatarFromDisk() {
        if let data = try? Data(contentsOf: avatarFileURL()),
           let img = UIImage(data: data) {
            avatarImage = img
        }
    }

    private func shortAddress(_ addr: String) -> String {
        guard addr.count > 12 else { return addr }
        return "\(addr.prefix(6))...\(addr.suffix(6))"
    }
}

private struct TransactionDetailSheet: View {
    let tx: TonTransaction
    @Environment(\.dismiss) private var dismiss
    @State private var copiedField: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: tx.isIncoming ? "arrow.down.left.circle.fill" : "arrow.up.right.circle.fill")
                            .font(.system(size: 44))
                            .foregroundStyle(tx.isIncoming ? .green : .primary)

                        Text("\(tx.isIncoming ? "+" : "-")\(String(format: "%.4f", tx.amountTON)) GRAM")
                            .font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit())

                        HStack(spacing: 6) {
                            Circle()
                                .fill(tx.isSuccess ? Color.green : Color.red)
                                .frame(width: 8, height: 8)
                            Text(tx.isSuccess ? "Подтверждено в TON Mainnet" : "Ошибка (exit \(tx.exitCode))")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(tx.isSuccess ? .green : .red)
                        }

                        Text(tx.timestamp.formatted(date: .long, time: .standard))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }

                Section("Детали перевода") {
                    detailRow(title: tx.isIncoming ? "Отправитель" : "Получатель", value: tx.rawCounterparty, copyId: "addr", monospaced: true)
                    detailRow(title: "Сеть", value: "TON Mainnet (Workchain 0)", copyId: nil)
                    detailRow(title: "Комиссия сети (газ)", value: String(format: "%.6f GRAM", tx.feeTON), copyId: nil)
                    detailRow(title: "Тип сообщения", value: tx.msgType, copyId: nil)
                    if let comment = tx.comment, !comment.isEmpty {
                        detailRow(title: "Комментарий", value: comment, copyId: "comment")
                    }
                }

                Section("Криптография и протокол") {
                    detailRow(title: "Хэш транзакции", value: tx.id, copyId: "hash", monospaced: true)
                    detailRow(title: "Logical Time (LT)", value: "\(tx.lt)", copyId: "lt", monospaced: true)
                    detailRow(title: "Подпись и контракт", value: "Ed25519 · Wallet W5 (v5r1)", copyId: nil)
                    detailRow(
                        title: "Шифрование payload",
                        value: tx.isEncryptedComment
                            ? "Зашифровано (TON NaCl / 0x2167da4b)"
                            : (tx.comment != nil ? "Открытый UTF-8 текст (0x00000000)" : "Без шифрования / RAW BOC"),
                        copyId: nil
                    )
                    detailRow(title: "Opcode", value: tx.opcode ?? "0x00000000", copyId: "op", monospaced: true)
                    if let opName = tx.decodedOpName {
                        detailRow(title: "Операция TVM", value: opName, copyId: nil)
                    }
                    detailRow(title: "Compute Exit Code", value: "\(tx.exitCode)", copyId: nil, monospaced: true)
                    if let hex = tx.rawPayloadHex, !hex.isEmpty {
                        detailRow(title: "Raw Payload (Hex)", value: hex, copyId: "payload", monospaced: true)
                    }
                }

                Section {
                    if let url = URL(string: "https://tonviewer.com/transaction/\(tx.id)") {
                        Link(destination: url) {
                            Label("Открыть в Tonviewer", systemImage: "arrow.up.right.square")
                        }
                    }
                }
            }
            .navigationTitle("Транзакция")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private func detailRow(title: String, value: String, copyId: String?, monospaced: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if let copyId {
                    Button {
                        UIPasteboard.general.string = value
                        copiedField = copyId
                    } label: {
                        Image(systemName: copiedField == copyId ? "checkmark" : "doc.on.doc")
                            .font(.caption2)
                            .foregroundStyle(copiedField == copyId ? .green : .secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            Text(value)
                .font(monospaced ? .caption.monospaced() : .subheadline)
                .textSelection(.enabled)
        }
        .padding(.vertical, 2)
    }
}

private struct ConnectedDAppsView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @Environment(\.colorScheme) private var colorScheme

    private var screenBg: Color {
        colorScheme == .dark ? Color.black : Color(.systemGroupedBackground)
    }

    private var rowBg: Color {
        colorScheme == .dark ? Color(white: 0.08) : Color.white
    }

    var body: some View {
        List {
            if viewModel.tonConnect.sessions.isEmpty {
                ContentUnavailableView(
                    "Нет подключённых dApp",
                    systemImage: "link.badge.plus",
                    description: Text("Откройте Fragment, Getgems или любой другой dApp в браузере и подключите кошелёк.")
                )
                .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(viewModel.tonConnect.sessions) { session in
                        HStack(spacing: 12) {
                            dAppIcon(for: session.dAppURL)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(session.dAppName)
                                    .font(.subheadline.weight(.semibold))
                                Text(session.dAppURL)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            Spacer()
                            Button("Отключить") {
                                withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                                    viewModel.tonConnect.disconnectSession(session)
                                }
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.red)
                        }
                        .padding(.vertical, 4)
                    }
                } header: {
                    Text("Активные браузеры и сайты")
                }
                .listRowBackground(rowBg)

                if viewModel.tonConnect.sessions.count > 1 {
                    Section {
                        Button("Отключить все приложения", role: .destructive) {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                for s in viewModel.tonConnect.sessions {
                                    viewModel.tonConnect.disconnectSession(s)
                                }
                            }
                        }
                    }
                    .listRowBackground(rowBg)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(screenBg.ignoresSafeArea())
        .navigationTitle("Подключённые dApp")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func dAppIcon(for urlString: String) -> some View {
        let low = urlString.lowercased()
        let asset: String? = low.contains("fragment") ? "fragment_logo"
            : low.contains("getgems") ? "getgems_logo"
            : low.contains("tonviewer") ? "tonviewer_logo"
            : low.contains("gllit") ? "gllit_app_logo"
            : nil

        if let asset {
            Image(asset)
                .resizable()
                .scaledToFill()
                .frame(width: 36, height: 36)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        } else {
            Image(systemName: "globe")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(Color.blue.gradient)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }
}

private struct WalletsManagementView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    let onCreateWallet: () -> Void
    let onImportWallet: () -> Void

    @State private var renameTarget: StoredWallet?
    @State private var renameText = ""

    private var screenBg: Color {
        colorScheme == .dark ? Color.black : Color(.systemGroupedBackground)
    }

    private var rowBg: Color {
        colorScheme == .dark ? Color(white: 0.08) : Color.white
    }

    var body: some View {
        List {
            Section("Ваши кошельки") {
                ForEach(viewModel.wallets) { item in
                    HStack(spacing: 12) {
                        Button {
                            Task { await viewModel.switchWallet(to: item) }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "wallet.pass.fill")
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(width: 32, height: 32)
                                    .background(item.id == viewModel.activeWalletId ? Color.blue.gradient : Color.gray.gradient)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                                Text(item.name)
                                    .foregroundStyle(.primary)

                                Spacer()

                                if item.id == viewModel.activeWalletId {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.blue)
                                }
                            }
                        }
                        .buttonStyle(.plain)

                        Button {
                            renameTarget = item
                            renameText = item.name
                        } label: {
                            Image(systemName: "pencil")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .padding(7)
                                .background(Color.primary.opacity(0.06))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .listRowBackground(rowBg)

            Section {
                Button {
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        onCreateWallet()
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "plus")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                            .background(Color.green.gradient)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        Text("Создать кошелёк")
                            .foregroundStyle(.primary)
                    }
                }

                Button {
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        onImportWallet()
                    }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "square.and.arrow.down.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                            .background(Color.teal.gradient)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        Text("Импортировать кошелёк")
                            .foregroundStyle(.primary)
                    }
                }
            }
            .listRowBackground(rowBg)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(screenBg.ignoresSafeArea())
        .navigationTitle("Кошельки")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Переименовать кошелёк", isPresented: Binding(
            get: { renameTarget != nil },
            set: { if !$0 { renameTarget = nil } }
        )) {
            TextField("Название кошелька", text: $renameText)
            Button("Сохранить") {
                if let target = renameTarget {
                    viewModel.renameWallet(id: target.id, to: renameText)
                }
                renameTarget = nil
            }
            Button("Отмена", role: .cancel) {
                renameTarget = nil
            }
        }
    }
}

private struct TelegramRowPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.975 : 1.0)
            .opacity(configuration.isPressed ? 0.85 : 1.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

private struct WalletVersionSettingsView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    private var screenBg: Color {
        colorScheme == .dark ? Color.black : Color(.systemGroupedBackground)
    }

    private var rowBg: Color {
        colorScheme == .dark ? Color(white: 0.08) : Color.white
    }

    var body: some View {
        List {
            Section {
                ForEach(WalletVersion.allCases) { version in
                    Button {
                        if hapticsEnabled {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        }
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            viewModel.setWalletVersion(version)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Text(version.shortBadge)
                                .font(.caption.weight(.bold).monospaced())
                                .foregroundStyle(.white)
                                .frame(width: 44, height: 32)
                                .background(viewModel.walletVersion == version ? Color.blue.gradient : Color.gray.gradient)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                            VStack(alignment: .leading, spacing: 2) {
                                Text(version.displayName)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text(version.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            if viewModel.walletVersion == version {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.blue)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }
            } header: {
                Text("Выберите стандарт смарт-контракта")
            } footer: {
                Text("Для одной и той же сид-фразы разные версии контрактов (W5, v4R2, Wallet TG v3R2) формируют разные адреса в сети TON.")
            }
            .listRowBackground(rowBg)

            Section("Текущий адрес (\(viewModel.walletVersion.shortBadge))") {
                Text(viewModel.friendlyAddress)
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
            }
            .listRowBackground(rowBg)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(screenBg.ignoresSafeArea())
        .navigationTitle("Версия контракта")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct AddressBookSettingsView: View {
    @ObservedObject private var store = AddressBookStore.shared
    @Environment(\.colorScheme) private var colorScheme
    @State private var showAdd = false
    @State private var newName = ""
    @State private var newAddress = ""

    private var screenBg: Color {
        colorScheme == .dark ? Color.black : Color(.systemGroupedBackground)
    }

    private var rowBg: Color {
        colorScheme == .dark ? Color(white: 0.08) : Color.white
    }

    var body: some View {
        List {
            if store.contacts.isEmpty {
                ContentUnavailableView(
                    "Адресная книга пуста",
                    systemImage: "person.crop.circle.badge.plus",
                    description: Text("Добавьте частые адреса TON или домены .ton для быстрых переводов.")
                )
                .listRowBackground(Color.clear)
            } else {
                Section("Сохранённые контакты") {
                    ForEach(store.contacts) { contact in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(contact.name)
                                .font(.subheadline.weight(.semibold))
                            Text(contact.address)
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        .padding(.vertical, 2)
                    }
                    .onDelete { offsets in
                        store.remove(at: offsets)
                    }
                }
                .listRowBackground(rowBg)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(screenBg.ignoresSafeArea())
        .navigationTitle("Адресная книга")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    newName = ""
                    newAddress = ""
                    showAdd = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .alert("Новый контакт", isPresented: $showAdd) {
            TextField("Имя", text: $newName)
            TextField("UQ... или name.ton", text: $newAddress)
            Button("Сохранить") {
                store.add(name: newName, address: newAddress)
            }
            Button("Отмена", role: .cancel) {}
        }
    }
}

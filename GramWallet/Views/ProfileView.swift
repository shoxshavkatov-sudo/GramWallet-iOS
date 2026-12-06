import CoreImage.CIFilterBuiltins
import PhotosUI
import SwiftUI

enum ProfileAuraColor: String, CaseIterable, Identifiable {
    case blue = "Синий"
    case emerald = "Изумруд"
    case purple = "Фиолет"
    case gold = "Золото"
    case neon = "Неон"

    var id: String { rawValue }

    var colors: [Color] {
        switch self {
        case .blue: return [.blue, .cyan]
        case .emerald: return [.green, .mint]
        case .purple: return [.purple, .pink]
        case .gold: return [.orange, .yellow]
        case .neon: return [.cyan, .purple]
        }
    }
}

struct ProfileView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @EnvironmentObject var lockManager: AppLockManager
    @Binding var avatarImage: UIImage?
    let onSaveAvatar: (UIImage) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("profileName") private var profileName = "Мой профиль"
    @AppStorage("profileBio") private var profileBio = "@gllit_member"
    @AppStorage("profileAura") private var profileAuraRaw = ProfileAuraColor.blue.rawValue
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showEditName = false
    @State private var showEditBio = false
    @State private var draftName = ""
    @State private var draftBio = ""
    @State private var auraPulse = false
    @State private var copiedAddress = false

    private let context = CIContext()
    private let qrFilter = CIFilter.qrCodeGenerator()

    private var aura: ProfileAuraColor {
        ProfileAuraColor(rawValue: profileAuraRaw) ?? .blue
    }

    private var screenBg: Color {
        colorScheme == .dark ? .black : Color(.systemGroupedBackground)
    }

    var body: some View {
        ZStack {
            screenBg.ignoresSafeArea()

            // Ambient aura glow at top
            RadialGradient(
                colors: [
                    aura.colors[0].opacity(colorScheme == .dark ? 0.24 : 0.12),
                    aura.colors[1].opacity(colorScheme == .dark ? 0.10 : 0.05),
                    Color.clear
                ],
                center: .top,
                startRadius: 20,
                endRadius: 360
            )
            .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    // 1. Hero Avatar + Name + @tag
                    VStack(spacing: 12) {
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            ZStack {
                                Circle()
                                    .strokeBorder(
                                        LinearGradient(colors: aura.colors, startPoint: .topLeading, endPoint: .bottomTrailing),
                                        lineWidth: 3.5
                                    )
                                    .frame(width: 108, height: 108)
                                    .scaleEffect(auraPulse ? 1.04 : 0.98)

                                if let avatarImage {
                                    Image(uiImage: avatarImage)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 96, height: 96)
                                        .clipShape(Circle())
                                } else {
                                    Circle()
                                        .fill(LinearGradient(colors: aura.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(width: 96, height: 96)
                                        .overlay(
                                            Text(String(profileName.prefix(1)).uppercased())
                                                .font(.system(size: 40, weight: .bold, design: .rounded))
                                                .foregroundStyle(.white)
                                        )
                                }

                                Image(systemName: "camera.fill")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 28, height: 28)
                                    .background(Color.black.opacity(0.8))
                                    .clipShape(Circle())
                                    .overlay(Circle().stroke(Color.white, lineWidth: 2))
                                    .offset(x: 34, y: 34)
                            }
                        }
                        .buttonStyle(.plain)

                        VStack(spacing: 4) {
                            Button {
                                draftName = profileName
                                showEditName = true
                            } label: {
                                HStack(spacing: 6) {
                                    Text(profileName)
                                        .font(.system(size: 24, weight: .bold, design: .rounded))
                                        .foregroundStyle(.primary)
                                    Image(systemName: "pencil")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.plain)

                            Button {
                                draftBio = profileBio
                                showEditBio = true
                            } label: {
                                Text(profileBio)
                                    .font(.system(.subheadline, design: .rounded, weight: .medium))
                                    .foregroundStyle(aura.colors[0])
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 8)

                    // 2. Aura Color Selector
                    VStack(alignment: .leading, spacing: 10) {
                        Text("ЦВЕТ АУРЫ ПРОФИЛЯ")
                            .font(.system(.caption2, design: .rounded, weight: .bold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 4)

                        HStack(spacing: 12) {
                            ForEach(ProfileAuraColor.allCases) { item in
                                Button {
                                    if hapticsEnabled {
                                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                    }
                                    withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                                        profileAuraRaw = item.rawValue
                                    }
                                } label: {
                                    VStack(spacing: 5) {
                                        Circle()
                                            .fill(LinearGradient(colors: item.colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                                            .frame(width: 34, height: 34)
                                            .overlay(
                                                Circle()
                                                    .stroke(Color.white, lineWidth: profileAuraRaw == item.rawValue ? 2.5 : 0)
                                            )
                                            .scaleEffect(profileAuraRaw == item.rawValue ? 1.12 : 1.0)
                                        Text(item.rawValue)
                                            .font(.system(size: 10, weight: .medium, design: .rounded))
                                            .foregroundStyle(profileAuraRaw == item.rawValue ? .primary : .secondary)
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(14)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.65), lineWidth: 0.7)
                        )
                    }

                    // 3. Stats Strip
                    HStack(spacing: 10) {
                        statTile(value: "\(viewModel.wallets.count)", label: "Кошельков")
                        statTile(value: "\(viewModel.tonConnect.sessions.count)", label: "dApp")
                        statTile(value: viewModel.walletVersion.shortBadge, label: "Контракт")
                        statTile(value: String(format: "$%.0f", viewModel.overview?.totalUSDValue ?? 0), label: "Баланс")
                    }

                    // 4. Collectible Badges
                    VStack(alignment: .leading, spacing: 10) {
                        Text("ДОСТИЖЕНИЯ GLLIT")
                            .font(.system(.caption2, design: .rounded, weight: .bold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 4)

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            badgeCard(
                                icon: "bolt.fill",
                                color: .blue,
                                title: "Пионер W5",
                                unlocked: viewModel.walletVersion == .w5
                            )
                            badgeCard(
                                icon: "link.circle.fill",
                                color: .green,
                                title: "dApp Explorer",
                                unlocked: !viewModel.tonConnect.sessions.isEmpty
                            )
                            badgeCard(
                                icon: "sparkles",
                                color: .purple,
                                title: "NFT Холдер",
                                unlocked: !viewModel.nfts.isEmpty
                            )
                            badgeCard(
                                icon: "lock.shield.fill",
                                color: .orange,
                                title: "Кибер-сейф",
                                unlocked: lockManager.pinEnabled || lockManager.requireAuthForTransactions
                            )
                        }
                    }

                    // 5. Shareable GLLIT ID Card with QR
                    VStack(spacing: 14) {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("ВИЗИТКА GLLIT ID")
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundStyle(.secondary)
                                Text(profileName)
                                    .font(.system(.headline, design: .rounded, weight: .bold))
                                Text("\(viewModel.friendlyAddress.prefix(8))...\(viewModel.friendlyAddress.suffix(6))")
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if let qr = generateQRCode(from: viewModel.friendlyAddress) {
                                Image(uiImage: qr)
                                    .interpolation(.none)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 72, height: 72)
                                    .padding(6)
                                    .background(Color.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                        }

                        HStack(spacing: 10) {
                            Button {
                                UIPasteboard.general.string = viewModel.friendlyAddress
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                                    copiedAddress = true
                                }
                                UINotificationFeedbackGenerator().notificationOccurred(.success)
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                    copiedAddress = false
                                }
                            } label: {
                                Label(copiedAddress ? "Скопировано!" : "Копировать", systemImage: copiedAddress ? "checkmark" : "doc.on.doc")
                                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                    .foregroundStyle(copiedAddress ? .green : .primary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                            }
                            .buttonStyle(TrueGlassCapsuleButtonStyle(tint: copiedAddress ? .green : .clear))

                            ShareLink(item: viewModel.friendlyAddress) {
                                Label("Поделиться", systemImage: "square.and.arrow.up")
                                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                    .foregroundStyle(.primary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 44)
                            }
                            .buttonStyle(TrueGlassCapsuleButtonStyle(tint: aura.colors[0]))
                        }
                    }
                    .padding(16)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.16 : 0.70), lineWidth: 0.8)
                    )
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 100)
            }
        }
        .navigationTitle("Профиль")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
                auraPulse = true
            }
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    onSaveAvatar(img)
                    await MainActor.run {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                            avatarImage = img
                        }
                    }
                }
            }
        }
        .alert("Имя профиля", isPresented: $showEditName) {
            TextField("Ваше имя", text: $draftName)
            Button("Сохранить") {
                let clean = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
                if !clean.isEmpty { profileName = clean }
            }
            Button("Отмена", role: .cancel) {}
        }
        .alert("Тег / Статус", isPresented: $showEditBio) {
            TextField("@username или статус", text: $draftBio)
            Button("Сохранить") {
                let clean = draftBio.trimmingCharacters(in: .whitespacesAndNewlines)
                if !clean.isEmpty { profileBio = clean }
            }
            Button("Отмена", role: .cancel) {}
        }
    }

    private func statTile(value: String, label: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(.headline, design: .rounded, weight: .bold).monospacedDigit())
                .lineLimit(1)
            Text(label)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.12 : 0.6), lineWidth: 0.6)
        )
    }

    private func badgeCard(icon: String, color: Color, title: String, unlocked: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(unlocked ? .white : .secondary)
                .frame(width: 34, height: 34)
                .background(unlocked ? color : Color.primary.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(unlocked ? .primary : .secondary)
                    .lineLimit(1)
                Text(unlocked ? "Открыто" : "Закрыто")
                    .font(.system(size: 10, design: .rounded))
                    .foregroundStyle(unlocked ? color : .secondary)
            }
            Spacer()
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.12 : 0.6), lineWidth: 0.6)
        )
        .opacity(unlocked ? 1.0 : 0.65)
    }

    private func generateQRCode(from string: String) -> UIImage? {
        qrFilter.message = Data(string.utf8)
        guard let outputImage = qrFilter.outputImage else { return nil }
        let scaled = outputImage.transformed(by: CGAffineTransform(scaleX: 6, y: 6))
        guard let cgimg = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgimg)
    }
}

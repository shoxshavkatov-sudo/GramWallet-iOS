import PhotosUI
import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @Binding var avatarImage: UIImage?
    let onSaveAvatar: (UIImage) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("profileName") private var profileName = "GLLIT User"
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showEditName = false
    @State private var draftName = ""
    @State private var copiedAddress = false

    private var screenBg: Color {
        colorScheme == .dark ? .black : Color(.systemGroupedBackground)
    }

    private var shortAddress: String {
        let addr = viewModel.friendlyAddress
        guard addr.count > 12 else { return addr }
        return "\(addr.prefix(6))...\(addr.suffix(6))"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                coverHeader
                nameSection
                statsGlassCard
                addressGlassCard
                infoGlassCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 100)
        }
        .background(screenBg.ignoresSafeArea())
        .navigationTitle("Профиль")
        .navigationBarTitleDisplayMode(.inline)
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
                if !clean.isEmpty {
                    profileName = clean
                }
            }
            Button("Отмена", role: .cancel) {}
        }
    }

    private var coverHeader: some View {
        ZStack {
            RadialGradient(
                colors: [
                    Color.blue.opacity(colorScheme == .dark ? 0.24 : 0.14),
                    Color.indigo.opacity(colorScheme == .dark ? 0.12 : 0.06),
                    Color.clear
                ],
                center: .center,
                startRadius: 12,
                endRadius: 140
            )
            .frame(height: 140)

            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                avatarView
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 4)
    }

    private var avatarView: some View {
        ZStack(alignment: .bottomTrailing) {
            if let avatarImage {
                Image(uiImage: avatarImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 104, height: 104)
                    .clipShape(Circle())
                    .liquidGlassAvatarRing(lineWidth: 5)
                    .shadow(color: .black.opacity(0.22), radius: 16, y: 8)
            } else {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.14, green: 0.15, blue: 0.19), Color.black],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 104, height: 104)
                    .overlay(
                        Text(String(profileName.prefix(1)).uppercased())
                            .font(.system(size: 40, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    )
                    .liquidGlassAvatarRing(lineWidth: 5)
                    .shadow(color: .black.opacity(0.25), radius: 16, y: 8)
            }

            cameraBadge
        }
    }

    @ViewBuilder
    private var cameraBadge: some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            Image(systemName: "camera.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: 32, height: 32)
                .glassEffect(.clear.interactive(), in: .circle)
        } else {
            Image(systemName: "camera.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.5), lineWidth: 1))
        }
        #else
        Image(systemName: "camera.fill")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 32, height: 32)
            .background(.ultraThinMaterial, in: Circle())
            .overlay(Circle().strokeBorder(Color.white.opacity(0.5), lineWidth: 1))
        #endif
    }

    private var nameSection: some View {
        VStack(spacing: 6) {
            Button {
                draftName = profileName
                showEditName = true
            } label: {
                HStack(spacing: 6) {
                    Text(profileName)
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)
                    Image(systemName: "pencil.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            Text("\(viewModel.activeWalletName) · \(viewModel.walletVersion.shortBadge)")
                .font(.system(.subheadline, design: .rounded, weight: .medium))
                .foregroundStyle(.secondary)
        }
    }

    private var statsGlassCard: some View {
        HStack(spacing: 0) {
            statCell(
                title: "Баланс",
                value: String(format: "$%.2f", viewModel.overview?.totalUSDValue ?? 0)
            )
            Divider().frame(height: 32)
            statCell(
                title: "TON",
                value: String(format: "%.2f", viewModel.overview?.tonBalance ?? 0)
            )
            Divider().frame(height: 32)
            statCell(
                title: "NFT",
                value: "\(viewModel.nfts.count)"
            )
        }
        .padding(.vertical, 14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.68), lineWidth: 0.7)
        )
    }

    private func statCell(title: String, value: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(.headline, design: .rounded, weight: .bold).monospacedDigit())
                .foregroundStyle(.primary)
            Text(title)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var addressGlassCard: some View {
        if !viewModel.friendlyAddress.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("АДРЕС КОШЕЛЬКА TON")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(.secondary)
                        Text(shortAddress)
                            .font(.system(.subheadline, design: .monospaced, weight: .semibold))
                            .foregroundStyle(.primary)
                    }
                    Spacer()
                }

                HStack(spacing: 10) {
                    Button {
                        UIPasteboard.general.string = viewModel.friendlyAddress
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                            copiedAddress = true
                        }
                        if hapticsEnabled {
                            UINotificationFeedbackGenerator().notificationOccurred(.success)
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            withAnimation(.easeOut(duration: 0.2)) {
                                copiedAddress = false
                            }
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
                            .foregroundStyle(.blue)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                    }
                    .buttonStyle(TrueGlassCapsuleButtonStyle(tint: .blue))
                }
            }
            .padding(16)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.68), lineWidth: 0.7)
            )
        }
    }

    private var infoGlassCard: some View {
        VStack(spacing: 0) {
            Button {
                draftName = profileName
                showEditName = true
            } label: {
                HStack {
                    Label("Изменить имя", systemImage: "person.fill")
                        .foregroundStyle(.primary)
                    Spacer()
                    Text(profileName)
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(16)
            }
            .buttonStyle(.plain)

            Divider().padding(.leading, 48)

            HStack {
                Label("Кошельков", systemImage: "wallet.pass.fill")
                    .foregroundStyle(.primary)
                Spacer()
                Text("\(viewModel.wallets.count)")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .padding(16)
        }
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.68), lineWidth: 0.7)
        )
    }
}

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
        guard addr.count > 14 else { return addr }
        return "\(addr.prefix(6))...\(addr.suffix(6))"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                // Avatar & Name Header
                VStack(spacing: 12) {
                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        avatarView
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
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)

                        Text("\(viewModel.activeWalletName) · \(viewModel.walletVersion.shortBadge)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.top, 12)

                // Uniform SDK Liquid Glass Info Group
                VStack(spacing: 0) {
                    Button {
                        draftName = profileName
                        showEditName = true
                    } label: {
                        profileRow(
                            icon: "person.fill",
                            color: .blue,
                            title: "Имя профиля",
                            value: profileName,
                            showChevron: true
                        )
                    }
                    .buttonStyle(.plain)

                    Divider().padding(.leading, 58)

                    profileRow(
                        icon: "wallet.pass.fill",
                        color: .indigo,
                        title: "Активный кошелёк",
                        value: viewModel.activeWalletName,
                        showChevron: false
                    )

                    Divider().padding(.leading, 58)

                    profileRow(
                        icon: "cpu.fill",
                        color: .purple,
                        title: "Версия контракта",
                        value: viewModel.walletVersion.shortBadge,
                        showChevron: false
                    )

                    Divider().padding(.leading, 58)

                    profileRow(
                        icon: "sparkles",
                        color: .teal,
                        title: "Коллекция NFT",
                        value: "\(viewModel.nfts.count)",
                        showChevron: false
                    )
                }
                .sdkGlassCard(cornerRadius: 22)

                // Address Glass Card
                if !viewModel.friendlyAddress.isEmpty {
                    VStack(spacing: 0) {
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
                            HStack(spacing: 12) {
                                iconBadge(icon: copiedAddress ? "checkmark" : "doc.on.doc", color: copiedAddress ? .green : .blue)
                                Text(copiedAddress ? "Адрес скопирован" : "Адрес TON")
                                    .font(.system(.body, design: .rounded))
                                    .foregroundStyle(copiedAddress ? .green : .primary)
                                Spacer()
                                Text(shortAddress)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 16)
                            .frame(height: 52)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Divider().padding(.leading, 58)

                        ShareLink(item: viewModel.friendlyAddress) {
                            HStack(spacing: 12) {
                                iconBadge(icon: "square.and.arrow.up", color: .orange)
                                Text("Поделиться адресом")
                                    .font(.system(.body, design: .rounded))
                                    .foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.horizontal, 16)
                            .frame(height: 52)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .sdkGlassCard(cornerRadius: 22)
                }
            }
            .padding(.horizontal, 16)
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

    private func profileRow(icon: String, color: Color, title: String, value: String, showChevron: Bool) -> some View {
        HStack(spacing: 12) {
            iconBadge(icon: icon, color: color)
            Text(title)
                .font(.system(.body, design: .rounded))
                .foregroundStyle(.primary)
            Spacer()
            Text(value)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            if showChevron {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .contentShape(Rectangle())
    }

    private func iconBadge(icon: String, color: Color) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(color.gradient)
                .frame(width: 29, height: 29)
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
        }
    }

    private var avatarView: some View {
        ZStack(alignment: .bottomTrailing) {
            if let avatarImage {
                Image(uiImage: avatarImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 96, height: 96)
                    .clipShape(Circle())
                    .liquidGlassAvatarRing(lineWidth: 4)
            } else {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.14, green: 0.15, blue: 0.19), Color.black],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 96, height: 96)
                    .overlay(
                        Text(String(profileName.prefix(1)).uppercased())
                            .font(.system(size: 38, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    )
                    .liquidGlassAvatarRing(lineWidth: 4)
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
                .frame(width: 30, height: 30)
                .glassEffect(.clear.interactive(), in: .circle)
        } else {
            Image(systemName: "camera.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.5), lineWidth: 1))
        }
        #else
        Image(systemName: "camera.fill")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 30, height: 30)
            .background(.ultraThinMaterial, in: Circle())
            .overlay(Circle().strokeBorder(Color.white.opacity(0.5), lineWidth: 1))
        #endif
    }
}

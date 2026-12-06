import PhotosUI
import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @Binding var avatarImage: UIImage?
    let onSaveAvatar: (UIImage) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("profileName") private var profileName = "GLLIT User"
    @AppStorage("chatUsername") private var chatUsername = ""
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showEditName = false
    @State private var showEditUsername = false
    @State private var draftName = ""
    @State private var draftUsername = ""
    @State private var copiedLink = false

    private var screenBg: Color {
        colorScheme == .dark ? .black : Color(.systemGroupedBackground)
    }

    private var cleanUsername: String {
        ChatService.cleanUsername(chatUsername)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                coverHeader
                nameSection
                settingsCard
                if !cleanUsername.isEmpty {
                    shareLinkCard
                }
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
                    publishUpdatedProfile()
                }
            }
            Button("Отмена", role: .cancel) {}
        }
        .alert("Юзернейм для чата", isPresented: $showEditUsername) {
            TextField("например: shox", text: $draftUsername)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Сохранить") {
                let clean = ChatService.cleanUsername(draftUsername)
                if !clean.isEmpty {
                    chatUsername = clean
                    publishUpdatedProfile()
                }
            }
            Button("Отмена", role: .cancel) {}
        }
    }

    private var coverHeader: some View {
        ZStack {
            // Мягкое фоновое свечение вместо громоздкого прямоугольника
            RadialGradient(
                colors: [
                    Color.blue.opacity(colorScheme == .dark ? 0.28 : 0.16),
                    Color.cyan.opacity(colorScheme == .dark ? 0.12 : 0.06),
                    Color.clear
                ],
                center: .center,
                startRadius: 12,
                endRadius: 150
            )
            .frame(height: 150)

            PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                avatarView
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 6)
    }

    private var avatarView: some View {
        ZStack(alignment: .bottomTrailing) {
            if let avatarImage {
                Image(uiImage: avatarImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 108, height: 108)
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.22 : 0.85), lineWidth: 2)
                    )
                    .shadow(color: .black.opacity(0.20), radius: 18, y: 8)
            } else {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.20, green: 0.56, blue: 1.0), Color(red: 0.34, green: 0.32, blue: 0.96)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 108, height: 108)
                    .overlay(
                        Text(String(profileName.prefix(1)).uppercased())
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.25 : 0.85), lineWidth: 2)
                    )
                    .shadow(color: Color.blue.opacity(0.28), radius: 18, y: 8)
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
        VStack(spacing: 8) {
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

            HStack(spacing: 8) {
                Button {
                    draftUsername = cleanUsername
                    showEditUsername = true
                } label: {
                    Text(cleanUsername.isEmpty ? "Указать @username" : "@\(cleanUsername)")
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(.blue)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                }
                .buttonStyle(TrueGlassCapsuleButtonStyle(tint: .blue))

                if !viewModel.friendlyAddress.isEmpty {
                    let addr = viewModel.friendlyAddress
                    let shortAddr = addr.count > 10 ? "\(addr.prefix(4))...\(addr.suffix(4))" : addr
                    Text(shortAddr)
                        .font(.system(.caption, design: .monospaced, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05))
                        )
                }
            }
        }
    }

    private var settingsCard: some View {
        VStack(spacing: 0) {
            Button {
                draftName = profileName
                showEditName = true
            } label: {
                HStack {
                    Label("Имя", systemImage: "person.fill")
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

            Button {
                draftUsername = cleanUsername
                showEditUsername = true
            } label: {
                HStack {
                    Label("Юзернейм", systemImage: "at")
                        .foregroundStyle(.primary)
                    Spacer()
                    Text(cleanUsername.isEmpty ? "Не задан" : "@\(cleanUsername)")
                        .foregroundStyle(cleanUsername.isEmpty ? Color.secondary : Color.blue)
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(16)
            }
            .buttonStyle(.plain)
        }
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.65), lineWidth: 0.7)
        )
    }

    private var shareLinkCard: some View {
        let link = ChatService.shareLink(for: cleanUsername)
        return VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("ССЫЛКА НА ВАШ ЧАТ")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(.secondary)
                    Text(link)
                        .font(.caption.monospaced())
                        .foregroundStyle(.primary)
                }
                Spacer()
            }

            HStack(spacing: 10) {
                Button {
                    UIPasteboard.general.string = link
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                        copiedLink = true
                    }
                    if hapticsEnabled {
                        UINotificationFeedbackGenerator().notificationOccurred(.success)
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        copiedLink = false
                    }
                } label: {
                    Label(copiedLink ? "Скопировано!" : "Копировать", systemImage: copiedLink ? "checkmark" : "doc.on.doc")
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(copiedLink ? .green : .primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                }
                .buttonStyle(TrueGlassCapsuleButtonStyle(tint: copiedLink ? .green : .clear))

                ShareLink(item: link) {
                    Label("Поделиться", systemImage: "square.and.arrow.up")
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                }
                .buttonStyle(TrueGlassCapsuleButtonStyle(tint: .blue))
            }
        }
        .padding(16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.65), lineWidth: 0.7)
        )
    }

    private func publishUpdatedProfile() {
        let clean = cleanUsername
        guard !clean.isEmpty else { return }
        Task {
            await ChatService.shared.publishProfile(
                username: clean,
                displayName: profileName,
                address: viewModel.friendlyAddress
            )
        }
    }
}

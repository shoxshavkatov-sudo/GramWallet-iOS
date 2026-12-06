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
                // Sleek Telegram / Apple-style Cover Header
                ZStack(alignment: .bottom) {
                    LinearGradient(
                        colors: colorScheme == .dark
                            ? [Color(red: 0.08, green: 0.16, blue: 0.34), Color(red: 0.05, green: 0.07, blue: 0.14), Color.black]
                            : [Color(red: 0.24, green: 0.56, blue: 0.98), Color(red: 0.16, green: 0.36, blue: 0.85)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .frame(height: 185)
                    .overlay(
                        RadialGradient(
                            colors: [Color.white.opacity(0.20), Color.clear],
                            center: .topTrailing,
                            startRadius: 10,
                            endRadius: 200
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))

                    VStack(spacing: 10) {
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            ZStack(alignment: .bottomTrailing) {
                                if let avatarImage {
                                    Image(uiImage: avatarImage)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 96, height: 96)
                                        .clipShape(Circle())
                                        .overlay(Circle().stroke(Color.white, lineWidth: 3))
                                        .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
                                } else {
                                    Circle()
                                        .fill(LinearGradient(colors: [.blue, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(width: 96, height: 96)
                                        .overlay(
                                            Text(String(profileName.prefix(1)).uppercased())
                                                .font(.system(size: 40, weight: .bold, design: .rounded))
                                                .foregroundStyle(.white)
                                        )
                                        .overlay(Circle().stroke(Color.white, lineWidth: 3))
                                        .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
                                }

                                Image(systemName: "camera.fill")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 28, height: 28)
                                    .background(Color.black.opacity(0.8))
                                    .clipShape(Circle())
                                    .overlay(Circle().stroke(Color.white, lineWidth: 2))
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    .offset(y: 44)
                }
                .padding(.bottom, 42)

                // Name & @username
                VStack(spacing: 6) {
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
                        draftUsername = cleanUsername
                        showEditUsername = true
                    } label: {
                        Text(cleanUsername.isEmpty ? "Указать @username" : "@\(cleanUsername)")
                            .font(.system(.subheadline, design: .rounded, weight: .semibold))
                            .foregroundStyle(.blue)
                    }
                    .buttonStyle(.plain)
                }

                // Profile Settings Card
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
                                .foregroundStyle(cleanUsername.isEmpty ? .secondary : .blue)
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

                // Shareable Chat Link
                if !cleanUsername.isEmpty {
                    let link = ChatService.shareLink(for: cleanUsername)
                    VStack(spacing: 12) {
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
                    if !cleanUsername.isEmpty {
                        Task {
                            await ChatService.shared.publishProfile(
                                username: cleanUsername,
                                displayName: clean,
                                address: viewModel.friendlyAddress
                            )
                        }
                    }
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
                    Task {
                        await ChatService.shared.publishProfile(
                            username: clean,
                            displayName: profileName,
                            address: viewModel.friendlyAddress
                        )
                    }
                }
            }
            Button("Отмена", role: .cancel) {}
        }
    }
}

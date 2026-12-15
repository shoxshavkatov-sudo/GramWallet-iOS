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
    @State private var appeared = false

    private var screenBg: Color {
        colorScheme == .dark ? .black : Color(.systemGroupedBackground)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                coverHeader
                    .opacity(appeared ? 1 : 0)
                    .scaleEffect(appeared ? 1 : 0.92)
                    .animation(.spring(response: 0.42, dampingFraction: 0.78), value: appeared)

                nameSection
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 12)
                    .animation(.spring(response: 0.45, dampingFraction: 0.82).delay(0.06), value: appeared)

                settingsCard
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 14)
                    .animation(.spring(response: 0.45, dampingFraction: 0.82).delay(0.12), value: appeared)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 100)
        }
        .background(screenBg.ignoresSafeArea())
        .navigationTitle("Профиль")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            withAnimation {
                appeared = true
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
                    .frame(width: 104, height: 104)
                    .clipShape(Circle())
                    .liquidGlassAvatarRing(lineWidth: 5)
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
                    .frame(width: 104, height: 104)
                    .overlay(
                        Text(String(profileName.prefix(1)).uppercased())
                            .font(.system(size: 42, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    )
                    .liquidGlassAvatarRing(lineWidth: 5)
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

            if !viewModel.friendlyAddress.isEmpty {
                let addr = viewModel.friendlyAddress
                let shortAddr = addr.count > 10 ? "\(addr.prefix(6))...\(addr.suffix(6))" : addr
                Button {
                    UIPasteboard.general.string = addr
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.75)) {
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
                    HStack(spacing: 6) {
                        Image(systemName: copiedAddress ? "checkmark" : "doc.on.doc")
                            .font(.caption2.weight(.semibold))
                        Text(copiedAddress ? "Скопировано!" : shortAddr)
                            .font(.system(.caption, design: .monospaced, weight: .medium))
                    }
                    .foregroundStyle(copiedAddress ? .green : .secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        Capsule().fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.05))
                    )
                }
                .buttonStyle(.plain)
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

            HStack {
                Label("Кошелёк", systemImage: "wallet.pass.fill")
                    .foregroundStyle(.primary)
                Spacer()
                Text(viewModel.activeWalletName)
                    .foregroundStyle(.secondary)
            }
            .padding(16)
        }
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.14 : 0.65), lineWidth: 0.7)
        )
    }
}

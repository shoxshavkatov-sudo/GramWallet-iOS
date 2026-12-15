import SwiftUI

struct TonConnectApprovalSheet: View {
    let dAppName: String
    let dAppURL: String
    let hasTonProof: Bool
    let walletName: String
    let walletAddress: String
    let tonBalance: Double
    let onApprove: () -> Void
    let onCancel: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var appeared = false
    @State private var beamPhase = false
    @State private var isConnectedAnim = false
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    private var domainText: String {
        let host = URL(string: dAppURL)?.host ?? dAppURL
        return host.replacingOccurrences(of: "www.", with: "")
    }

    private var cleanDAppTitle: String {
        let low = domainText.lowercased()
        if low.contains("fragment") { return "Fragment" }
        if low.contains("getgems") { return "Getgems" }
        if low.contains("tonviewer") { return "Tonviewer" }
        if low.contains("gllit") { return "GLLIT" }
        return dAppName.isEmpty ? domainText : dAppName
    }

    private var knownLogoAsset: String? {
        let low = domainText.lowercased()
        if low.contains("fragment") { return "fragment_logo" }
        if low.contains("getgems") { return "getgems_logo" }
        if low.contains("tonviewer") { return "tonviewer_logo" }
        if low.contains("gllit") { return "gllit_app_logo" }
        return nil
    }

    private var shortAddress: String {
        guard walletAddress.count > 14 else { return walletAddress }
        return "\(walletAddress.prefix(6))...\(walletAddress.suffix(6))"
    }

    private var screenBg: Color {
        colorScheme == .dark ? Color.black : Color(.systemGroupedBackground)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    // Hero Connection Bridge
                    VStack(spacing: 14) {
                        HStack(spacing: 16) {
                            dAppBadgeView
                                .scaleEffect(appeared ? 1.0 : 0.8)

                            ZStack {
                                if isConnectedAnim {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 28, weight: .bold))
                                        .foregroundStyle(.green)
                                        .transition(.scale.combined(with: .opacity))
                                } else {
                                    HStack(spacing: 5) {
                                        ForEach(0..<3, id: \.self) { idx in
                                            Circle()
                                                .fill(Color.blue)
                                                .frame(width: 6, height: 6)
                                                .scaleEffect(beamPhase ? 1.2 : 0.75)
                                                .opacity(beamPhase ? 1.0 : 0.3)
                                                .animation(
                                                    .easeInOut(duration: 0.6)
                                                        .repeatForever(autoreverses: true)
                                                        .delay(Double(idx) * 0.16),
                                                    value: beamPhase
                                                )
                                        }
                                    }
                                    .transition(.opacity)
                                }
                            }
                            .frame(width: 34, height: 34)

                            ZStack {
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(Color.black)
                                    .frame(width: 60, height: 60)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.75)
                                    )
                                Image("gllit_symbol")
                                    .resizable()
                                    .renderingMode(.template)
                                    .scaledToFit()
                                    .foregroundStyle(.white)
                                    .frame(width: 28, height: 28)
                            }
                            .scaleEffect(appeared ? 1.0 : 0.8)
                        }
                        .animation(.spring(response: 0.35, dampingFraction: 0.76), value: appeared)
                        .animation(.spring(response: 0.30, dampingFraction: 0.74), value: isConnectedAnim)

                        VStack(spacing: 6) {
                            Text(isConnectedAnim ? "Подключено к \(cleanDAppTitle)" : "Подключить \(cleanDAppTitle)?")
                                .font(.system(.title3, design: .rounded, weight: .bold))
                                .multilineTextAlignment(.center)
                                .contentTransition(.opacity)

                            HStack(spacing: 5) {
                                Image(systemName: "checkmark.shield.fill")
                                    .font(.caption2)
                                    .foregroundStyle(.green)
                                Text(domainText)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .sdkGlassCard(cornerRadius: 24)

                    // Card 1: Wallet
                    VStack(alignment: .leading, spacing: 6) {
                        Text("КОШЕЛЁК")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 12)

                        HStack(spacing: 12) {
                            Image(systemName: "wallet.pass.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 32, height: 32)
                                .background(Color.blue.gradient, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(walletName)
                                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                    Text("W5")
                                        .font(.caption2.weight(.bold).monospaced())
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.green.opacity(0.16), in: Capsule())
                                        .foregroundStyle(.green)
                                }
                                Text(shortAddress)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            Text(String(format: "%.2f TON", tonBalance))
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 16)
                        .frame(height: 60)
                        .sdkGlassCard(cornerRadius: 22)
                    }

                    // Card 2: Permissions
                    VStack(alignment: .leading, spacing: 6) {
                        Text("РАЗРЕШЕНИЯ")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 12)

                        VStack(spacing: 0) {
                            permissionRow(icon: "eye.fill", color: .blue, title: "Просмотр адреса и баланса")
                            Divider().padding(.leading, 58)
                            permissionRow(icon: "signature", color: .purple, title: "Запрос подписи транзакций")
                            if hasTonProof {
                                Divider().padding(.leading, 58)
                                permissionRow(icon: "checkmark.seal.fill", color: .green, title: "Подтверждение входа (ton_proof)")
                            }
                        }
                        .sdkGlassCard(cornerRadius: 22)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
            .background(screenBg.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 12) {
                    Button {
                        onCancel()
                    } label: {
                        Text("Отмена")
                            .font(.system(.body, design: .rounded, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                    }
                    .buttonStyle(TrueGlassCapsuleButtonStyle(tint: .clear))
                    .disabled(isConnectedAnim)

                    Button {
                        guard !isConnectedAnim else { return }
                        if hapticsEnabled {
                            UINotificationFeedbackGenerator().notificationOccurred(.success)
                        }
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                            isConnectedAnim = true
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            onApprove()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: isConnectedAnim ? "checkmark.circle.fill" : "link")
                            Text(isConnectedAnim ? "Подключено" : "Подключить")
                        }
                        .font(.system(.body, design: .rounded, weight: .semibold))
                        .foregroundStyle(isConnectedAnim ? .green : .blue)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                    }
                    .buttonStyle(TrueGlassCapsuleButtonStyle(tint: isConnectedAnim ? .green : .blue))
                    .disabled(isConnectedAnim)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)
            }
            .navigationTitle("TON Connect")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { onCancel() }
                }
            }
            .onAppear {
                appeared = true
                beamPhase = true
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func permissionRow(icon: String, color: Color, title: String) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(color.gradient)
                    .frame(width: 29, height: 29)
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
            }
            Text(title)
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(.primary)
            Spacer()
        }
        .padding(.horizontal, 16)
        .frame(height: 50)
    }

    @ViewBuilder
    private var dAppBadgeView: some View {
        if let asset = knownLogoAsset {
            Image(asset)
                .resizable()
                .scaledToFill()
                .frame(width: 60, height: 60)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.blue.gradient)
                    .frame(width: 60, height: 60)
                Text(String(cleanDAppTitle.prefix(1)).uppercased())
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
        }
    }
}

struct TonConnectTxApprovalSheet: View {
    let dAppName: String
    let messages: [TonConnectDAppTxMessage]
    let isSending: Bool
    let errorText: String?
    let onApprove: () -> Void
    let onReject: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var appeared = false
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    private var totalTonAmount: Double {
        let totalNano = messages.reduce(UInt64(0)) { $0 + $1.amountNanotons }
        return Double(totalNano) / 1_000_000_000.0
    }

    private var screenBg: Color {
        colorScheme == .dark ? Color.black : Color(.systemGroupedBackground)
    }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    // Hero Payment Glass Card
                    VStack(spacing: 10) {
                        Image(systemName: "signature")
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundStyle(.blue)
                            .frame(width: 56, height: 56)
                            .background(Color.blue.opacity(0.14), in: Circle())
                            .scaleEffect(appeared ? 1.0 : 0.8)
                            .animation(.spring(response: 0.34, dampingFraction: 0.75), value: appeared)

                        Text("Подтвердить оплату")
                            .font(.system(.title3, design: .rounded, weight: .bold))

                        Text("Запрос от \(dAppName) · W5")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        Text(String(format: "%.4f TON", totalTonAmount))
                            .font(.system(size: 32, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.primary)
                            .padding(.top, 4)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .sdkGlassCard(cornerRadius: 24)

                    // Transaction Details Glass Card
                    VStack(alignment: .leading, spacing: 6) {
                        Text("ДЕТАЛИ")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 12)

                        VStack(spacing: 0) {
                            ForEach(Array(messages.enumerated()), id: \.element.id) { idx, msg in
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(String(format: "%.4f TON", Double(msg.amountNanotons) / 1_000_000_000.0))
                                            .font(.headline.monospacedDigit())
                                        Spacer()
                                        if msg.payloadBase64 != nil {
                                            Text("Payload")
                                                .font(.caption2.weight(.semibold))
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(Color.blue.opacity(0.14), in: Capsule())
                                                .foregroundStyle(.blue)
                                        }
                                    }
                                    Text(msg.address)
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)

                                if idx < messages.count - 1 {
                                    Divider().padding(.leading, 16)
                                }
                            }
                        }
                        .sdkGlassCard(cornerRadius: 22)
                    }

                    if let errorText {
                        Text(errorText)
                            .font(.caption)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .sdkGlassCard(cornerRadius: 16)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 20)
            }
            .background(screenBg.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                HStack(spacing: 12) {
                    Button {
                        onReject()
                    } label: {
                        Text("Отклонить")
                            .font(.system(.body, design: .rounded, weight: .semibold))
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                    }
                    .buttonStyle(TrueGlassCapsuleButtonStyle(tint: .red))
                    .disabled(isSending)

                    Button {
                        if hapticsEnabled {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        }
                        onApprove()
                    } label: {
                        HStack(spacing: 8) {
                            if isSending {
                                ProgressView()
                                    .tint(.blue)
                            }
                            Text(isSending ? "Отправка..." : "Оплатить")
                        }
                        .font(.system(.body, design: .rounded, weight: .semibold))
                        .foregroundStyle(.blue)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                    }
                    .buttonStyle(TrueGlassCapsuleButtonStyle(tint: .blue))
                    .disabled(isSending)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)
            }
            .navigationTitle("dApp Запрос")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отклонить", role: .destructive) { onReject() }
                }
            }
            .onAppear { appeared = true }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

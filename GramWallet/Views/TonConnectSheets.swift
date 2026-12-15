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
        ZStack {
            screenBg.ignoresSafeArea()

            // Ambient Liquid Glass glow
            RadialGradient(
                colors: [
                    Color.blue.opacity(colorScheme == .dark ? 0.28 : 0.14),
                    Color.cyan.opacity(colorScheme == .dark ? 0.12 : 0.06),
                    Color.clear
                ],
                center: .top,
                startRadius: 20,
                endRadius: 360
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        // Hero Connection Bridge
                        VStack(spacing: 16) {
                            HStack(spacing: 16) {
                                dAppBadgeView
                                    .shadow(color: .black.opacity(0.22), radius: 12, y: 6)
                                    .scaleEffect(appeared ? 1.0 : 0.8)

                                ZStack {
                                    if isConnectedAnim {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 30, weight: .bold))
                                            .foregroundStyle(.green)
                                            .transition(.scale.combined(with: .opacity))
                                    } else {
                                        HStack(spacing: 6) {
                                            ForEach(0..<3, id: \.self) { idx in
                                                Circle()
                                                    .fill(Color.blue)
                                                    .frame(width: 6, height: 6)
                                                    .scaleEffect(beamPhase ? 1.25 : 0.75)
                                                    .opacity(beamPhase ? 1.0 : 0.3)
                                                    .animation(
                                                        .easeInOut(duration: 0.65)
                                                            .repeatForever(autoreverses: true)
                                                            .delay(Double(idx) * 0.16),
                                                        value: beamPhase
                                                    )
                                            }
                                        }
                                        .transition(.opacity)
                                    }
                                }
                                .frame(width: 36, height: 36)

                                ZStack {
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: [Color(red: 0.14, green: 0.15, blue: 0.19), Color.black],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                        .frame(width: 64, height: 64)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                                .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.8)
                                        )
                                        .shadow(color: .black.opacity(0.25), radius: 12, y: 6)

                                    Image("gllit_symbol")
                                        .resizable()
                                        .renderingMode(.template)
                                        .scaledToFit()
                                        .foregroundStyle(.white)
                                        .frame(width: 30, height: 30)
                                }
                                .scaleEffect(appeared ? 1.0 : 0.8)
                            }
                            .animation(.spring(response: 0.36, dampingFraction: 0.75), value: appeared)
                            .animation(.spring(response: 0.32, dampingFraction: 0.72), value: isConnectedAnim)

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
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 5)
                                .background(.ultraThinMaterial, in: Capsule())
                            }
                        }
                        .padding(.top, 26)
                        .padding(.bottom, 6)

                        // Dual Glass Card 1: Wallet
                        VStack(alignment: .leading, spacing: 10) {
                            Text("КОШЕЛЁК")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 4)

                            HStack(spacing: 12) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: [Color(red: 0.14, green: 0.15, blue: 0.19), Color.black],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                        .frame(width: 42, height: 42)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.7)
                                        )
                                    Image("gllit_symbol")
                                        .resizable()
                                        .renderingMode(.template)
                                        .scaledToFit()
                                        .foregroundStyle(.white)
                                        .frame(width: 20, height: 20)
                                }

                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(walletName)
                                            .font(.system(.subheadline, design: .rounded, weight: .bold))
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
                                    .font(.system(.subheadline, design: .rounded, weight: .bold).monospacedDigit())
                                    .foregroundStyle(.primary)
                            }
                            .padding(14)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.16 : 0.72), lineWidth: 0.8)
                            )
                        }

                        // Dual Glass Card 2: Permissions
                        VStack(alignment: .leading, spacing: 10) {
                            Text("РАЗРЕШЕНИЯ")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 4)

                            VStack(spacing: 0) {
                                permissionRow(
                                    icon: "eye.fill",
                                    color: .blue,
                                    title: "Просмотр адреса и баланса"
                                )

                                Divider().padding(.leading, 48)

                                permissionRow(
                                    icon: "signature",
                                    color: .purple,
                                    title: "Запрос подписи транзакций"
                                )

                                if hasTonProof {
                                    Divider().padding(.leading, 48)
                                    permissionRow(
                                        icon: "checkmark.seal.fill",
                                        color: .green,
                                        title: "Подтверждение входа (ton_proof)"
                                    )
                                }
                            }
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.16 : 0.72), lineWidth: 0.8)
                            )
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                }

                // Dual Liquid Glass Bottom Action Buttons
                HStack(spacing: 12) {
                    Button {
                        onCancel()
                    } label: {
                        Text("Отмена")
                            .font(.system(.body, design: .rounded, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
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
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.50) {
                            onApprove()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: isConnectedAnim ? "checkmark.circle.fill" : "link")
                            Text(isConnectedAnim ? "Подключено" : "Подключить")
                        }
                        .font(.system(.body, design: .rounded, weight: .bold))
                        .foregroundStyle(isConnectedAnim ? .green : .blue)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                    }
                    .buttonStyle(TrueGlassCapsuleButtonStyle(tint: isConnectedAnim ? .green : .blue))
                    .disabled(isConnectedAnim)
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 16)
            }
        }
        .onAppear {
            appeared = true
            beamPhase = true
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func permissionRow(icon: String, color: Color, title: String) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(color.opacity(0.16))
                    .frame(width: 30, height: 30)
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(color)
            }
            Text(title)
                .font(.system(.subheadline, design: .rounded, weight: .medium))
                .foregroundStyle(.primary)
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    @ViewBuilder
    private var dAppBadgeView: some View {
        if let asset = knownLogoAsset {
            Image(asset)
                .resizable()
                .scaledToFill()
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.8)
                )
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.blue.gradient)
                    .frame(width: 64, height: 64)
                Text(String(cleanDAppTitle.prefix(1)).uppercased())
                    .font(.system(size: 28, weight: .bold, design: .rounded))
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
        ZStack {
            screenBg.ignoresSafeArea()

            // Ambient Liquid Glass glow
            RadialGradient(
                colors: [
                    Color.blue.opacity(colorScheme == .dark ? 0.28 : 0.14),
                    Color.indigo.opacity(colorScheme == .dark ? 0.14 : 0.06),
                    Color.clear
                ],
                center: .top,
                startRadius: 20,
                endRadius: 340
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        // Hero Payment Glass Card
                        VStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(Color.blue.opacity(colorScheme == .dark ? 0.22 : 0.12))
                                    .frame(width: 66, height: 66)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(Color.blue.opacity(0.35), lineWidth: 1)
                                    )
                                Image(systemName: "signature")
                                    .font(.system(size: 28, weight: .semibold))
                                    .foregroundStyle(.blue)
                            }
                            .scaleEffect(appeared ? 1.0 : 0.8)
                            .animation(.spring(response: 0.35, dampingFraction: 0.75), value: appeared)

                            VStack(spacing: 4) {
                                Text("Подтвердить оплату")
                                    .font(.system(.title3, design: .rounded, weight: .bold))
                                Text("Запрос от \(dAppName) · W5")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.secondary)
                            }

                            Text(String(format: "%.4f TON", totalTonAmount))
                                .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.primary)
                                .padding(.top, 2)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 22)
                        .padding(.horizontal, 16)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 26, style: .continuous)
                                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.16 : 0.72), lineWidth: 0.8)
                        )
                        .padding(.top, 20)

                        // Transaction Details Glass Card
                        VStack(alignment: .leading, spacing: 10) {
                            Text("ДЕТАЛИ ТРАНЗАКЦИИ")
                                .font(.system(size: 11, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 4)

                            VStack(spacing: 0) {
                                ForEach(Array(messages.enumerated()), id: \.element.id) { idx, msg in
                                    VStack(alignment: .leading, spacing: 6) {
                                        HStack {
                                            Text(String(format: "%.4f TON", Double(msg.amountNanotons) / 1_000_000_000.0))
                                                .font(.system(.headline, design: .rounded, weight: .bold).monospacedDigit())
                                            Spacer()
                                            if msg.payloadBase64 != nil {
                                                Text("Payload")
                                                    .font(.caption2.weight(.bold))
                                                    .padding(.horizontal, 8)
                                                    .padding(.vertical, 3)
                                                    .background(Color.blue.opacity(0.16), in: Capsule())
                                                    .foregroundStyle(.blue)
                                            }
                                        }

                                        HStack(spacing: 6) {
                                            Image(systemName: "arrow.up.right.circle.fill")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                            Text(msg.address)
                                                .font(.caption.monospaced())
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                        }
                                    }
                                    .padding(14)

                                    if idx < messages.count - 1 {
                                        Divider().padding(.leading, 14)
                                    }
                                }
                            }
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.16 : 0.72), lineWidth: 0.8)
                            )
                        }

                        if let errorText {
                            HStack(spacing: 8) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(.red)
                                Text(errorText)
                                    .font(.caption)
                                    .foregroundStyle(.red)
                                Spacer()
                            }
                            .padding(14)
                            .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(Color.red.opacity(0.3), lineWidth: 0.8)
                            )
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                }

                // Dual Liquid Glass Bottom Action Buttons
                HStack(spacing: 12) {
                    Button {
                        onReject()
                    } label: {
                        Text("Отклонить")
                            .font(.system(.body, design: .rounded, weight: .semibold))
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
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
                            } else {
                                Image(systemName: "checkmark.shield.fill")
                            }
                            Text(isSending ? "Отправка..." : "Оплатить")
                        }
                        .font(.system(.body, design: .rounded, weight: .bold))
                        .foregroundStyle(.blue)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                    }
                    .buttonStyle(TrueGlassCapsuleButtonStyle(tint: .blue))
                    .disabled(isSending)
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 16)
            }
        }
        .onAppear { appeared = true }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

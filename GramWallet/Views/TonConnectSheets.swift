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
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    private var screenBg: Color {
        colorScheme == .dark ? Color(red: 0.03, green: 0.03, blue: 0.05) : Color(.systemGroupedBackground)
    }

    private var cardBg: Color {
        colorScheme == .dark ? Color.white.opacity(0.06) : Color.white.opacity(0.88)
    }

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

    var body: some View {
        ZStack {
            screenBg.ignoresSafeArea()

            // Subtle ambient top glow
            RadialGradient(
                colors: [
                    Color.blue.opacity(colorScheme == .dark ? 0.22 : 0.12),
                    Color.cyan.opacity(colorScheme == .dark ? 0.08 : 0.04),
                    Color.clear
                ],
                center: .top,
                startRadius: 20,
                endRadius: 340
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                // Top bar with close pill
                HStack {
                    Spacer()
                    Button {
                        onCancel()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 30, height: 30)
                            .background(Color.primary.opacity(0.08))
                            .clipShape(Circle())
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 22) {
                        // Hero Connection Emblem (Real dApp Logo <-> Energy Beam <-> GLLIT Wallet)
                        HStack(spacing: 14) {
                            dAppBadgeView
                                .scaleEffect(appeared ? 1.0 : 0.7)

                            // Animated glowing connection dots
                            HStack(spacing: 6) {
                                ForEach(0..<3, id: \.self) { idx in
                                    Circle()
                                        .fill(
                                            LinearGradient(
                                                colors: [.blue, .green],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: 6, height: 6)
                                        .scaleEffect(beamPhase ? 1.25 : 0.75)
                                        .opacity(beamPhase ? 1.0 : 0.3)
                                        .animation(
                                            .easeInOut(duration: 0.65)
                                                .repeatForever(autoreverses: true)
                                                .delay(Double(idx) * 0.18),
                                            value: beamPhase
                                        )
                                }
                            }

                            ZStack {
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [Color(white: 0.14), Color.black],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 68, height: 68)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                                            .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.8)
                                    )
                                    .shadow(color: .black.opacity(0.28), radius: 12, y: 6)

                                Image("gllit_symbol")
                                    .resizable()
                                    .renderingMode(.template)
                                    .scaledToFit()
                                    .foregroundStyle(.white)
                                    .frame(width: 32, height: 32)
                            }
                            .scaleEffect(appeared ? 1.0 : 0.7)
                        }
                        .padding(.top, 6)
                        .animation(.spring(response: 0.38, dampingFraction: 0.74), value: appeared)

                        // Title & Verified Domain Pill
                        VStack(spacing: 8) {
                            Text("Подключить \(cleanDAppTitle)")
                                .font(.system(size: 24, weight: .bold, design: .rounded))
                                .multilineTextAlignment(.center)

                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.shield.fill")
                                    .font(.caption)
                                    .foregroundStyle(.green)
                                Text(domainText)
                                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(cardBg)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.6)
                            )
                        }
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 12)
                        .animation(.spring(response: 0.36, dampingFraction: 0.82).delay(0.05), value: appeared)

                        // Wallet Card
                        HStack(spacing: 12) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color.primary.opacity(0.08))
                                    .frame(width: 44, height: 44)
                                Image("gllit_symbol")
                                    .resizable()
                                    .renderingMode(.template)
                                    .scaledToFit()
                                    .frame(width: 20, height: 20)
                                    .foregroundStyle(.primary)
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(walletName)
                                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                    Text("W5")
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.green.opacity(0.16))
                                        .foregroundStyle(.green)
                                        .clipShape(Capsule())
                                }
                                Text(shortAddress)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 2) {
                                Text(String(format: "%.2f TON", tonBalance))
                                    .font(.system(.subheadline, design: .rounded, weight: .bold).monospacedDigit())
                                Text("TON Mainnet")
                                    .font(.system(size: 10, weight: .medium, design: .rounded))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(14)
                        .background(cardBg)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.6)
                        )
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 14)
                        .animation(.spring(response: 0.36, dampingFraction: 0.82).delay(0.09), value: appeared)

                        // Permissions Card
                        VStack(alignment: .leading, spacing: 12) {
                            Text("РАЗРЕШЕНИЯ")
                                .font(.system(.caption2, design: .rounded, weight: .bold))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 4)

                            VStack(spacing: 12) {
                                permissionRow(
                                    icon: "eye.fill",
                                    color: .blue,
                                    text: "Просмотр адреса и баланса"
                                )
                                permissionRow(
                                    icon: "signature",
                                    color: .purple,
                                    text: "Запрос подписи транзакций"
                                )
                                if hasTonProof {
                                    permissionRow(
                                        icon: "checkmark.seal.fill",
                                        color: .green,
                                        text: "Подпись входа (ton_proof)"
                                    )
                                }
                            }
                            .padding(14)
                            .background(cardBg)
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.6)
                            )
                        }
                        .opacity(appeared ? 1 : 0)
                        .offset(y: appeared ? 0 : 16)
                        .animation(.spring(response: 0.36, dampingFraction: 0.82).delay(0.13), value: appeared)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                }

                // Bottom CTA
                VStack(spacing: 8) {
                    Button {
                        if hapticsEnabled {
                            UINotificationFeedbackGenerator().notificationOccurred(.success)
                        }
                        onApprove()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "bolt.shield.fill")
                                .font(.system(size: 16, weight: .semibold))
                            Text("Подключить кошелёк")
                                .font(.system(.headline, design: .rounded))
                        }
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                    }
                    .buttonStyle(LiquidGlassPillButtonStyle(prominent: true))

                    Button("Отмена") {
                        onCancel()
                    }
                    .font(.system(.subheadline, design: .rounded, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 6)
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 14)
                .background(.ultraThinMaterial)
            }
        }
        .presentationDetents([.fraction(0.76), .large])
        .presentationDragIndicator(.visible)
        .onAppear {
            appeared = true
            beamPhase = true
        }
    }

    @ViewBuilder
    private var dAppBadgeView: some View {
        if let asset = knownLogoAsset {
            Image(asset)
                .resizable()
                .scaledToFill()
                .frame(width: 68, height: 68)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.8)
                )
                .shadow(color: .black.opacity(0.22), radius: 12, y: 6)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [.blue, .indigo],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 68, height: 68)
                Text(String(cleanDAppTitle.prefix(1)).uppercased())
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }
            .shadow(color: .blue.opacity(0.30), radius: 12, y: 6)
        }
    }

    private func permissionRow(icon: String, color: Color, text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 28, height: 28)
                .background(color.opacity(0.14))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            Text(text)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(.primary)
            Spacer()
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

    private var screenBg: Color {
        colorScheme == .dark ? Color(red: 0.03, green: 0.03, blue: 0.05) : Color(.systemGroupedBackground)
    }

    private var cardBg: Color {
        colorScheme == .dark ? Color.white.opacity(0.06) : Color.white.opacity(0.88)
    }

    var body: some View {
        ZStack {
            screenBg.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Spacer()
                    Button {
                        onReject()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 30, height: 30)
                            .background(Color.primary.opacity(0.08))
                            .clipShape(Circle())
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        ZStack {
                            Circle()
                                .fill(Color.blue.opacity(0.14))
                                .frame(width: 72, height: 72)
                            Image(systemName: "signature")
                                .font(.system(size: 32, weight: .semibold))
                                .foregroundStyle(.blue)
                        }
                        .scaleEffect(appeared ? 1.0 : 0.75)
                        .animation(.spring(response: 0.34, dampingFraction: 0.75), value: appeared)

                        VStack(spacing: 4) {
                            Text("Подтвердить транзакцию")
                                .font(.system(size: 22, weight: .bold, design: .rounded))
                            Text("Запрос от \(dAppName) · W5")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(messages) { msg in
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(String(format: "%.4f TON", Double(msg.amountNanotons) / 1_000_000_000.0))
                                            .font(.system(.headline, design: .rounded, weight: .bold).monospacedDigit())
                                        Spacer()
                                        if msg.payloadBase64 != nil {
                                            Text("Payload")
                                                .font(.caption2.weight(.semibold))
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(Color.blue.opacity(0.14))
                                                .foregroundStyle(.blue)
                                                .clipShape(Capsule())
                                        }
                                    }
                                    Text(msg.address)
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(14)
                                .background(cardBg)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.6)
                                )
                            }
                        }

                        if let errorText {
                            Text(errorText)
                                .font(.caption)
                                .foregroundStyle(.red)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                }

                VStack(spacing: 8) {
                    Button {
                        if hapticsEnabled {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        }
                        onApprove()
                    } label: {
                        HStack(spacing: 8) {
                            if isSending {
                                ProgressView()
                                    .tint(.primary)
                            }
                            Text(isSending ? "Отправка в TON Mainnet..." : "Подписать и отправить")
                        }
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                    }
                    .disabled(isSending)
                    .buttonStyle(LiquidGlassPillButtonStyle(prominent: true))

                    Button("Отклонить") {
                        onReject()
                    }
                    .font(.system(.subheadline, design: .rounded, weight: .medium))
                    .foregroundStyle(.red)
                    .padding(.vertical, 6)
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 14)
                .background(.ultraThinMaterial)
            }
        }
        .presentationDetents([.fraction(0.72), .large])
        .presentationDragIndicator(.visible)
        .onAppear { appeared = true }
    }
}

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
    @State private var pulse = false
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    private var screenBg: Color {
        colorScheme == .dark ? Color.black : Color(.systemGroupedBackground)
    }

    private var cardBg: Color {
        colorScheme == .dark ? Color(white: 0.09) : Color.white
    }

    private var domainText: String {
        URL(string: dAppURL)?.host ?? dAppURL
    }

    private var shortAddress: String {
        guard walletAddress.count > 14 else { return walletAddress }
        return "\(walletAddress.prefix(6))...\(walletAddress.suffix(6))"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    // Animated Connection Bridge Header
                    HStack(spacing: 16) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(Color.blue.opacity(colorScheme == .dark ? 0.22 : 0.12))
                                .frame(width: 66, height: 66)
                            Image(systemName: "globe")
                                .font(.system(size: 28, weight: .semibold))
                                .foregroundStyle(.blue)
                        }
                        .scaleEffect(appeared ? 1.0 : 0.75)

                        HStack(spacing: 5) {
                            ForEach(0..<3, id: \.self) { idx in
                                Circle()
                                    .fill(Color.green)
                                    .frame(width: 6, height: 6)
                                    .opacity(pulse ? 1.0 : 0.25)
                                    .scaleEffect(pulse ? 1.15 : 0.8)
                                    .animation(
                                        .easeInOut(duration: 0.65)
                                            .repeatForever(autoreverses: true)
                                            .delay(Double(idx) * 0.18),
                                        value: pulse
                                    )
                            }
                        }

                        ZStack {
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(colorScheme == .dark ? Color(white: 0.14) : Color.black.opacity(0.06))
                                .frame(width: 66, height: 66)
                            Image("gllit_symbol")
                                .resizable()
                                .renderingMode(.template)
                                .scaledToFit()
                                .foregroundStyle(.primary)
                                .frame(width: 34, height: 34)
                        }
                        .scaleEffect(appeared ? 1.0 : 0.75)
                    }
                    .padding(.top, 14)
                    .animation(.spring(response: 0.36, dampingFraction: 0.75), value: appeared)

                    // Title & Verified Domain Pill
                    VStack(spacing: 8) {
                        Text("Подключить \(dAppName)?")
                            .font(.system(.title2, design: .rounded, weight: .bold))
                            .multilineTextAlignment(.center)

                        HStack(spacing: 6) {
                            Image(systemName: "lock.shield.fill")
                                .font(.caption)
                                .foregroundStyle(.green)
                            Text(domainText)
                                .font(.system(size: 13, weight: .medium, design: .rounded))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(cardBg)
                        .clipShape(Capsule())
                    }
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 10)
                    .animation(.spring(response: 0.34, dampingFraction: 0.82).delay(0.04), value: appeared)

                    // Wallet Card
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(Color.primary.opacity(0.08))
                                .frame(width: 42, height: 42)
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

                        Text(String(format: "%.2f TON", tonBalance))
                            .font(.system(.subheadline, design: .rounded, weight: .semibold).monospacedDigit())
                            .foregroundStyle(.primary)
                    }
                    .padding(14)
                    .background(cardBg)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 12)
                    .animation(.spring(response: 0.34, dampingFraction: 0.82).delay(0.08), value: appeared)

                    // Permissions List
                    VStack(alignment: .leading, spacing: 12) {
                        Text("РАЗРЕШЕНИЯ")
                            .font(.system(.caption2, design: .rounded, weight: .bold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 4)

                        VStack(spacing: 12) {
                            permissionRow(
                                icon: "eye.fill",
                                color: .blue,
                                text: "Просмотр адреса и баланса кошелька"
                            )
                            permissionRow(
                                icon: "signature",
                                color: .purple,
                                text: "Запрос подтверждения транзакций"
                            )
                            if hasTonProof {
                                permissionRow(
                                    icon: "checkmark.seal.fill",
                                    color: .green,
                                    text: "Подтверждение владения (ton_proof)"
                                )
                            }
                        }
                        .padding(14)
                        .background(cardBg)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .opacity(appeared ? 1 : 0)
                    .offset(y: appeared ? 0 : 14)
                    .animation(.spring(response: 0.34, dampingFraction: 0.82).delay(0.12), value: appeared)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    Button {
                        if hapticsEnabled {
                            UINotificationFeedbackGenerator().notificationOccurred(.success)
                        }
                        onApprove()
                    } label: {
                        Text("Подключить кошелёк")
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(colorScheme == .dark ? .black : .white)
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
                .padding(.bottom, 12)
                .background(.ultraThinMaterial)
            }
            .background(screenBg.ignoresSafeArea())
            .navigationTitle("TON Connect")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                appeared = true
                pulse = true
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func permissionRow(icon: String, color: Color, text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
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
        colorScheme == .dark ? Color.black : Color(.systemGroupedBackground)
    }

    private var cardBg: Color {
        colorScheme == .dark ? Color(white: 0.09) : Color.white
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    ZStack {
                        Circle()
                            .fill(Color.blue.opacity(0.14))
                            .frame(width: 72, height: 72)
                        Image(systemName: "signature")
                            .font(.system(size: 32, weight: .semibold))
                            .foregroundStyle(.blue)
                    }
                    .padding(.top, 14)
                    .scaleEffect(appeared ? 1.0 : 0.78)
                    .animation(.spring(response: 0.34, dampingFraction: 0.75), value: appeared)

                    VStack(spacing: 4) {
                        Text("Подтвердить транзакцию")
                            .font(.system(.title2, design: .rounded, weight: .bold))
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
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    Button {
                        if hapticsEnabled {
                            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        }
                        onApprove()
                    } label: {
                        HStack(spacing: 8) {
                            if isSending {
                                ProgressView()
                                    .tint(colorScheme == .dark ? .black : .white)
                            }
                            Text(isSending ? "Отправка в TON Mainnet..." : "Подписать и отправить")
                        }
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(colorScheme == .dark ? .black : .white)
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
                .padding(.bottom, 12)
                .background(.ultraThinMaterial)
            }
            .background(screenBg.ignoresSafeArea())
            .navigationTitle("dApp Запрос")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { appeared = true }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

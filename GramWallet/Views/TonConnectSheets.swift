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

    var body: some View {
        NavigationStack {
            List {
                // Hero header inside List
                Section {
                    VStack(spacing: 14) {
                        HStack(spacing: 16) {
                            dAppBadgeView
                                .scaleEffect(appeared ? 1.0 : 0.72)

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
                                            .strokeBorder(Color.white.opacity(0.2), lineWidth: 0.7)
                                    )
                                Image("gllit_symbol")
                                    .resizable()
                                    .renderingMode(.template)
                                    .scaledToFit()
                                    .foregroundStyle(.white)
                                    .frame(width: 28, height: 28)
                            }
                            .scaleEffect(appeared ? 1.0 : 0.72)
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
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .listRowBackground(Color.clear)
                }

                // Wallet section (native iOS inset-grouped)
                Section("Кошелёк") {
                    HStack(spacing: 12) {
                        Image(systemName: "wallet.pass.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(Color.blue.gradient)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(walletName)
                                    .font(.subheadline.weight(.semibold))
                                Text("W5")
                                    .font(.caption2.weight(.bold).monospaced())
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
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }

                // Permissions section (native iOS inset-grouped)
                Section("Разрешения") {
                    Label {
                        Text("Просмотр адреса и баланса")
                            .font(.subheadline)
                    } icon: {
                        Image(systemName: "eye.fill")
                            .foregroundStyle(.blue)
                    }

                    Label {
                        Text("Запрос подписи транзакций")
                            .font(.subheadline)
                    } icon: {
                        Image(systemName: "signature")
                            .foregroundStyle(.purple)
                    }

                    if hasTonProof {
                        Label {
                            Text("Подтверждение входа (ton_proof)")
                                .font(.subheadline)
                        } icon: {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundStyle(.green)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    Button {
                        guard !isConnectedAnim else { return }
                        if hapticsEnabled {
                            UINotificationFeedbackGenerator().notificationOccurred(.success)
                        }
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                            isConnectedAnim = true
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                            onApprove()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: isConnectedAnim ? "checkmark.circle.fill" : "link")
                            Text(isConnectedAnim ? "Подключено!" : "Подключить кошелёк")
                                .font(.headline)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .tint(isConnectedAnim ? .green : .blue)
                    .disabled(isConnectedAnim)
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 14)
                .background(.ultraThinMaterial)
            }
            .navigationTitle("TON Connect")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { onCancel() }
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

    @State private var appeared = false
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 10) {
                        Image(systemName: "signature")
                            .font(.system(size: 36, weight: .semibold))
                            .foregroundStyle(.blue)
                            .scaleEffect(appeared ? 1.0 : 0.75)
                            .animation(.spring(response: 0.34, dampingFraction: 0.75), value: appeared)

                        Text("Подтвердить транзакцию")
                            .font(.system(.title3, design: .rounded, weight: .bold))
                        Text("Запрос от \(dAppName) · W5")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .listRowBackground(Color.clear)
                }

                Section("Детали") {
                    ForEach(messages) { msg in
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
                        .padding(.vertical, 4)
                    }
                }

                if let errorText {
                    Section {
                        Text(errorText)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .safeAreaInset(edge: .bottom) {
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
                                    .tint(.white)
                            }
                            Text(isSending ? "Отправка в TON Mainnet..." : "Подписать и отправить")
                                .font(.headline)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .tint(.blue)
                    .disabled(isSending)
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                .padding(.bottom, 14)
                .background(.ultraThinMaterial)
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

import SwiftUI
import CoreImage.CIFilterBuiltins

struct ReceiveView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var copied = false
    @State private var appeared = false
    @State private var qrPop: CGFloat = 1.0
    @State private var scanlineOffset: CGFloat = -105
    @State private var sparkleTrigger = 0

    private let context = CIContext()
    private let filter = CIFilter.qrCodeGenerator()

    private var screenBg: Color {
        colorScheme == .dark ? .black : Color(.systemGroupedBackground)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                screenBg.ignoresSafeArea()

                // Ambient glow behind glass card
                RadialGradient(
                    colors: [
                        Color.blue.opacity(colorScheme == .dark ? 0.18 : 0.08),
                        Color.cyan.opacity(colorScheme == .dark ? 0.08 : 0.04),
                        Color.clear
                    ],
                    center: .top,
                    startRadius: 20,
                    endRadius: 380
                )
                .ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        // Frosted Glass QR Card
                        VStack(spacing: 18) {
                            HStack(spacing: 8) {
                                Image("gllit_symbol")
                                    .resizable()
                                    .renderingMode(.template)
                                    .scaledToFit()
                                    .foregroundStyle(.primary)
                                    .frame(width: 22, height: 22)
                                Text(viewModel.activeWalletName)
                                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                                    .foregroundStyle(.primary)
                                Spacer()
                                Text(viewModel.walletVersion.shortBadge)
                                    .font(.caption2.weight(.bold).monospaced())
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(Color.green.opacity(0.16))
                                    .foregroundStyle(.green)
                                    .clipShape(Capsule())
                            }

                            ZStack {
                                if let qrImage = generateQRCode(from: viewModel.friendlyAddress) {
                                    Image(uiImage: qrImage)
                                        .interpolation(.none)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 210, height: 210)
                                        .padding(14)
                                        .background(Color.white)
                                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                                        .overlay(
                                            // Animated holographic scanline sweep
                                            Rectangle()
                                                .fill(
                                                    LinearGradient(
                                                        colors: [.clear, Color.blue.opacity(0.22), .clear],
                                                        startPoint: .top,
                                                        endPoint: .bottom
                                                    )
                                                )
                                                .frame(height: 28)
                                                .offset(y: scanlineOffset)
                                                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                                        )
                                }

                                SparkleBurstView(trigger: sparkleTrigger)
                            }
                            .scaleEffect(qrPop)
                            .onTapGesture {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.55)) {
                                    qrPop = 1.06
                                }
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                                    withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) {
                                        qrPop = 1.0
                                    }
                                }
                            }

                            Text(viewModel.friendlyAddress)
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .textSelection(.enabled)
                                .padding(.horizontal, 8)
                        }
                        .padding(22)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 28, style: .continuous)
                                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.16 : 0.72), lineWidth: 0.8)
                        )
                        .scaleEffect(appeared ? 1.0 : 0.94)
                        .opacity(appeared ? 1.0 : 0.0)

                        Text("Отправляйте только TON и токены (GRAM, USDT, NOT) в сети TON Mainnet на этот адрес.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)

                        // True Glass Capsule Action Buttons
                        VStack(spacing: 12) {
                            Button {
                                UIPasteboard.general.string = viewModel.friendlyAddress
                                sparkleTrigger += 1
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.72)) {
                                    copied = true
                                }
                                UINotificationFeedbackGenerator().notificationOccurred(.success)
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                                    withAnimation(.easeOut(duration: 0.2)) {
                                        copied = false
                                    }
                                }
                            } label: {
                                Label(
                                    copied ? "Адрес скопирован!" : "Скопировать адрес",
                                    systemImage: copied ? "checkmark.circle.fill" : "doc.on.doc"
                                )
                                .font(.system(.headline, design: .rounded))
                                .foregroundStyle(copied ? .green : .primary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 54)
                            }
                            .buttonStyle(TrueGlassCapsuleButtonStyle(tint: copied ? .green : .blue))

                            ShareLink(item: viewModel.friendlyAddress) {
                                Label("Поделиться адресом", systemImage: "square.and.arrow.up")
                                    .font(.system(.headline, design: .rounded))
                                    .foregroundStyle(.primary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 52)
                            }
                            .buttonStyle(TrueGlassCapsuleButtonStyle())
                        }
                        .offset(y: appeared ? 0 : 14)
                        .opacity(appeared ? 1.0 : 0.0)
                    }
                    .padding(20)
                }
            }
            .navigationTitle("Получить")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Готово") { dismiss() }
                }
            }
            .onAppear {
                withAnimation(.spring(response: 0.42, dampingFraction: 0.80)) {
                    appeared = true
                }
                withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
                    scanlineOffset = 105
                }
            }
        }
    }

    private func generateQRCode(from string: String) -> UIImage? {
        filter.message = Data(string.utf8)
        guard let outputImage = filter.outputImage else { return nil }
        let scaled = outputImage.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        guard let cgimg = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgimg)
    }
}

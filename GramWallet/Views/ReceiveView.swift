import SwiftUI
import CoreImage.CIFilterBuiltins

struct ReceiveView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var copied = false

    private let context = CIContext()
    private let filter = CIFilter.qrCodeGenerator()

    private var screenBg: Color {
        colorScheme == .dark ? .black : Color(.systemGroupedBackground)
    }

    private var cardBg: Color {
        colorScheme == .dark ? Color(white: 0.08) : .white
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 22) {
                Spacer()

                VStack(spacing: 18) {
                    HStack(spacing: 10) {
                        Image("gllit_symbol")
                            .resizable()
                            .renderingMode(.template)
                            .scaledToFit()
                            .frame(width: 24, height: 24)
                            .foregroundStyle(.primary)
                        Text(viewModel.activeWalletName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        Spacer()
                        Text("TON Mainnet")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.primary.opacity(0.06))
                            .clipShape(Capsule())
                    }

                    ZStack {
                        if let qrImage = generateQRCode(from: viewModel.friendlyAddress) {
                            Image(uiImage: qrImage)
                                .interpolation(.none)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 204, height: 204)
                                .padding(12)
                                .background(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }

                        QRCornerBrackets()
                            .stroke(Color.primary.opacity(0.35), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                            .frame(width: 238, height: 238)
                    }

                    Text(viewModel.friendlyAddress)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 6)
                }
                .padding(22)
                .background(cardBg)
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.5 : 0.06), radius: 18, y: 8)
                .padding(.horizontal, 24)

                Text("Отправляйте только TON и токены (GRAM, USDT, NOT) в сети TON Mainnet на этот адрес.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)

                Button {
                    UIPasteboard.general.string = viewModel.friendlyAddress
                    copied = true
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        copied = false
                    }
                } label: {
                    Label(copied ? "Адрес скопирован!" : "Скопировать адрес", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .font(.headline)
                        .foregroundStyle(colorScheme == .dark ? .black : .white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                }
                .buttonStyle(LiquidGlassPillButtonStyle(prominent: true))
                .padding(.horizontal, 24)

                Spacer()
            }
            .background(screenBg.ignoresSafeArea())
            .navigationTitle("Получить")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Готово") { dismiss() }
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

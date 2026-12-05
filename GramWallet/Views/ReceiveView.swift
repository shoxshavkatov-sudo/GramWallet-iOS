import SwiftUI
import CoreImage.CIFilterBuiltins

struct ReceiveView: View {
    @EnvironmentObject var viewModel: WalletViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    private let context = CIContext()
    private let filter = CIFilter.qrCodeGenerator()

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                Circle()
                    .fill(Color.white.opacity(0.07))
                    .frame(width: 260, height: 260)
                    .blur(radius: 70)
                    .offset(y: -80)

                VStack(spacing: 24) {
                    Spacer()

                    VStack(spacing: 16) {
                        HStack(spacing: 8) {
                            Image("gllit_logo")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 24, height: 24)
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            Text(viewModel.activeWalletName)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                        }

                        if let qrImage = generateQRCode(from: viewModel.friendlyAddress) {
                            Image(uiImage: qrImage)
                                .interpolation(.none)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 210, height: 210)
                                .padding(14)
                                .background(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        }

                        Text(viewModel.friendlyAddress)
                            .font(.caption.monospaced())
                            .foregroundStyle(Color.white.opacity(0.75))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 8)
                    }
                    .padding(22)
                    .liquidGlassCard(cornerRadius: 28)
                    .padding(.horizontal, 24)

                    Text("Отправляйте только TON и токены (GRAM / Jettons) в сети TON Mainnet на этот адрес.")
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.5))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)

                    Button {
                        UIPasteboard.general.string = viewModel.friendlyAddress
                        copied = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            copied = false
                        }
                    } label: {
                        Label(copied ? "Адрес скопирован!" : "Скопировать адрес", systemImage: copied ? "checkmark" : "doc.on.doc")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .foregroundStyle(.black)
                    }
                    .buttonStyle(LiquidGlassPillButtonStyle(prominent: true))
                    .padding(.horizontal, 24)

                    Spacer()
                }
            }
            .navigationTitle("Получить")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Готово") { dismiss() }
                        .foregroundStyle(.white)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func generateQRCode(from string: String) -> UIImage? {
        filter.message = Data(string.utf8)
        guard let outputImage = filter.outputImage else { return nil }
        let scaled = outputImage.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        guard let cgimg = context.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgimg)
    }
}

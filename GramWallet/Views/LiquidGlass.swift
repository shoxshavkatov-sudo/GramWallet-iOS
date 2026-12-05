import SwiftUI
import UIKit
import CoreImage.CIFilterBuiltins

/// Real Apple UIKit UIVisualEffectView blur adapting automatically to Light / Dark theme.
struct AppleSystemBlur: UIViewRepresentable {
    @Environment(\.colorScheme) private var colorScheme

    func makeUIView(context: Context) -> UIVisualEffectView {
        UIVisualEffectView(effect: UIBlurEffect(style: blurStyle))
    }

    func updateUIView(_ uiView: UIVisualEffectView, context: Context) {
        uiView.effect = UIBlurEffect(style: blurStyle)
    }

    private var blurStyle: UIBlurEffect.Style {
        colorScheme == .dark ? .systemUltraThinMaterialDark : .systemUltraThinMaterialLight
    }
}

/// Native-feeling iOS pill button.
struct LiquidGlassPillButtonStyle: ButtonStyle {
    var prominent: Bool = false
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    func makeBody(configuration: Configuration) -> some View {
        let isDark = colorScheme == .dark
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .opacity(configuration.isPressed ? 0.85 : 1.0)
            .background {
                if prominent {
                    Capsule()
                        .fill(isDark ? Color.white : Color.black)
                } else {
                    Capsule()
                        .fill(isDark ? Color(white: 0.14) : Color(.systemGray5))
                }
            }
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed && hapticsEnabled {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                }
            }
    }
}

/// 3D Flippable Black Card matching the reference video:
/// - Front: pure matte black card with GLLIT logo in bottom-right corner + live balance
/// - Back (tap to flip 180° in 3D): white QR code inside corner brackets + copyable address
struct FlippingBlackWalletCard: View {
    let walletName: String
    let heroBalance: String
    let subBalance: String
    let currencyLabel: String
    let address: String
    let shortAddress: String
    @Binding var hideBalance: Bool
    let onCycleCurrency: () -> Void

    @State private var isFlipped = false
    @State private var dragTilt: CGSize = .zero
    @State private var copied = false
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    private let qrContext = CIContext()
    private let qrFilter = CIFilter.qrCodeGenerator()

    private var flipAngle: Double {
        isFlipped ? 180 : 0
    }

    var body: some View {
        ZStack {
            // Front Face
            frontCard
                .opacity(isFlipped ? 0 : 1)
                .rotation3DEffect(.degrees(flipAngle), axis: (x: 0, y: 1, z: 0), perspective: 0.55)

            // Back Face (QR Code + Corner Brackets)
            backCard
                .opacity(isFlipped ? 1 : 0)
                .rotation3DEffect(.degrees(flipAngle - 180), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
        }
        .frame(height: 214)
        .rotation3DEffect(
            .degrees(Double(-dragTilt.height / 16).clamped(to: -10...10)),
            axis: (x: 1, y: 0, z: 0),
            perspective: 0.65
        )
        .rotation3DEffect(
            .degrees(Double(dragTilt.width / 16).clamped(to: -10...10)),
            axis: (x: 0, y: 1, z: 0),
            perspective: 0.65
        )
        .shadow(color: .black.opacity(0.32), radius: 22, y: 12)
        .onTapGesture {
            if hapticsEnabled {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
            withAnimation(.spring(response: 0.62, dampingFraction: 0.78)) {
                isFlipped.toggle()
            }
        }
        .gesture(
            DragGesture(minimumDistance: 8)
                .onChanged { value in
                    withAnimation(.interactiveSpring(response: 0.2, dampingFraction: 0.75)) {
                        dragTilt = value.translation
                    }
                }
                .onEnded { value in
                    if abs(value.translation.width) > 70 {
                        if hapticsEnabled {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        }
                        withAnimation(.spring(response: 0.62, dampingFraction: 0.78)) {
                            isFlipped.toggle()
                        }
                    }
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.68)) {
                        dragTilt = .zero
                    }
                }
        )
    }

    private var frontCard: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(white: 0.11), Color(white: 0.03), Color.black],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8)
                )

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(walletName.uppercased())
                        .font(.caption.weight(.semibold))
                        .tracking(1.1)
                        .foregroundStyle(Color.white.opacity(0.6))

                    Spacer()

                    Button {
                        onCycleCurrency()
                    } label: {
                        HStack(spacing: 4) {
                            Text(currencyLabel)
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 9, weight: .bold))
                        }
                        .font(.caption2.weight(.semibold).monospaced())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.12))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(heroBalance)
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .contentTransition(.numericText())
                        .blur(radius: hideBalance ? 14 : 0)
                        .animation(.spring(response: 0.35, dampingFraction: 0.78), value: heroBalance)
                        .animation(.spring(response: 0.3, dampingFraction: 0.75), value: hideBalance)

                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                            hideBalance.toggle()
                        }
                    } label: {
                        Image(systemName: hideBalance ? "eye.slash.fill" : "eye.fill")
                            .font(.subheadline)
                            .foregroundStyle(Color.white.opacity(0.55))
                    }
                    .buttonStyle(.plain)
                }

                Text(subBalance)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.white.opacity(0.5))
                    .blur(radius: hideBalance ? 8 : 0)
                    .padding(.top, 4)

                Spacer()

                HStack {
                    Text("Нажмите на карту для QR")
                        .font(.caption2)
                        .foregroundStyle(Color.white.opacity(0.35))

                    Spacer()

                    // GLLIT logo in bottom-right corner (matching the reference video)
                    Image("gllit_logo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 34, height: 34)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            }
            .padding(20)
        }
    }

    private var backCard: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(white: 0.08), Color.black],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8)
                )

            VStack(spacing: 10) {
                Spacer()

                // QR code inside corner brackets (matching 00:02 in the reference video)
                ZStack {
                    if let qr = generateQRCode(from: address) {
                        Image(uiImage: qr)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 112, height: 112)
                            .padding(8)
                            .background(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }

                    QRCornerBrackets()
                        .stroke(Color.white.opacity(0.7), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .frame(width: 142, height: 142)
                }

                Spacer()

                HStack {
                    Image("gllit_logo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 24)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

                    Spacer()

                    Button {
                        UIPasteboard.general.string = address
                        copied = true
                        if hapticsEnabled {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            copied = false
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: copied ? "checkmark" : "doc.on.doc")
                                .font(.caption2)
                            Text(copied ? "Скопировано!" : shortAddress)
                                .font(.caption.monospaced())
                        }
                        .foregroundStyle(copied ? .green : Color.white.opacity(0.85))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(18)
        }
    }

    private func generateQRCode(from string: String) -> UIImage? {
        qrFilter.message = Data(string.utf8)
        guard let outputImage = qrFilter.outputImage else { return nil }
        let scaled = outputImage.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        guard let cgimg = qrContext.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgimg)
    }
}

/// Four corner brackets around the QR code (matching the video).
struct QRCornerBrackets: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let len: CGFloat = 16
        let r: CGFloat = 6

        // Top-left
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + len))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        path.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + len, y: rect.minY))

        // Top-right
        path.move(to: CGPoint(x: rect.maxX - len, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + r), control: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + len))

        // Bottom-left
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY - len))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - r))
        path.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.maxY), control: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + len, y: rect.maxY))

        // Bottom-right
        path.move(to: CGPoint(x: rect.maxX - len, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY - r), control: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - len))

        return path
    }
}

/// Prismatic 3D Crystal / Diamond shape for the wallet creation reveal (00:05–00:06 in reference video).
struct FacetedDiamondShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let w = rect.width
        let h = rect.height
        p.move(to: CGPoint(x: w * 0.22, y: h * 0.14))
        p.addLine(to: CGPoint(x: w * 0.78, y: h * 0.14))
        p.addLine(to: CGPoint(x: w * 0.98, y: h * 0.42))
        p.addLine(to: CGPoint(x: w * 0.50, y: h * 0.96))
        p.addLine(to: CGPoint(x: w * 0.02, y: h * 0.42))
        p.closeSubpath()
        return p
    }
}

/// 3D Faceted Diamond + Black Card reveal animation shown when creating a wallet.
struct WalletRevealOverlay: View {
    let walletName: String
    let address: String
    let onFinish: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var stage = 0 // 0: diamond zoom, 1: card flip reveal

    var body: some View {
        let isDark = colorScheme == .dark
        ZStack {
            (isDark ? Color.black : Color(white: 0.12))
                .opacity(0.96)
                .ignoresSafeArea()

            VStack(spacing: 28) {
                Spacer()

                ZStack {
                    // Black Card beneath
                    VStack(alignment: .leading, spacing: 18) {
                        HStack {
                            Text(walletName.uppercased())
                                .font(.caption.weight(.bold))
                                .tracking(1.1)
                                .foregroundStyle(.white.opacity(0.7))
                            Spacer()
                            Text("TON v4R2")
                                .font(.caption2.weight(.semibold).monospaced())
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        Spacer()
                        HStack {
                            Text(address)
                                .font(.caption.monospaced())
                                .foregroundStyle(.white.opacity(0.7))
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer()
                            Image("gllit_logo")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 34, height: 34)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                    .padding(22)
                    .frame(height: 210)
                    .background(
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(LinearGradient(colors: [Color(white: 0.11), .black], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(0.18), lineWidth: 1))
                            .shadow(color: .black.opacity(0.6), radius: 28, y: 14)
                    )
                    .padding(.horizontal, 24)
                    .rotation3DEffect(.degrees(stage >= 1 ? 0 : -55), axis: (x: 0.2, y: 1, z: 0), perspective: 0.55)
                    .scaleEffect(stage >= 1 ? 1.0 : 0.78)
                    .opacity(stage >= 1 ? 1.0 : 0.4)

                    // 3D Iridescent Dark Diamond popping out & rotating
                    FacetedDiamondShape()
                        .fill(
                            AngularGradient(
                                colors: [
                                    Color(white: 0.15),
                                    Color.cyan.opacity(0.45),
                                    Color.purple.opacity(0.4),
                                    Color(white: 0.85),
                                    Color(white: 0.12),
                                    Color(white: 0.15)
                                ],
                                center: .center
                            )
                        )
                        .overlay(
                            FacetedDiamondShape()
                                .stroke(Color.white.opacity(0.45), lineWidth: 1.2)
                        )
                        .frame(width: 170, height: 150)
                        .shadow(color: .white.opacity(0.22), radius: 24)
                        .rotation3DEffect(.degrees(stage == 0 ? -35 : 25), axis: (x: 0.2, y: 1, z: 0), perspective: 0.5)
                        .scaleEffect(stage == 0 ? 1.08 : 0.15)
                        .opacity(stage == 0 ? 1.0 : 0.0)
                }

                VStack(spacing: 8) {
                    Text("Кошелёк создан!")
                        .font(.title2.bold())
                        .foregroundStyle(.white)
                    Text("Подключено к TON Mainnet")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.65))
                }

                Spacer()

                Button {
                    onFinish()
                } label: {
                    Text("Открыть баланс")
                        .font(.headline)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(Color.white)
                        .clipShape(Capsule())
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 32)
            }
        }
        .onAppear {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) {
                withAnimation(.spring(response: 0.7, dampingFraction: 0.72)) {
                    stage = 1
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                onFinish()
            }
        }
    }
}

/// Sparkle burst animation overlay when tapping the GLLIT logo.
struct SparkleBurstView: View {
    let trigger: Int
    @State private var animate = false

    var body: some View {
        ZStack {
            ForEach(0..<8, id: \.self) { i in
                let angle = Double(i) * (.pi / 4.0)
                Image(systemName: "sparkle")
                    .font(.system(size: i % 2 == 0 ? 11 : 8, weight: .bold))
                    .foregroundStyle(.primary)
                    .offset(
                        x: animate ? CGFloat(cos(angle)) * 28 : 0,
                        y: animate ? CGFloat(sin(angle)) * 28 : 0
                    )
                    .scaleEffect(animate ? 0.2 : 1.0)
                    .opacity(animate ? 0.0 : 0.9)
            }
        }
        .allowsHitTesting(false)
        .onChange(of: trigger) { _, _ in
            animate = false
            withAnimation(.easeOut(duration: 0.55)) {
                animate = true
            }
        }
    }
}

private extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}

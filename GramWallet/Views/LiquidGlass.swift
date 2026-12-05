import SwiftUI
import UIKit
import SceneKit
import CoreImage.CIFilterBuiltins

/// Crisp vector GLLIT 2-sparkle logo (zero square box, optional gentle twinkle animation).
struct GLLITSparkleLogo: View {
    var size: CGFloat = 28
    var color: Color = .primary
    var animated: Bool = true

    @State private var pulse = false

    var body: some View {
        ZStack {
            FourPointStar()
                .fill(color)
                .frame(width: size * 0.72, height: size * 0.72)
                .offset(x: size * 0.12, y: -size * 0.08)
                .scaleEffect(animated && pulse ? 1.08 : 1.0)

            FourPointStar()
                .fill(color.opacity(0.88))
                .frame(width: size * 0.38, height: size * 0.38)
                .offset(x: -size * 0.24, y: size * 0.20)
                .scaleEffect(animated && pulse ? 0.90 : 1.0)
        }
        .frame(width: size, height: size)
        .onAppear {
            guard animated else { return }
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

struct FourPointStar: Shape {
    func path(in rect: CGRect) -> Path {
        let cx = rect.midX
        let cy = rect.midY
        let r = min(rect.width, rect.height) / 2
        let inner = r * 0.26

        var p = Path()
        p.move(to: CGPoint(x: cx, y: cy - r))
        p.addQuadCurve(to: CGPoint(x: cx + r, y: cy), control: CGPoint(x: cx + inner, y: cy - inner))
        p.addQuadCurve(to: CGPoint(x: cx, y: cy + r), control: CGPoint(x: cx + inner, y: cy + inner))
        p.addQuadCurve(to: CGPoint(x: cx - r, y: cy), control: CGPoint(x: cx - inner, y: cy + inner))
        p.addQuadCurve(to: CGPoint(x: cx, y: cy - r), control: CGPoint(x: cx - inner, y: cy - inner))
        p.closeSubpath()
        return p
    }
}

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

/// Matches the native iOS 26 "Готово" clear glass button in the user's screenshot.
struct LiquidGlassPillButtonStyle: ButtonStyle {
    var prominent: Bool = false
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    func makeBody(configuration: Configuration) -> some View {
        let isDark = colorScheme == .dark
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
            .background {
                if prominent {
                    Capsule()
                        .fill(isDark ? Color.white : Color.black)
                        .shadow(color: .black.opacity(0.18), radius: 12, y: 5)
                } else {
                    Capsule()
                        .fill(isDark ? Color.white.opacity(configuration.isPressed ? 0.18 : 0.08) : Color.white.opacity(configuration.isPressed ? 0.95 : 0.72))
                        .background(AppleSystemBlur())
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    isDark ? Color.white.opacity(0.18) : Color.black.opacity(0.06),
                                    lineWidth: 0.6
                                )
                        )
                        .shadow(color: .black.opacity(isDark ? 0.35 : 0.08), radius: 10, y: 3)
                }
            }
            .animation(.spring(response: 0.24, dampingFraction: 0.68), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed && hapticsEnabled {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                }
            }
    }
}

/// Circular glass button matching the exact look of the "Готово" glass pill in the screenshot.
struct LiquidGlassCircleButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    func makeBody(configuration: Configuration) -> some View {
        let isDark = colorScheme == .dark
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1.0)
            .background {
                Circle()
                    .fill(isDark ? Color.white.opacity(configuration.isPressed ? 0.18 : 0.08) : Color.white.opacity(configuration.isPressed ? 0.95 : 0.78))
                    .background(AppleSystemBlur())
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(
                                isDark ? Color.white.opacity(0.20) : Color.black.opacity(0.06),
                                lineWidth: 0.6
                            )
                    )
                    .shadow(color: .black.opacity(isDark ? 0.45 : 0.08), radius: 10, y: 4)
            }
            .animation(.spring(response: 0.24, dampingFraction: 0.65), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed && hapticsEnabled {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                }
            }
    }
}

/// Smooth 3D card flip modifier with clean front/back swap at 90°.
struct CardFlipEffect: ViewModifier, Animatable {
    var angle: Double
    let showBack: Bool

    nonisolated var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func body(content: Content) -> some View {
        let normalized = angle.truncatingRemainder(dividingBy: 360)
        let isBackVisible = normalized >= 90 && normalized < 270
        let shouldShow = showBack ? isBackVisible : !isBackVisible
        return content
            .opacity(shouldShow ? 1 : 0)
            .rotation3DEffect(
                .degrees(showBack ? angle - 180 : angle),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.55
            )
    }
}

/// 3D Flippable Black Card matching the reference video:
/// - Front: pure matte black card with animated GLLIT vector logo in bottom-right + live balance
/// - Back (tap or swipe to flip 180° in 3D): white QR code inside corner brackets + copyable address
struct FlippingBlackWalletCard: View {
    let walletName: String
    let heroBalance: String
    let subBalance: String
    let currencyLabel: String
    let address: String
    let shortAddress: String
    @Binding var hideBalance: Bool
    let onCycleCurrency: () -> Void

    @State private var flipAngle: Double = 0
    @State private var dragTilt: CGSize = .zero
    @State private var copied = false
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    private let qrContext = CIContext()
    private let qrFilter = CIFilter.qrCodeGenerator()

    var body: some View {
        ZStack {
            frontCard
                .modifier(CardFlipEffect(angle: flipAngle, showBack: false))

            backCard
                .modifier(CardFlipEffect(angle: flipAngle, showBack: true))
        }
        .frame(height: 214)
        .rotation3DEffect(
            .degrees(Double(-dragTilt.height / 18).clamped(to: -8...8)),
            axis: (x: 1, y: 0, z: 0),
            perspective: 0.65
        )
        .rotation3DEffect(
            .degrees(Double(dragTilt.width / 18).clamped(to: -8...8)),
            axis: (x: 0, y: 1, z: 0),
            perspective: 0.65
        )
        .shadow(color: .black.opacity(0.28), radius: 22, y: 12)
        .onTapGesture {
            toggleFlip()
        }
        .gesture(
            DragGesture(minimumDistance: 10)
                .onChanged { value in
                    withAnimation(.interactiveSpring(response: 0.2, dampingFraction: 0.75)) {
                        dragTilt = value.translation
                    }
                }
                .onEnded { value in
                    if abs(value.translation.width) > 65 {
                        toggleFlip()
                    }
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.68)) {
                        dragTilt = .zero
                    }
                }
        )
    }

    private func toggleFlip() {
        if hapticsEnabled {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        withAnimation(.spring(response: 0.65, dampingFraction: 0.80)) {
            flipAngle = flipAngle == 0 ? 180 : 0
        }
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

                    GLLITSparkleLogo(size: 30, color: .white, animated: true)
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
                    GLLITSparkleLogo(size: 22, color: .white, animated: false)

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

/// Four corner brackets around the QR code.
struct QRCornerBrackets: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let len: CGFloat = 16
        let r: CGFloat = 6

        path.move(to: CGPoint(x: rect.minX, y: rect.minY + len))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        path.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + len, y: rect.minY))

        path.move(to: CGPoint(x: rect.maxX - len, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + r), control: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + len))

        path.move(to: CGPoint(x: rect.minX, y: rect.maxY - len))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - r))
        path.addQuadCurve(to: CGPoint(x: rect.minX + r, y: rect.maxY), control: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + len, y: rect.maxY))

        path.move(to: CGPoint(x: rect.maxX - len, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - r, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY - r), control: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - len))

        return path
    }
}

/// Real 3D SceneKit rotating dark faceted diamond (matching 00:05–00:06 in reference video).
struct Real3DDiamondView: UIViewRepresentable {
    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = .clear
        view.allowsCameraControl = false
        view.autoenablesDefaultLighting = false

        let scene = SCNScene()
        view.scene = scene

        // Build a brilliant-cut 3D diamond mesh
        let crownRadius: Float = 1.05
        let tableRadius: Float = 0.62
        let crownHeight: Float = 0.34
        let pavilionDepth: Float = -1.05
        let segments = 12

        var vertices: [SCNVector3] = []
        var indices: [Int32] = []

        let tableCenterIdx: Int32 = 0
        vertices.append(SCNVector3(0, crownHeight, 0))
        let tipIdx: Int32 = 1
        vertices.append(SCNVector3(0, pavilionDepth, 0))

        let tableStart: Int32 = 2
        for i in 0..<segments {
            let a = Float(i) * (2 * .pi / Float(segments))
            vertices.append(SCNVector3(cos(a) * tableRadius, crownHeight, sin(a) * tableRadius))
        }
        let girdleStart: Int32 = tableStart + Int32(segments)
        for i in 0..<segments {
            let a = (Float(i) + 0.5) * (2 * .pi / Float(segments))
            vertices.append(SCNVector3(cos(a) * crownRadius, 0, sin(a) * crownRadius))
        }

        for i in 0..<segments {
            let next = (i + 1) % segments
            let t0 = tableStart + Int32(i)
            let t1 = tableStart + Int32(next)
            let g0 = girdleStart + Int32(i)
            let g1 = girdleStart + Int32(next)

            // Table
            indices.append(contentsOf: [tableCenterIdx, t1, t0])
            // Crown facets
            indices.append(contentsOf: [t0, t1, g0])
            indices.append(contentsOf: [t1, g1, g0])
            // Pavilion facets
            indices.append(contentsOf: [g0, g1, tipIdx])
        }

        let source = SCNGeometrySource(vertices: vertices)
        let element = SCNGeometryElement(indices: indices, primitiveType: .triangles)
        let geometry = SCNGeometry(sources: [source], elements: [element])

        let mat = SCNMaterial()
        mat.lightingModel = .physicallyBased
        mat.diffuse.contents = UIColor(white: 0.08, alpha: 1.0)
        mat.metalness.contents = 0.92
        mat.roughness.contents = 0.08
        mat.specular.contents = UIColor.white
        mat.isDoubleSided = true
        geometry.materials = [mat]

        let diamondNode = SCNNode(geometry: geometry)
        diamondNode.eulerAngles = SCNVector3(0.28, 0, 0.12)
        diamondNode.runAction(SCNAction.repeatForever(SCNAction.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 4.0)))
        scene.rootNode.addChildNode(diamondNode)

        // Studio lights for prismatic reflections
        let keyLight = SCNNode()
        keyLight.light = SCNLight()
        keyLight.light?.type = .omni
        keyLight.light?.color = UIColor.cyan
        keyLight.light?.intensity = 1400
        keyLight.position = SCNVector3(3, 4, 4)
        scene.rootNode.addChildNode(keyLight)

        let rimLight = SCNNode()
        rimLight.light = SCNLight()
        rimLight.light?.type = .omni
        rimLight.light?.color = UIColor.systemPurple
        rimLight.light?.intensity = 1200
        rimLight.position = SCNVector3(-4, -2, 3)
        scene.rootNode.addChildNode(rimLight)

        let topLight = SCNNode()
        topLight.light = SCNLight()
        topLight.light?.type = .omni
        topLight.light?.color = UIColor.white
        topLight.light?.intensity = 1800
        topLight.position = SCNVector3(0, 5, 2)
        scene.rootNode.addChildNode(topLight)

        let cameraNode = SCNNode()
        cameraNode.camera = SCNCamera()
        cameraNode.position = SCNVector3(0, 0.1, 3.3)
        scene.rootNode.addChildNode(cameraNode)

        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {}
}

/// 3D SceneKit Diamond + Black Card reveal animation shown when creating a wallet.
struct WalletRevealOverlay: View {
    let walletName: String
    let address: String
    let onFinish: () -> Void

    @State private var showCard = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.94).ignoresSafeArea()

            VStack(spacing: 28) {
                Spacer()

                ZStack {
                    // Black Card underneath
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
                            GLLITSparkleLogo(size: 30, color: .white, animated: true)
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
                    .rotation3DEffect(.degrees(showCard ? 0 : -45), axis: (x: 0.2, y: 1, z: 0), perspective: 0.55)
                    .scaleEffect(showCard ? 1.0 : 0.82)
                    .opacity(showCard ? 1.0 : 0.35)

                    // Real 3D rotating SceneKit diamond above the card
                    Real3DDiamondView()
                        .frame(width: 240, height: 220)
                        .scaleEffect(showCard ? 0.2 : 1.05)
                        .opacity(showCard ? 0.0 : 1.0)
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
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                withAnimation(.spring(response: 0.7, dampingFraction: 0.75)) {
                    showCard = true
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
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

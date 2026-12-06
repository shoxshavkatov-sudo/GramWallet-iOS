import SwiftUI
import UIKit
import SceneKit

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

/// Clean, non-stretching Liquid Glass circular button with crisp specular rim and spring press.
struct StretchyGlassCircleButton: View {
    let icon: String
    var size: CGFloat = 58
    var iconSize: CGFloat = 20
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: iconSize, weight: .semibold, design: .rounded))
                .foregroundStyle(.primary)
                .frame(width: size, height: size)
        }
        .buttonStyle(LiquidGlassCircleButtonStyle(size: size))
    }
}

private struct LiquidGlassCircleButtonStyle: ButtonStyle {
    let size: CGFloat
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    func makeBody(configuration: Configuration) -> some View {
        let isDark = colorScheme == .dark
        configuration.label
            .background {
                ZStack {
                    AppleSystemBlur()
                        .clipShape(Circle())
                        .opacity(0.32)
                    Circle()
                        .fill(isDark ? Color.white.opacity(configuration.isPressed ? 0.12 : 0.03) : Color.white.opacity(configuration.isPressed ? 0.36 : 0.16))
                        .overlay(
                            Circle()
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            Color.white.opacity(isDark ? 0.16 : 0.65),
                                            Color.clear
                                        ],
                                        startPoint: .top,
                                        endPoint: .center
                                    )
                                )
                        )
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    LinearGradient(
                                        stops: [
                                            .init(color: isDark ? .white.opacity(0.35) : .white.opacity(0.95), location: 0.0),
                                            .init(color: isDark ? .white.opacity(0.08) : .black.opacity(0.10), location: 1.0)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 0.9
                                )
                        )
                        .shadow(color: .black.opacity(isDark ? 0.42 : 0.06), radius: 10, y: 4)
                }
            }
            .scaleEffect(configuration.isPressed ? 0.93 : 1.0)
            .animation(.spring(response: 0.26, dampingFraction: 0.72), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed && hapticsEnabled {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                }
            }
    }
}

/// Non-stretching Liquid Glass pill button.
struct LiquidGlassPillButtonStyle: ButtonStyle {
    var prominent: Bool = false
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    func makeBody(configuration: Configuration) -> some View {
        let isDark = colorScheme == .dark
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .background {
                if prominent {
                    ZStack {
                        Capsule()
                            .fill(.ultraThinMaterial)
                            .opacity(0.62)
                        Capsule()
                            .fill((isDark ? Color.white : Color.black).opacity(configuration.isPressed ? 0.22 : 0.12))
                        Capsule()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        .white.opacity(isDark ? 0.42 : 0.85),
                                        .white.opacity(isDark ? 0.10 : 0.18)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 1.0
                            )
                    }
                    .shadow(color: .black.opacity(isDark ? 0.30 : 0.08), radius: 12, y: 5)
                } else {
                    Capsule()
                        .fill(isDark ? Color.white.opacity(configuration.isPressed ? 0.14 : 0.06) : Color.black.opacity(configuration.isPressed ? 0.09 : 0.04))
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [
                                            isDark ? .white.opacity(0.32) : .white.opacity(0.9),
                                            isDark ? .white.opacity(0.08) : .black.opacity(0.10)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 0.85
                                )
                        )
                        .shadow(color: .black.opacity(isDark ? 0.35 : 0.05), radius: 8, y: 3)
                }
            }
            .animation(.spring(response: 0.30, dampingFraction: 0.48), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed && hapticsEnabled {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                }
            }
    }
}

/// Bounded Interactive 3D Front-Only Black Card (never overflows screen edges).
struct FlippingBlackWalletCard: View {
    let walletName: String
    let heroBalance: String
    let subBalance: String
    let currencyLabel: String
    let address: String
    let shortAddress: String
    @Binding var hideBalance: Bool
    let onCycleCurrency: () -> Void

    @State private var dragTilt: CGSize = .zero
    @State private var isDragging = false
    @State private var shimmerPhase = false
    @State private var prismOffset: CGFloat = -1.2
    @State private var spinAngle: Double = 0
    @State private var copied = false
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    var body: some View {
        let dragX = Double(-dragTilt.height / 14).clamped(to: -11...11)
        let dragY = Double(dragTilt.width / 14).clamped(to: -11...11)
        let rotX = isDragging ? dragX : (shimmerPhase ? 2.2 : -2.2)
        let rotY = isDragging ? dragY : (shimmerPhase ? 3.2 : -3.2)
        let sheenX = isDragging
            ? (0.5 + (dragTilt.width / 260).clamped(to: -0.4...0.4))
            : (shimmerPhase ? 0.82 : 0.18)
        let sheenY = isDragging
            ? (0.25 + (dragTilt.height / 260).clamped(to: -0.3...0.3))
            : (shimmerPhase ? 0.48 : 0.16)

        ZStack {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.07, green: 0.08, blue: 0.14),
                                Color(red: 0.04, green: 0.05, blue: 0.08),
                                Color.black
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    // Ambient holographic obsidian-aurora glow
                    .overlay(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(
                                RadialGradient(
                                    colors: [
                                        Color(red: 0.25, green: 0.52, blue: 1.0).opacity(0.28),
                                        Color(red: 0.48, green: 0.24, blue: 0.96).opacity(0.14),
                                        Color(red: 0.06, green: 0.82, blue: 0.92).opacity(0.08),
                                        Color.clear
                                    ],
                                    center: UnitPoint(x: shimmerPhase ? 0.86 : 0.68, y: shimmerPhase ? 0.22 : 0.14),
                                    startRadius: 8,
                                    endRadius: 230
                                )
                            )
                    )
                    // Unique diagonal prism foil sweep
                    .overlay(
                        GeometryReader { geo in
                            LinearGradient(
                                stops: [
                                    .init(color: .clear, location: 0.0),
                                    .init(color: Color.cyan.opacity(0.10), location: 0.35),
                                    .init(color: Color.white.opacity(0.18), location: 0.5),
                                    .init(color: Color.purple.opacity(0.12), location: 0.65),
                                    .init(color: .clear, location: 1.0)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            .frame(width: geo.size.width * 0.75)
                            .offset(x: prismOffset * geo.size.width)
                            .blendMode(.screen)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    )
                    // Dynamic specular sheen
                    .overlay(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(
                                RadialGradient(
                                    colors: [
                                        Color.white.opacity(0.22),
                                        Color.white.opacity(0.05),
                                        Color.clear
                                    ],
                                    center: UnitPoint(x: sheenX, y: sheenY),
                                    startRadius: 10,
                                    endRadius: 240
                                )
                            )
                    )
                    // Subtle geometric watermark
                    .overlay(alignment: .bottomTrailing) {
                        Image("gllit_symbol")
                            .resizable()
                            .renderingMode(.template)
                            .scaledToFit()
                            .foregroundStyle(Color.white.opacity(0.035))
                            .frame(width: 140, height: 140)
                            .offset(x: 24, y: 24)
                            .allowsHitTesting(false)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.40),
                                        Color(red: 0.35, green: 0.65, blue: 1.0).opacity(0.28),
                                        Color.white.opacity(0.08)
                                    ],
                                    startPoint: shimmerPhase ? .topLeading : .bottomLeading,
                                    endPoint: shimmerPhase ? .bottomTrailing : .topTrailing
                                ),
                                lineWidth: 1.1
                            )
                    )

                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 6, height: 6)
                            .shadow(color: .green.opacity(0.8), radius: 4)

                        Text(walletName.uppercased())
                            .font(.caption.weight(.semibold))
                            .tracking(1.1)
                            .foregroundStyle(Color.white.opacity(0.72))

                        Image(systemName: "wave.3.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.45))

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
                            .background(Color.white.opacity(0.14))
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
                        .foregroundStyle(Color.white.opacity(0.52))
                        .blur(radius: hideBalance ? 8 : 0)
                        .padding(.top, 4)

                    Spacer()

                    HStack {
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
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5)
                            .foregroundStyle(copied ? .green : Color.white.opacity(0.88))
                            .background(Color.white.opacity(0.11))
                            .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Image("gllit_symbol")
                            .resizable()
                            .renderingMode(.template)
                            .scaledToFit()
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .offset(x: CGFloat(rotY) * 0.4, y: CGFloat(-rotX) * 0.4)
                    }
                }
                .padding(20)
            }
            .frame(height: 200)
            .shadow(color: .black.opacity(0.36), radius: 20, x: CGFloat(-rotY) * 0.6, y: 12 + CGFloat(rotX) * 0.4)
            .rotation3DEffect(.degrees(rotX), axis: (x: 1, y: 0, z: 0), perspective: 0.65)
            .rotation3DEffect(.degrees(rotY + spinAngle), axis: (x: 0, y: 1, z: 0), perspective: 0.65)
            .onTapGesture(count: 2) {
                if hapticsEnabled {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                }
                withAnimation(.spring(response: 0.75, dampingFraction: 0.68)) {
                    spinAngle += 360
                }
            }
            .gesture(
                DragGesture(minimumDistance: 6)
                    .onChanged { value in
                        isDragging = true
                        withAnimation(.interactiveSpring(response: 0.2, dampingFraction: 0.72)) {
                            dragTilt = value.translation
                        }
                    }
                    .onEnded { _ in
                        isDragging = false
                        withAnimation(.spring(response: 0.55, dampingFraction: 0.62)) {
                            dragTilt = .zero
                        }
                    }
            )
            .onAppear {
                withAnimation(.easeInOut(duration: 4.0).repeatForever(autoreverses: true)) {
                    shimmerPhase = true
                }
                withAnimation(.easeInOut(duration: 3.4).repeatForever(autoreverses: false)) {
                    prismOffset = 1.4
                }
            }
    }
}

/// Four corner brackets around the QR code in ReceiveView.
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

/// Real 3D SceneKit rotating dark faceted diamond.
struct Real3DDiamondView: UIViewRepresentable {
    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = .clear
        view.allowsCameraControl = false
        view.autoenablesDefaultLighting = false

        let scene = SCNScene()
        view.scene = scene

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

            indices.append(contentsOf: [tableCenterIdx, t1, t0])
            indices.append(contentsOf: [t0, t1, g0])
            indices.append(contentsOf: [t1, g1, g0])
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
                    VStack(alignment: .leading, spacing: 18) {
                        HStack {
                            Text(walletName.uppercased())
                                .font(.caption.weight(.bold))
                                .tracking(1.1)
                                .foregroundStyle(.white.opacity(0.7))
                            Spacer()
                            Text("TON W5")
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
                            Image("gllit_symbol")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 30, height: 30)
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

/// Swap "Coming Soon" animated modal with GLLIT logo.
struct SwapComingSoonView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var pulse = false

    var body: some View {
        let isDark = colorScheme == .dark
        NavigationStack {
            ZStack {
                (isDark ? Color.black : Color(.systemGroupedBackground)).ignoresSafeArea()

                VStack(spacing: 24) {
                    Spacer()

                    ZStack {
                        Circle()
                            .stroke(Color.primary.opacity(0.08), lineWidth: 1.5)
                            .frame(width: 148, height: 148)
                            .scaleEffect(pulse ? 1.15 : 0.95)
                            .opacity(pulse ? 0.2 : 0.7)

                        Circle()
                            .stroke(Color.primary.opacity(0.14), lineWidth: 1.5)
                            .frame(width: 112, height: 112)
                            .scaleEffect(pulse ? 1.08 : 0.98)

                        Image("gllit_symbol")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 68, height: 68)
                            .scaleEffect(pulse ? 1.06 : 0.96)
                    }

                    VStack(spacing: 8) {
                        Text("GLLIT Swap")
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)

                        Text("Coming Soon")
                            .font(.system(.title3, design: .rounded, weight: .semibold))
                            .foregroundStyle(.secondary)

                        Text("Мгновенный обмен TON, GRAM, USDT и NOT прямо внутри кошелька.")
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 36)
                            .padding(.top, 4)
                    }

                    Spacer()

                    Button {
                        dismiss()
                    } label: {
                        Text("Понятно")
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(isDark ? .black : .white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                    }
                    .buttonStyle(LiquidGlassPillButtonStyle(prominent: true))
                    .padding(.horizontal, 24)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Swap")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
            .onAppear {
                withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                    pulse = true
                }
            }
        }
    }
}

/// Sparkle burst animation overlay when tapping the GLLIT logo.
struct SparkleBurstView: View {
    let trigger: Int
    @State private var isVisible = false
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
                    .opacity(isVisible ? (animate ? 0.0 : 0.9) : 0.0)
            }
        }
        .allowsHitTesting(false)
        .onChange(of: trigger) { _, _ in
            animate = false
            isVisible = true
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

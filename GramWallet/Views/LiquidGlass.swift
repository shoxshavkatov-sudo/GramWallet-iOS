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

/// Procedurally generated crisp Apple/Revolut Metal card theme per wallet.
struct WalletCardTheme: Sendable {
    let baseColors: [Color]
    let highlightColor: Color
    let borderTint: Color

    static func forWallet(id: UUID, index: Int) -> WalletCardTheme {
        let palettes: [WalletCardTheme] = [
            // 0: Carbon Black Metal
            WalletCardTheme(
                baseColors: [Color(red: 0.05, green: 0.06, blue: 0.08), Color(red: 0.09, green: 0.10, blue: 0.14), Color(red: 0.02, green: 0.02, blue: 0.03)],
                highlightColor: Color(red: 0.35, green: 0.58, blue: 1.0),
                borderTint: Color.white.opacity(0.24)
            ),
            // 1: Midnight Sapphire
            WalletCardTheme(
                baseColors: [Color(red: 0.04, green: 0.09, blue: 0.20), Color(red: 0.07, green: 0.16, blue: 0.34), Color(red: 0.02, green: 0.05, blue: 0.12)],
                highlightColor: Color(red: 0.25, green: 0.72, blue: 1.0),
                borderTint: Color(red: 0.55, green: 0.80, blue: 1.0).opacity(0.28)
            ),
            // 2: Emerald Noir
            WalletCardTheme(
                baseColors: [Color(red: 0.03, green: 0.12, blue: 0.09), Color(red: 0.05, green: 0.22, blue: 0.17), Color(red: 0.02, green: 0.07, blue: 0.05)],
                highlightColor: Color(red: 0.20, green: 0.88, blue: 0.62),
                borderTint: Color(red: 0.45, green: 0.90, blue: 0.72).opacity(0.26)
            ),
            // 3: Royal Plum
            WalletCardTheme(
                baseColors: [Color(red: 0.10, green: 0.05, blue: 0.17), Color(red: 0.18, green: 0.09, blue: 0.28), Color(red: 0.05, green: 0.02, blue: 0.09)],
                highlightColor: Color(red: 0.76, green: 0.42, blue: 1.0),
                borderTint: Color(red: 0.82, green: 0.60, blue: 1.0).opacity(0.26)
            ),
            // 4: Gunmetal Titanium
            WalletCardTheme(
                baseColors: [Color(red: 0.12, green: 0.13, blue: 0.16), Color(red: 0.20, green: 0.22, blue: 0.26), Color(red: 0.07, green: 0.08, blue: 0.10)],
                highlightColor: Color.white,
                borderTint: Color.white.opacity(0.30)
            )
        ]
        let hash = abs(id.uuidString.hashValue)
        let idx = (index == 0) ? 0 : ((hash + index) % palettes.count)
        return palettes[idx]
    }
}

/// 3D Obsidian Black wallet card with static specular depth, currency tap-switch, and GLLIT emblem.
struct FlippingBlackWalletCard: View {
    let walletId: UUID
    let cardIndex: Int
    let walletName: String
    let versionBadge: String
    let heroBalance: String
    let address: String
    let shortAddress: String
    @Binding var hideBalance: Bool
    var onRename: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @State private var copied = false
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true
    @AppStorage("cardDisplayCurrency") private var cardDisplayCurrency = "GRAM"

    private func cycleCurrency() {
        if hapticsEnabled {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
            switch cardDisplayCurrency {
            case "GRAM": cardDisplayCurrency = "TON"
            case "TON": cardDisplayCurrency = "USD"
            default: cardDisplayCurrency = "GRAM"
            }
        }
    }

    var body: some View {
        ZStack {
            // 3D Deep Obsidian Black base
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.12, green: 0.13, blue: 0.16),
                            Color(red: 0.05, green: 0.05, blue: 0.07),
                            Color(red: 0.01, green: 0.01, blue: 0.02)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                // Clean static 3D top bevel highlight
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.11),
                                    Color.white.opacity(0.02),
                                    Color.clear
                                ],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                        .allowsHitTesting(false)
                )
                // Subtle GLLIT watermark
                .overlay(alignment: .bottomTrailing) {
                    Image("gllit_symbol")
                        .resizable()
                        .renderingMode(.template)
                        .scaledToFit()
                        .foregroundStyle(Color.white.opacity(0.045))
                        .frame(width: 124, height: 124)
                        .offset(x: 18, y: 18)
                        .allowsHitTesting(false)
                }
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                // 3D metallic rim
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.32),
                                    Color.white.opacity(0.10),
                                    Color.white.opacity(0.03)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.0
                        )
                )
                .shadow(
                    color: Color.black.opacity(colorScheme == .dark ? 0.65 : 0.24),
                    radius: 16,
                    x: 0,
                    y: 8
                )

            VStack(alignment: .leading, spacing: 0) {
                // Top row: Wallet name + version pill + currency cycle + eye toggle
                HStack(spacing: 8) {
                    Button {
                        onRename?()
                    } label: {
                        HStack(spacing: 5) {
                            Text(walletName)
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            if onRename != nil {
                                Image(systemName: "pencil")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(Color.white.opacity(0.5))
                            }
                        }
                    }
                    .buttonStyle(.plain)

                    if !versionBadge.isEmpty {
                        Text(versionBadge)
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.9))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.white.opacity(0.13), in: Capsule())
                    }

                    Spacer()

                    Button(action: cycleCurrency) {
                        Text(cardDisplayCurrency)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.92))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        if hapticsEnabled {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        }
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                            hideBalance.toggle()
                        }
                    } label: {
                        Image(systemName: hideBalance ? "eye.slash.fill" : "eye.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.85))
                            .contentTransition(.symbolEffect(.replace))
                            .frame(width: 30, height: 30)
                            .background(Color.white.opacity(0.12), in: Circle())
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                // Center: Balance (tap to cycle currency)
                Button(action: cycleCurrency) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Баланс кошелька")
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(Color.white.opacity(0.55))

                        Text(heroBalance)
                            .font(.system(size: 36, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .contentTransition(.numericText())
                            .blur(radius: hideBalance ? 14 : 0)
                            .animation(.spring(response: 0.32, dampingFraction: 0.8), value: heroBalance)
                            .animation(.spring(response: 0.28, dampingFraction: 0.78), value: hideBalance)
                    }
                }
                .buttonStyle(.plain)

                Spacer()

                // Bottom row: Address pill + GLLIT emblem
                HStack {
                    Button {
                        UIPasteboard.general.string = address
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.75)) {
                            copied = true
                        }
                        if hapticsEnabled {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            withAnimation(.easeOut(duration: 0.2)) {
                                copied = false
                            }
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: copied ? "checkmark" : "doc.on.doc")
                                .font(.caption2.weight(.semibold))
                            Text(copied ? "Скопировано!" : shortAddress)
                                .font(.caption.monospaced().weight(.medium))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .foregroundStyle(copied ? .green : Color.white.opacity(0.92))
                        .background(
                            Capsule()
                                .fill(copied ? Color.green.opacity(0.20) : Color.white.opacity(0.12))
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.6)
                        )
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Image("gllit_symbol")
                        .resizable()
                        .renderingMode(.template)
                        .scaledToFit()
                        .foregroundStyle(.white.opacity(0.9))
                        .frame(width: 28, height: 28)
                }
            }
            .padding(20)
        }
        .frame(height: 196)
    }
}

extension View {
    /// Native iOS 26 SDK Liquid Glass card container with clean material fallback on iOS 17-25.
    @ViewBuilder
    func sdkGlassCard(cornerRadius: CGFloat = 22) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, *) {
            self
                .glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            self
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.75)
                )
        }
        #else
        self
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.75)
            )
        #endif
    }
}

/// Stretched-oval iOS 26 Liquid Glass button style for main action buttons.
struct TrueGlassOvalButtonStyle: ButtonStyle {
    var width: CGFloat = 74
    var height: CGFloat = 48
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    func makeBody(configuration: Configuration) -> some View {
        let isDark = colorScheme == .dark
        Group {
            #if compiler(>=6.2)
            if #available(iOS 26, *) {
                configuration.label
                    .frame(width: width, height: height)
                    .glassEffect(.clear.interactive(), in: .capsule)
            } else {
                legacyOval(configuration: configuration, isDark: isDark)
            }
            #else
            legacyOval(configuration: configuration, isDark: isDark)
            #endif
        }
        .scaleEffect(configuration.isPressed ? 0.92 : 1.0)
        .animation(.spring(response: 0.25, dampingFraction: 0.68), value: configuration.isPressed)
        .onChange(of: configuration.isPressed) { _, pressed in
            if pressed && hapticsEnabled {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
        }
    }

    private func legacyOval(configuration: Configuration, isDark: Bool) -> some View {
        configuration.label
            .frame(width: width, height: height)
            .background {
                ZStack {
                    AppleSystemBlur().opacity(0.25)
                    Capsule()
                        .fill(Color.white.opacity(isDark ? (configuration.isPressed ? 0.12 : 0.04) : (configuration.isPressed ? 0.35 : 0.18)))
                    Capsule()
                        .strokeBorder(Color.white.opacity(isDark ? 0.24 : 0.75), lineWidth: 0.8)
                }
            }
            .clipShape(Capsule())
    }
}

/// True iOS 26 Liquid Glass circular button style (matching the bottom toolbar).
struct TrueGlassCircleButtonStyle: ButtonStyle {
    var size: CGFloat = 56
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    func makeBody(configuration: Configuration) -> some View {
        let isDark = colorScheme == .dark
        Group {
            #if compiler(>=6.2)
            if #available(iOS 26, *) {
                configuration.label
                    .frame(width: size, height: size)
                    .contentShape(Circle())
                    .glassEffect(.clear.interactive(), in: .circle)
            } else {
                legacyCircle(configuration: configuration, isDark: isDark)
            }
            #else
            legacyCircle(configuration: configuration, isDark: isDark)
            #endif
        }
        .contentShape(Circle())
        .scaleEffect(configuration.isPressed ? 0.91 : 1.0)
        .animation(.spring(response: 0.25, dampingFraction: 0.68), value: configuration.isPressed)
        .onChange(of: configuration.isPressed) { _, pressed in
            if pressed && hapticsEnabled {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
        }
    }

    private func legacyCircle(configuration: Configuration, isDark: Bool) -> some View {
        configuration.label
            .frame(width: size, height: size)
            .background {
                ZStack {
                    AppleSystemBlur().opacity(0.25)
                    Circle()
                        .fill(Color.white.opacity(isDark ? (configuration.isPressed ? 0.12 : 0.04) : (configuration.isPressed ? 0.35 : 0.18)))
                    Circle()
                        .strokeBorder(Color.white.opacity(isDark ? 0.24 : 0.75), lineWidth: 0.8)
                }
            }
            .clipShape(Circle())
    }
}

/// True iOS 26 Liquid Glass capsule button style (matching the bottom toolbar).
struct TrueGlassCapsuleButtonStyle: ButtonStyle {
    var tint: Color = .clear
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    func makeBody(configuration: Configuration) -> some View {
        let isDark = colorScheme == .dark
        Group {
            #if compiler(>=6.2)
            if #available(iOS 26, *) {
                configuration.label
                    .contentShape(Capsule())
                    .glassEffect(
                        tint == .clear ? .clear.interactive() : .clear.tint(tint).interactive(),
                        in: .capsule
                    )
            } else {
                legacyCapsule(configuration: configuration, isDark: isDark)
            }
            #else
            legacyCapsule(configuration: configuration, isDark: isDark)
            #endif
        }
        .contentShape(Capsule())
        .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
        .transaction { tx in
            // Only animate press scale, never initial layout/width
            if !configuration.isPressed {
                tx.animation = nil
            }
        }
        .onChange(of: configuration.isPressed) { _, pressed in
            if pressed && hapticsEnabled {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
        }
    }

    private func legacyCapsule(configuration: Configuration, isDark: Bool) -> some View {
        configuration.label
            .background {
                ZStack {
                    AppleSystemBlur().opacity(0.28)
                    Capsule()
                        .fill(tint == .clear ? Color.white.opacity(isDark ? 0.06 : 0.22) : tint.opacity(0.20))
                    Capsule()
                        .strokeBorder(Color.white.opacity(isDark ? 0.26 : 0.80), lineWidth: 0.85)
                }
            }
            .clipShape(Capsule())
    }
}

/// Second swipeable card for creating or importing another wallet.
struct AddWalletCarouselCard: View {
    let onCreate: () -> Void
    let onImport: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let isDark = colorScheme == .dark
        ZStack {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(isDark ? Color(white: 0.08) : Color.white.opacity(0.85))
                .overlay(
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .strokeBorder(
                            Color.primary.opacity(isDark ? 0.14 : 0.08),
                            style: StrokeStyle(lineWidth: 1.2, dash: [6, 5])
                        )
                )

            VStack(spacing: 14) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(.primary)

                VStack(spacing: 3) {
                    Text("Добавить кошелёк")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                    Text("Создайте новую карту W5 или импортируйте сид-фразу")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 10) {
                    Button("Создать", action: onCreate)
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(Color.primary.opacity(0.09))
                        .clipShape(Capsule())

                    Button("Импорт", action: onImport)
                        .font(.system(.subheadline, design: .rounded, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 9)
                        .background(Color.primary.opacity(0.05))
                        .clipShape(Capsule())
                }
            }
            .padding(20)
        }
        .frame(height: 200)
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

/// Telegram-style verified checkmark badge.
struct VerifiedBadge: View {
    var body: some View {
        Image(systemName: "checkmark.seal.fill")
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(
                LinearGradient(
                    colors: [Color(red: 0.22, green: 0.62, blue: 1.0), Color.cyan],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
    }
}

extension View {
    /// Liquid Glass specular ring over/around an avatar circle.
    func liquidGlassAvatarRing(lineWidth: CGFloat = 3.5) -> some View {
        self
            .padding(lineWidth)
            .background {
                #if compiler(>=6.2)
                if #available(iOS 26, *) {
                    Circle()
                        .fill(Color.clear)
                        .glassEffect(.clear, in: .circle)
                } else {
                    Circle()
                        .fill(.ultraThinMaterial)
                }
                #else
                Circle()
                    .fill(.ultraThinMaterial)
                #endif
            }
            .overlay(
                Circle()
                    .strokeBorder(
                        LinearGradient(
                            stops: [
                                .init(color: Color.white.opacity(0.90), location: 0.0),
                                .init(color: Color.cyan.opacity(0.35), location: 0.35),
                                .init(color: Color.white.opacity(0.18), location: 0.70),
                                .init(color: Color.white.opacity(0.65), location: 1.0)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.5
                    )
            )
    }
}

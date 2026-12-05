import SwiftUI
import UIKit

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

/// Clean static Apple Wallet Card (pitch-black OLED in Dark Mode, crisp white in Light Mode).
struct StaticWalletCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        let isDark = colorScheme == .dark
        content()
            .background {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(isDark ? Color(white: 0.06) : Color.white)
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(
                                isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.06),
                                lineWidth: 0.8
                            )
                    )
                    .shadow(color: .black.opacity(isDark ? 0.65 : 0.07), radius: 18, y: 8)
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

/// 3D Wallet creation & receiving animation shown right after creating a new wallet.
struct WalletRevealOverlay: View {
    let walletName: String
    let address: String
    let onFinish: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var flipped = false
    @State private var cardScale: CGFloat = 0.65
    @State private var opacity: Double = 0

    var body: some View {
        let isDark = colorScheme == .dark
        ZStack {
            (isDark ? Color.black : Color(.systemGroupedBackground))
                .opacity(0.96)
                .ignoresSafeArea()

            VStack(spacing: 28) {
                Spacer()

                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        Image("gllit_logo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 40, height: 40)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        Text("GLLIT WALLET")
                            .font(.headline.weight(.bold))
                            .tracking(1.0)
                            .foregroundStyle(.white)
                        Spacer()
                        Text("TON v4R2")
                            .font(.caption2.weight(.semibold).monospaced())
                            .foregroundStyle(.white.opacity(0.7))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.14))
                            .clipShape(Capsule())
                    }

                    Spacer()

                    VStack(alignment: .leading, spacing: 6) {
                        Text(walletName)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(.white)
                        Text(address)
                            .font(.caption.monospaced())
                            .foregroundStyle(.white.opacity(0.65))
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
                .padding(24)
                .frame(height: 210)
                .background {
                    ZStack {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(white: 0.14), Color.black],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        Image("gllit_logo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 140, height: 140)
                            .opacity(0.12)
                            .offset(x: 90, y: 10)
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(0.45), radius: 30, y: 14)
                }
                .padding(.horizontal, 24)
                .scaleEffect(cardScale)
                .rotation3DEffect(.degrees(flipped ? 0 : -65), axis: (x: 0.3, y: 1, z: 0), perspective: 0.6)
                .opacity(opacity)

                VStack(spacing: 8) {
                    Text("Кошелёк создан!")
                        .font(.title2.bold())
                        .foregroundStyle(.primary)
                    Text("Подключено к TON Mainnet")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .opacity(opacity)

                Spacer()

                Button {
                    onFinish()
                } label: {
                    Text("Открыть баланс")
                        .font(.headline)
                        .foregroundStyle(isDark ? .black : .white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                }
                .buttonStyle(LiquidGlassPillButtonStyle(prominent: true))
                .padding(.horizontal, 24)
                .padding(.bottom, 32)
                .opacity(opacity)
            }
        }
        .onAppear {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            withAnimation(.spring(response: 0.75, dampingFraction: 0.68)) {
                flipped = true
                cardScale = 1.0
                opacity = 1.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                onFinish()
            }
        }
    }
}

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

/// Ultra-transparent Apple-style glass pill button (adapts to Light & Dark theme + spring + haptic).
struct LiquidGlassPillButtonStyle: ButtonStyle {
    var prominent: Bool = false
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    func makeBody(configuration: Configuration) -> some View {
        let isDark = colorScheme == .dark
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .background {
                if prominent {
                    Capsule()
                        .fill(isDark ? Color.white : Color.black)
                        .shadow(color: .black.opacity(isDark ? 0.4 : 0.16), radius: 12, y: 5)
                } else {
                    Capsule()
                        .fill(Color.white.opacity(configuration.isPressed ? (isDark ? 0.16 : 0.35) : (isDark ? 0.05 : 0.16)))
                        .background(AppleSystemBlur())
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [
                                            .white.opacity(isDark ? 0.38 : 0.85),
                                            .black.opacity(isDark ? 0.2 : 0.08)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 0.9
                                )
                        )
                        .shadow(color: .black.opacity(isDark ? 0.35 : 0.08), radius: 10, y: 4)
                }
            }
            .animation(.spring(response: 0.24, dampingFraction: 0.65), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed && hapticsEnabled {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                }
            }
    }
}

/// Ultra-transparent circular glass button (adapts to Light & Dark theme + specular rim).
struct LiquidGlassCircleButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    func makeBody(configuration: Configuration) -> some View {
        let isDark = colorScheme == .dark
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.91 : 1.0)
            .background {
                Circle()
                    .fill(Color.white.opacity(configuration.isPressed ? (isDark ? 0.20 : 0.36) : (isDark ? 0.05 : 0.12)))
                    .background(AppleSystemBlur())
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [
                                        .white.opacity(isDark ? 0.42 : 0.9),
                                        .black.opacity(isDark ? 0.2 : 0.08)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.0
                            )
                    )
                    .shadow(color: .black.opacity(isDark ? 0.45 : 0.08), radius: 12, y: 5)
            }
            .animation(.spring(response: 0.24, dampingFraction: 0.62), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed && hapticsEnabled {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                }
            }
    }
}

/// Clean static Apple Wallet Card adapting cleanly to Light & Dark themes.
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
                    .fill(isDark ? Color(white: 0.10) : Color.white)
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(
                                isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.06),
                                lineWidth: 0.8
                            )
                    )
                    .shadow(color: .black.opacity(isDark ? 0.55 : 0.07), radius: 18, y: 8)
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

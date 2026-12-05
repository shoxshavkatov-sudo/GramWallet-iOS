import SwiftUI
import UIKit

/// Real Apple UIKit UIVisualEffectView blur (authentic iPhone system glass).
struct AppleSystemBlur: UIViewRepresentable {
    var style: UIBlurEffect.Style = .systemUltraThinMaterialLight

    func makeUIView(context: Context) -> UIVisualEffectView {
        UIVisualEffectView(effect: UIBlurEffect(style: style))
    }

    func updateUIView(_ uiView: UIVisualEffectView, context: Context) {
        uiView.effect = UIBlurEffect(style: style)
    }
}

/// Ultra-transparent Apple-style glass pill button (light theme + spring + haptic).
struct LiquidGlassPillButtonStyle: ButtonStyle {
    var prominent: Bool = false
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .background {
                if prominent {
                    Capsule()
                        .fill(Color.black)
                        .shadow(color: .black.opacity(0.16), radius: 12, y: 5)
                } else {
                    Capsule()
                        .fill(Color.white.opacity(configuration.isPressed ? 0.35 : 0.16))
                        .background(AppleSystemBlur(style: .systemUltraThinMaterialLight))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [.white.opacity(0.85), .black.opacity(0.08)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 0.9
                                )
                        )
                        .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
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

/// Ultra-transparent circular glass button (light theme + clear blur + specular rim).
struct LiquidGlassCircleButtonStyle: ButtonStyle {
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.91 : 1.0)
            .background {
                Circle()
                    .fill(Color.white.opacity(configuration.isPressed ? 0.36 : 0.12))
                    .background(AppleSystemBlur(style: .systemUltraThinMaterialLight))
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.9), .black.opacity(0.08)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 1.0
                            )
                    )
                    .shadow(color: .black.opacity(0.08), radius: 12, y: 5)
            }
            .animation(.spring(response: 0.24, dampingFraction: 0.62), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed && hapticsEnabled {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                }
            }
    }
}

/// Clean Apple-style specular rim.
struct LiquidGlassRim: View {
    var cornerRadius: CGFloat = 22
    var isCircle: Bool = false

    private var rimGradient: LinearGradient {
        LinearGradient(
            colors: [.white.opacity(0.85), .black.opacity(0.07)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    var body: some View {
        Group {
            if isCircle {
                Circle().strokeBorder(rimGradient, lineWidth: 1)
            } else {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(rimGradient, lineWidth: 1)
            }
        }
    }
}

/// Clean static Apple Wallet Card (no 3D tilt/wobble).
struct StaticWalletCard<Content: View>: View {
    let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        content()
            .background {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.white)
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(Color.black.opacity(0.06), lineWidth: 0.8)
                    )
                    .shadow(color: .black.opacity(0.07), radius: 18, y: 8)
            }
    }
}

import SwiftUI

/// Liquid Glass specular rim gradient matching `.matte::before` in liquid-glass-kit.
struct LiquidGlassRim: View {
    var cornerRadius: CGFloat = 22
    var isCircle: Bool = false

    private var rimGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: .white.opacity(0.04), location: 0.0),
                .init(color: .white.opacity(0.16), location: 0.20),
                .init(color: .white.opacity(0.28), location: 0.50),
                .init(color: .white.opacity(0.16), location: 0.80),
                .init(color: .white.opacity(0.04), location: 1.0)
            ],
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

struct LiquidGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 22

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .fill(Color.white.opacity(0.04))
                    )
                    .overlay(LiquidGlassRim(cornerRadius: cornerRadius))
                    .shadow(color: .black.opacity(0.55), radius: 18, y: 8)
            }
    }
}

extension View {
    func liquidGlassCard(cornerRadius: CGFloat = 22) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius))
    }
}

/// Springy Liquid Glass pill button (from `.matte.gb.pill` in buttons.html).
struct LiquidGlassPillButtonStyle: ButtonStyle {
    var prominent: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .brightness(configuration.isPressed ? 0.08 : 0)
            .background {
                Capsule()
                    .fill(prominent ? AnyShapeStyle(Color.white) : AnyShapeStyle(.ultraThinMaterial))
                    .overlay {
                        if !prominent {
                            Capsule()
                                .fill(Color.white.opacity(configuration.isPressed ? 0.14 : 0.07))
                        }
                    }
                    .overlay {
                        if !prominent {
                            Capsule()
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [.white.opacity(0.28), .white.opacity(0.06)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 1
                                )
                        }
                    }
                    .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
            }
            .animation(.spring(response: 0.28, dampingFraction: 0.62), value: configuration.isPressed)
    }
}

/// Springy Liquid Glass circular button (from `.matte.circle` in buttons.html).
struct LiquidGlassCircleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 1.08 : 1.0)
            .background {
                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(
                        Circle()
                            .fill(Color.white.opacity(configuration.isPressed ? 0.18 : 0.08))
                    )
                    .overlay(LiquidGlassRim(isCircle: true))
                    .shadow(color: .black.opacity(0.5), radius: 12, y: 6)
            }
            .animation(.spring(response: 0.26, dampingFraction: 0.58), value: configuration.isPressed)
    }
}

/// Floating Liquid Glass Tab Bar with sliding droplet lens (from tabbar.html).
struct LiquidGlassTabBar: View {
    @Binding var selectedTab: Int
    @Namespace private var lensNamespace

    private let tabs: [(title: String, icon: String)] = [
        ("Кошелёк", "wallet.pass.fill"),
        ("История", "clock.arrow.circlepath"),
        ("Настройки", "gearshape.fill")
    ]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<tabs.count, id: \.self) { index in
                let isSelected = selectedTab == index
                Button {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.68)) {
                        selectedTab = index
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tabs[index].icon)
                            .font(.system(size: 18, weight: .semibold))
                        Text(tabs[index].title)
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(isSelected ? .white : Color.white.opacity(0.52))
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(Color.white.opacity(0.14))
                                .overlay(
                                    Capsule()
                                        .strokeBorder(
                                            LinearGradient(
                                                colors: [.white.opacity(0.45), .white.opacity(0.08)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            ),
                                            lineWidth: 1
                                        )
                                )
                                .shadow(color: .white.opacity(0.12), radius: 8, y: 0)
                                .matchedGeometryEffect(id: "liquidLens", in: lensNamespace)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background {
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(Capsule().fill(Color.black.opacity(0.38)))
                .overlay(
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.24), .white.opacity(0.05)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1
                        )
                )
                .shadow(color: .black.opacity(0.75), radius: 22, y: 10)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 6)
    }
}

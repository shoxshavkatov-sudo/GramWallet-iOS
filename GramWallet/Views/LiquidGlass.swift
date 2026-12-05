import SwiftUI

/// Liquid Glass specular rim gradient matching `.matte::before` in liquid-glass-kit.
struct LiquidGlassRim: View {
    var cornerRadius: CGFloat = 22
    var isCircle: Bool = false

    private var rimGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: .white.opacity(0.05), location: 0.0),
                .init(color: .white.opacity(0.18), location: 0.20),
                .init(color: .white.opacity(0.32), location: 0.50),
                .init(color: .white.opacity(0.18), location: 0.80),
                .init(color: .white.opacity(0.05), location: 1.0)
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

/// Interactive 3D tiltable Liquid Glass Card (Telegram Wallet / iOS 26 style).
struct LiquidGlass3DCard<Content: View>: View {
    @State private var dragOffset: CGSize = .zero
    let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    private var tiltX: Double {
        Double(-dragOffset.height / 14).clamped(to: -12...12)
    }

    private var tiltY: Double {
        Double(dragOffset.width / 14).clamped(to: -12...12)
    }

    var body: some View {
        content()
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(white: 0.14),
                                    Color(white: 0.06),
                                    Color(white: 0.03)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                    // Dynamic specular sheen that moves with 3D tilt
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color.white.opacity(0.16),
                                    Color.white.opacity(0.03),
                                    Color.clear
                                ],
                                center: UnitPoint(
                                    x: 0.5 + (dragOffset.width / 320).clamped(to: -0.35...0.35),
                                    y: 0.25 + (dragOffset.height / 320).clamped(to: -0.25...0.25)
                                ),
                                startRadius: 10,
                                endRadius: 240
                            )
                        )

                    LiquidGlassRim(cornerRadius: 26)
                }
                .shadow(color: .white.opacity(0.05), radius: 16, y: -2)
                .shadow(color: .black.opacity(0.8), radius: 24, y: 12)
            }
            .rotation3DEffect(.degrees(tiltX), axis: (x: 1, y: 0, z: 0), perspective: 0.65)
            .rotation3DEffect(.degrees(tiltY), axis: (x: 0, y: 1, z: 0), perspective: 0.65)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.72)) {
                            dragOffset = value.translation
                        }
                    }
                    .onEnded { _ in
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.6)) {
                            dragOffset = .zero
                        }
                    }
            )
    }
}

private extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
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

/// Floating Liquid Glass Tab Bar with sliding & stretching droplet lens (from tabbar.html).
struct LiquidGlassTabBar: View {
    @Binding var selectedTab: Int
    @Namespace private var lensNamespace
    @State private var isStretching = false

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
                    guard selectedTab != index else { return }
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.64)) {
                        isStretching = true
                        selectedTab = index
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) {
                            isStretching = false
                        }
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tabs[index].icon)
                            .font(.system(size: 18, weight: .semibold))
                        Text(tabs[index].title)
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(isSelected ? .white : Color.white.opacity(0.50))
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.22), Color.white.opacity(0.09)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .overlay(
                                    Capsule()
                                        .strokeBorder(
                                            LinearGradient(
                                                colors: [.white.opacity(0.55), .white.opacity(0.10)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            ),
                                            lineWidth: 1.1
                                        )
                                )
                                .shadow(color: .white.opacity(0.14), radius: 10, y: 0)
                                .scaleEffect(x: isStretching ? 1.12 : 1.0, y: isStretching ? 0.94 : 1.0)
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
                .overlay(Capsule().fill(Color.black.opacity(0.45)))
                .overlay(
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.28), .white.opacity(0.06)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1
                        )
                )
                .shadow(color: .black.opacity(0.82), radius: 24, y: 12)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 6)
    }
}

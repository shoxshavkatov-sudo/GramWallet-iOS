import SwiftUI
import UIKit

/// Real Apple UIKit UIVisualEffectView blur (authentic iPhone system glass).
struct AppleSystemBlur: UIViewRepresentable {
    var style: UIBlurEffect.Style = .systemChromeMaterialDark

    func makeUIView(context: Context) -> UIVisualEffectView {
        UIVisualEffectView(effect: UIBlurEffect(style: style))
    }

    func updateUIView(_ uiView: UIVisualEffectView, context: Context) {
        uiView.effect = UIBlurEffect(style: style)
    }
}

/// Real Apple-style floating iPhone Liquid Glass TabBar using UIBlurEffect + UIImpactFeedbackGenerator.
struct AppleFloatingTabBar: View {
    @Binding var selectedTab: Int
    @Namespace private var pillNamespace
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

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
                    if hapticsEnabled {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.74)) {
                        selectedTab = index
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tabs[index].icon)
                            .font(.system(size: 19, weight: isSelected ? .semibold : .regular))
                            .symbolRenderingMode(.hierarchical)
                        Text(tabs[index].title)
                            .font(.system(size: 10, weight: isSelected ? .semibold : .medium))
                    }
                    .foregroundStyle(isSelected ? Color(uiColor: .systemBlue) : Color(uiColor: .secondaryLabel))
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(Color.white.opacity(0.13))
                                .overlay(
                                    Capsule()
                                        .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.6)
                                )
                                .matchedGeometryEffect(id: "appleTabPill", in: pillNamespace)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background {
            Capsule()
                .fill(Color.clear)
                .background(AppleSystemBlur(style: .systemChromeMaterialDark))
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.26), Color.white.opacity(0.06)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.75
                        )
                )
                .shadow(color: .black.opacity(0.55), radius: 20, y: 8)
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 4)
    }
}

/// Adaptive iOS 26-style glass pill button (clear UIKit glass + spring + haptic).
struct LiquidGlassPillButtonStyle: ButtonStyle {
    var prominent: Bool = false
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .brightness(configuration.isPressed ? 0.08 : 0)
            .background {
                if prominent {
                    Capsule()
                        .fill(Color.white)
                        .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
                } else {
                    Capsule()
                        .fill(Color.clear)
                        .background(AppleSystemBlur(style: .systemUltraThinMaterialDark))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .fill(Color.white.opacity(configuration.isPressed ? 0.14 : 0.03))
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [.white.opacity(0.42), .white.opacity(0.08)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 0.85
                                )
                        )
                        .shadow(color: .black.opacity(0.5), radius: 14, y: 6)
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

/// Adaptive iOS 26-style circular glass button (clear UIKit glass + specular rim + spring + haptic).
struct LiquidGlassCircleButtonStyle: ButtonStyle {
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.91 : 1.0)
            .background {
                Circle()
                    .fill(Color.clear)
                    .background(AppleSystemBlur(style: .systemUltraThinMaterialDark))
                    .clipShape(Circle())
                    .overlay(
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(configuration.isPressed ? 0.22 : 0.06),
                                        Color.clear
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    )
                    .overlay(
                        Circle()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.45), .white.opacity(0.08)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.9
                            )
                    )
                    .shadow(color: .white.opacity(0.08), radius: 8, y: -1)
                    .shadow(color: .black.opacity(0.65), radius: 14, y: 6)
            }
            .animation(.spring(response: 0.24, dampingFraction: 0.62), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed && hapticsEnabled {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                }
            }
    }
}

/// Liquid Glass specular rim gradient.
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

/// Continuously animated + interactive 3D Apple Card.
struct LiquidGlass3DCard<Content: View>: View {
    @State private var dragOffset: CGSize = .zero
    @State private var isDragging = false
    let content: () -> Content

    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let autoTiltX = sin(t * 1.1) * 3.0
            let autoTiltY = cos(t * 0.85) * 4.2
            let dragTiltX = Double(-dragOffset.height / 14).clamped(to: -14...14)
            let dragTiltY = Double(dragOffset.width / 14).clamped(to: -14...14)
            let totalX = isDragging ? dragTiltX : autoTiltX
            let totalY = isDragging ? dragTiltY : autoTiltY

            let sheenX = isDragging
                ? (0.5 + (dragOffset.width / 320).clamped(to: -0.35...0.35))
                : (0.5 + sin(t * 0.85) * 0.28)
            let sheenY = isDragging
                ? (0.28 + (dragOffset.height / 320).clamped(to: -0.25...0.25))
                : (0.30 + cos(t * 1.1) * 0.18)

            content()
                .background {
                    ZStack {
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color(white: 0.14),
                                        Color(white: 0.06),
                                        Color(white: 0.025)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )

                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(
                                RadialGradient(
                                    colors: [
                                        Color.white.opacity(0.18),
                                        Color.white.opacity(0.03),
                                        Color.clear
                                    ],
                                    center: UnitPoint(x: sheenX, y: sheenY),
                                    startRadius: 8,
                                    endRadius: 250
                                )
                            )

                        LiquidGlassRim(cornerRadius: 26)
                    }
                    .shadow(color: .white.opacity(0.05), radius: 16, y: -2)
                    .shadow(color: .black.opacity(0.85), radius: 24, y: 12)
                }
                .rotation3DEffect(.degrees(totalX), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
                .rotation3DEffect(.degrees(totalY), axis: (x: 0, y: 1, z: 0), perspective: 0.6)
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            isDragging = true
                            withAnimation(.interactiveSpring(response: 0.2, dampingFraction: 0.7)) {
                                dragOffset = value.translation
                            }
                        }
                        .onEnded { _ in
                            isDragging = false
                            withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) {
                                dragOffset = .zero
                            }
                        }
                )
        }
    }
}

private extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}

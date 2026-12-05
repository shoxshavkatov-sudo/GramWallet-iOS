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

/// Continuously animated + interactive 3D Liquid Glass Card.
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
            let autoTiltX = sin(t * 1.1) * 3.2
            let autoTiltY = cos(t * 0.85) * 4.5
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

                        // Animated holographic specular sheen
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(
                                RadialGradient(
                                    colors: [
                                        Color.white.opacity(0.19),
                                        Color.white.opacity(0.04),
                                        Color.clear
                                    ],
                                    center: UnitPoint(x: sheenX, y: sheenY),
                                    startRadius: 8,
                                    endRadius: 250
                                )
                            )

                        LiquidGlassRim(cornerRadius: 26)
                    }
                    .shadow(color: .white.opacity(0.06), radius: 16, y: -2)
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

/// Floating Liquid Glass Tab Bar with drag-to-scrub physics & droplet lens (ported from tabbar.html).
struct LiquidGlassTabBar: View {
    @Binding var selectedTab: Int
    @State private var dragFraction: CGFloat? = nil
    @State private var isPressing = false
    @State private var stretchX: CGFloat = 1.0

    private let tabs: [(title: String, icon: String)] = [
        ("Кошелёк", "wallet.pass.fill"),
        ("История", "clock.arrow.circlepath"),
        ("Настройки", "gearshape.fill")
    ]

    var body: some View {
        GeometryReader { geo in
            let innerWidth = max(1, geo.size.width - 12)
            let tabWidth = innerWidth / CGFloat(tabs.count)
            let currentPos = dragFraction ?? CGFloat(selectedTab)
            let clampedPos = min(max(currentPos, 0), CGFloat(tabs.count - 1))
            let dropletWidth = tabWidth - 4

            ZStack(alignment: .leading) {
                // Sliding & stretching liquid glass droplet (.thumb / .lens)
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(isPressing ? 0.26 : 0.19),
                                Color.white.opacity(0.08)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.58), .white.opacity(0.10)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 1.1
                            )
                    )
                    .shadow(color: .white.opacity(isPressing ? 0.22 : 0.10), radius: isPressing ? 14 : 8)
                    .frame(width: dropletWidth, height: 54)
                    .scaleEffect(x: isPressing ? 1.08 * stretchX : stretchX, y: isPressing ? 1.10 : 1.0)
                    .offset(x: 6 + clampedPos * tabWidth + 2)

                // Tab icons & labels
                HStack(spacing: 0) {
                    ForEach(0..<tabs.count, id: \.self) { index in
                        let isSelected = Int(clampedPos.rounded()) == index
                        VStack(spacing: 3) {
                            Image(systemName: tabs[index].icon)
                                .font(.system(size: 18, weight: .semibold))
                            Text(tabs[index].title)
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundStyle(isSelected ? Color(red: 0.227, green: 0.545, blue: 0.969) : Color.white.opacity(0.65))
                        .frame(width: tabWidth, height: 54)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            triggerTabSwitch(to: index)
                        }
                    }
                }
                .padding(.horizontal, 6)
            }
            .frame(height: 66)
            .background {
                Capsule()
                    .fill(.ultraThinMaterial)
                    .overlay(Capsule().fill(Color(white: 0.14).opacity(0.55)))
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                LinearGradient(
                                    colors: [.white.opacity(0.28), .white.opacity(0.05)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 1
                            )
                    )
                    .shadow(color: .black.opacity(0.85), radius: 24, y: 12)
            }
            .gesture(
                DragGesture(minimumDistance: 6)
                    .onChanged { value in
                        if !isPressing {
                            withAnimation(.spring(response: 0.2, dampingFraction: 0.65)) {
                                isPressing = true
                            }
                        }
                        let raw = (value.location.x - 6 - tabWidth / 2) / tabWidth
                        let clamped = min(max(raw, -0.15), CGFloat(tabs.count - 1) + 0.15)
                        let vel = abs(value.velocity.width)
                        stretchX = min(1.24, 1.0 + vel / 3200.0)
                        dragFraction = clamped
                    }
                    .onEnded { value in
                        let raw = (value.location.x - 6 - tabWidth / 2) / tabWidth
                        let target = Int(min(max(raw.rounded(), 0), CGFloat(tabs.count - 1)))
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.62)) {
                            isPressing = false
                            stretchX = 1.0
                            dragFraction = nil
                            selectedTab = target
                        }
                    }
            )
        }
        .frame(height: 66)
        .padding(.horizontal, 20)
        .padding(.bottom, 6)
    }

    private func triggerTabSwitch(to index: Int) {
        guard selectedTab != index else { return }
        withAnimation(.spring(response: 0.22, dampingFraction: 0.65)) {
            stretchX = 1.18
            selectedTab = index
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.68)) {
                stretchX = 1.0
            }
        }
    }
}

import SwiftUI
import UIKit

/// From unionst/union-tab-view: hides UISegmentedControl's track while keeping Apple's native sliding pill indicator.
final class TracklessSegmentedControl: UISegmentedControl {
    override func layoutSubviews() {
        super.layoutSubviews()
        hideTrack()
    }

    private func hideTrack() {
        let indicator = subviews.last
        for subview in subviews where subview is UIImageView && subview !== indicator {
            subview.alpha = 0
        }
    }
}

struct UnionSegmentedControl<Tab: Hashable>: UIViewRepresentable {
    let tabs: [Tab]
    @Binding var selection: Tab

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> TracklessSegmentedControl {
        let items = tabs.map { _ in "" }
        let control = TracklessSegmentedControl(items: items)
        control.selectedSegmentIndex = tabs.firstIndex(of: selection) ?? 0
        control.backgroundColor = .clear
        control.selectedSegmentTintColor = UIColor.white.withAlphaComponent(0.18)
        control.addTarget(context.coordinator, action: #selector(Coordinator.valueChanged(_:)), for: .valueChanged)
        return control
    }

    func updateUIView(_ uiView: TracklessSegmentedControl, context: Context) {
        let targetIndex = tabs.firstIndex(of: selection) ?? 0
        if uiView.selectedSegmentIndex != targetIndex {
            uiView.selectedSegmentIndex = targetIndex
        }
    }

    final class Coordinator: NSObject {
        var parent: UnionSegmentedControl

        init(_ parent: UnionSegmentedControl) {
            self.parent = parent
        }

        @MainActor @objc func valueChanged(_ sender: UISegmentedControl) {
            let idx = sender.selectedSegmentIndex
            guard idx >= 0, idx < parent.tabs.count else { return }
            withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                parent.selection = parent.tabs[idx]
            }
        }
    }
}

/// UnionTabView-powered floating glass tab bar with real UISegmentedControl sliding pill & UIBlurEffect.
struct UnionGlassTabBar<Tab: Hashable, ItemContent: View>: View {
    @Binding var selection: Tab
    let tabs: [Tab]
    let item: (Tab, Bool) -> ItemContent

    init(
        selection: Binding<Tab>,
        tabs: [Tab],
        @ViewBuilder item: @escaping (Tab, Bool) -> ItemContent
    ) {
        self._selection = selection
        self.tabs = tabs
        self.item = item
    }

    var body: some View {
        ZStack {
            UnionSegmentedControl(tabs: tabs, selection: $selection)
                .frame(height: 54)

            HStack(spacing: 0) {
                ForEach(tabs, id: \.self) { tab in
                    item(tab, selection == tab)
                        .frame(maxWidth: .infinity, maxHeight: 54)
                }
            }
            .allowsHitTesting(false)
        }
        .padding(4)
        .background {
            Capsule()
                .fill(Color.clear)
                .background(AppleSystemBlur(style: .systemChromeMaterialDark))
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.26), .white.opacity(0.06)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.75
                        )
                )
                .shadow(color: .black.opacity(0.55), radius: 20, y: 8)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 4)
    }
}

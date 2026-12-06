import SwiftUI

struct ContentView: View {
    @EnvironmentObject var viewModel: WalletViewModel

    var body: some View {
        Group {
            if viewModel.wallet != nil {
                DashboardView()
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.96).combined(with: .opacity),
                        removal: .scale(scale: 1.03).combined(with: .opacity)
                    ))
            } else {
                OnboardingView()
                    .transition(.asymmetric(
                        insertion: .scale(scale: 0.96).combined(with: .opacity),
                        removal: .scale(scale: 0.94).combined(with: .opacity)
                    ))
            }
        }
        .animation(.spring(response: 0.30, dampingFraction: 0.86), value: viewModel.wallet != nil)
    }
}

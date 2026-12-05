import SwiftUI

@main
struct GramWalletApp: App {
    @StateObject private var viewModel = WalletViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(viewModel)
                .preferredColorScheme(.light)
        }
    }
}

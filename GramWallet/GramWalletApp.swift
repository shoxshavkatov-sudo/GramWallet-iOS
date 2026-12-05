import SwiftUI

enum AppTheme: String, CaseIterable, Identifiable {
    case light = "Светлая"
    case dark = "Тёмная"
    case system = "Системная"

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }
}

@main
struct GramWalletApp: App {
    @StateObject private var viewModel = WalletViewModel()
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.light.rawValue

    private var selectedScheme: ColorScheme? {
        (AppTheme(rawValue: appThemeRaw) ?? .light).colorScheme
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(viewModel)
                .preferredColorScheme(selectedScheme)
                .onOpenURL { url in
                    viewModel.handleIncomingURL(url)
                }
        }
    }
}

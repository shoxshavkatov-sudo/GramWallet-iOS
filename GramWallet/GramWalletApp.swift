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
    @StateObject private var lockManager = AppLockManager()
    @AppStorage("appTheme") private var appThemeRaw: String = AppTheme.light.rawValue
    @Environment(\.scenePhase) private var scenePhase

    private var selectedScheme: ColorScheme? {
        (AppTheme(rawValue: appThemeRaw) ?? .light).colorScheme
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                ContentView()
                    .environmentObject(viewModel)
                    .environmentObject(lockManager)

                if !lockManager.isUnlocked {
                    LockScreenView(lockManager: lockManager)
                        .environmentObject(viewModel)
                        .transition(.opacity)
                        .zIndex(100)
                }
            }
            .preferredColorScheme(selectedScheme)
            .onOpenURL { url in
                viewModel.handleIncomingURL(url)
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background {
                    lockManager.lockIfNeeded()
                }
            }
        }
    }
}

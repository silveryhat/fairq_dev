import SwiftUI

@main
struct FairQApp: App {
    @StateObject private var localization = LocalizationManager()
    @StateObject private var liveQueueViewModel = LiveQueueViewModel()
    @StateObject private var onboardingCoordinator: OnboardingCoordinator

    init() {
        let dbManager = try? PersistenceBootstrap.launch(keychainStore: KeychainStore()).databaseManager
        _onboardingCoordinator = StateObject(
            wrappedValue: OnboardingCoordinator(databaseManager: dbManager)
        )
    }

    private var isRunningUnitTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if isRunningUnitTests {
                    Color.clear
                } else {
                    switch onboardingCoordinator.route {
                    case .quickStartOverSandbox:
                        QuickStartOverlayContainer(coordinator: onboardingCoordinator)
                    case .interactiveSandbox:
                        InteractiveSandboxView(coordinator: onboardingCoordinator)
                    case .quickSetupWizard:
                        QuickSetupWizardView(coordinator: onboardingCoordinator) { config in
                            liveQueueViewModel.salonName = config.salonName
                            if let lang = AppLanguage(rawValue: config.appLanguage) {
                                localization.setLanguage(lang)
                            }
                        }
                    case .liveQueue:
                        LiveQueueScreen(viewModel: liveQueueViewModel)
                    }
                }
            }
            .environmentObject(localization)
        }
    }
}

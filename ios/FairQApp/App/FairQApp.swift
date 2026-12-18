import SwiftUI

@main
struct FairQApp: App {
    @StateObject private var localization = LocalizationManager()
    @StateObject private var themeManager = FairQThemeManager.shared
    @StateObject private var liveQueueViewModel: LiveQueueViewModel
    @StateObject private var ownerHubViewModel: OwnerHubViewModel
    @StateObject private var techPortalViewModel: TechnicianPortalViewModel
    @StateObject private var onboardingCoordinator: OnboardingCoordinator

    @State private var activePortal: ActivePortalOverlay?

    private enum ActivePortalOverlay: Identifiable {
        case ownerHub
        case technicianPortal

        var id: String {
            switch self {
            case .ownerHub: return "ownerHub"
            case .technicianPortal: return "technicianPortal"
            }
        }
    }

    init() {
        let dbManager = try? PersistenceBootstrap.launch(keychainStore: KeychainStore()).databaseManager
        let liveQueue = LiveQueueViewModel()
        let ownerHub = OwnerHubViewModel(liveQueue: liveQueue)
        let techPortal = TechnicianPortalViewModel(
            liveQueue: liveQueue,
            databaseManager: dbManager,
            currentTierProvider: { ownerHub.entitlementState.currentTier },
            uniformModeProvider: { ownerHub.uniformMode },
            uniformColorHexProvider: { ownerHub.uniformColorHex }
        )

        _liveQueueViewModel = StateObject(wrappedValue: liveQueue)
        _ownerHubViewModel = StateObject(wrappedValue: ownerHub)
        _techPortalViewModel = StateObject(wrappedValue: techPortal)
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
                        QuickStartOverlayContainer(coordinator: onboardingCoordinator) { outcome in
                            liveQueueViewModel.salonName = outcome.restoredPayload.salonName
                            liveQueueViewModel.shiftState = outcome.restoredPayload.shiftState
                            ownerHubViewModel.entitlementState = outcome.finalSalonState
                            if let lang = AppLanguage(rawValue: outcome.restoredPayload.appLanguage) {
                                localization.setLanguage(lang)
                            }
                        }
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
                        LiveQueueScreen(
                            viewModel: liveQueueViewModel,
                            onOpenOwnerHub: {
                                liveQueueViewModel.isExternallyObscured = true
                                activePortal = .ownerHub
                            },
                            onOpenTechPortal: {
                                liveQueueViewModel.isExternallyObscured = true
                                activePortal = .technicianPortal
                            }
                        )
                        .fullScreenCover(item: $activePortal, onDismiss: {
                            liveQueueViewModel.isExternallyObscured = false
                        }) { overlay in
                            switch overlay {
                            case .ownerHub:
                                OwnerHubView(viewModel: ownerHubViewModel) {
                                    activePortal = nil
                                }
                                .environmentObject(localization)
                            case .technicianPortal:
                                TechnicianPortalFlowView(viewModel: techPortalViewModel) {
                                    activePortal = nil
                                }
                                .environmentObject(localization)
                            }
                        }
                    }
                }
            }
            .environmentObject(localization)
            .preferredColorScheme(.light)
        }
    }
}

import SwiftUI

@main
struct FairQApp: App {
    @StateObject private var localization: LocalizationManager
    @StateObject private var themeManager = FairQThemeManager.shared
    @StateObject private var liveQueueViewModel: LiveQueueViewModel
    @StateObject private var ownerHubViewModel: OwnerHubViewModel
    @StateObject private var techPortalViewModel: TechnicianPortalViewModel
    @StateObject private var liveDisplayManager: LiveDisplayManager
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
        let loc = LocalizationManager()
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
        let liveDisplay = LiveDisplayManager(
            liveQueue: liveQueue,
            ownerHub: ownerHub,
            localization: loc
        )

        _localization = StateObject(wrappedValue: loc)
        _liveQueueViewModel = StateObject(wrappedValue: liveQueue)
        _ownerHubViewModel = StateObject(wrappedValue: ownerHub)
        _techPortalViewModel = StateObject(wrappedValue: techPortal)
        _liveDisplayManager = StateObject(wrappedValue: liveDisplay)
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
                            liveDisplayManager: liveDisplayManager,
                            onOpenOwnerHub: {
                                liveQueueViewModel.isExternallyObscured = true
                                activePortal = .ownerHub
                            },
                            onOpenTechPortal: {
                                liveQueueViewModel.isExternallyObscured = true
                                activePortal = .technicianPortal
                            },
                            onOpenUpgradeToPro: {
                                ownerHubViewModel.selectedTab = .membership
                                liveQueueViewModel.isExternallyObscured = true
                                activePortal = .ownerHub
                            }
                        )
                        .fullScreenCover(item: $activePortal, onDismiss: {
                            liveQueueViewModel.isExternallyObscured = false
                        }) { overlay in
                            switch overlay {
                            case .ownerHub:
                                OwnerHubView(
                                    viewModel: ownerHubViewModel,
                                    liveDisplayManager: liveDisplayManager
                                ) {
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
            .onAppear {
                liveDisplayManager.isLiveQueueRouteActive = (onboardingCoordinator.route == .liveQueue)
            }
            .onChange(of: onboardingCoordinator.route) { newRoute in
                liveDisplayManager.isLiveQueueRouteActive = (newRoute == .liveQueue)
            }
        }
    }
}

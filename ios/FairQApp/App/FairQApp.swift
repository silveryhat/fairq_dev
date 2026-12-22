import SwiftUI

@main
struct FairQApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var localization: LocalizationManager
    @StateObject private var themeManager = FairQThemeManager.shared
    @StateObject private var liveQueueViewModel: LiveQueueViewModel
    @StateObject private var ownerHubViewModel: OwnerHubViewModel
    @StateObject private var techPortalViewModel: TechnicianPortalViewModel
    @StateObject private var liveDisplayManager: LiveDisplayManager
    @StateObject private var onboardingCoordinator: OnboardingCoordinator

    @State private var activePortal: ActivePortalOverlay?
    private let persistenceStore: SalonDatabaseStore?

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
        let isUnitTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        let keychain = KeychainStore()
        let dbManager = isUnitTesting ? nil : (try? PersistenceBootstrap.launch(keychainStore: keychain).databaseManager)
        let store = dbManager.map { SalonDatabaseStore(databaseManager: $0) }
        self.persistenceStore = store

        let liveQueue = LiveQueueViewModel(persistenceStore: store)
        let ownerHub = OwnerHubViewModel(
            liveQueue: liveQueue,
            persistenceStore: store,
            localization: loc
        )

        if let store,
           let snapshot = try? store.loadHydrationSnapshot(keychainStore: keychain) {
            ownerHub.hydrate(from: snapshot)
            liveQueue.runMidnightResetIfNeeded(timezoneIdentifier: ownerHub.timezoneIdentifier)
        }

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
                            if let persistenceStore {
                                persistenceStore.persistRestoredSalon(outcome: outcome)
                                if let snapshot = try? persistenceStore.loadHydrationSnapshot(keychainStore: onboardingCoordinator.keychainStore) {
                                    ownerHubViewModel.hydrate(from: snapshot)
                                    return
                                }
                            }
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
                            if let persistenceStore,
                               let snapshot = try? persistenceStore.loadHydrationSnapshot(keychainStore: onboardingCoordinator.keychainStore) {
                                ownerHubViewModel.hydrate(from: snapshot)
                            } else {
                                liveQueueViewModel.salonName = config.salonName
                                if let lang = AppLanguage(rawValue: config.appLanguage) {
                                    localization.setLanguage(lang)
                                }
                            }
                            ownerHubViewModel.selectedTab = .technicians
                            liveQueueViewModel.isExternallyObscured = true
                            activePortal = .ownerHub
                        }
                    case .liveQueue:
                        GeometryReader { geo in
                            ZStack {
                                LiveQueueScreen(
                                    viewModel: liveQueueViewModel,
                                    liveDisplayManager: liveDisplayManager,
                                    adProvider: ownerHubViewModel.adProvider,
                                    showSponsorsBanner: ownerHubViewModel.entitlementState.currentTier == .free,
                                    onOpenOwnerHub: {
                                        presentOwnerAuthenticatedHub(tab: .salonInfo)
                                    },
                                    onOpenTechPortal: {
                                        liveQueueViewModel.isExternallyObscured = true
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            activePortal = .technicianPortal
                                        }
                                    },
                                    onOpenUpgradeToPro: {
                                        presentOwnerAuthenticatedHub(tab: .membership)
                                    }
                                )
                                .blur(radius: activePortal != nil ? 10 : 0)
                                .allowsHitTesting(activePortal == nil)

                                if let overlay = activePortal {
                                    PortalOverlayContainer(containerSize: geo.size) {
                                        switch overlay {
                                        case .ownerHub:
                                            OwnerHubView(
                                                viewModel: ownerHubViewModel,
                                                liveDisplayManager: liveDisplayManager,
                                                onFactoryResetCompleted: {
                                                    withAnimation(.easeInOut(duration: 0.2)) {
                                                        activePortal = nil
                                                    }
                                                    _ = liveDisplayManager.setEnabled(false)
                                                    liveQueueViewModel.resetInMemoryForFactoryReset()
                                                    ownerHubViewModel.resetInMemoryForFactoryReset()
                                                    onboardingCoordinator.resetSandbox()
                                                    onboardingCoordinator.route = .quickStartOverSandbox
                                                }
                                            ) {
                                                withAnimation(.easeInOut(duration: 0.2)) {
                                                    activePortal = nil
                                                }
                                                liveQueueViewModel.isExternallyObscured = false
                                            }
                                            .environmentObject(localization)
                                        case .technicianPortal:
                                            TechnicianPortalFlowView(viewModel: techPortalViewModel) {
                                                withAnimation(.easeInOut(duration: 0.2)) {
                                                    activePortal = nil
                                                }
                                                liveQueueViewModel.isExternallyObscured = false
                                            }
                                            .environmentObject(localization)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .environmentObject(localization)
            .preferredColorScheme(themeManager.currentTheme.isDark ? .dark : .light)
            .fairQAutoDismissKeyboard()
            .onAppear {
                liveDisplayManager.isLiveQueueRouteActive = (onboardingCoordinator.route == .liveQueue)
            }
            .onChange(of: onboardingCoordinator.route) { newRoute in
                liveDisplayManager.isLiveQueueRouteActive = (newRoute == .liveQueue)
            }
            .onChange(of: localization.language) { _ in
                if onboardingCoordinator.route == .liveQueue {
                    ownerHubViewModel.persistSalonConfig()
                }
            }
            .onChange(of: themeManager.currentTheme) { _ in
                if onboardingCoordinator.route == .liveQueue {
                    ownerHubViewModel.persistSalonConfig()
                }
            }
            .onChange(of: scenePhase) { newPhase in
                if newPhase == .active && onboardingCoordinator.route == .liveQueue {
                    liveQueueViewModel.runMidnightResetIfNeeded(timezoneIdentifier: ownerHubViewModel.timezoneIdentifier)
                }
            }
        }
    }

    private func presentOwnerAuthenticatedHub(tab: OwnerHubTab) {
        let storedHash: String? = (try? onboardingCoordinator.keychainStore.get(.ownerCredentialHash)) ?? nil
        let hasOwnerCredential = !(storedHash?.isEmpty ?? true)
        let openHub: () -> Void = {
            ownerHubViewModel.selectedTab = tab
            liveQueueViewModel.isExternallyObscured = true
            withAnimation(.easeInOut(duration: 0.2)) {
                activePortal = .ownerHub
            }
        }
        guard hasOwnerCredential else {
            openHub()
            return
        }
        liveQueueViewModel.activeAuthRequest = AdaptiveAuthRequest(
            title: localization.string(for: "hub.title"),
            mode: .ownerOnly(ownerMode: liveQueueViewModel.ownerAuthMode, context: .ownerHubLogin),
            onAuthorized: openHub
        )
    }
}

/// Hosts Salon Settings and Technician Portal overlays with responsive sizing:
/// 92% × 92% on small/compact screens (< 600pt) and small tablets (< 900pt width),
/// and 75% × 85% on larger tablets (>= 900pt width).
private struct PortalOverlayContainer<Content: View>: View {
    let containerSize: CGSize
    @ViewBuilder let content: () -> Content

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        let modalSize = FairQModalLayout.overlaySize(
            for: containerSize,
            horizontalSizeClass: horizontalSizeClass,
            verticalSizeClass: verticalSizeClass
        )

        ZStack {
            Color.black.opacity(0.28)
                .ignoresSafeArea()
                .transition(.opacity)

            content()
                .frame(width: modalSize.width, height: modalSize.height)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(FairQTheme.borderWarm, lineWidth: 1)
                )
                .shadow(color: Color.black.opacity(0.22), radius: 16, x: 6, y: 8)
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
        }
    }
}

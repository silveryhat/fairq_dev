import Security
import SwiftUI

@main
struct FairQApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var localization: LocalizationManager
    @ObservedObject private var themeManager = FairQThemeManager.shared
    @StateObject private var liveQueueViewModel: LiveQueueViewModel
    @StateObject private var ownerHubViewModel: OwnerHubViewModel
    @StateObject private var techPortalViewModel: TechnicianPortalViewModel
    @StateObject private var liveDisplayManager: LiveDisplayManager
    @StateObject private var onboardingCoordinator: OnboardingCoordinator

    @State private var activePortal: ActivePortalOverlay?
    @State private var startupAlertMessage: String?
    private let persistenceStore: SalonDatabaseStore?
    private let storeKitAdapter: StoreKit2Adapter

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
        let storeAdapter = StoreKit2Adapter()
        self.storeKitAdapter = storeAdapter

        var dbManager: DatabaseManager?
        var initialErrorMessage: String?
        if !isUnitTesting {
            do {
                dbManager = try PersistenceBootstrap.launch(keychainStore: keychain).databaseManager
            } catch {
                NSLog("[FairQ Bootstrap] Failed initializing local database: %@", error.localizedDescription)
                initialErrorMessage = "FairQ could not open local salon storage (\(error.localizedDescription)). Please restart the app."
            }
        }

        let store = dbManager.map { SalonDatabaseStore(databaseManager: $0) }
        self.persistenceStore = store

        let liveQueue = LiveQueueViewModel(persistenceStore: store)
        let ownerHub = OwnerHubViewModel(
            liveQueue: liveQueue,
            storeAdapter: storeAdapter,
            keychainStore: keychain,
            persistenceStore: store,
            localization: loc
        )

        if let store {
            do {
                if let snapshot = try store.loadHydrationSnapshot(keychainStore: keychain) {
                    ownerHub.hydrate(from: snapshot)
                    liveQueue.runMidnightResetIfNeeded(timezoneIdentifier: ownerHub.timezoneIdentifier)
                }
            } catch {
                NSLog("[FairQ Bootstrap] Failed hydrating salon snapshot: %@", error.localizedDescription)
                initialErrorMessage = "FairQ could not load saved salon data (\(error.localizedDescription))."
            }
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
            wrappedValue: OnboardingCoordinator(
                databaseManager: dbManager,
                keychainStore: keychain,
                storeAdapter: storeAdapter
            )
        )
        _startupAlertMessage = State(initialValue: initialErrorMessage)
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
                                do {
                                    if let snapshot = try persistenceStore.loadHydrationSnapshot(keychainStore: onboardingCoordinator.keychainStore) {
                                        ownerHubViewModel.hydrate(from: snapshot)
                                        return
                                    }
                                } catch {
                                    NSLog("[FairQ Restore] Failed hydrating restored salon: %@", error.localizedDescription)
                                    startupAlertMessage = "Salon restored, but hydration failed: \(error.localizedDescription)"
                                }
                            }
                            liveQueueViewModel.salonName = outcome.restoredPayload.salonName
                            liveQueueViewModel.ownerAuthMode = outcome.restoredPayload.ownerAuthMode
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
                            if let persistenceStore {
                                do {
                                    if let snapshot = try persistenceStore.loadHydrationSnapshot(keychainStore: onboardingCoordinator.keychainStore) {
                                        ownerHubViewModel.hydrate(from: snapshot)
                                    }
                                } catch {
                                    NSLog("[FairQ Setup] Failed hydrating new salon: %@", error.localizedDescription)
                                    liveQueueViewModel.salonName = config.salonName
                                }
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
                            let showDailyLock = liveQueueViewModel.isDailyLocked && activePortal == nil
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
                                .blur(radius: (activePortal != nil || showDailyLock) ? 10 : 0)
                                .allowsHitTesting(activePortal == nil && !showDailyLock)

                                if showDailyLock {
                                    DailyInteractiveLockOverlay(
                                        salonName: liveQueueViewModel.salonName,
                                        shiftDate: liveQueueViewModel.shiftState.shiftDate,
                                        onUnlockQueue: {
                                            presentDailyLockUnlockPrompt()
                                        },
                                        onOpenOwnerHub: {
                                            presentOwnerAuthenticatedHub(tab: .salonInfo)
                                        }
                                    )
                                    .environmentObject(localization)
                                }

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
                                                    techPortalViewModel.signOut()
                                                    liveQueueViewModel.resetInMemoryForFactoryReset()
                                                    ownerHubViewModel.resetInMemoryForFactoryReset()
                                                    localization.setLanguage(.en)
                                                    FairQThemeManager.shared.currentTheme = .warmSpa
                                                    onboardingCoordinator.resetSandbox()
                                                    onboardingCoordinator.route = .quickStartOverSandbox
                                                },
                                                onPostRestoreGateRequired: {
                                                    withAnimation(.easeInOut(duration: 0.2)) {
                                                        activePortal = nil
                                                    }
                                                    liveQueueViewModel.isExternallyObscured = true
                                                    presentPostRestoreOwnerAuthGate()
                                                }
                                            ) {
                                                withAnimation(.easeInOut(duration: 0.2)) {
                                                    activePortal = nil
                                                }
                                                liveQueueViewModel.isExternallyObscured = liveQueueViewModel.isDailyLocked
                                            }
                                            .environmentObject(localization)
                                        case .technicianPortal:
                                            TechnicianPortalFlowView(viewModel: techPortalViewModel) {
                                                withAnimation(.easeInOut(duration: 0.2)) {
                                                    activePortal = nil
                                                }
                                                liveQueueViewModel.isExternallyObscured = liveQueueViewModel.isDailyLocked
                                            }
                                            .environmentObject(localization)
                                        }
                                    }
                                }
                            }
                            .onChange(of: showDailyLock) { locked in
                                if locked {
                                    liveQueueViewModel.isExternallyObscured = true
                                } else if activePortal == nil {
                                    liveQueueViewModel.isExternallyObscured = false
                                }
                            }
                        }
                    }
                }
            }
            .environmentObject(localization)
            .preferredColorScheme(themeManager.currentTheme.isDark ? .dark : .light)
            .fairQAutoDismissKeyboard()
            .alert(
                localization.string(for: "app.notice.title"),
                isPresented: Binding(
                    get: { startupAlertMessage != nil },
                    set: { if !$0 { startupAlertMessage = nil } }
                )
            ) {
                Button(localization.string(for: "common.ok"), role: .cancel) { startupAlertMessage = nil }
            } message: {
                Text(startupAlertMessage ?? "")
            }
            .task {
                guard !isRunningUnitTests else { return }
                let ownerHub = ownerHubViewModel
                if onboardingCoordinator.route == .liveQueue {
                    await ownerHub.reconcileEntitlementStatus()
                }
                await storeKitAdapter.observeTransactionUpdates { snapshot in
                    await MainActor.run {
                        ownerHub.applyStoreEntitlementSnapshot(snapshot)
                    }
                }
            }
            .onAppear {
                liveDisplayManager.isLiveQueueRouteActive = (onboardingCoordinator.route == .liveQueue)
                if onboardingCoordinator.route == .liveQueue && liveQueueViewModel.isDailyLocked {
                    liveQueueViewModel.isExternallyObscured = true
                }
            }
            .onChange(of: onboardingCoordinator.route) { newRoute in
                liveDisplayManager.isLiveQueueRouteActive = (newRoute == .liveQueue)
                if newRoute == .liveQueue && liveQueueViewModel.isDailyLocked {
                    liveQueueViewModel.isExternallyObscured = true
                }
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
                    let didReset = liveQueueViewModel.runMidnightResetIfNeeded(timezoneIdentifier: ownerHubViewModel.timezoneIdentifier)
                    if didReset && activePortal == nil {
                        liveQueueViewModel.isExternallyObscured = liveQueueViewModel.isDailyLocked
                    }
                    Task {
                        await ownerHubViewModel.reconcileEntitlementStatus()
                    }
                }
            }
        }
    }

    private func unlockDailySession() {
        let tz = TimeZone(identifier: ownerHubViewModel.timezoneIdentifier) ?? .current
        do {
            try liveQueueViewModel.authService.markUnlockedToday(timeZone: tz)
        } catch KeychainStoreError.unexpectedStatus(errSecMissingEntitlement) {
            // Unsigned simulator test host without Keychain entitlements.
        } catch {
            NSLog("[FairQ Auth] Failed saving lastUnlockedDate: %@", error.localizedDescription)
        }
        liveQueueViewModel.shiftState.lastUnlockedDate = liveQueueViewModel.shiftState.shiftDate
        if activePortal == nil {
            liveQueueViewModel.isExternallyObscured = false
        }
    }

    private func presentDailyLockUnlockPrompt() {
        liveQueueViewModel.activeAuthRequest = AdaptiveAuthRequest(
            title: liveQueueViewModel.salonName,
            mode: .ownerOnly(ownerMode: liveQueueViewModel.ownerAuthMode, context: .dailyLockUnlock),
            onAuthorized: {
                unlockDailySession()
            }
        )
    }

    private func presentPostRestoreOwnerAuthGate() {
        liveQueueViewModel.activeAuthRequest = AdaptiveAuthRequest(
            title: localization.string(for: "hub.title"),
            mode: .ownerOnly(ownerMode: liveQueueViewModel.ownerAuthMode, context: .postRestoreGate),
            onAuthorized: {
                unlockDailySession()
                ownerHubViewModel.selectedTab = .salonInfo
                liveQueueViewModel.isExternallyObscured = true
                withAnimation(.easeInOut(duration: 0.2)) {
                    activePortal = .ownerHub
                }
            }
        )
    }

    private func presentOwnerAuthenticatedHub(tab: OwnerHubTab) {
        let openHub: () -> Void = {
            unlockDailySession()
            ownerHubViewModel.selectedTab = tab
            liveQueueViewModel.isExternallyObscured = true
            withAnimation(.easeInOut(duration: 0.2)) {
                activePortal = .ownerHub
            }
        }

        // Fail CLOSED on unexpected Keychain errors so Owner Hub is never opened without authentication.
        let hasOwnerCredential: Bool
        do {
            let storedHash = try onboardingCoordinator.keychainStore.get(.ownerCredentialHash)
            hasOwnerCredential = !(storedHash?.isEmpty ?? true)
        } catch KeychainStoreError.unexpectedStatus(errSecMissingEntitlement) {
            hasOwnerCredential = false
        } catch {
            NSLog("[FairQ Auth] Keychain read error on Owner Hub access (failing closed): %@", error.localizedDescription)
            startupAlertMessage = localization.string(for: "app.error.keychain_owner")
            return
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

/// Full-screen Daily Interactive Lock overlay shown whenever `today_local_date != last_unlocked_date`
/// (e.g., after Midnight Auto-Reset or after restoring a `.fairqbackup`), pausing the floor at 0 fps.
private struct DailyInteractiveLockOverlay: View {
    let salonName: String
    let shiftDate: String
    let onUnlockQueue: () -> Void
    let onOpenOwnerHub: () -> Void

    @EnvironmentObject private var localization: LocalizationManager

    var body: some View {
        ZStack {
            Color.black.opacity(0.32)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundColor(FairQTheme.sageTeal)

                VStack(spacing: 4) {
                    Text(salonName)
                        .font(.title2.bold())
                        .foregroundColor(FairQTheme.espresso)
                        .multilineTextAlignment(.center)
                    Text(shiftDate)
                        .font(.subheadline.monospacedDigit())
                        .foregroundColor(FairQTheme.espressoSecondary)
                }

                VStack(spacing: 10) {
                    Button {
                        FairQKeypadFeedback.buttonTap()
                        onUnlockQueue()
                    } label: {
                        Text(localization.string(for: "app.daily_lock.unlock_button"))
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity, minHeight: 50)
                            .background(FairQTheme.sageTeal)
                            .cornerRadius(12)
                    }
                    .buttonStyle(.plain)

                    Button {
                        FairQKeypadFeedback.buttonTap()
                        onOpenOwnerHub()
                    } label: {
                        Text(localization.string(for: "hub.title"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(FairQTheme.espresso)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(FairQTheme.chromeSurface)
                            .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(24)
            .frame(maxWidth: 360)
            .background(FairQTheme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(FairQTheme.borderWarm, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.24), radius: 18, y: 8)
            .padding(20)
        }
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

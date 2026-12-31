import SwiftUI
import UIKit

/// Salon Settings (formerly Owner Management Hub) with Salon, Technicians, Services,
/// History (merged Dashboard), Live Display, Membership, and Backup & Reset tabs.
public struct OwnerHubView: View {
    @ObservedObject public var viewModel: OwnerHubViewModel
    public var liveDisplayManager: LiveDisplayManager?
    @ObservedObject var themeManager = FairQThemeManager.shared
    @EnvironmentObject var localization: LocalizationManager
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    public var isOnline: Bool
    public var onFactoryResetCompleted: () -> Void
    public var onPostRestoreGateRequired: (() -> Void)?
    public var onReturnToQueue: () -> Void

    enum OwnerHubSheet: Identifiable {
        case shareFile(URL)
        case editTech(QueuedTechnician)
        case editService(CatalogServiceOption)

        var id: String {
            switch self {
            case .shareFile(let url): return "share_\(url.path)"
            case .editTech(let tech): return "edit_tech_\(tech.id)"
            case .editService(let svc): return "edit_service_\(svc.id)"
            }
        }
    }

    enum OwnerHubAlert {
        case deleteTech(QueuedTechnician)
        case deleteService(CatalogServiceOption)
    }

    @State var activeSectionId: String?
    @State var salonNameDraft: String = ""
    @State var salonAddressDraft: String = ""
    @State var identityDebounceTask: Task<Void, Never>?

    @State var newTechName: String = ""
    @State var newTechPin: String = "1234"
    @State var newTechGender: CharacterPresetGender = .female
    @State var newTechPresetId: String = "tech_f_01"

    @State var newServiceName: String = ""
    @State var newServicePriceDollars: Double = 35
    @State var newServiceStation: StationType = .nailDesk

    @State var activeSheet: OwnerHubSheet?
    @State var activeAlert: OwnerHubAlert?
    @State var showOfferCodeSheet: Bool = false
    @State var isExportingPDF: Bool = false
    @State var isExportingBackup: Bool = false
    @State var backupErrorMessage: String?
    @State var showCreatedDoneToast: Bool = false
    @State var doneToastDismissTask: Task<Void, Never>?
    @State var focusedPlanIsPro: Bool? = nil

    public init(
        viewModel: OwnerHubViewModel,
        liveDisplayManager: LiveDisplayManager? = nil,
        isOnline: Bool = true,
        onFactoryResetCompleted: @escaping () -> Void = {},
        onPostRestoreGateRequired: (() -> Void)? = nil,
        onReturnToQueue: @escaping () -> Void
    ) {
        self.viewModel = viewModel
        self.liveDisplayManager = liveDisplayManager
        self.isOnline = isOnline
        self.onFactoryResetCompleted = onFactoryResetCompleted
        self.onPostRestoreGateRequired = onPostRestoreGateRequired
        self.onReturnToQueue = onReturnToQueue
        _salonNameDraft = State(initialValue: viewModel.liveQueue.salonName)
        _salonAddressDraft = State(initialValue: viewModel.salonAddress)
    }

    public var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                // Persistent Header across all Salon Settings tabs
                HStack {
                    Text(localization.string(for: "hub.title"))
                        .font(.headline)
                        .foregroundColor(FairQTheme.espresso)
                    Spacer()
                    Button {
                        onReturnToQueue()
                    } label: {
                        Text(localization.string(for: "common.done"))
                            .font(.subheadline.bold())
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(FairQTheme.sageTeal)
                            .cornerRadius(9)
                            .frame(minWidth: 44, minHeight: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(FairQTheme.cardSurface)

                // Tab Strip (Default: Salon; Dashboard merged into History)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        tabButton(.salonInfo, title: localization.string(for: "hub.tab.salon"))
                        tabButton(.technicians, title: localization.string(for: "hub.tab.technicians"))
                        tabButton(.services, title: localization.string(for: "hub.tab.services"))
                        tabButton(.history, title: localization.string(for: "hub.tab.history"))
                        tabButton(.liveDisplay, title: localization.string(for: "hub.tab.live_display"))
                        tabButton(.membership, title: localization.string(for: "hub.tab.membership"))
                        tabButton(.backupAndReset, title: localization.string(for: "hub.tab.backup"))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, horizontalSizeClass == .regular ? 8 : 6)
                }
                .background(FairQTheme.ivoryBackground)

                Divider().background(FairQTheme.borderWarm)

                // Active Tab Content
                Group {
                    switch viewModel.selectedTab {
                    case .salonInfo: salonInfoTab
                    case .technicians: techniciansTab(containerSize: geo.size)
                    case .services: servicesTab(containerSize: geo.size)
                    case .history: historyTab
                    case .liveDisplay:
                        let liveSponsors: AnyView? = shouldShowSponsors ? AnyView(sponsorsAdCard) : nil
                        if let manager = liveDisplayManager {
                            LiveDisplaySettingsTabView(manager: manager, sponsorsBanner: liveSponsors) {
                                viewModel.selectedTab = .membership
                            }
                        } else {
                            FallbackLiveDisplayTabView(
                                viewModel: viewModel,
                                sponsorsBanner: liveSponsors
                            ) {
                                viewModel.selectedTab = .membership
                            }
                        }
                    case .membership: membershipTab(containerSize: geo.size)
                    case .backupAndReset:
                        Tab6BackupAndResetView(
                            viewModel: viewModel,
                            sponsorsBanner: shouldShowSponsors ? AnyView(sponsorsAdCard) : nil,
                            onExportBackup: { password in
                                guard !isExportingBackup else { return }
                                isExportingBackup = true
                                backupErrorMessage = nil
                                Task { @MainActor in
                                    defer { isExportingBackup = false }
                                    do {
                                        let url = try await viewModel.exportEncryptedBackupAsync(
                                            password: password,
                                            language: localization.language
                                        )
                                        backupErrorMessage = nil
                                        activeSheet = .shareFile(url)
                                    } catch {
                                        backupErrorMessage = localization.string(for: "backup.export.error_failed")
                                    }
                                }
                            },
                            onRestoreBackup: { url, password in
                                backupErrorMessage = nil
                                let outcome = try await viewModel.restoreEncryptedBackup(from: url, password: password)
                                if outcome.requiresPostRestoreOwnerAuthGate {
                                    onPostRestoreGateRequired?()
                                }
                            },
                            onFactoryResetCompleted: onFactoryResetCompleted
                        )
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if let backupErrorMessage, viewModel.selectedTab == .backupAndReset {
                    Text(backupErrorMessage)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.red)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background(FairQTheme.ivoryBackground.ignoresSafeArea())
            .overlay {
                FairQDoneToastOverlay(
                    title: localization.string(for: "settings.created.done_toast"),
                    isVisible: showCreatedDoneToast
                )
            }
        }
        .onAppear {
            salonNameDraft = viewModel.liveQueue.salonName
            salonAddressDraft = viewModel.salonAddress
        }
        .onDisappear {
            doneToastDismissTask?.cancel()
            doneToastDismissTask = nil
            identityDebounceTask?.cancel()
            identityDebounceTask = nil
            flushSalonIdentityDrafts()
            viewModel.persistSalonConfig()
        }
        .onChange(of: viewModel.liveQueue.salonName) { newName in
            if salonNameDraft != newName, TextNormalizer.normalizeSingleLine(salonNameDraft) != nil {
                salonNameDraft = newName
            }
        }
        .onChange(of: viewModel.salonAddress) { newAddress in
            if salonAddressDraft != newAddress {
                salonAddressDraft = newAddress
            }
        }
        .alert(
            activeAlertTitle,
            isPresented: Binding(
                get: { activeAlert != nil },
                set: { if !$0 { activeAlert = nil } }
            ),
            presenting: activeAlert
        ) { alert in
            switch alert {
            case .deleteTech(let tech):
                Button(localization.string(for: "common.cancel"), role: .cancel) {
                    activeAlert = nil
                }
                Button(localization.string(for: "settings.tech.action.delete"), role: .destructive) {
                    _ = viewModel.softDeleteTechnician(techId: tech.id)
                    activeAlert = nil
                }
            case .deleteService(let svc):
                Button(localization.string(for: "common.cancel"), role: .cancel) {
                    activeAlert = nil
                }
                Button(localization.string(for: "settings.tech.action.delete"), role: .destructive) {
                    viewModel.deleteService(id: svc.id)
                    activeAlert = nil
                }
            }
        } message: { alert in
            switch alert {
            case .deleteTech(let tech):
                Text(
                    localization.string(
                        for: "settings.tech.delete_confirm_message",
                        params: ["name": tech.displayName]
                    )
                )
            case .deleteService(let svc):
                Text(
                    localization.string(
                        for: "settings.services.delete_confirm_message",
                        params: ["name": svc.name]
                    )
                )
            }
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .shareFile(let url):
                ActivityShareSheet(items: [url])
            case .editTech(let tech):
                EditTechnicianSheet(
                    technician: tech,
                    cache: viewModel.liveQueue.characterCache,
                    onSave: { newName, newPresetId, newPin in
                        viewModel.updateTechnician(
                            techId: tech.id,
                            displayName: newName,
                            presetId: newPresetId,
                            newPin4: newPin
                        )
                    }
                )
                .environmentObject(localization)
            case .editService(let service):
                EditServiceSheet(
                    service: service,
                    furnitureStore: viewModel.liveQueue.furnitureStore,
                    onSave: { newName, newPriceCents, newStation, newCategory in
                        viewModel.updateService(
                            id: service.id,
                            name: newName,
                            priceCents: newPriceCents,
                            stationType: newStation,
                            categoryName: newCategory
                        )
                    }
                )
                .environmentObject(localization)
            }
        }
    }

    var activeAlertTitle: String {
        switch activeAlert {
        case .deleteTech:
            return localization.string(for: "settings.tech.delete_confirm_title")
        case .deleteService:
            return localization.string(for: "settings.services.delete_confirm_title")
        case nil:
            return ""
        }
    }

    func flushSalonIdentityDrafts() {
        identityDebounceTask?.cancel()
        identityDebounceTask = nil
        if let normalizedName = TextNormalizer.normalizeSingleLine(salonNameDraft),
           viewModel.liveQueue.salonName != normalizedName {
            viewModel.liveQueue.salonName = normalizedName
        }
        if viewModel.salonAddress != salonAddressDraft {
            viewModel.salonAddress = salonAddressDraft
        }
    }

    func scheduleIdentityDraftFlush() {
        identityDebounceTask?.cancel()
        identityDebounceTask = Task { @MainActor in
            do {
                try await Task.sleep(nanoseconds: 350_000_000)
            } catch {
                // Expected cancellation while user continues typing.
                return
            }
            guard !Task.isCancelled else { return }
            flushSalonIdentityDrafts()
        }
    }

    func triggerCreatedDoneToast() {
        doneToastDismissTask?.cancel()
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
            showCreatedDoneToast = true
        }
        doneToastDismissTask = Task { @MainActor in
            do {
                try await Task.sleep(nanoseconds: 1_000_000_000)
            } catch {
                // Cancelled when another creation toast is triggered or view disappears.
                return
            }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.3)) {
                showCreatedDoneToast = false
            }
        }
    }

    var shouldShowSponsors: Bool {
        viewModel.entitlementState.currentTier == .free
            && isOnline
            && activeSheet == nil
            && !showOfferCodeSheet
    }

    @ViewBuilder
    var sponsorsAdCard: some View {
        if shouldShowSponsors {
            SponsorsAdCardView(
                title: localization.string(for: "ads.sponsors.title"),
                placeholderText: localization.string(for: "ads.sponsors.placeholder"),
                provider: viewModel.adProvider,
                adUnitID: "fairq-owner-hub-banner",
                isAllowed: true
            )
        }
    }

    func tabButton(_ tab: OwnerHubTab, title: String) -> some View {
        let selected = (viewModel.selectedTab == tab)
        let isCompactScreen = (horizontalSizeClass != .regular)
        return Button {
            viewModel.selectedTab = tab
            activeSectionId = nil
            focusedPlanIsPro = nil
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(selected ? .white : FairQTheme.espresso)
                .padding(.horizontal, 17)
                .padding(.vertical, isCompactScreen ? 12 : 16)
                .frame(minWidth: 48, minHeight: isCompactScreen ? 44 : 52)
                .background(selected ? FairQTheme.sageTeal : FairQTheme.cardSurface)
                .cornerRadius(10)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct LabeledContentRow: View {
    let label: String
    let value: String

    init(_ label: String, _ value: String) {
        self.label = label
        self.value = value
    }

    var body: some View {
        HStack {
            Text(label).foregroundColor(FairQTheme.espresso)
            Spacer()
            Text(value)
                .foregroundColor(FairQTheme.espressoSecondary)
                .font(.subheadline.bold().monospacedDigit())
        }
    }
}

struct FallbackLiveDisplayTabView: View {
    @ObservedObject var viewModel: OwnerHubViewModel
    let sponsorsBanner: AnyView?
    let onOpenMembership: () -> Void
    @EnvironmentObject private var localization: LocalizationManager
    @State private var fallbackManager: LiveDisplayManager?

    var body: some View {
        Group {
            if let manager = fallbackManager {
                LiveDisplaySettingsTabView(
                    manager: manager,
                    sponsorsBanner: sponsorsBanner,
                    onOpenMembership: onOpenMembership
                )
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(FairQTheme.ivoryBackground)
            }
        }
        .onAppear {
            if fallbackManager == nil {
                fallbackManager = LiveDisplayManager(
                    liveQueue: viewModel.liveQueue,
                    ownerHub: viewModel,
                    localization: localization,
                    enableSystemSideEffects: false
                )
            }
        }
    }
}

struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

import StoreKit
import SwiftUI
import UIKit

/// Owner Management Hub (Dashboard + Tabs 1–5) with persistent `"View / Open Queue"` header
/// and Free-tier BannerAdSlotView governed strictly by `AdVisibilityPolicy`.
public struct OwnerHubView: View {
    @ObservedObject public var viewModel: OwnerHubViewModel
    public var liveDisplayManager: LiveDisplayManager?
    @ObservedObject private var themeManager = FairQThemeManager.shared
    @EnvironmentObject private var localization: LocalizationManager
    public var isOnline: Bool
    public var onReturnToQueue: () -> Void

    @State private var newTechName: String = ""
    @State private var newTechPin: String = "1234"
    @State private var newServiceName: String = ""
    @State private var newServicePrice: String = "35"
    @State private var newServiceStation: StationType = .nailDesk
    @State private var showShareSheet: Bool = false
    @State private var showOfferCodeSheet: Bool = false

    public init(
        viewModel: OwnerHubViewModel,
        liveDisplayManager: LiveDisplayManager? = nil,
        isOnline: Bool = true,
        onReturnToQueue: @escaping () -> Void
    ) {
        self.viewModel = viewModel
        self.liveDisplayManager = liveDisplayManager
        self.isOnline = isOnline
        self.onReturnToQueue = onReturnToQueue
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Persistent Header across Dashboard & Tabs 1-5
            HStack {
                Text(localization.string(for: "hub.title"))
                    .font(.headline)
                    .foregroundColor(FairQTheme.espresso)
                Spacer()
                Button {
                    onReturnToQueue()
                } label: {
                    Label("View / Open Queue", systemImage: "arrow.uturn.left")
                        .font(.subheadline.bold())
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(FairQTheme.sageTeal)
                        .cornerRadius(9)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(FairQTheme.cardSurface)

            // Tab Strip
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    tabButton(.dashboard, title: "Dashboard")
                    tabButton(.salonInfo, title: localization.string(for: "hub.tab.salon"))
                    tabButton(.technicians, title: localization.string(for: "hub.tab.technicians"))
                    tabButton(.services, title: localization.string(for: "hub.tab.services"))
                    tabButton(.history, title: localization.string(for: "hub.tab.history"))
                    tabButton(.liveDisplay, title: localization.string(for: "hub.tab.live_display"))
                    tabButton(.membership, title: localization.string(for: "hub.tab.membership"))
                    tabButton(.backupAndReset, title: localization.string(for: "hub.tab.backup"))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            }
            .background(FairQTheme.ivoryBackground)

            Divider().background(FairQTheme.borderWarm)

            // Active Tab Content
            Group {
                switch viewModel.selectedTab {
                case .dashboard: dashboardTab
                case .salonInfo: salonInfoTab
                case .technicians: techniciansTab
                case .services: servicesTab
                case .history: historyTab
                case .liveDisplay:
                    if let manager = liveDisplayManager {
                        LiveDisplaySettingsTabView(manager: manager) {
                            viewModel.selectedTab = .membership
                        }
                    } else {
                        LiveDisplaySettingsTabView(
                            manager: LiveDisplayManager(
                                liveQueue: viewModel.liveQueue,
                                ownerHub: viewModel,
                                localization: localization,
                                enableSystemSideEffects: false
                            )
                        ) {
                            viewModel.selectedTab = .membership
                        }
                    }
                case .membership: membershipTab
                case .backupAndReset: Tab6BackupAndResetView(viewModel: viewModel)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Free-tier online-only Banner Ad Slot (collapses with zero gap when paid/offline/sensitive screen or modal open)
            BannerAdSlotView(
                provider: viewModel.adProvider,
                adUnitID: "fairq-owner-hub-banner",
                isAllowed: AdVisibilityPolicy.shouldShowBannerAd(
                    currentTier: viewModel.entitlementState.currentTier,
                    screen: .authenticatedOwnerHub,
                    isOnline: isOnline,
                    isSensitiveModalOrSheetOpen: showShareSheet
                        || showOfferCodeSheet
                        || viewModel.selectedTab == .membership
                        || viewModel.selectedTab == .backupAndReset
                )
            )
        }
        .background(FairQTheme.ivoryBackground.ignoresSafeArea())
        .sheet(isPresented: $showShareSheet) {
            if let url = viewModel.exportedPDFURL {
                ActivityShareSheet(items: [url])
            }
        }
    }

    private func tabButton(_ tab: OwnerHubTab, title: String) -> some View {
        let selected = (viewModel.selectedTab == tab)
        return Button {
            viewModel.selectedTab = tab
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(selected ? .white : FairQTheme.espresso)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(selected ? FairQTheme.sageTeal : FairQTheme.cardSurface)
                .cornerRadius(8)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - Dashboard

    private var dashboardTab: some View {
        let metrics = viewModel.activeShiftMetrics
        let snap = viewModel.liveQueue.rosterSnapshot
        return Form {
            Section(header: Text("Live Shift (\(metrics.shiftDate) — In-Progress)")) {
                LabeledContentRow("Served Clients", "\(metrics.servedClientsCount)")
                LabeledContentRow("Active Technicians", "\(viewModel.liveQueue.activeTechnicianCount) / \(viewModel.entitlementState.effectiveTechnicianCap)")
                LabeledContentRow("Busy / Idle / On Break", "\(snap.busy.count) / \(snap.idle.count) / \(snap.onBreak.count)")
                LabeledContentRow("Total Points", "\(QueueMath.formatTenths(metrics.totalTenths)) pts")
                LabeledContentRow("Shift Revenue", String(format: "$%.2f", Double(metrics.totalRevenueCents) / 100.0))
            }

            if viewModel.liveQueue.shiftState.clockTamperingDetected {
                Section {
                    Text("Device Date/Time Mismatch — Midnight Auto-Reset paused until clock is corrected.")
                        .foregroundColor(.red)
                        .font(.caption.bold())
                }
            }
        }
    }

    // MARK: - Tab 1: Salon Information + Embedded 0-fps Static Floor Preview

    private var salonInfoTab: some View {
        Form {
            Section(header: Text("Live Static Floor Preview (0 fps)")) {
                SalonFloorView(
                    activeTechnicianCount: viewModel.liveQueue.activeTechnicianCount,
                    renderMode: .staticMode,
                    isObscured: false,
                    seasonalTheme: viewModel.liveQueue.seasonalTheme,
                    floorTileStyle: viewModel.liveQueue.floorTileStyle,
                    wallSlatStyle: viewModel.liveQueue.wallSlatStyle,
                    ongDiaAltarStyle: viewModel.liveQueue.ongDiaAltarStyle,
                    waterFountainStyle: viewModel.liveQueue.waterFountainStyle,
                    technicians: viewModel.liveQueue.floorTechRenderStates,
                    waitingClientPresetIds: viewModel.liveQueue.waitingClientPresetIds,
                    furnitureStore: viewModel.liveQueue.furnitureStore,
                    characterCache: viewModel.liveQueue.characterCache,
                    aquarium: viewModel.liveQueue.aquarium
                )
                .frame(height: 220)
                .cornerRadius(12)
            }

            Section(header: Text("Salon Identity & Timezone")) {
                TextField("Salon Name", text: $viewModel.liveQueue.salonName)
                TextField("Salon Address (Optional)", text: $viewModel.salonAddress)
                Picker("Timezone", selection: Binding(
                    get: { viewModel.timezoneIdentifier },
                    set: { viewModel.updateTimezone(to: $0) }
                )) {
                    ForEach(TimeZone.knownTimeZoneIdentifiers, id: \.self) { tz in
                        Text(tz).tag(tz)
                    }
                }
            }

            Section(header: Text(localization.string(for: "theme.section"))) {
                Picker(localization.string(for: "theme.section"), selection: $themeManager.currentTheme) {
                    ForEach(InterfaceTheme.allCases, id: \.self) { theme in
                        Text(localization.string(for: theme.localizationKey)).tag(theme)
                    }
                }
            }

            Section(header: Text(localization.string(for: "floor.options.section"))) {
                Picker("Floor Mode", selection: $viewModel.liveQueue.renderMode) {
                    Text("Live").tag(FloorRenderMode.live)
                    Text("Static").tag(FloorRenderMode.staticMode)
                }
                .pickerStyle(.segmented)

                Picker(localization.string(for: "floor.tile.section"), selection: $viewModel.liveQueue.floorTileStyle) {
                    Text(localization.string(for: "floor.tile.oak_plank")).tag(FloorTileStyle.oakPlank)
                    Text(localization.string(for: "floor.tile.cream_marble")).tag(FloorTileStyle.creamMarble)
                    Text(localization.string(for: "floor.tile.blush_checker")).tag(FloorTileStyle.blushChecker)
                    Text(localization.string(for: "floor.tile.slate_porcelain")).tag(FloorTileStyle.slatePorcelain)
                    Text(localization.string(for: "floor.tile.sage_ceramic")).tag(FloorTileStyle.sageCeramic)
                    Text(localization.string(for: "floor.tile.travertine_sand")).tag(FloorTileStyle.travertineSand)
                }

                Picker(localization.string(for: "floor.altar.label"), selection: $viewModel.liveQueue.ongDiaAltarStyle) {
                    Text(localization.string(for: "floor.altar.none")).tag(OngDiaAltarStyle.none)
                    Text(localization.string(for: "floor.altar.rosewood")).tag(OngDiaAltarStyle.rosewood)
                    Text(localization.string(for: "floor.altar.honey_oak")).tag(OngDiaAltarStyle.honeyOak)
                    Text(localization.string(for: "floor.altar.cream_walnut")).tag(OngDiaAltarStyle.creamWalnut)
                }

                Picker(localization.string(for: "floor.fountain.label"), selection: $viewModel.liveQueue.waterFountainStyle) {
                    Text(localization.string(for: "floor.fountain.none")).tag(WaterFountainStyle.none)
                    Text(localization.string(for: "floor.fountain.zen_bamboo")).tag(WaterFountainStyle.zenBamboo)
                    Text(localization.string(for: "floor.fountain.lotus_ceramic")).tag(WaterFountainStyle.lotusCeramic)
                    Text(localization.string(for: "floor.fountain.terracotta_urn")).tag(WaterFountainStyle.terracottaUrn)
                }

                Picker("Seasonal Theme", selection: $viewModel.liveQueue.seasonalTheme) {
                    Text("None").tag(SeasonalFloorTheme.none)
                    Text("New Year").tag(SeasonalFloorTheme.newYear)
                    Text("Lunar New Year").tag(SeasonalFloorTheme.lunarNewYear)
                    Text("Summer").tag(SeasonalFloorTheme.summer)
                    Text("Fall").tag(SeasonalFloorTheme.fall)
                    Text("Halloween").tag(SeasonalFloorTheme.halloween)
                    Text("Winter").tag(SeasonalFloorTheme.winter)
                }
            }

            Section(header: Text(localization.string(for: "wall.slats.section"))) {
                Picker(localization.string(for: "wall.slats.section"), selection: $viewModel.liveQueue.wallSlatStyle) {
                    Text(localization.string(for: "wall.slats.warm_oak")).tag(WallSlatStyle.warmOak)
                    Text(localization.string(for: "wall.slats.space_gray")).tag(WallSlatStyle.spaceGray)
                    Text(localization.string(for: "wall.slats.sage_green")).tag(WallSlatStyle.sageGreen)
                    Text(localization.string(for: "wall.slats.warm_beige")).tag(WallSlatStyle.warmBeige)
                }
            }

            Section(header: Text("Late Rule & Uniform")) {

                Picker("Uniform Mode", selection: $viewModel.uniformMode) {
                    Text("Preset Colors").tag(UniformMode.presetColors)
                    Text("Salon Uniform Color").tag(UniformMode.salonUniform)
                }
                .pickerStyle(.segmented)

                Toggle("Late Rule Enabled", isOn: Binding(
                    get: { viewModel.liveQueue.shiftState.lateRule.enabled },
                    set: { viewModel.setLateRuleEnabled($0) }
                ))
                if viewModel.liveQueue.shiftState.lateRule.enabled {
                    Stepper(
                        "Grace Period: \(viewModel.liveQueue.shiftState.lateRule.graceMinutes) min",
                        value: Binding(
                            get: { viewModel.liveQueue.shiftState.lateRule.graceMinutes },
                            set: { viewModel.setLateRuleGraceMinutes($0) }
                        ),
                        in: 0...120,
                        step: 5
                    )
                }
            }
        }
    }

    // MARK: - Tab 2: My Technicians

    private var techniciansTab: some View {
        let techs = viewModel.liveQueue.shiftState.technicians.values
            .filter { $0.activeStatus != .deleted }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }

        return Form {
            Section(header: Text("Add Technician")) {
                TextField("Technician Display Name", text: $newTechName)
                    .autocorrectionDisabled(true)
                TextField("4-Digit PIN", text: $newTechPin)
                    .keyboardType(.numberPad)
                    .autocorrectionDisabled(true)
                Button("Add Technician") {
                    if viewModel.addTechnician(displayName: newTechName, pin4: newTechPin) != nil {
                        newTechName = ""
                        newTechPin = String(format: "%04d", Int.random(in: 0...9999))
                    }
                }
            }

            if let err = viewModel.lastErrorMessage {
                Section {
                    Text(err).font(.caption).foregroundColor(.red)
                }
            }

            Section(header: Text("Technicians (\(techs.count))")) {
                ForEach(techs, id: \.id) { tech in
                    HStack(spacing: 10) {
                        BustAvatarView(presetId: tech.presetId, displayName: tech.displayName, size: 36, cache: viewModel.liveQueue.characterCache)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading) {
                            Text(tech.displayName).font(.subheadline.bold()).foregroundColor(FairQTheme.espresso)
                            Text("\(tech.presetId) • \(tech.activeStatus.rawValue)")
                                .font(.caption)
                                .foregroundColor(FairQTheme.espressoSecondary)
                        }
                        Spacer()
                        if tech.activeStatus == .pausedDowngrade {
                            Button {
                                _ = viewModel.reactivatePausedTechnician(techId: tech.id)
                            } label: {
                                Text("Reactivate")
                                    .font(.caption.bold())
                                    .foregroundColor(FairQTheme.sageTeal)
                                    .frame(minWidth: 44, minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.borderless)
                        }
                        Button(role: .destructive) {
                            _ = viewModel.softDeleteTechnician(techId: tech.id)
                        } label: {
                            Text("Delete")
                                .font(.caption.weight(.semibold))
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
        }
    }

    // MARK: - Tab 3: Salon Services

    private var servicesTab: some View {
        Form {
            Section(header: Text("Appointment Point Reduction %")) {
                Stepper(
                    viewModel.liveQueue.appointmentReductionPct == 0 ? "Off (0%)" : "-\(viewModel.liveQueue.appointmentReductionPct)% pts",
                    value: $viewModel.liveQueue.appointmentReductionPct,
                    in: 0...40,
                    step: 5
                )
            }

            Section(header: Text("Add Service")) {
                TextField("Service Name", text: $newServiceName)
                TextField("Price ($)", text: $newServicePrice).keyboardType(.decimalPad)
                Picker("Station", selection: $newServiceStation) {
                    Text("Nail Desk").tag(StationType.nailDesk)
                    Text("Pedicure Chair").tag(StationType.pedicure)
                }
                Button("Save Service") {
                    let cents = Int(((Double(newServicePrice) ?? 0) * 100).rounded())
                    if viewModel.addService(
                        name: newServiceName,
                        priceCents: max(0, cents),
                        stationType: newServiceStation,
                        categoryName: SalonConstants.protectedCategoryCanonicalName
                    ) {
                        newServiceName = ""
                    }
                }
            }

            Section(header: Text("Catalog (\(viewModel.liveQueue.catalogServices.count))")) {
                ForEach(viewModel.liveQueue.catalogServices) { svc in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(svc.name).font(.subheadline.bold())
                            Text(svc.categoryName).font(.caption).foregroundColor(FairQTheme.espressoSecondary)
                        }
                        Spacer()
                        Text(String(format: "$%.2f • %@ pts", Double(svc.priceCents) / 100.0, QueueMath.formatTenths(svc.baseTenths)))
                            .font(.caption.monospacedDigit())
                    }
                }
            }
        }
    }

    // MARK: - Tab 4: Shift History & Bundled-Font PDF Export

    private var historyTab: some View {
        let summary = viewModel.activeShiftMetrics
        return Form {
            Section(header: Text("Active Shift — \(summary.shiftDate) (In-Progress)")) {
                LabeledContentRow("Served Clients", "\(summary.servedClientsCount)")
                LabeledContentRow("Total Points", "\(QueueMath.formatTenths(summary.totalTenths)) pts")
                if !viewModel.omitDollarValuesInPDF {
                    LabeledContentRow("Revenue", String(format: "$%.2f", Double(summary.totalRevenueCents) / 100.0))
                }
                Toggle("Omit Dollar Values in PDF", isOn: $viewModel.omitDollarValuesInPDF)
                Button {
                    if (try? viewModel.exportActiveShiftPDF(localization: localization)) != nil {
                        showShareSheet = true
                    }
                } label: {
                    Label("Export UTF-8 PDF (Bundled NotoSans)", systemImage: "square.and.arrow.up")
                        .font(.subheadline.bold())
                        .foregroundColor(FairQTheme.sageTeal)
                }
            }

            Section(header: Text("Per-Technician Breakdown")) {
                ForEach(summary.techTotals) { row in
                    LabeledContentRow(row.displayName, "\(row.turnCount) turns • \(QueueMath.formatTenths(row.totalTenths)) pts")
                }
            }
        }
    }

    // MARK: - Tab 5: Membership

    private var membershipTab: some View {
        Form {
            Section(header: Text("Current Membership")) {
                LabeledContentRow("Tier", viewModel.entitlementState.currentTier.rawValue.capitalized)
                LabeledContentRow("Active Techs / Cap", "\(viewModel.liveQueue.activeTechnicianCount) / \(viewModel.entitlementState.effectiveTechnicianCap)")
                if let pending = viewModel.entitlementState.pendingDowngradeTier {
                    Text("Pending Downgrade to \(pending.rawValue.capitalized) at next safe window.")
                        .font(.caption)
                        .foregroundColor(FairQTheme.upNextCoralText)
                }
            }

            Section(header: Text("Plans")) {
                Button("Upgrade to Standard ($12/mo — up to 12 techs, 2 live displays)") {
                    Task { _ = await viewModel.storeAdapter.purchase(productId: FairQProductIDs.standardMonthly) }
                }
                Button("Upgrade to Pro ($18/mo — up to 25 techs, 5 live displays)") {
                    Task { _ = await viewModel.storeAdapter.purchase(productId: FairQProductIDs.proMonthly) }
                }
                Button(localization.string(for: "hub.membership.redeem_code")) {
                    presentOfferCodeRedemption()
                }
                Button("Restore Purchases") {
                    Task { await viewModel.restorePurchases() }
                }
            }
        }
        .modifier(OfferCodeRedemptionModifier(isPresented: $showOfferCodeSheet) {
            Task { await viewModel.restorePurchases() }
        })
    }

    private func presentOfferCodeRedemption() {
        if #available(iOS 16.0, *) {
            showOfferCodeSheet = true
        } else {
            SKPaymentQueue.default().presentCodeRedemptionSheet()
        }
    }
}

private struct OfferCodeRedemptionModifier: ViewModifier {
    @Binding var isPresented: Bool
    let onComplete: () -> Void

    func body(content: Content) -> some View {
        if #available(iOS 16.0, *) {
            content.offerCodeRedemption(isPresented: $isPresented) { _ in
                onComplete()
            }
        } else {
            content
        }
    }
}

private struct LabeledContentRow: View {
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

private struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

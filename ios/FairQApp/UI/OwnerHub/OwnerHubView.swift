import StoreKit
import SwiftUI
import UIKit

/// Salon Settings (formerly Owner Management Hub) with Salon, Technicians, Services,
/// History (merged Dashboard), Live Display, Membership, and Backup & Reset tabs.
public struct OwnerHubView: View {
    @ObservedObject public var viewModel: OwnerHubViewModel
    public var liveDisplayManager: LiveDisplayManager?
    @ObservedObject private var themeManager = FairQThemeManager.shared
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public var isOnline: Bool
    public var onFactoryResetCompleted: () -> Void
    public var onReturnToQueue: () -> Void

    @State private var activeSectionId: String?

    @State private var newTechName: String = ""
    @State private var newTechPin: String = "1234"
    @State private var newTechGender: CharacterPresetGender = .female
    @State private var newTechPresetId: String = "tech_f_01"
    @State private var editingTech: QueuedTechnician?

    @State private var newServiceName: String = ""
    @State private var newServicePriceDollars: Double = 35
    @State private var newServiceStation: StationType = .nailDesk
    @State private var editingService: CatalogServiceOption?

    @State private var shareFileItem: OwnerHubShareFile?
    @State private var showOfferCodeSheet: Bool = false
    @State private var backupErrorMessage: String?
    @State private var techPendingDelete: QueuedTechnician?
    @State private var servicePendingDelete: CatalogServiceOption?
    @State private var showCreatedDoneToast: Bool = false
    @State private var doneToastDismissTask: Task<Void, Never>?
    @State private var focusedPlanIsPro: Bool? = nil

    public init(
        viewModel: OwnerHubViewModel,
        liveDisplayManager: LiveDisplayManager? = nil,
        isOnline: Bool = true,
        onFactoryResetCompleted: @escaping () -> Void = {},
        onReturnToQueue: @escaping () -> Void
    ) {
        self.viewModel = viewModel
        self.liveDisplayManager = liveDisplayManager
        self.isOnline = isOnline
        self.onFactoryResetCompleted = onFactoryResetCompleted
        self.onReturnToQueue = onReturnToQueue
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
                            LiveDisplaySettingsTabView(
                                manager: LiveDisplayManager(
                                    liveQueue: viewModel.liveQueue,
                                    ownerHub: viewModel,
                                    localization: localization,
                                    enableSystemSideEffects: false
                                ),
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
                                do {
                                    let url = try viewModel.exportEncryptedBackup(
                                        password: password,
                                        language: localization.language
                                    )
                                    backupErrorMessage = nil
                                    shareFileItem = OwnerHubShareFile(url: url)
                                } catch {
                                    backupErrorMessage = "Could not export backup. Please check your backup password."
                                }
                            },
                            onRestoreBackup: { url, password in
                                backupErrorMessage = nil
                                _ = try await viewModel.restoreEncryptedBackup(from: url, password: password)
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
        .alert(
            localization.string(for: "settings.tech.delete_confirm_title"),
            isPresented: Binding(
                get: { techPendingDelete != nil },
                set: { if !$0 { techPendingDelete = nil } }
            ),
            presenting: techPendingDelete
        ) { tech in
            Button(localization.string(for: "common.cancel"), role: .cancel) {
                techPendingDelete = nil
            }
            Button(localization.string(for: "settings.tech.action.delete"), role: .destructive) {
                _ = viewModel.softDeleteTechnician(techId: tech.id)
                techPendingDelete = nil
            }
        } message: { tech in
            Text(
                localization.string(
                    for: "settings.tech.delete_confirm_message",
                    params: ["name": tech.displayName]
                )
            )
        }
        .alert(
            localization.string(for: "settings.services.delete_confirm_title"),
            isPresented: Binding(
                get: { servicePendingDelete != nil },
                set: { if !$0 { servicePendingDelete = nil } }
            ),
            presenting: servicePendingDelete
        ) { svc in
            Button(localization.string(for: "common.cancel"), role: .cancel) {
                servicePendingDelete = nil
            }
            Button(localization.string(for: "settings.tech.action.delete"), role: .destructive) {
                viewModel.deleteService(id: svc.id)
                servicePendingDelete = nil
            }
        } message: { svc in
            Text(
                localization.string(
                    for: "settings.services.delete_confirm_message",
                    params: ["name": svc.name]
                )
            )
        }
        .sheet(item: $shareFileItem) { item in
            ActivityShareSheet(items: [item.url])
        }
        .sheet(item: $editingTech) { tech in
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
        }
        .sheet(item: $editingService) { service in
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

    private func triggerCreatedDoneToast() {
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

    private var shouldShowSponsors: Bool {
        viewModel.entitlementState.currentTier == .free
            && isOnline
            && shareFileItem == nil
            && !showOfferCodeSheet
            && editingTech == nil
            && editingService == nil
    }

    @ViewBuilder
    private var sponsorsAdCard: some View {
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

    private func tabButton(_ tab: OwnerHubTab, title: String) -> some View {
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

    // MARK: - Salon Tab

    private var uniformColorBinding: Binding<Color> {
        Binding(
            get: { Color.fromHex(viewModel.uniformColorHex) },
            set: { newColor in
                viewModel.uniformColorHex = newColor.toHexString()
            }
        )
    }

    private var salonInfoTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                sponsorsAdCard

                SalonSettingsSectionCard(
                    id: "salon.identity",
                    title: localization.string(for: "settings.salon.section.identity"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 5) {
                            fieldTitle(localization.string(for: "settings.salon.name.label"))
                            styledTextField(
                                localization.string(for: "settings.salon.name.label"),
                                text: $viewModel.liveQueue.salonName
                            )
                            if TextNormalizer.normalizeSingleLine(viewModel.liveQueue.salonName) == nil {
                                Text(localization.string(for: "settings.salon.name.error_blank"))
                                    .font(.caption)
                                    .foregroundColor(.red)
                            }
                            optionTip(localization.string(for: "settings.salon.name.tip"))
                        }

                        Divider()

                        VStack(alignment: .leading, spacing: 5) {
                            fieldTitle(localization.string(for: "settings.salon.address.label"))
                            styledTextField(
                                localization.string(for: "settings.salon.address.placeholder"),
                                text: $viewModel.salonAddress
                            )
                            optionTip(localization.string(for: "settings.salon.address.tip"))
                        }

                        Divider()

                        VStack(alignment: .leading, spacing: 5) {
                            FairQInlineMenuPickerRow(
                                title: localization.string(for: "settings.salon.timezone.label"),
                                selection: Binding(
                                    get: { viewModel.timezoneIdentifier },
                                    set: { viewModel.updateTimezone(to: $0) }
                                ),
                                options: FairQTimeZones.americaAndCanadaIdentifiers(including: viewModel.timezoneIdentifier).map { ($0, $0) },
                                isBoldTitle: true,
                                onSelect: { activeSectionId = "salon.identity" }
                            )
                            optionTip(localization.string(for: "settings.salon.timezone.tip"))
                        }

                        Divider()

                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 12) {
                                fieldTitle(localization.string(for: "settings.salon.language.label"))
                                Spacer()
                                FairQSegmentedControl(
                                    selection: Binding(
                                        get: { localization.language },
                                        set: { localization.setLanguage($0) }
                                    ),
                                    options: [
                                        (.en, "English"),
                                        (.vi, "Tiếng Việt")
                                    ],
                                    onSelect: { activeSectionId = "salon.identity" }
                                )
                                .frame(maxWidth: 240)
                            }
                            optionTip(localization.string(for: "settings.salon.language.tip"))
                        }
                    }
                }

                SalonSettingsSectionCard(
                    id: "salon.theme",
                    title: localization.string(for: "theme.section"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 6) {
                        FairQInlineMenuPickerRow(
                            title: localization.string(for: "theme.section"),
                            selection: $themeManager.currentTheme,
                            options: InterfaceTheme.allCases.map { ($0, localization.string(for: $0.localizationKey)) },
                            isBoldTitle: true,
                            onSelect: { activeSectionId = "salon.theme" }
                        )
                        optionTip(localization.string(for: "settings.salon.theme.tip"))
                    }
                }

                SalonSettingsSectionCard(
                    id: "salon.design",
                    title: localization.string(for: "settings.salon.section.design_and_preview"),
                    activeSection: $activeSectionId
                ) {
                    Group {
                        if horizontalSizeClass == .regular {
                            HStack(alignment: .top, spacing: 18) {
                                salonDesignOptionsColumn
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                salonFloorPreviewColumn
                                    .frame(maxWidth: .infinity, alignment: .top)
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 16) {
                                salonFloorPreviewColumn
                                Divider()
                                salonDesignOptionsColumn
                            }
                        }
                    }
                }

                SalonSettingsSectionCard(
                    id: "salon.uniform",
                    title: localization.string(for: "settings.salon.section.uniform"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            fieldTitle(localization.string(for: "settings.salon.uniform.mode_label"))
                            FairQSegmentedControl(
                                selection: $viewModel.uniformMode,
                                options: [
                                    (.presetColors, localization.string(for: "settings.salon.uniform.preset")),
                                    (.salonUniform, localization.string(for: "settings.salon.uniform.salon_color"))
                                ],
                                onSelect: { activeSectionId = "salon.uniform" }
                            )
                        }

                        if viewModel.uniformMode == .salonUniform {
                            Divider()
                            VStack(alignment: .leading, spacing: 5) {
                                ColorPicker(
                                    localization.string(for: "settings.salon.uniform.color_label"),
                                    selection: uniformColorBinding,
                                    supportsOpacity: false
                                )
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(FairQTheme.espresso)
                                optionTip(localization.string(for: "settings.salon.uniform.color_tip"))
                            }
                        }

                        Divider()

                        uniformPreviewBlock
                    }
                }

                SalonSettingsSectionCard(
                    id: "salon.logics",
                    title: localization.string(for: "settings.salon.section.queue_logics"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 5) {
                            Toggle(
                                localization.string(for: "settings.salon.late_rule.label"),
                                isOn: Binding(
                                    get: { viewModel.liveQueue.shiftState.lateRule.enabled },
                                    set: {
                                        activeSectionId = "salon.logics"
                                        viewModel.setLateRuleEnabled($0)
                                    }
                                )
                            )
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(FairQTheme.espresso)
                            .tint(FairQTheme.sageTeal)
                            optionTip(localization.string(for: "settings.salon.late_rule.tip"))
                        }

                        if viewModel.liveQueue.shiftState.lateRule.enabled {
                            Divider()
                            VStack(alignment: .leading, spacing: 5) {
                                Stepper(
                                    localization.string(
                                        for: "settings.salon.grace.label",
                                        params: ["minutes": "\(viewModel.liveQueue.shiftState.lateRule.graceMinutes)"]
                                    ),
                                    value: Binding(
                                        get: { viewModel.liveQueue.shiftState.lateRule.graceMinutes },
                                        set: {
                                            activeSectionId = "salon.logics"
                                            viewModel.setLateRuleGraceMinutes($0)
                                        }
                                    ),
                                    in: 0...120,
                                    step: 5
                                )
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(FairQTheme.espresso)
                                optionTip(localization.string(for: "settings.salon.grace.tip"))
                            }
                        }

                        Divider()

                        VStack(alignment: .leading, spacing: 5) {
                            Stepper(
                                viewModel.liveQueue.appointmentReductionPct == 0
                                    ? localization.string(for: "settings.salon.appt_reduction.off")
                                    : localization.string(
                                        for: "settings.salon.appt_reduction.value",
                                        params: ["pct": "\(viewModel.liveQueue.appointmentReductionPct)"]
                                    ),
                                value: Binding(
                                    get: { viewModel.liveQueue.appointmentReductionPct },
                                    set: {
                                        activeSectionId = "salon.logics"
                                        viewModel.liveQueue.appointmentReductionPct = $0
                                    }
                                ),
                                in: 0...40,
                                step: 5
                            )
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(FairQTheme.espresso)
                            optionTip(localization.string(for: "settings.salon.appt_reduction.tip"))
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(FairQTheme.ivoryBackground)
    }

    private func fieldTitle(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.semibold))
            .foregroundColor(FairQTheme.espresso)
    }

    private func styledTextField(_ placeholder: String, text: Binding<String>) -> some View {
        TextField(placeholder, text: text)
            .autocorrectionDisabled(true)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(FairQTheme.ivoryBackground)
            .cornerRadius(9)
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(FairQTheme.borderWarm, lineWidth: 1)
            )
    }

    private func optionTip(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundColor(FairQTheme.espressoSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var salonDesignOptionsColumn: some View {
        VStack(alignment: .leading, spacing: 12) {
            if horizontalSizeClass == .regular {
                Text(localization.string(for: "settings.salon.design.header"))
                    .font(.subheadline.bold())
                    .foregroundColor(FairQTheme.espresso)
            }

            // 1. Wall Slats
            FairQInlineMenuPickerRow(
                title: localization.string(for: "wall.slats.section"),
                selection: $viewModel.liveQueue.wallSlatStyle,
                options: [
                    (.warmOak, localization.string(for: "wall.slats.warm_oak")),
                    (.spaceGray, localization.string(for: "wall.slats.space_gray")),
                    (.sageGreen, localization.string(for: "wall.slats.sage_green")),
                    (.warmBeige, localization.string(for: "wall.slats.warm_beige"))
                ],
                onSelect: { activeSectionId = "salon.design" }
            )

            Divider()

            // 2. Floor Tile
            FairQInlineMenuPickerRow(
                title: localization.string(for: "floor.tile.section"),
                selection: $viewModel.liveQueue.floorTileStyle,
                options: [
                    (.oakPlank, localization.string(for: "floor.tile.oak_plank")),
                    (.creamMarble, localization.string(for: "floor.tile.cream_marble")),
                    (.blushChecker, localization.string(for: "floor.tile.blush_checker")),
                    (.slatePorcelain, localization.string(for: "floor.tile.slate_porcelain")),
                    (.sageCeramic, localization.string(for: "floor.tile.sage_ceramic")),
                    (.travertineSand, localization.string(for: "floor.tile.travertine_sand"))
                ],
                onSelect: { activeSectionId = "salon.design" }
            )

            Divider()

            // 3. Water Fountain
            FairQInlineMenuPickerRow(
                title: localization.string(for: "floor.fountain.label"),
                selection: $viewModel.liveQueue.waterFountainStyle,
                options: [
                    (.none, localization.string(for: "floor.fountain.none")),
                    (.zenBamboo, localization.string(for: "floor.fountain.zen_bamboo")),
                    (.lotusCeramic, localization.string(for: "floor.fountain.lotus_ceramic")),
                    (.terracottaUrn, localization.string(for: "floor.fountain.terracotta_urn")),
                    (.japaneseZen, localization.string(for: "floor.fountain.japanese_zen")),
                    (.karesansuiWaterfall, localization.string(for: "floor.fountain.karesansui_waterfall")),
                    (.chineseBamboo, localization.string(for: "floor.fountain.chinese_bamboo")),
                    (.spinningBall, localization.string(for: "floor.fountain.spinning_ball"))
                ],
                onSelect: { activeSectionId = "salon.design" }
            )

            Divider()

            // 4. Altar
            FairQInlineMenuPickerRow(
                title: localization.string(for: "floor.altar.label"),
                selection: $viewModel.liveQueue.ongDiaAltarStyle,
                options: [
                    (.none, localization.string(for: "floor.altar.none")),
                    (.rosewood, localization.string(for: "floor.altar.rosewood")),
                    (.honeyOak, localization.string(for: "floor.altar.honey_oak")),
                    (.creamWalnut, localization.string(for: "floor.altar.cream_walnut"))
                ],
                onSelect: { activeSectionId = "salon.design" }
            )

            Divider()

            // 5. Seasonal Decorations
            FairQInlineMenuPickerRow(
                title: localization.string(for: "settings.salon.seasonal.label"),
                selection: $viewModel.liveQueue.seasonalTheme,
                options: [
                    (.none, localization.string(for: "settings.salon.seasonal.none")),
                    (.newYear, localization.string(for: "settings.salon.seasonal.new_year")),
                    (.lunarNewYear, localization.string(for: "settings.salon.seasonal.lunar_new_year")),
                    (.summer, localization.string(for: "settings.salon.seasonal.summer")),
                    (.fall, localization.string(for: "settings.salon.seasonal.fall")),
                    (.halloween, localization.string(for: "settings.salon.seasonal.halloween")),
                    (.winter, localization.string(for: "settings.salon.seasonal.winter"))
                ],
                onSelect: { activeSectionId = "salon.design" }
            )

            Divider()

            // 6. Floor Mode
            HStack {
                Text(localization.string(for: "settings.salon.floor_mode.label"))
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(FairQTheme.espresso)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer()
                FairQSegmentedControl(
                    selection: $viewModel.liveQueue.renderMode,
                    options: [
                        (.live, localization.string(for: "queue.floor.mode.live")),
                        (.staticMode, localization.string(for: "queue.floor.mode.static"))
                    ],
                    onSelect: { activeSectionId = "salon.design" }
                )
                .frame(maxWidth: 190)
            }
        }
    }

    private var salonFloorPreviewColumn: some View {
        VStack(alignment: .center, spacing: 8) {
            HStack {
                Text(localization.string(for: "settings.salon.preview.header"))
                    .font(.subheadline.bold())
                    .foregroundColor(FairQTheme.espresso)
                Spacer()
            }

            SalonFloorView(
                activeTechnicianCount: viewModel.liveQueue.activeTechnicianCount,
                renderMode: .staticMode,
                isObscured: false,
                isInteractionEnabled: false,
                cameraFraming: .fitFullRoom,
                seasonalTheme: viewModel.liveQueue.seasonalTheme,
                floorTileStyle: viewModel.liveQueue.floorTileStyle,
                wallSlatStyle: viewModel.liveQueue.wallSlatStyle,
                ongDiaAltarStyle: viewModel.liveQueue.ongDiaAltarStyle,
                waterFountainStyle: viewModel.liveQueue.waterFountainStyle,
                uniformMode: viewModel.uniformMode,
                uniformColorHex: viewModel.uniformColorHex,
                salonName: viewModel.liveQueue.salonName,
                technicians: viewModel.liveQueue.floorTechRenderStates,
                waitingClientPresetIds: viewModel.liveQueue.waitingClientPresetIds,
                furnitureStore: viewModel.liveQueue.furnitureStore,
                characterCache: viewModel.liveQueue.characterCache,
                aquarium: viewModel.liveQueue.aquarium
            )
            .aspectRatio(1.38, contentMode: .fit)
            .frame(maxWidth: .infinity, minHeight: 250)
            .background(FairQTheme.ivoryBackground)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(FairQTheme.borderWarm, lineWidth: 1)
            )
        }
    }

    private var uniformPreviewBlock: some View {
        let previewPresetId = viewModel.liveQueue.shiftState.technicians.values
            .first(where: { $0.activeStatus == .active })?.presetId ?? "tech_f_01"
        let uniformColor = Color.fromHex(viewModel.uniformColorHex)
        let isUniform = (viewModel.uniformMode == .salonUniform)

        return HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(FairQTheme.ivoryBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(isUniform ? uniformColor.opacity(0.65) : FairQTheme.borderWarm, lineWidth: isUniform ? 2 : 1)
                    )

                if let sheet = viewModel.liveQueue.characterCache?.techSheet(presetId: previewPresetId, anim: "idle", angle: .se),
                   let frame = sheet.croppedFrame(at: 0) {
                    let displayFrame: CGImage = {
                        guard isUniform else { return frame }
                        let key = "\(previewPresetId)_idle_se_0_\(viewModel.uniformColorHex)"
                        return UniformTintProcessor.tintedClothingImage(
                            from: frame,
                            uniformHex: viewModel.uniformColorHex,
                            cacheKey: key
                        ) ?? frame
                    }()
                    Image(decorative: displayFrame, scale: 2.0)
                        .resizable()
                        .scaledToFit()
                        .padding(6)
                } else {
                    BustAvatarView(
                        presetId: previewPresetId,
                        displayName: "Tech",
                        size: 56,
                        cache: viewModel.liveQueue.characterCache
                    )
                }

                if isUniform {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            Circle()
                                .fill(uniformColor)
                                .frame(width: 18, height: 18)
                                .overlay(Circle().stroke(Color.white, lineWidth: 2))
                                .shadow(color: Color.black.opacity(0.15), radius: 2, y: 1)
                                .padding(6)
                        }
                    }
                }
            }
            .frame(width: 84, height: 96)

            VStack(alignment: .leading, spacing: 6) {
                Text(
                    isUniform
                        ? localization.string(for: "settings.salon.uniform.preview_uniform_title")
                        : localization.string(for: "settings.salon.uniform.preview_preset_title")
                )
                .font(.subheadline.bold())
                .foregroundColor(FairQTheme.espresso)
                Text(
                    isUniform
                        ? localization.string(for: "settings.salon.uniform.preview_uniform_desc")
                        : localization.string(for: "settings.salon.uniform.preview_preset_desc")
                )
                .font(.caption)
                .foregroundColor(FairQTheme.espressoSecondary)
                .fixedSize(horizontal: false, vertical: true)

                if isUniform {
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(uniformColor)
                            .frame(width: 16, height: 16)
                            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(FairQTheme.borderWarm, lineWidth: 1))
                        Text(viewModel.uniformColorHex)
                            .font(.caption.monospaced().bold())
                            .foregroundColor(FairQTheme.espresso)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
    }

    // MARK: - Technicians Tab

    private func techniciansTab(containerSize: CGSize) -> some View {
        let isTabletLandscape = horizontalSizeClass == .regular && containerSize.width > containerSize.height
        let availableRowWidth = max(320, containerSize.width - 32 - 36 - 20)
        let avatarColumnWidth = availableRowWidth * 0.35
        let techs = viewModel.liveQueue.shiftState.technicians.values
            .filter { $0.activeStatus != .deleted }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
        let genderPresets = CuratedCharacterPreset.allPresets.filter { $0.gender == newTechGender }
        let currentAvatarIndex = genderPresets.firstIndex(where: { $0.presetId == newTechPresetId }) ?? 0
        let activePresetId = genderPresets.indices.contains(currentAvatarIndex)
            ? genderPresets[currentAvatarIndex].presetId
            : (genderPresets.first?.presetId ?? "tech_f_01")
        let canAddTech = TextNormalizer.normalizeSingleLine(newTechName) != nil
            && AuthService.validateTechPin(newTechPin)

        let numericPinBinding = Binding<String>(
            get: { newTechPin },
            set: { raw in
                let digitsOnly = raw.filter { $0.isNumber }
                newTechPin = String(digitsOnly.prefix(4))
            }
        )

        let leftInputs = VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                fieldTitle(localization.string(for: "settings.tech.field.name"))
                styledTextField(
                    localization.string(for: "settings.tech.field.name_placeholder"),
                    text: $newTechName
                )
            }

            VStack(alignment: .leading, spacing: 5) {
                fieldTitle(localization.string(for: "settings.tech.field.pin"))
                TextField(
                    localization.string(for: "settings.tech.field.pin_placeholder"),
                    text: numericPinBinding
                )
                .font(.system(.title3, design: .monospaced).bold())
                .foregroundColor(FairQTheme.espresso)
                .multilineTextAlignment(.center)
                .keyboardType(.numberPad)
                .autocorrectionDisabled(true)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(FairQTheme.upNextGoldBg.opacity(0.45))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .stroke(FairQTheme.highlightGlow.opacity(0.75), lineWidth: 1.5)
                )
                .shadow(color: FairQTheme.highlightGlow.opacity(0.5), radius: 8, x: 0, y: 0)
            }

            VStack(alignment: .leading, spacing: 6) {
                fieldTitle(localization.string(for: "settings.tech.field.gender"))
                FairQSegmentedControl(
                    selection: $newTechGender,
                    options: [
                        (.female, localization.string(for: "portal.character.female")),
                        (.male, localization.string(for: "portal.character.male"))
                    ],
                    onSelect: { activeSectionId = "tech.add" }
                )
            }
            .onChange(of: newTechGender) { gender in
                let matching = CuratedCharacterPreset.allPresets.filter { $0.gender == gender }
                if !matching.contains(where: { $0.presetId == newTechPresetId }),
                   let first = matching.first {
                    newTechPresetId = first.presetId
                }
            }

            Button {
                FairQKeypadFeedback.buttonTap()
                activeSectionId = "tech.add"
                if viewModel.addTechnician(
                    displayName: newTechName,
                    pin4: newTechPin,
                    gender: newTechGender,
                    presetId: activePresetId
                ) != nil {
                    newTechName = ""
                    newTechPin = String(format: "%04d", Int.random(in: 0...9999))
                    let used = Set(
                        viewModel.liveQueue.shiftState.technicians.values
                            .filter { $0.activeStatus != .deleted }
                            .map(\.presetId)
                    )
                    if let nextUnused = genderPresets.first(where: { !used.contains($0.presetId) }) {
                        newTechPresetId = nextUnused.presetId
                    }
                    FairQKeyboardDismiss.dismiss()
                    triggerCreatedDoneToast()
                }
            } label: {
                HStack(spacing: 8) {
                    Spacer()
                    Image(systemName: "person.badge.plus")
                    Text(localization.string(for: "settings.tech.action.add"))
                        .font(.subheadline.bold())
                    Spacer()
                }
                .foregroundColor(.white)
                .frame(minHeight: 46)
                .background(canAddTech ? FairQTheme.sageTeal : FairQTheme.espressoSecondary.opacity(0.35))
                .cornerRadius(10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canAddTech)
            .padding(.top, 4)
        }

        let rightAvatarCarousel = VStack(alignment: .center, spacing: 12) {
            HStack(spacing: 6) {
                fieldTitle(localization.string(for: "settings.tech.field.avatar"))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                Text(
                    localization.string(
                        for: "settings.tech.avatar.counter",
                        params: ["current": "\(currentAvatarIndex + 1)", "total": "\(max(1, genderPresets.count))"]
                    )
                )
                .font(.caption.weight(.semibold))
                .foregroundColor(FairQTheme.espressoSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            }

            // Close-up portrait preview
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(FairQTheme.ivoryBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(FairQTheme.borderWarm, lineWidth: 1)
                    )

                BustAvatarView(
                    presetId: activePresetId,
                    displayName: newTechName.isEmpty ? "Tech" : newTechName,
                    size: 164,
                    cache: viewModel.liveQueue.characterCache
                )
            }
            .frame(maxWidth: .infinity, minHeight: 190, maxHeight: 220)

            // Navigation bar under the avatar preview
            HStack(spacing: 4) {
                Button {
                    activeSectionId = "tech.add"
                    guard !genderPresets.isEmpty else { return }
                    let prevIndex = (currentAvatarIndex - 1 + genderPresets.count) % genderPresets.count
                    newTechPresetId = genderPresets[prevIndex].presetId
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.subheadline.bold())
                        .foregroundColor(.white)
                        .frame(width: 36, height: 36)
                        .background(FairQTheme.sageTeal)
                        .cornerRadius(9)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Spacer(minLength: 2)

                HStack(spacing: 2) {
                    ForEach(Array(genderPresets.enumerated()), id: \.element.id) { idx, preset in
                        let isSelected = (idx == currentAvatarIndex)
                        Button {
                            activeSectionId = "tech.add"
                            newTechPresetId = preset.presetId
                        } label: {
                            Circle()
                                .fill(isSelected ? FairQTheme.sageTeal : FairQTheme.borderWarm)
                                .frame(width: isSelected ? 9 : 7, height: isSelected ? 9 : 7)
                                .padding(3)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer(minLength: 2)

                Button {
                    activeSectionId = "tech.add"
                    guard !genderPresets.isEmpty else { return }
                    let nextIndex = (currentAvatarIndex + 1) % genderPresets.count
                    newTechPresetId = genderPresets[nextIndex].presetId
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.subheadline.bold())
                        .foregroundColor(.white)
                        .frame(width: 36, height: 36)
                        .background(FairQTheme.sageTeal)
                        .cornerRadius(9)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .background(FairQTheme.ivoryBackground)
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(FairQTheme.borderWarm, lineWidth: 1)
            )
        }

        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                sponsorsAdCard

                if techs.isEmpty {
                    TechniciansEmptyRosterNoticeView(
                        text: localization.string(for: "settings.tech.empty_notice"),
                        reduceMotion: reduceMotion
                    )
                }

                SalonSettingsSectionCard(
                    id: "tech.add",
                    title: localization.string(for: "settings.tech.section.add"),
                    activeSection: $activeSectionId
                ) {
                    Group {
                        if horizontalSizeClass == .regular {
                            HStack(alignment: .top, spacing: 20) {
                                leftInputs
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                if isTabletLandscape {
                                    rightAvatarCarousel
                                        .frame(width: avatarColumnWidth, alignment: .top)
                                } else {
                                    rightAvatarCarousel
                                        .frame(maxWidth: .infinity, alignment: .top)
                                }
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 16) {
                                leftInputs
                                rightAvatarCarousel
                            }
                        }
                    }

                    if viewModel.lastErrorTab == .technicians, let err = viewModel.lastErrorMessage {
                        Text(err)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.red)
                    }
                }

                if !techs.isEmpty {
                    SalonSettingsSectionCard(
                        id: "tech.list",
                        title: localization.string(
                            for: "settings.tech.section.list",
                            params: ["count": "\(techs.count)"]
                        ),
                        activeSection: $activeSectionId
                    ) {
                        VStack(spacing: 0) {
                            ForEach(Array(techs.enumerated()), id: \.element.id) { idx, tech in
                                HStack(spacing: 12) {
                                    BustAvatarView(
                                        presetId: tech.presetId,
                                        displayName: tech.displayName,
                                        size: 40,
                                        cache: viewModel.liveQueue.characterCache
                                    )
                                    .accessibilityHidden(true)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(tech.displayName)
                                            .font(.subheadline.bold())
                                            .foregroundColor(FairQTheme.espresso)
                                        if tech.activeStatus == .pausedDowngrade {
                                            Text(localization.string(for: "portal.picker.paused_badge"))
                                                .font(.caption2.bold())
                                                .foregroundColor(FairQTheme.lateAmberText)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(FairQTheme.lateAmberBg)
                                                .clipShape(Capsule())
                                        }
                                    }

                                    Spacer()

                                    if tech.activeStatus == .pausedDowngrade {
                                        Button {
                                            activeSectionId = "tech.list"
                                            _ = viewModel.reactivatePausedTechnician(techId: tech.id)
                                        } label: {
                                            Text(localization.string(for: "settings.tech.action.reactivate"))
                                                .font(.caption.bold())
                                                .foregroundColor(FairQTheme.sageTeal)
                                                .frame(minWidth: 44, minHeight: 40)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                    }

                                    Button {
                                        activeSectionId = "tech.list"
                                        editingTech = tech
                                    } label: {
                                        Text(localization.string(for: "settings.tech.action.edit"))
                                            .font(.caption.weight(.semibold))
                                            .foregroundColor(FairQTheme.sageTeal)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(FairQTheme.sageTeal.opacity(0.12))
                                            .cornerRadius(7)
                                            .frame(minWidth: 44, minHeight: 38)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)

                                    Button(role: .destructive) {
                                        activeSectionId = "tech.list"
                                        techPendingDelete = tech
                                    } label: {
                                        Text("X")
                                            .font(.caption.weight(.bold))
                                            .foregroundColor(.red)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(Color.red.opacity(0.08))
                                            .cornerRadius(7)
                                            .frame(minWidth: 38, minHeight: 38)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(localization.string(for: "settings.tech.action.delete"))
                                }
                                .padding(.vertical, 8)

                                if idx < techs.count - 1 {
                                    Divider()
                                }
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(FairQTheme.ivoryBackground)
    }

    // MARK: - Services Tab

    private func servicesTab(containerSize: CGSize) -> some View {
        let isLandscapeTablet = horizontalSizeClass == .regular && containerSize.width > containerSize.height
        let canSaveService = TextNormalizer.normalizeSingleLine(newServiceName) != nil
        let sortedServices = viewModel.liveQueue.catalogServices.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }

        let addServiceCard = SalonSettingsSectionCard(
            id: "services.add",
            title: localization.string(for: "settings.services.section.add"),
            activeSection: $activeSectionId
        ) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 5) {
                    fieldTitle(localization.string(for: "settings.services.field.name"))
                    styledTextField(
                        localization.string(for: "settings.services.field.name"),
                        text: $newServiceName
                    )
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        fieldTitle(localization.string(for: "settings.services.field.price"))
                        Spacer()
                        Text("$\(Int(newServicePriceDollars.rounded()))")
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundColor(FairQTheme.sageTeal)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(FairQTheme.ivoryBackground)
                            .cornerRadius(7)
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .stroke(FairQTheme.borderWarm, lineWidth: 1)
                            )
                    }
                    Slider(value: $newServicePriceDollars, in: 1...250, step: 1) {
                        Text(localization.string(for: "settings.services.field.price"))
                    } minimumValueLabel: {
                        Text("$1")
                            .font(.caption2.monospacedDigit())
                            .foregroundColor(FairQTheme.espressoSecondary)
                    } maximumValueLabel: {
                        Text("$250")
                            .font(.caption2.monospacedDigit())
                            .foregroundColor(FairQTheme.espressoSecondary)
                    }
                    .tint(FairQTheme.sageTeal)
                }

                VStack(alignment: .leading, spacing: 6) {
                    fieldTitle(localization.string(for: "settings.services.field.station"))
                    StationPhotoSegmentedControl(
                        selection: $newServiceStation,
                        furnitureStore: viewModel.liveQueue.furnitureStore,
                        onSelect: { activeSectionId = "services.add" }
                    )
                }

                if viewModel.lastErrorTab == .services, let err = viewModel.lastErrorMessage {
                    Text(err)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.red)
                }

                Button {
                    FairQKeypadFeedback.buttonTap()
                    activeSectionId = "services.add"
                    let cents = Int(newServicePriceDollars.rounded()) * 100
                    if viewModel.addService(
                        name: newServiceName,
                        priceCents: cents,
                        stationType: newServiceStation,
                        categoryName: SalonConstants.protectedCategoryCanonicalName
                    ) {
                        newServiceName = ""
                        FairQKeyboardDismiss.dismiss()
                        triggerCreatedDoneToast()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Spacer()
                        Image(systemName: "plus.circle.fill")
                        Text(localization.string(for: "settings.services.action.save"))
                            .font(.subheadline.bold())
                        Spacer()
                    }
                    .foregroundColor(.white)
                    .frame(minHeight: 46)
                    .background(canSaveService ? FairQTheme.sageTeal : FairQTheme.espressoSecondary.opacity(0.35))
                    .cornerRadius(10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!canSaveService)
            }
        }

        let catalogCard = SalonSettingsSectionCard(
            id: "services.catalog",
            title: localization.string(
                for: "settings.services.section.catalog",
                params: ["count": "\(sortedServices.count)"]
            ),
            activeSection: $activeSectionId
        ) {
            VStack(spacing: 0) {
                ForEach(Array(sortedServices.enumerated()), id: \.element.id) { idx, svc in
                    HStack(spacing: 12) {
                        StationIconPhotoView(
                            stationType: svc.stationType,
                            furnitureStore: viewModel.liveQueue.furnitureStore,
                            size: 36
                        )
                        .padding(4)
                        .background(FairQTheme.ivoryBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(FairQTheme.borderWarm, lineWidth: 1)
                        )

                        VStack(alignment: .leading, spacing: 2) {
                            Button {
                                activeSectionId = "services.catalog"
                                editingService = svc
                            } label: {
                                Text(svc.name)
                                    .font(.subheadline.bold())
                                    .underline()
                                    .foregroundColor(FairQTheme.sageTeal)
                                    .multilineTextAlignment(.leading)
                            }
                            .buttonStyle(.plain)
                            Text(Self.formatCatalogPrice(cents: svc.priceCents))
                                .font(.caption.monospacedDigit())
                                .foregroundColor(FairQTheme.espressoSecondary)
                        }
                        Spacer()

                        Button(role: .destructive) {
                            activeSectionId = "services.catalog"
                            servicePendingDelete = svc
                        } label: {
                            Text("X")
                                .font(.caption.weight(.bold))
                                .foregroundColor(.red)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.red.opacity(0.08))
                                .cornerRadius(7)
                                .frame(minWidth: 38, minHeight: 38)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(localization.string(for: "settings.tech.action.delete"))
                    }
                    .padding(.vertical, 8)

                    if idx < sortedServices.count - 1 {
                        Divider()
                    }
                }
            }
        }

        return Group {
            if isLandscapeTablet {
                HStack(alignment: .top, spacing: 18) {
                    addServiceCard
                        .frame(maxWidth: .infinity, alignment: .top)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            sponsorsAdCard
                            catalogCard
                        }
                        .padding(.bottom, 16)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .padding(16)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        sponsorsAdCard
                        addServiceCard
                        catalogCard
                    }
                    .padding(16)
                }
            }
        }
        .background(FairQTheme.ivoryBackground)
    }

    private static func formatCatalogPrice(cents: Int) -> String {
        if cents % 100 == 0 {
            return String(format: "$%.0f", Double(cents) / 100.0)
        }
        return String(format: "$%.2f", Double(cents) / 100.0)
    }

    // MARK: - History Tab (Merged Live Shift Dashboard + History & PDF Export)

    private var historyTab: some View {
        let report = viewModel.selectedHistoryReport
        let summary = report.summary
        let isLive = viewModel.isViewingLiveShift
        let snap = viewModel.liveQueue.rosterSnapshot
        let hasEventsLogged = !report.events.isEmpty

        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                sponsorsAdCard

                if viewModel.liveQueue.shiftState.clockTamperingDetected {
                    Text("Device Date/Time Mismatch — Midnight Auto-Reset paused until clock is corrected.")
                        .foregroundColor(.red)
                        .font(.caption.bold())
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.red.opacity(0.08))
                        .cornerRadius(12)
                }

                SalonSettingsSectionCard(
                    id: "history.date",
                    title: localization.string(for: "settings.history.date_label"),
                    activeSection: $activeSectionId
                ) {
                    HStack(spacing: 12) {
                        DatePicker(
                            localization.string(for: "settings.history.date_label"),
                            selection: $viewModel.selectedHistoryDate,
                            in: ...max(viewModel.clock.nowWallClock, viewModel.selectedHistoryDate),
                            displayedComponents: [.date]
                        )
                        .datePickerStyle(.compact)
                        .labelsHidden()
                        .tint(FairQTheme.sageTeal)

                        Spacer()

                        if !isLive {
                            Button {
                                activeSectionId = "history.date"
                                viewModel.resetHistoryDateToToday()
                            } label: {
                                Text(localization.string(for: "settings.history.today_button"))
                                    .font(.caption.bold())
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(FairQTheme.sageTeal)
                                    .cornerRadius(8)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                SalonSettingsSectionCard(
                    id: "history.live",
                    title: isLive
                        ? localization.string(for: "settings.history.section.live_shift", params: ["date": summary.shiftDate])
                        : localization.string(for: "settings.history.section.past_shift", params: ["date": summary.shiftDate]),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        if !isLive && !hasEventsLogged && summary.servedClientsCount == 0 && summary.totalTenths == 0 {
                            Text(
                                localization.string(
                                    for: "settings.history.no_records_for_date",
                                    params: ["date": summary.shiftDate]
                                )
                            )
                            .font(.subheadline)
                            .foregroundColor(FairQTheme.espressoSecondary)
                            .padding(.vertical, 4)
                        } else {
                            LabeledContentRow(localization.string(for: "settings.history.served_clients"), "\(summary.servedClientsCount)")
                            if isLive {
                                Divider()
                                LabeledContentRow(localization.string(for: "settings.history.active_techs"), "\(viewModel.liveQueue.activeTechnicianCount) / \(viewModel.entitlementState.effectiveTechnicianCap)")
                                Divider()
                                LabeledContentRow(localization.string(for: "settings.history.status_split"), "\(snap.busy.count) / \(snap.idle.count) / \(snap.onBreak.count)")
                            }
                            Divider()
                            LabeledContentRow(localization.string(for: "settings.history.total_points"), "\(QueueMath.formatTenths(summary.totalTenths)) pts")
                            if !viewModel.omitDollarValuesInPDF {
                                Divider()
                                LabeledContentRow(localization.string(for: "settings.history.shift_revenue"), String(format: "$%.2f", Double(summary.totalRevenueCents) / 100.0))
                            }
                            if isLive {
                                let clockedInTechs = viewModel.liveQueue.shiftState.technicians.values
                                    .filter { $0.activeStatus == .active && $0.isClockedIn }
                                    .sorted {
                                        if $0.turnPointsTenths != $1.turnPointsTenths {
                                            return $0.turnPointsTenths > $1.turnPointsTenths
                                        }
                                        return $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
                                    }
                                if !clockedInTechs.isEmpty {
                                    Divider()
                                    VStack(alignment: .leading, spacing: 6) {
                                        ForEach(clockedInTechs) { tech in
                                            LabeledContentRow(
                                                tech.displayName,
                                                "\(QueueMath.formatTenths(tech.turnPointsTenths)) pts"
                                            )
                                        }
                                    }
                                }
                            }
                            Divider()
                            Toggle(
                                localization.string(for: "settings.history.omit_dollars"),
                                isOn: $viewModel.omitDollarValuesInPDF
                            )
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(FairQTheme.espresso)
                            .tint(FairQTheme.sageTeal)

                            Button {
                                activeSectionId = "history.live"
                                if let url = try? viewModel.exportActiveShiftPDF(localization: localization) {
                                    shareFileItem = OwnerHubShareFile(url: url)
                                }
                            } label: {
                                HStack {
                                    Spacer()
                                    Label(localization.string(for: "settings.history.export_pdf"), systemImage: "square.and.arrow.up")
                                        .font(.subheadline.bold())
                                    Spacer()
                                }
                                .foregroundColor(.white)
                                .frame(minHeight: 44)
                                .background(FairQTheme.sageTeal)
                                .cornerRadius(10)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if hasEventsLogged && !summary.techTotals.isEmpty {
                    SalonSettingsSectionCard(
                        id: "history.breakdown",
                        title: localization.string(for: "settings.history.section.breakdown"),
                        activeSection: $activeSectionId
                    ) {
                        VStack(spacing: 10) {
                            ForEach(Array(summary.techTotals.enumerated()), id: \.element.id) { idx, row in
                                LabeledContentRow(row.displayName, "\(row.turnCount) turns • \(QueueMath.formatTenths(row.totalTenths)) pts")
                                if idx < summary.techTotals.count - 1 {
                                    Divider()
                                }
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(FairQTheme.ivoryBackground)
    }

    // MARK: - Membership Tab

    private func membershipTab(containerSize: CGSize) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                sponsorsAdCard

                SalonSettingsSectionCard(
                    id: "membership.current",
                    title: localization.string(for: "settings.membership.section.current"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        LabeledContentRow(
                            localization.string(for: "settings.membership.tier"),
                            viewModel.entitlementState.currentTier.rawValue.capitalized
                        )
                        Divider()
                        LabeledContentRow(
                            localization.string(for: "settings.membership.active_cap"),
                            "\(viewModel.liveQueue.activeTechnicianCount) / \(viewModel.entitlementState.effectiveTechnicianCap)"
                        )
                        Divider()
                        HStack {
                            Text(localization.string(for: "settings.membership.floor_streaming"))
                                .foregroundColor(FairQTheme.espresso)
                            Spacer()
                            let supportsStreaming = viewModel.entitlementState.currentTier.supportsLiveDisplay
                            Image(systemName: supportsStreaming ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .font(.subheadline.bold())
                                .foregroundColor(supportsStreaming ? .green : .red)
                        }
                        if let pending = viewModel.entitlementState.pendingDowngradeTier {
                            Text("Pending Downgrade to \(pending.rawValue.capitalized) at next safe window.")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(FairQTheme.upNextCoralText)
                        }
                    }
                }

                SalonSettingsSectionCard(
                    id: "membership.plans",
                    title: localization.string(for: "settings.membership.section.plans"),
                    activeSection: $activeSectionId
                ) {
                    Group {
                        if horizontalSizeClass == .regular {
                            let availableWidth = max(320, containerSize.width - 80)
                            let stdFactor: CGFloat = focusedPlanIsPro == false ? 0.625 : (focusedPlanIsPro == true ? 0.375 : 0.5)
                            let proFactor: CGFloat = focusedPlanIsPro == true ? 0.625 : (focusedPlanIsPro == false ? 0.375 : 0.5)
                            HStack(alignment: .top, spacing: 16) {
                                membershipPlanCard(isPro: false)
                                    .frame(width: availableWidth * stdFactor)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.8)) {
                                            activeSectionId = "membership.plans"
                                            focusedPlanIsPro = false
                                        }
                                    }
                                membershipPlanCard(isPro: true)
                                    .frame(width: availableWidth * proFactor)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.8)) {
                                            activeSectionId = "membership.plans"
                                            focusedPlanIsPro = true
                                        }
                                    }
                            }
                        } else {
                            VStack(spacing: 16) {
                                membershipPlanCard(isPro: false)
                                membershipPlanCard(isPro: true)
                            }
                        }
                    }
                }
                .onChange(of: activeSectionId) { newSection in
                    if newSection != "membership.plans", focusedPlanIsPro != nil {
                        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.8)) {
                            focusedPlanIsPro = nil
                        }
                    }
                }

                SalonSettingsSectionCard(
                    id: "membership.manage",
                    title: localization.string(for: "settings.membership.section.manage"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            Button {
                                activeSectionId = "membership.manage"
                                presentOfferCodeRedemption()
                            } label: {
                                Label(localization.string(for: "hub.membership.redeem_code"), systemImage: "giftcard")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(FairQTheme.sageTeal)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(FairQTheme.ivoryBackground)
                                    .cornerRadius(10)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(FairQTheme.sageTeal.opacity(0.45), lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                            .disabled(viewModel.isProcessingPurchase)

                            Button {
                                activeSectionId = "membership.manage"
                                Task { await viewModel.restorePurchases() }
                            } label: {
                                Label(localization.string(for: "settings.membership.restore_purchases"), systemImage: "arrow.clockwise")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(FairQTheme.espresso)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(FairQTheme.ivoryBackground)
                                    .cornerRadius(10)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(FairQTheme.borderWarm, lineWidth: 1)
                                    )
                            }
                            .buttonStyle(.plain)
                            .disabled(viewModel.isProcessingPurchase)
                        }

                        if viewModel.isProcessingPurchase {
                            HStack(spacing: 8) {
                                ProgressView()
                                Text("Processing App Store request...")
                                    .font(.caption)
                                    .foregroundColor(FairQTheme.espressoSecondary)
                            }
                        }

                        if let status = viewModel.membershipStatusMessage {
                            Text(status)
                                .font(.caption)
                                .foregroundColor(FairQTheme.espressoSecondary)
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(FairQTheme.ivoryBackground)
        .modifier(OfferCodeRedemptionModifier(isPresented: $showOfferCodeSheet) {
            Task { await viewModel.restorePurchases() }
        })
    }

    private func membershipPlanCard(isPro: Bool) -> some View {
        let targetTier: SubscriptionTier = isPro ? .pro : .standard
        let isCurrent = (viewModel.entitlementState.currentTier == targetTier)
        let title = isPro ? "Pro" : "Standard"
        let price = isPro ? "$15" : "$8"
        let subtitle = isPro
            ? localization.string(for: "settings.membership.pro_subtitle")
            : localization.string(for: "settings.membership.standard_subtitle")
        let previewTechCount = isPro ? 20 : 12
        let previewTechs = sampleMembershipPreviewTechnicians(isPro: isPro)
        let benefits: [String] = isPro
            ? [
                localization.string(for: "settings.membership.pro.b1"),
                localization.string(for: "settings.membership.pro.b2"),
                localization.string(for: "settings.membership.pro.b3"),
                localization.string(for: "settings.membership.std.b4"),
                localization.string(for: "settings.membership.std.b5"),
                localization.string(for: "settings.membership.std.b6")
            ]
            : [
                localization.string(for: "settings.membership.std.b1"),
                localization.string(for: "settings.membership.std.b2"),
                localization.string(for: "settings.membership.std.b3"),
                localization.string(for: "settings.membership.std.b4"),
                localization.string(for: "settings.membership.std.b5"),
                localization.string(for: "settings.membership.std.b6")
            ]

        return VStack(alignment: .leading, spacing: 12) {
            // Header & Badge
            HStack(alignment: .center) {
                Text(title)
                    .font(.system(size: 20, weight: .bold, design: .serif))
                    .foregroundColor(FairQTheme.espresso)
                Spacer()
                if isCurrent {
                    Text(localization.string(for: "settings.membership.current_badge"))
                        .font(.caption2.bold())
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(FairQTheme.sageTeal)
                        .clipShape(Capsule())
                } else if !isPro {
                    Text(localization.string(for: "settings.membership.best_value"))
                        .font(.caption2.bold())
                        .foregroundColor(FairQTheme.espresso)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(FairQTheme.lateAmberBg)
                        .clipShape(Capsule())
                }
            }

            // Price Point
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(price)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundColor(FairQTheme.espresso)
                Text(localization.string(for: "settings.membership.per_month"))
                    .font(.subheadline)
                    .foregroundColor(FairQTheme.espressoSecondary)
            }

            Text(subtitle)
                .font(.caption)
                .foregroundColor(FairQTheme.espressoSecondary)

            // Visual Salon Preview for Standard vs. Pro
            ZStack(alignment: .bottomLeading) {
                SalonFloorView(
                    activeTechnicianCount: previewTechCount,
                    renderMode: .staticMode,
                    isObscured: false,
                    isInteractionEnabled: false,
                    seasonalTheme: viewModel.liveQueue.seasonalTheme,
                    floorTileStyle: viewModel.liveQueue.floorTileStyle,
                    wallSlatStyle: viewModel.liveQueue.wallSlatStyle,
                    ongDiaAltarStyle: viewModel.liveQueue.ongDiaAltarStyle,
                    waterFountainStyle: viewModel.liveQueue.waterFountainStyle,
                    uniformMode: viewModel.uniformMode,
                    uniformColorHex: viewModel.uniformColorHex,
                    salonName: viewModel.liveQueue.salonName,
                    technicians: previewTechs,
                    waitingClientPresetIds: isPro ? ["client_n_01", "client_n_02", "client_n_03"] : ["client_n_01"],
                    furnitureStore: viewModel.liveQueue.furnitureStore,
                    characterCache: viewModel.liveQueue.characterCache,
                    aquarium: viewModel.liveQueue.aquarium
                )
                .aspectRatio(1.48, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .background(FairQTheme.ivoryBackground)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(FairQTheme.borderWarm, lineWidth: 1)
                )

                Text(
                    isPro
                        ? localization.string(for: "settings.membership.floor_pro_badge")
                        : localization.string(for: "settings.membership.floor_standard_badge")
                )
                .font(.caption2.bold())
                .foregroundColor(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.black.opacity(0.55))
                .clipShape(Capsule())
                .padding(8)
            }

            // Benefits Bullet List
            VStack(alignment: .leading, spacing: 8) {
                ForEach(benefits, id: \.self) { item in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.subheadline)
                            .foregroundColor(FairQTheme.sageTeal)
                            .padding(.top, 2)
                        Text(item)
                            .font(.subheadline)
                            .foregroundColor(FairQTheme.espresso)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            // Pro vs. Standard Advantages Callout
            if isPro {
                VStack(alignment: .leading, spacing: 6) {
                    Text(localization.string(for: "settings.membership.pro_advantages_title"))
                        .font(.subheadline.bold())
                        .foregroundColor(FairQTheme.espresso)
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.caption)
                            .foregroundColor(FairQTheme.sageTeal)
                            .padding(.top, 3)
                        Text(localization.string(for: "settings.membership.pro.adv1"))
                            .font(.subheadline)
                            .foregroundColor(FairQTheme.espressoSecondary)
                    }
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "tv.fill")
                            .font(.caption)
                            .foregroundColor(FairQTheme.sageTeal)
                            .padding(.top, 3)
                        Text(localization.string(for: "settings.membership.pro.adv2"))
                            .font(.subheadline)
                            .foregroundColor(FairQTheme.espressoSecondary)
                    }
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "square.grid.3x3.fill")
                            .font(.caption)
                            .foregroundColor(FairQTheme.sageTeal)
                            .padding(.top, 3)
                        Text(localization.string(for: "settings.membership.pro.adv3"))
                            .font(.subheadline)
                            .foregroundColor(FairQTheme.espressoSecondary)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(FairQTheme.sageTeal.opacity(0.09))
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            }

            Spacer(minLength: 8)

            // Bottom CTA Button
            Button {
                activeSectionId = "membership.plans"
                let productId = isPro ? FairQProductIDs.proMonthly : FairQProductIDs.standardMonthly
                Task { await viewModel.purchaseSubscription(productId: productId) }
            } label: {
                HStack {
                    Spacer()
                    Text(
                        isCurrent
                            ? localization.string(for: "settings.membership.current_badge")
                            : (isPro
                                ? localization.string(for: "settings.membership.choose_pro")
                                : localization.string(for: "settings.membership.choose_standard"))
                    )
                    .font(.subheadline.bold())
                    Spacer()
                }
                .foregroundColor(.white)
                .frame(minHeight: 46)
                .background(
                    (isCurrent || viewModel.isProcessingPurchase)
                        ? FairQTheme.espressoSecondary.opacity(0.35)
                        : FairQTheme.sageTeal
                )
                .cornerRadius(10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isCurrent || viewModel.isProcessingPurchase)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(FairQTheme.ivoryBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(!isPro ? FairQTheme.sageTeal.opacity(0.7) : FairQTheme.borderWarm, lineWidth: !isPro ? 2 : 1)
        )
    }

    private func sampleMembershipPreviewTechnicians(isPro: Bool) -> [FloorTechRenderState] {
        let presets = SalonConstants.starterPresetIds
        if isPro {
            return [
                FloorTechRenderState(id: "pro_1", presetId: presets[0], queueState: .busy, occupiedSeat: .nailDesk(index: 0), activeClientPresetId: "client_n_01"),
                FloorTechRenderState(id: "pro_2", presetId: presets[1], queueState: .busy, occupiedSeat: .nailDesk(index: 2), activeClientPresetId: "client_n_02"),
                FloorTechRenderState(id: "pro_3", presetId: presets[2], queueState: .busy, occupiedSeat: .nailDesk(index: 5), activeClientPresetId: "client_n_03"),
                FloorTechRenderState(id: "pro_4", presetId: presets[3], queueState: .busy, occupiedSeat: .nailDesk(index: 8), activeClientPresetId: "client_n_04"),
                FloorTechRenderState(id: "pro_5", presetId: presets[4], queueState: .busy, occupiedSeat: .pedicureChair(index: 0), activeClientPresetId: "client_n_01"),
                FloorTechRenderState(id: "pro_6", presetId: presets[5], queueState: .busy, occupiedSeat: .pedicureChair(index: 3), activeClientPresetId: "client_n_02"),
                FloorTechRenderState(id: "pro_7", presetId: presets[6], queueState: .busy, occupiedSeat: .pedicureChair(index: 6), activeClientPresetId: "client_n_03"),
                FloorTechRenderState(id: "pro_8", presetId: presets[7], queueState: .idle),
                FloorTechRenderState(id: "pro_9", presetId: presets[8], queueState: .idle)
            ]
        } else {
            return [
                FloorTechRenderState(id: "std_1", presetId: presets[0], queueState: .busy, occupiedSeat: .nailDesk(index: 0), activeClientPresetId: "client_n_01"),
                FloorTechRenderState(id: "std_2", presetId: presets[1], queueState: .busy, occupiedSeat: .nailDesk(index: 3), activeClientPresetId: "client_n_02"),
                FloorTechRenderState(id: "std_3", presetId: presets[2], queueState: .busy, occupiedSeat: .pedicureChair(index: 1), activeClientPresetId: "client_n_03"),
                FloorTechRenderState(id: "std_4", presetId: presets[3], queueState: .idle)
            ]
        }
    }

    private func presentOfferCodeRedemption() {
        if #available(iOS 16.0, *) {
            showOfferCodeSheet = true
        } else {
            SKPaymentQueue.default().presentCodeRedemptionSheet()
        }
    }
}

// MARK: - Edit Technician Sheet

private struct EditTechnicianSheet: View {
    let technician: QueuedTechnician
    let cache: CharacterSpriteSheetCache?
    let onSave: (String, String, String?) -> Bool

    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    @State private var displayName: String
    @State private var selectedGender: CharacterPresetGender
    @State private var selectedPresetId: String
    @State private var newPin: String = ""
    @State private var activeSectionId: String? = "edit.tech.details"
    @State private var errorMessage: String?

    private let columns = [GridItem(.adaptive(minimum: 84), spacing: 12)]

    init(
        technician: QueuedTechnician,
        cache: CharacterSpriteSheetCache?,
        onSave: @escaping (String, String, String?) -> Bool
    ) {
        self.technician = technician
        self.cache = cache
        self.onSave = onSave
        _displayName = State(initialValue: technician.displayName)
        let initialGender: CharacterPresetGender = technician.presetId.hasPrefix("tech_m_") ? .male : .female
        _selectedGender = State(initialValue: initialGender)
        _selectedPresetId = State(initialValue: technician.presetId)
    }

    private var canSave: Bool {
        TextNormalizer.normalizeSingleLine(displayName) != nil &&
        (newPin.isEmpty || AuthService.validateTechPin(newPin))
    }

    var body: some View {
        let presets = CuratedCharacterPreset.allPresets.filter { $0.gender == selectedGender }
        let numericPinBinding = Binding<String>(
            get: { newPin },
            set: { raw in
                let digits = raw.filter { $0.isNumber }
                newPin = String(digits.prefix(4))
            }
        )

        FairQModalScaffold(
            title: localization.string(for: "settings.tech.action.edit"),
            headerLeading: {
                FairQHeaderPillButton(localization.string(for: "common.cancel"), style: .secondary) {
                    dismiss()
                }
            },
            headerTrailing: {
                FairQHeaderPillButton(localization.string(for: "common.save"), style: .primary, isEnabled: canSave) {
                    let pinToApply = newPin.isEmpty ? nil : newPin
                    if onSave(displayName, selectedPresetId, pinToApply) {
                        dismiss()
                    } else {
                        errorMessage = "Please check the technician name and 4-digit PIN."
                    }
                }
            }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SalonSettingsSectionCard(
                        id: "edit.tech.details",
                        title: technician.displayName,
                        activeSection: $activeSectionId
                    ) {
                        VStack(alignment: .leading, spacing: 14) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(localization.string(for: "settings.tech.field.name"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(FairQTheme.espresso)
                                TextField(localization.string(for: "settings.tech.field.name_placeholder"), text: $displayName)
                                    .autocorrectionDisabled(true)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(FairQTheme.ivoryBackground)
                                    .cornerRadius(9)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .stroke(FairQTheme.borderWarm, lineWidth: 1)
                                    )
                            }

                            VStack(alignment: .leading, spacing: 5) {
                                Text(localization.string(for: "settings.tech.field.pin"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(FairQTheme.espresso)
                                TextField(localization.string(for: "settings.tech.field.pin_placeholder"), text: numericPinBinding)
                                    .font(.system(.title3, design: .monospaced).bold())
                                    .foregroundColor(FairQTheme.espresso)
                                    .keyboardType(.numberPad)
                                    .autocorrectionDisabled(true)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .fill(FairQTheme.upNextGoldBg.opacity(0.45))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .stroke(FairQTheme.highlightGlow.opacity(0.75), lineWidth: 1.5)
                                    )
                                    .shadow(color: FairQTheme.highlightGlow.opacity(0.45), radius: 6, x: 0, y: 0)
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text(localization.string(for: "settings.tech.field.gender"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(FairQTheme.espresso)
                                FairQSegmentedControl(
                                    selection: $selectedGender,
                                    options: [
                                        (.female, localization.string(for: "portal.character.female")),
                                        (.male, localization.string(for: "portal.character.male"))
                                    ],
                                    onSelect: { activeSectionId = "edit.tech.details" }
                                )
                            }
                            .onChange(of: selectedGender) { gender in
                                let matching = CuratedCharacterPreset.allPresets.filter { $0.gender == gender }
                                if !matching.contains(where: { $0.presetId == selectedPresetId }),
                                   let first = matching.first {
                                    selectedPresetId = first.presetId
                                }
                            }
                        }
                    }

                    SalonSettingsSectionCard(
                        id: "edit.tech.avatar",
                        title: localization.string(for: "settings.tech.field.avatar"),
                        activeSection: $activeSectionId
                    ) {
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(presets) { preset in
                                let isSelected = (selectedPresetId == preset.presetId)
                                Button {
                                    activeSectionId = "edit.tech.avatar"
                                    selectedPresetId = preset.presetId
                                } label: {
                                    ZStack(alignment: .bottomTrailing) {
                                        BustAvatarView(
                                            presetId: preset.presetId,
                                            displayName: displayName.isEmpty ? technician.displayName : displayName,
                                            size: 60,
                                            cache: cache
                                        )
                                        if isSelected {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.caption)
                                                .foregroundColor(FairQTheme.sageTeal)
                                                .background(Circle().fill(Color.white))
                                        }
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(10)
                                    .background(isSelected ? FairQTheme.sageTeal.opacity(0.16) : FairQTheme.ivoryBackground)
                                    .cornerRadius(12)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .stroke(isSelected ? FairQTheme.sageTeal : FairQTheme.borderWarm, lineWidth: isSelected ? 2 : 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.red)
                    }
                }
                .padding(16)
            }
        }
    }
}

// MARK: - Edit Service Sheet

private struct EditServiceSheet: View {
    let service: CatalogServiceOption
    let furnitureStore: FurnitureSpriteStore?
    let onSave: (String, Int, StationType, String) -> Bool

    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var priceDollars: Double
    @State private var stationType: StationType
    @State private var categoryName: String
    @State private var activeSectionId: String? = "edit.service"
    @State private var errorMessage: String?

    init(
        service: CatalogServiceOption,
        furnitureStore: FurnitureSpriteStore?,
        onSave: @escaping (String, Int, StationType, String) -> Bool
    ) {
        self.service = service
        self.furnitureStore = furnitureStore
        self.onSave = onSave
        _name = State(initialValue: service.name)
        let clampedDollars = min(250.0, max(1.0, (Double(service.priceCents) / 100.0).rounded()))
        _priceDollars = State(initialValue: clampedDollars)
        _stationType = State(initialValue: service.stationType)
        _categoryName = State(initialValue: service.categoryName)
    }

    private var canSave: Bool {
        TextNormalizer.normalizeSingleLine(name) != nil
    }

    var body: some View {
        FairQModalScaffold(
            title: localization.string(for: "settings.tech.action.edit"),
            headerLeading: {
                FairQHeaderPillButton(localization.string(for: "common.cancel"), style: .secondary) {
                    dismiss()
                }
            },
            headerTrailing: {
                FairQHeaderPillButton(localization.string(for: "common.save"), style: .primary, isEnabled: canSave) {
                    let cents = Int(priceDollars.rounded()) * 100
                    let resolvedCategory = TextNormalizer.normalizeSingleLine(categoryName) ?? SalonConstants.protectedCategoryCanonicalName
                    if onSave(name, cents, stationType, resolvedCategory) {
                        dismiss()
                    } else {
                        errorMessage = "Please enter a unique service name and valid price."
                    }
                }
            }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SalonSettingsSectionCard(
                        id: "edit.service",
                        title: service.name,
                        activeSection: $activeSectionId
                    ) {
                        VStack(alignment: .leading, spacing: 14) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(localization.string(for: "settings.services.field.name"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(FairQTheme.espresso)
                                TextField(localization.string(for: "settings.services.field.name"), text: $name)
                                    .autocorrectionDisabled(true)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(FairQTheme.ivoryBackground)
                                    .cornerRadius(9)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .stroke(FairQTheme.borderWarm, lineWidth: 1)
                                    )
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(localization.string(for: "settings.services.field.price"))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundColor(FairQTheme.espresso)
                                    Spacer()
                                    Text("$\(Int(priceDollars.rounded()))")
                                        .font(.subheadline.bold().monospacedDigit())
                                        .foregroundColor(FairQTheme.sageTeal)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                        .background(FairQTheme.ivoryBackground)
                                        .cornerRadius(7)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                .stroke(FairQTheme.borderWarm, lineWidth: 1)
                                        )
                                }
                                Slider(value: $priceDollars, in: 1...250, step: 1) {
                                    Text(localization.string(for: "settings.services.field.price"))
                                } minimumValueLabel: {
                                    Text("$1")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundColor(FairQTheme.espressoSecondary)
                                } maximumValueLabel: {
                                    Text("$250")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundColor(FairQTheme.espressoSecondary)
                                }
                                .tint(FairQTheme.sageTeal)
                            }

                            VStack(alignment: .leading, spacing: 6) {
                                Text(localization.string(for: "settings.services.field.station"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(FairQTheme.espresso)
                                StationPhotoSegmentedControl(
                                    selection: $stationType,
                                    furnitureStore: furnitureStore,
                                    onSelect: { activeSectionId = "edit.service" }
                                )
                            }

                            if let errorMessage {
                                Text(errorMessage)
                                    .font(.caption.weight(.semibold))
                                    .foregroundColor(.red)
                            }
                        }
                    }
                }
                .padding(16)
            }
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

private struct OwnerHubShareFile: Identifiable {
    let id = UUID()
    let url: URL
}

private struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

private struct TechniciansEmptyRosterNoticeView: View {
    let text: String
    let reduceMotion: Bool
    @State private var isGlowing: Bool = false

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "person.badge.plus")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(FairQTheme.lateAmberText)
            Text(text)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(FairQTheme.espresso)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FairQTheme.upNextGoldBg)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(
                    FairQTheme.highlightGlow.opacity(isGlowing ? 0.95 : 0.45),
                    lineWidth: isGlowing ? 1.8 : 1.1
                )
        )
        .shadow(
            color: FairQTheme.highlightGlow.opacity(isGlowing ? 0.52 : 0.14),
            radius: isGlowing ? 10 : 3,
            x: 0,
            y: 0
        )
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                isGlowing = true
            }
        }
    }
}

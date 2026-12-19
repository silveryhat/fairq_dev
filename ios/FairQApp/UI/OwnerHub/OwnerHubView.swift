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
    public var isOnline: Bool
    public var onFactoryResetCompleted: () -> Void
    public var onReturnToQueue: () -> Void

    @State private var newTechName: String = ""
    @State private var newTechPin: String = "1234"
    @State private var newTechGender: CharacterPresetGender = .female
    @State private var newTechPresetId: String = "tech_f_01"
    @State private var editingTech: QueuedTechnician?

    @State private var newServiceName: String = ""
    @State private var newServicePrice: String = "35"
    @State private var newServiceStation: StationType = .nailDesk
    @State private var editingService: CatalogServiceOption?

    @State private var shareFileItem: OwnerHubShareFile?
    @State private var pendingRestoreFile: OwnerHubShareFile?
    @State private var showOfferCodeSheet: Bool = false
    @State private var backupErrorMessage: String?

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
                    Text(localization.string(for: "common.close"))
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
                .padding(.vertical, 8)
            }
            .background(FairQTheme.ivoryBackground)

            Divider().background(FairQTheme.borderWarm)

            // Active Tab Content
            Group {
                switch viewModel.selectedTab {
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
                case .backupAndReset:
                    Tab6BackupAndResetView(
                        viewModel: viewModel,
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
                        onImportBackupURL: { url in
                            backupErrorMessage = nil
                            pendingRestoreFile = OwnerHubShareFile(url: url)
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

            // Free-tier online-only Banner Ad Slot (collapses with zero gap when paid/offline/sensitive screen or modal open)
            BannerAdSlotView(
                provider: viewModel.adProvider,
                adUnitID: "fairq-owner-hub-banner",
                isAllowed: AdVisibilityPolicy.shouldShowBannerAd(
                    currentTier: viewModel.entitlementState.currentTier,
                    screen: .authenticatedOwnerHub,
                    isOnline: isOnline,
                    isSensitiveModalOrSheetOpen: shareFileItem != nil
                        || pendingRestoreFile != nil
                        || showOfferCodeSheet
                        || editingTech != nil
                        || editingService != nil
                        || viewModel.selectedTab == .membership
                        || viewModel.selectedTab == .backupAndReset
                )
            )
        }
        .background(FairQTheme.ivoryBackground.ignoresSafeArea())
        .sheet(item: $shareFileItem) { item in
            ActivityShareSheet(items: [item.url])
        }
        .sheet(item: $pendingRestoreFile) { item in
            Tab6RestorePasswordSheet(
                fileURL: item.url,
                onRestore: { password in
                    _ = try await viewModel.restoreEncryptedBackup(from: item.url, password: password)
                }
            )
            .environmentObject(localization)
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
                .frame(minWidth: 44, minHeight: 40)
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
        Form {
            Section(header: Text("Salon Identity & Timezone")) {
                VStack(alignment: .leading, spacing: 4) {
                    TextField("Salon Name", text: $viewModel.liveQueue.salonName)
                    if TextNormalizer.normalizeSingleLine(viewModel.liveQueue.salonName) == nil {
                        Text("Salon name cannot be blank.")
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                    optionTip("Displayed on the Live Queue header, Live Display TVs, and exported shift PDFs.")
                }

                VStack(alignment: .leading, spacing: 4) {
                    TextField("Salon Address (Optional)", text: $viewModel.salonAddress)
                    optionTip("Optional street address printed on exported daily shift reports.")
                }

                VStack(alignment: .leading, spacing: 4) {
                    Picker("Timezone", selection: Binding(
                        get: { viewModel.timezoneIdentifier },
                        set: { viewModel.updateTimezone(to: $0) }
                    )) {
                        ForEach(TimeZone.knownTimeZoneIdentifiers, id: \.self) { tz in
                            Text(tz).tag(tz)
                        }
                    }
                    optionTip("Controls local shift dates and automatic midnight queue resets.")
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 12) {
                        Text("Language")
                            .foregroundColor(FairQTheme.espresso)
                        Spacer()
                        Picker("Language", selection: Binding(
                            get: { localization.language },
                            set: { localization.setLanguage($0) }
                        )) {
                            Text("English").tag(AppLanguage.en)
                            Text("Tiếng Việt").tag(AppLanguage.vi)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(maxWidth: 230)
                    }
                    optionTip("Switches menus, alerts, and reports between English and Vietnamese.")
                }
            }

            Section(header: Text(localization.string(for: "theme.section"))) {
                VStack(alignment: .leading, spacing: 4) {
                    Picker(localization.string(for: "theme.section"), selection: $themeManager.currentTheme) {
                        ForEach(InterfaceTheme.allCases, id: \.self) { theme in
                            Text(localization.string(for: theme.localizationKey)).tag(theme)
                        }
                    }
                    optionTip("Changes the color palette across Live Queue and Salon Settings.")
                }
            }

            Section(header: Text("Salon Design Options & Floor Preview")) {
                Group {
                    if horizontalSizeClass == .regular {
                        HStack(alignment: .top, spacing: 16) {
                            salonDesignOptionsColumn
                                .frame(maxWidth: .infinity, alignment: .leading)
                            salonFloorPreviewColumn
                                .frame(maxWidth: .infinity, alignment: .top)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 16) {
                            salonDesignOptionsColumn
                            salonFloorPreviewColumn
                        }
                    }
                }
                .padding(.vertical, 6)
            }

            Section(header: Text("Uniform Settings")) {
                VStack(alignment: .leading, spacing: 6) {
                    Picker("Uniform Mode", selection: $viewModel.uniformMode) {
                        Text("Preset Colors").tag(UniformMode.presetColors)
                        Text("Salon Uniform Color").tag(UniformMode.salonUniform)
                    }
                    .pickerStyle(.segmented)
                    optionTip("Choose individual technician outfits or one shared salon uniform color.")
                }

                if viewModel.uniformMode == .salonUniform {
                    VStack(alignment: .leading, spacing: 4) {
                        ColorPicker("Uniform Color", selection: uniformColorBinding, supportsOpacity: false)
                        optionTip("Tints technician clothing to your brand color while keeping skin tones natural.")
                    }
                }

                uniformPreviewBlock
            }

            Section(header: Text("Additional Queue Logics")) {
                VStack(alignment: .leading, spacing: 4) {
                    Toggle("Late Rule Enabled", isOn: Binding(
                        get: { viewModel.liveQueue.shiftState.lateRule.enabled },
                        set: { viewModel.setLateRuleEnabled($0) }
                    ))
                    optionTip("Flags technicians who clock in past the grace period so late arrivals follow your fairness rule.")
                }

                if viewModel.liveQueue.shiftState.lateRule.enabled {
                    VStack(alignment: .leading, spacing: 4) {
                        Stepper(
                            "Grace Period: \(viewModel.liveQueue.shiftState.lateRule.graceMinutes) min",
                            value: Binding(
                                get: { viewModel.liveQueue.shiftState.lateRule.graceMinutes },
                                set: { viewModel.setLateRuleGraceMinutes($0) }
                            ),
                            in: 0...120,
                            step: 5
                        )
                        optionTip("Minutes after shift start before a technician is marked Late.")
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Stepper(
                        viewModel.liveQueue.appointmentReductionPct == 0
                            ? "Appointment Point Reduction: Off (0%)"
                            : "Appointment Point Reduction: -\(viewModel.liveQueue.appointmentReductionPct)% pts",
                        value: $viewModel.liveQueue.appointmentReductionPct,
                        in: 0...40,
                        step: 5
                    )
                    optionTip("Reduces queue points earned on pre-booked appointments to keep walk-in turn order balanced.")
                }
            }
        }
    }

    private func optionTip(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundColor(FairQTheme.espressoSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var salonDesignOptionsColumn: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Salon Design Options")
                .font(.subheadline.bold())
                .foregroundColor(FairQTheme.espresso)

            // 1. Wall Slats
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(localization.string(for: "wall.slats.section"))
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(FairQTheme.espresso)
                    Spacer()
                    Picker(localization.string(for: "wall.slats.section"), selection: $viewModel.liveQueue.wallSlatStyle) {
                        Text(localization.string(for: "wall.slats.warm_oak")).tag(WallSlatStyle.warmOak)
                        Text(localization.string(for: "wall.slats.space_gray")).tag(WallSlatStyle.spaceGray)
                        Text(localization.string(for: "wall.slats.sage_green")).tag(WallSlatStyle.sageGreen)
                        Text(localization.string(for: "wall.slats.warm_beige")).tag(WallSlatStyle.warmBeige)
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .tint(FairQTheme.sageTeal)
                }
                optionTip("Sets the accent wood-slat wall finish behind your pedicure chairs.")
            }

            Divider()

            // 2. Floor Tile
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(localization.string(for: "floor.tile.section"))
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(FairQTheme.espresso)
                    Spacer()
                    Picker(localization.string(for: "floor.tile.section"), selection: $viewModel.liveQueue.floorTileStyle) {
                        Text(localization.string(for: "floor.tile.oak_plank")).tag(FloorTileStyle.oakPlank)
                        Text(localization.string(for: "floor.tile.cream_marble")).tag(FloorTileStyle.creamMarble)
                        Text(localization.string(for: "floor.tile.blush_checker")).tag(FloorTileStyle.blushChecker)
                        Text(localization.string(for: "floor.tile.slate_porcelain")).tag(FloorTileStyle.slatePorcelain)
                        Text(localization.string(for: "floor.tile.sage_ceramic")).tag(FloorTileStyle.sageCeramic)
                        Text(localization.string(for: "floor.tile.travertine_sand")).tag(FloorTileStyle.travertineSand)
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .tint(FairQTheme.sageTeal)
                }
                optionTip("Changes the flooring material across your 2.5D salon floor.")
            }

            Divider()

            // 3. Water Fountain
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(localization.string(for: "floor.fountain.label"))
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(FairQTheme.espresso)
                    Spacer()
                    Picker(localization.string(for: "floor.fountain.label"), selection: $viewModel.liveQueue.waterFountainStyle) {
                        Text(localization.string(for: "floor.fountain.none")).tag(WaterFountainStyle.none)
                        Text(localization.string(for: "floor.fountain.zen_bamboo")).tag(WaterFountainStyle.zenBamboo)
                        Text(localization.string(for: "floor.fountain.lotus_ceramic")).tag(WaterFountainStyle.lotusCeramic)
                        Text(localization.string(for: "floor.fountain.terracotta_urn")).tag(WaterFountainStyle.terracottaUrn)
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .tint(FairQTheme.sageTeal)
                }
                optionTip("Places a decorative corner water fountain on the salon floor.")
            }

            Divider()

            // 4. Altar
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(localization.string(for: "floor.altar.label"))
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(FairQTheme.espresso)
                    Spacer()
                    Picker(localization.string(for: "floor.altar.label"), selection: $viewModel.liveQueue.ongDiaAltarStyle) {
                        Text(localization.string(for: "floor.altar.none")).tag(OngDiaAltarStyle.none)
                        Text(localization.string(for: "floor.altar.rosewood")).tag(OngDiaAltarStyle.rosewood)
                        Text(localization.string(for: "floor.altar.honey_oak")).tag(OngDiaAltarStyle.honeyOak)
                        Text(localization.string(for: "floor.altar.cream_walnut")).tag(OngDiaAltarStyle.creamWalnut)
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .tint(FairQTheme.sageTeal)
                }
                optionTip("Displays a traditional Ông Địa prosperity altar in the salon corner.")
            }

            Divider()

            // 5. Seasonal Decorations (renamed from Seasonal Theme)
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text("Seasonal Decorations")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(FairQTheme.espresso)
                    Spacer()
                    Picker("Seasonal Decorations", selection: $viewModel.liveQueue.seasonalTheme) {
                        Text("None").tag(SeasonalFloorTheme.none)
                        Text("New Year").tag(SeasonalFloorTheme.newYear)
                        Text("Lunar New Year").tag(SeasonalFloorTheme.lunarNewYear)
                        Text("Summer").tag(SeasonalFloorTheme.summer)
                        Text("Fall").tag(SeasonalFloorTheme.fall)
                        Text("Halloween").tag(SeasonalFloorTheme.halloween)
                        Text("Winter").tag(SeasonalFloorTheme.winter)
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .tint(FairQTheme.sageTeal)
                }
                optionTip("Adds seasonal wall art and festive accents around the salon.")
            }

            Divider()

            // 6. Floor Mode
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Floor Mode")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(FairQTheme.espresso)
                    Spacer()
                    Picker("Floor Mode", selection: $viewModel.liveQueue.renderMode) {
                        Text("Live").tag(FloorRenderMode.live)
                        Text("Static").tag(FloorRenderMode.staticMode)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(maxWidth: 180)
                }
                optionTip("Live animates technicians and koi fish; Static uses 0 fps to save battery.")
            }
        }
    }

    private var salonFloorPreviewColumn: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Floor Preview")
                .font(.subheadline.bold())
                .foregroundColor(FairQTheme.espresso)

            SalonFloorView(
                activeTechnicianCount: viewModel.liveQueue.activeTechnicianCount,
                renderMode: .staticMode,
                isObscured: false,
                isInteractionEnabled: false,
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
            .aspectRatio(1.38, contentMode: .fit)
            .frame(maxWidth: .infinity, minHeight: 250)
            .background(FairQTheme.ivoryBackground)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(FairQTheme.borderWarm, lineWidth: 1)
            )

            optionTip("Live static snapshot of your salon floor with the selected decor.")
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
                        let key = "\(previewPresetId)_\(viewModel.uniformColorHex)"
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
                Text(isUniform ? "Salon Uniform Preview" : "Individual Preset Outfits")
                    .font(.subheadline.bold())
                    .foregroundColor(FairQTheme.espresso)
                Text(
                    isUniform
                        ? "Clothing is tinted to your salon uniform color while keeping skin and hair natural."
                        : "Each technician wears their individual curated preset outfit colors."
                )
                .font(.caption)
                .foregroundColor(FairQTheme.espressoSecondary)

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

    private var techniciansTab: some View {
        let techs = viewModel.liveQueue.shiftState.technicians.values
            .filter { $0.activeStatus != .deleted }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
        let genderPresets = CuratedCharacterPreset.allPresets.filter { $0.gender == newTechGender }
        let avatarColumns = [GridItem(.adaptive(minimum: 72), spacing: 10)]
        let canAddTech = TextNormalizer.normalizeSingleLine(newTechName) != nil
            && AuthService.validateTechPin(newTechPin)

        let numericPinBinding = Binding<String>(
            get: { newTechPin },
            set: { raw in
                let digitsOnly = raw.filter { $0.isNumber }
                newTechPin = String(digitsOnly.prefix(4))
            }
        )

        return Form {
            Section(header: Text("Add Technician")) {
                TextField("Technician Display Name", text: $newTechName)
                    .autocorrectionDisabled(true)

                HStack(spacing: 12) {
                    Text("Gender")
                        .foregroundColor(FairQTheme.espresso)
                    Spacer()
                    Picker("Gender", selection: $newTechGender) {
                        Text(localization.string(for: "portal.character.female")).tag(CharacterPresetGender.female)
                        Text(localization.string(for: "portal.character.male")).tag(CharacterPresetGender.male)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(maxWidth: 220)
                }
                .onChange(of: newTechGender) { gender in
                    let matching = CuratedCharacterPreset.allPresets.filter { $0.gender == gender }
                    if !matching.contains(where: { $0.presetId == newTechPresetId }),
                       let first = matching.first {
                        newTechPresetId = first.presetId
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Choose Avatar")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(FairQTheme.espresso)
                    LazyVGrid(columns: avatarColumns, spacing: 10) {
                        ForEach(genderPresets) { preset in
                            let isSelected = (newTechPresetId == preset.presetId)
                            Button {
                                newTechPresetId = preset.presetId
                            } label: {
                                ZStack(alignment: .bottomTrailing) {
                                    BustAvatarView(
                                        presetId: preset.presetId,
                                        displayName: newTechName.isEmpty ? "Tech" : newTechName,
                                        size: 54,
                                        cache: viewModel.liveQueue.characterCache
                                    )
                                    .overlay(
                                        Circle()
                                            .stroke(isSelected ? FairQTheme.sageTeal : FairQTheme.borderWarm, lineWidth: isSelected ? 3 : 1)
                                    )
                                    if isSelected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.caption)
                                            .foregroundColor(FairQTheme.sageTeal)
                                            .background(Circle().fill(Color.white))
                                    }
                                }
                                .padding(4)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(isSelected ? FairQTheme.sageTeal.opacity(0.12) : Color.clear)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.vertical, 4)

                TextField("4-Digit PIN", text: numericPinBinding)
                    .keyboardType(.numberPad)
                    .autocorrectionDisabled(true)

                Button {
                    if viewModel.addTechnician(
                        displayName: newTechName,
                        pin4: newTechPin,
                        gender: newTechGender,
                        presetId: newTechPresetId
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
                    }
                } label: {
                    HStack {
                        Spacer()
                        Image(systemName: "person.badge.plus")
                        Text("Add Technician")
                            .font(.subheadline.bold())
                        Spacer()
                    }
                    .foregroundColor(.white)
                    .frame(minHeight: 44)
                    .background(canAddTech ? FairQTheme.sageTeal : FairQTheme.espressoSecondary.opacity(0.35))
                    .cornerRadius(10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!canAddTech)
                .padding(.vertical, 4)
            }

            if let err = viewModel.lastErrorMessage {
                Section {
                    Text(err).font(.caption).foregroundColor(.red)
                }
            }

            Section(header: Text("Technicians (\(techs.count))")) {
                ForEach(techs, id: \.id) { tech in
                    HStack(spacing: 10) {
                        BustAvatarView(presetId: tech.presetId, displayName: tech.displayName, size: 38, cache: viewModel.liveQueue.characterCache)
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
                        Button {
                            editingTech = tech
                        } label: {
                            Text("Edit")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(FairQTheme.sageTeal)
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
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

    // MARK: - Services Tab

    private var servicesTab: some View {
        let canSaveService = TextNormalizer.normalizeSingleLine(newServiceName) != nil
            && TextNormalizer.parsePriceCents(newServicePrice) != nil

        return Form {
            Section(header: Text("Catalog (\(viewModel.liveQueue.catalogServices.count))")) {
                ForEach(viewModel.liveQueue.catalogServices) { svc in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(svc.name).font(.subheadline.bold()).foregroundColor(FairQTheme.espresso)
                            Text("\(svc.categoryName) • \(svc.stationType == .pedicure ? "Pedicure Chair" : "Nail Desk")")
                                .font(.caption)
                                .foregroundColor(FairQTheme.espressoSecondary)
                            Text(String(format: "$%.2f • %@ pts", Double(svc.priceCents) / 100.0, QueueMath.formatTenths(svc.baseTenths)))
                                .font(.caption.monospacedDigit())
                                .foregroundColor(FairQTheme.espressoSecondary)
                        }
                        Spacer()
                        Button {
                            editingService = svc
                        } label: {
                            Text("Edit")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(FairQTheme.sageTeal)
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                        Button(role: .destructive) {
                            viewModel.deleteService(id: svc.id)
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

            if let err = viewModel.lastErrorMessage {
                Section {
                    Text(err).font(.caption).foregroundColor(.red)
                }
            }

            Section(header: Text("Add Service")) {
                TextField("Service Name", text: $newServiceName)
                TextField("Price ($)", text: $newServicePrice).keyboardType(.decimalPad)
                if TextNormalizer.parsePriceCents(newServicePrice) == nil {
                    Text("Enter a valid non-negative price (e.g. 35 or 35.50).")
                        .font(.caption)
                        .foregroundColor(.red)
                }
                Picker("Station", selection: $newServiceStation) {
                    Text("Nail Desk").tag(StationType.nailDesk)
                    Text("Pedicure Chair").tag(StationType.pedicure)
                }
                Button {
                    guard let cents = TextNormalizer.parsePriceCents(newServicePrice) else { return }
                    if viewModel.addService(
                        name: newServiceName,
                        priceCents: cents,
                        stationType: newServiceStation,
                        categoryName: SalonConstants.protectedCategoryCanonicalName
                    ) {
                        newServiceName = ""
                    }
                } label: {
                    HStack {
                        Spacer()
                        Image(systemName: "plus.circle.fill")
                        Text("Save Service")
                            .font(.subheadline.bold())
                        Spacer()
                    }
                    .foregroundColor(.white)
                    .frame(minHeight: 44)
                    .background(canSaveService ? FairQTheme.sageTeal : FairQTheme.espressoSecondary.opacity(0.35))
                    .cornerRadius(10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!canSaveService)
                .padding(.vertical, 4)
            }
        }
    }

    // MARK: - History Tab (Merged Live Shift Dashboard + History & PDF Export)

    private var historyTab: some View {
        let summary = viewModel.activeShiftMetrics
        let snap = viewModel.liveQueue.rosterSnapshot
        return Form {
            if viewModel.liveQueue.shiftState.clockTamperingDetected {
                Section {
                    Text("Device Date/Time Mismatch — Midnight Auto-Reset paused until clock is corrected.")
                        .foregroundColor(.red)
                        .font(.caption.bold())
                }
            }

            Section(header: Text("Live Shift — \(summary.shiftDate) (In-Progress)")) {
                LabeledContentRow("Served Clients", "\(summary.servedClientsCount)")
                LabeledContentRow("Active Technicians", "\(viewModel.liveQueue.activeTechnicianCount) / \(viewModel.entitlementState.effectiveTechnicianCap)")
                LabeledContentRow("Busy / Idle / On Break", "\(snap.busy.count) / \(snap.idle.count) / \(snap.onBreak.count)")
                LabeledContentRow("Total Points", "\(QueueMath.formatTenths(summary.totalTenths)) pts")
                if !viewModel.omitDollarValuesInPDF {
                    LabeledContentRow("Shift Revenue", String(format: "$%.2f", Double(summary.totalRevenueCents) / 100.0))
                }
                Toggle("Omit Dollar Values in PDF", isOn: $viewModel.omitDollarValuesInPDF)
                Button {
                    if let url = try? viewModel.exportActiveShiftPDF(localization: localization) {
                        shareFileItem = OwnerHubShareFile(url: url)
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

    // MARK: - Membership Tab

    private var membershipTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Current Membership Summary Card
                VStack(alignment: .leading, spacing: 10) {
                    Text("Current Membership")
                        .font(.headline)
                        .foregroundColor(FairQTheme.espresso)
                    LabeledContentRow("Tier", viewModel.entitlementState.currentTier.rawValue.capitalized)
                    LabeledContentRow("Active Techs / Cap", "\(viewModel.liveQueue.activeTechnicianCount) / \(viewModel.entitlementState.effectiveTechnicianCap)")
                    if let pending = viewModel.entitlementState.pendingDowngradeTier {
                        Text("Pending Downgrade to \(pending.rawValue.capitalized) at next safe window.")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(FairQTheme.upNextCoralText)
                    }
                }
                .padding(16)
                .background(FairQTheme.cardSurface)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(FairQTheme.borderWarm, lineWidth: 1)
                )

                // 2-Column Standard vs. Pro Comparison
                Group {
                    if horizontalSizeClass == .regular {
                        HStack(alignment: .top, spacing: 16) {
                            membershipPlanCard(isPro: false)
                                .frame(maxWidth: .infinity)
                            membershipPlanCard(isPro: true)
                                .frame(maxWidth: .infinity)
                        }
                    } else {
                        VStack(spacing: 16) {
                            membershipPlanCard(isPro: false)
                            membershipPlanCard(isPro: true)
                        }
                    }
                }

                // Promo Code, Restore Purchases & Status
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 12) {
                        Button {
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
                            Task { await viewModel.restorePurchases() }
                        } label: {
                            Label("Restore Purchases", systemImage: "arrow.clockwise")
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
                .padding(16)
                .background(FairQTheme.cardSurface)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(FairQTheme.borderWarm, lineWidth: 1)
                )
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
        let price = isPro ? "$18" : "$12"
        let subtitle = isPro
            ? "Built for high-volume salons & large multi-station teams"
            : "Everything a growing neighborhood nail salon needs"
        let previewTechCount = isPro ? 20 : 10
        let previewTechs = sampleMembershipPreviewTechnicians(isPro: isPro)
        let benefits: [String] = isPro
            ? [
                "Up to 25 active technicians on the roster",
                "5 simultaneous Live Queue Displays (TVs / iPads)",
                "Expanded grand salon floor with up to 20 nail desks & 10 pedicure chairs",
                "Unlimited custom services, split turns & Midnight Auto-Reset",
                "Encrypted .fairqbackup export/restore & UTF-8 PDF shift reports",
                "100% ad-free across Live Queue and Salon Settings"
            ]
            : [
                "Up to 12 active technicians on the roster",
                "2 simultaneous Live Queue Displays (TVs / iPads)",
                "Standard salon floor with up to 12 nail desks & 8 pedicure chairs",
                "Unlimited custom services, split turns & Midnight Auto-Reset",
                "Encrypted .fairqbackup export/restore & UTF-8 PDF shift reports",
                "100% ad-free across Live Queue and Salon Settings"
            ]

        return VStack(alignment: .leading, spacing: 12) {
            // Header & Badge
            HStack(alignment: .center) {
                Text(title)
                    .font(.title3.bold())
                    .foregroundColor(FairQTheme.espresso)
                Spacer()
                if isCurrent {
                    Text("Current Plan")
                        .font(.caption2.bold())
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(FairQTheme.sageTeal)
                        .clipShape(Capsule())
                } else if isPro {
                    Text("Best Value")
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
                Text("/ month")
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

                Text(isPro ? "Grand Salon Floor (Up to 25 Techs)" : "Standard Salon Floor (Up to 12 Techs)")
                    .font(.caption2.bold())
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.black.opacity(0.55))
                    .clipShape(Capsule())
                    .padding(8)
            }

            // Benefits Bullet List
            VStack(alignment: .leading, spacing: 7) {
                ForEach(benefits, id: \.self) { item in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundColor(FairQTheme.sageTeal)
                            .padding(.top, 2)
                        Text(item)
                            .font(.caption)
                            .foregroundColor(FairQTheme.espresso)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            // Pro vs. Standard Advantages Callout
            if isPro {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Pro Advantages vs. Standard")
                        .font(.caption.bold())
                        .foregroundColor(FairQTheme.espresso)
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.caption2)
                            .foregroundColor(FairQTheme.sageTeal)
                            .padding(.top, 2)
                        Text("+13 more technicians (25 vs. 12) for peak weekends")
                            .font(.caption)
                            .foregroundColor(FairQTheme.espressoSecondary)
                    }
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "tv.fill")
                            .font(.caption2)
                            .foregroundColor(FairQTheme.sageTeal)
                            .padding(.top, 2)
                        Text("+3 more Live Queue Displays (5 vs. 2) for lobby & back rooms")
                            .font(.caption)
                            .foregroundColor(FairQTheme.espressoSecondary)
                    }
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "square.grid.3x3.fill")
                            .font(.caption2)
                            .foregroundColor(FairQTheme.sageTeal)
                            .padding(.top, 2)
                        Text("Expanded grand salon layout for larger multi-station floors")
                            .font(.caption)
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
                let productId = isPro ? FairQProductIDs.proMonthly : FairQProductIDs.standardMonthly
                Task { await viewModel.purchaseSubscription(productId: productId) }
            } label: {
                HStack {
                    Spacer()
                    Text(isCurrent ? "Current Plan" : (isPro ? "Choose Pro" : "Choose Standard"))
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
        .background(FairQTheme.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(isPro ? FairQTheme.sageTeal.opacity(0.7) : FairQTheme.borderWarm, lineWidth: isPro ? 2 : 1)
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

    var body: some View {
        let presets = CuratedCharacterPreset.allPresets.filter { $0.gender == selectedGender }
        let numericPinBinding = Binding<String>(
            get: { newPin },
            set: { raw in
                let digits = raw.filter { $0.isNumber }
                newPin = String(digits.prefix(4))
            }
        )

        NavigationView {
            Form {
                Section(header: Text("Technician Details")) {
                    TextField("Technician Display Name", text: $displayName)
                        .autocorrectionDisabled(true)

                    HStack(spacing: 12) {
                        Text("Gender")
                            .foregroundColor(FairQTheme.espresso)
                        Spacer()
                        Picker("Gender", selection: $selectedGender) {
                            Text(localization.string(for: "portal.character.female")).tag(CharacterPresetGender.female)
                            Text(localization.string(for: "portal.character.male")).tag(CharacterPresetGender.male)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(maxWidth: 220)
                    }
                    .onChange(of: selectedGender) { gender in
                        let matching = CuratedCharacterPreset.allPresets.filter { $0.gender == gender }
                        if !matching.contains(where: { $0.presetId == selectedPresetId }),
                           let first = matching.first {
                            selectedPresetId = first.presetId
                        }
                    }

                    TextField("New 4-Digit PIN (Optional)", text: numericPinBinding)
                        .keyboardType(.numberPad)
                        .autocorrectionDisabled(true)
                }

                Section(header: Text("Avatar")) {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(presets) { preset in
                            let isSelected = (selectedPresetId == preset.presetId)
                            Button {
                                selectedPresetId = preset.presetId
                            } label: {
                                VStack(spacing: 4) {
                                    BustAvatarView(
                                        presetId: preset.presetId,
                                        displayName: displayName.isEmpty ? technician.displayName : displayName,
                                        size: 56,
                                        cache: cache
                                    )
                                    .overlay(
                                        Circle()
                                            .stroke(isSelected ? FairQTheme.sageTeal : Color.clear, lineWidth: 3)
                                    )
                                    if isSelected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.caption)
                                            .foregroundColor(FairQTheme.sageTeal)
                                    }
                                }
                                .padding(6)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(isSelected ? FairQTheme.sageTeal.opacity(0.12) : Color.clear)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                }
            }
            .navigationTitle("Edit Technician")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(localization.string(for: "common.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let pinToApply = newPin.isEmpty ? nil : newPin
                        if onSave(displayName, selectedPresetId, pinToApply) {
                            dismiss()
                        } else {
                            errorMessage = "Please check the technician name and 4-digit PIN."
                        }
                    }
                    .disabled(
                        TextNormalizer.normalizeSingleLine(displayName) == nil ||
                        (!newPin.isEmpty && !AuthService.validateTechPin(newPin))
                    )
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}

// MARK: - Edit Service Sheet

private struct EditServiceSheet: View {
    let service: CatalogServiceOption
    let onSave: (String, Int, StationType, String) -> Bool

    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var priceDollars: String
    @State private var stationType: StationType
    @State private var categoryName: String
    @State private var errorMessage: String?

    init(
        service: CatalogServiceOption,
        onSave: @escaping (String, Int, StationType, String) -> Bool
    ) {
        self.service = service
        self.onSave = onSave
        _name = State(initialValue: service.name)
        _priceDollars = State(initialValue: String(format: "%.2f", Double(service.priceCents) / 100.0))
        _stationType = State(initialValue: service.stationType)
        _categoryName = State(initialValue: service.categoryName)
    }

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Service Details")) {
                    TextField("Service Name", text: $name)
                    TextField("Category", text: $categoryName)
                    TextField("Price ($)", text: $priceDollars)
                        .keyboardType(.decimalPad)
                    if TextNormalizer.parsePriceCents(priceDollars) == nil {
                        Text("Enter a valid non-negative price (e.g. 35 or 35.50).")
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                    Picker("Station", selection: $stationType) {
                        Text("Nail Desk").tag(StationType.nailDesk)
                        Text("Pedicure Chair").tag(StationType.pedicure)
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                }
            }
            .navigationTitle("Edit Service")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(localization.string(for: "common.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let cents = TextNormalizer.parsePriceCents(priceDollars) else {
                            errorMessage = "Please enter a valid non-negative price."
                            return
                        }
                        if onSave(name, cents, stationType, categoryName) {
                            dismiss()
                        } else {
                            errorMessage = "Please enter a unique service name, category, and valid price."
                        }
                    }
                    .disabled(
                        TextNormalizer.normalizeSingleLine(name) == nil ||
                        TextNormalizer.normalizeSingleLine(categoryName) == nil ||
                        TextNormalizer.parsePriceCents(priceDollars) == nil
                    )
                }
            }
        }
        .navigationViewStyle(.stack)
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

private struct Tab6RestorePasswordSheet: View {
    let fileURL: URL
    let onRestore: (String) async throws -> Void

    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    @State private var password: String = ""
    @State private var revealPassword: Bool = false
    @State private var isRestoring: Bool = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Encrypted Backup File (.fairqbackup)")) {
                    Text(fileURL.lastPathComponent)
                        .font(.subheadline.bold())
                        .foregroundColor(FairQTheme.espresso)
                        .lineLimit(1)
                    Text("Restoring replaces the active salon on this device after verification.")
                        .font(.caption)
                        .foregroundColor(FairQTheme.espressoSecondary)
                }

                Section(header: Text("Backup Password")) {
                    HStack {
                        Group {
                            if revealPassword {
                                TextField("Enter Backup Password", text: $password)
                            } else {
                                SecureField("Enter Backup Password", text: $password)
                            }
                        }
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)

                        Button {
                            revealPassword.toggle()
                        } label: {
                            Image(systemName: revealPassword ? "eye.slash" : "eye")
                                .foregroundColor(FairQTheme.espressoSecondary)
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                }

                Section {
                    Button {
                        Task { await runRestore() }
                    } label: {
                        HStack {
                            Spacer()
                            if isRestoring {
                                ProgressView()
                            } else {
                                Text("Restore Salon")
                                    .font(.headline)
                            }
                            Spacer()
                        }
                    }
                    .disabled(TextNormalizer.normalizeBackupPassword(password) == nil || isRestoring)
                }
            }
            .navigationTitle("Restore Backup")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(localization.string(for: "common.cancel")) {
                        dismiss()
                    }
                    .disabled(isRestoring)
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    @MainActor
    private func runRestore() async {
        isRestoring = true
        errorMessage = nil
        defer { isRestoring = false }
        do {
            try await onRestore(password)
            dismiss()
        } catch {
            errorMessage = "Could not restore backup. Please verify the file and password."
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

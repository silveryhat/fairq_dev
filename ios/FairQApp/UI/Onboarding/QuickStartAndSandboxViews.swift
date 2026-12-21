import SwiftUI
import UniformTypeIdentifiers

/// Blurred Interactive Sandbox + Quick Start Modal (EN | VI toggle, Create my salon,
/// Have a salon backup?, Try the demo!) per Section 5A.
public struct QuickStartOverlayContainer: View {
    @ObservedObject public var coordinator: OnboardingCoordinator
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    public var onRestoreCompleted: (SafeRestoreOutcome) -> Void

    public init(
        coordinator: OnboardingCoordinator,
        onRestoreCompleted: @escaping (SafeRestoreOutcome) -> Void = { _ in }
    ) {
        self.coordinator = coordinator
        self.onRestoreCompleted = onRestoreCompleted
    }

    public var body: some View {
        GeometryReader { geo in
            ZStack {
                // Blurred Interactive Sandbox background
                LiveQueueScreen(viewModel: coordinator.sandboxViewModel)
                    .allowsHitTesting(false)
                    .blur(radius: 10)
                    .overlay(Color.black.opacity(0.22))

                if coordinator.showRestoreBackupSheet {
                    let modalSize = FairQModalLayout.overlaySize(
                        for: geo.size,
                        horizontalSizeClass: horizontalSizeClass,
                        verticalSizeClass: verticalSizeClass
                    )

                    Color.black.opacity(0.18)
                        .ignoresSafeArea()
                        .transition(.opacity)

                    QuickStartRestoreBackupSheet(
                        coordinator: coordinator,
                        modalWidth: modalSize.width,
                        onRestoreCompleted: { outcome in
                            onRestoreCompleted(outcome)
                            coordinator.showRestoreBackupSheet = false
                            coordinator.route = .liveQueue
                        }
                    )
                    .environmentObject(localization)
                    .frame(
                        width: modalSize.width,
                        height: modalSize.height
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(FairQTheme.borderWarm, lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.24), radius: 24, y: 10)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                } else {
                    // Quick Start Modal Card
                    VStack(spacing: 18) {
                        HStack {
                            Text(localization.string(for: "app.name"))
                                .font(.subheadline.bold())
                                .foregroundColor(FairQTheme.espressoSecondary)
                            Spacer()
                            languageTogglePill
                        }

                        VStack(spacing: 6) {
                            Text(localization.string(for: "onboarding.quick_start.title"))
                                .font(.title2.bold())
                                .foregroundColor(FairQTheme.espresso)
                                .multilineTextAlignment(.center)
                            Text(localization.string(for: "onboarding.quick_start.subtitle"))
                                .font(.subheadline)
                                .foregroundColor(FairQTheme.espressoSecondary)
                                .multilineTextAlignment(.center)
                        }

                        VStack(spacing: 12) {
                            Button {
                                coordinator.route = .quickSetupWizard
                            } label: {
                                Text(localization.string(for: "onboarding.quick_start.setup_salon"))
                                    .font(.headline)
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 14)
                                    .background(FairQTheme.sageTeal)
                                    .cornerRadius(12)
                            }
                            .buttonStyle(.plain)

                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    coordinator.showRestoreBackupSheet = true
                                }
                            } label: {
                                Text(localization.string(for: "onboarding.quick_start.restore_backup"))
                                    .font(.subheadline.bold())
                                    .foregroundColor(FairQTheme.espresso)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(FairQTheme.chromeSurface)
                                    .cornerRadius(12)
                            }
                            .buttonStyle(.plain)

                            Button {
                                coordinator.route = .interactiveSandbox
                            } label: {
                                Text(localization.string(for: "onboarding.quick_start.try_demo"))
                                    .font(.subheadline.bold())
                                    .foregroundColor(FairQTheme.sageTeal)
                                    .padding(.top, 4)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(24)
                    .frame(maxWidth: 440)
                    .background(FairQTheme.cardSurface)
                    .cornerRadius(20)
                    .shadow(color: Color.black.opacity(0.18), radius: 20, y: 8)
                    .padding(20)
                }
            }
        }
    }

    private var languageTogglePill: some View {
        HStack(spacing: 2) {
            ForEach(AppLanguage.allCases, id: \.self) { lang in
                Button {
                    coordinator.preSetupLanguage = lang
                    localization.setLanguage(lang)
                } label: {
                    Text(lang.rawValue.uppercased())
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(localization.language == lang ? .white : FairQTheme.espresso)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(localization.language == lang ? FairQTheme.sageTeal : Color.clear)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(FairQTheme.chromeSurface)
        .clipShape(Capsule())
    }
}

/// 100% ephemeral Interactive Sandbox with top CTA Banner ("Get Started" + "Demo Settings")
/// positioned above the Top Quick Control Bar / workspace so it remains accessible even in
/// Tablet Full Roster and Smartphone layouts.
public struct InteractiveSandboxView: View {
    @ObservedObject public var coordinator: OnboardingCoordinator
    @EnvironmentObject private var localization: LocalizationManager

    public init(coordinator: OnboardingCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        LiveQueueScreen(
            viewModel: coordinator.sandboxViewModel,
            customHeaderTitle: "Lotus Nail & Spa (Demo)",
            onOpenOwnerHub: { coordinator.showCreateSalonGateAlert = true },
            onOpenTechPortal: { coordinator.showCreateSalonGateAlert = true },
            onOpenDemoSettings: { coordinator.showDemoSettingsSheet = true },
            onDemoCTA: { coordinator.route = .quickStartOverSandbox }
        )
        .alert(localization.string(for: "demo.alert.title"), isPresented: $coordinator.showCreateSalonGateAlert) {
            Button(localization.string(for: "demo.alert.cta")) {
                coordinator.route = .quickSetupWizard
            }
            Button(localization.string(for: "common.cancel"), role: .cancel) {}
        } message: {
            Text(localization.string(for: "demo.alert.message"))
        }
        .sheet(isPresented: $coordinator.showDemoSettingsSheet) {
            DemoSettingsModalView(coordinator: coordinator)
                .environmentObject(localization)
        }
    }
}

public struct DemoSettingsModalView: View {
    @ObservedObject public var coordinator: OnboardingCoordinator
    @ObservedObject private var themeManager = FairQThemeManager.shared
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss
    @State private var activeSectionId: String? = "demo.lang"

    public var body: some View {
        FairQModalScaffold(
            title: localization.string(for: "queue.tip.demo_settings"),
            headerTrailing: {
                FairQHeaderPillButton(localization.string(for: "common.done"), style: .primary) {
                    dismiss()
                }
            }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SalonSettingsSectionCard(
                        id: "demo.lang",
                        title: localization.string(for: "settings.salon.language.label"),
                        activeSection: $activeSectionId
                    ) {
                        FairQSegmentedControl(
                            selection: Binding(
                                get: { localization.language },
                                set: { newLang in
                                    coordinator.preSetupLanguage = newLang
                                    localization.setLanguage(newLang)
                                }
                            ),
                            options: [
                                (AppLanguage.en, "English"),
                                (AppLanguage.vi, "Tiếng Việt")
                            ],
                            onSelect: { activeSectionId = "demo.lang" }
                        )
                    }

                    SalonSettingsSectionCard(
                        id: "demo.theme",
                        title: localization.string(for: "theme.section"),
                        activeSection: $activeSectionId
                    ) {
                        FairQInlineMenuPickerRow(
                            title: localization.string(for: "theme.section"),
                            selection: $themeManager.currentTheme,
                            options: InterfaceTheme.allCases.map { ($0, localization.string(for: $0.localizationKey)) },
                            isBoldTitle: true,
                            onSelect: { activeSectionId = "demo.theme" }
                        )
                    }

                    SalonSettingsSectionCard(
                        id: "demo.floor",
                        title: localization.string(for: "settings.salon.section.design_and_preview"),
                        activeSection: $activeSectionId
                    ) {
                        VStack(alignment: .leading, spacing: 12) {
                            FairQInlineMenuPickerRow(
                                title: localization.string(for: "wall.slats.section"),
                                selection: $coordinator.sandboxViewModel.wallSlatStyle,
                                options: [
                                    (.warmOak, localization.string(for: "wall.slats.warm_oak")),
                                    (.spaceGray, localization.string(for: "wall.slats.space_gray")),
                                    (.sageGreen, localization.string(for: "wall.slats.sage_green")),
                                    (.warmBeige, localization.string(for: "wall.slats.warm_beige"))
                                ],
                                onSelect: { activeSectionId = "demo.floor" }
                            )
                            Divider()
                            FairQInlineMenuPickerRow(
                                title: localization.string(for: "floor.tile.section"),
                                selection: $coordinator.sandboxViewModel.floorTileStyle,
                                options: [
                                    (.oakPlank, localization.string(for: "floor.tile.oak_plank")),
                                    (.creamMarble, localization.string(for: "floor.tile.cream_marble")),
                                    (.blushChecker, localization.string(for: "floor.tile.blush_checker")),
                                    (.slatePorcelain, localization.string(for: "floor.tile.slate_porcelain")),
                                    (.sageCeramic, localization.string(for: "floor.tile.sage_ceramic")),
                                    (.travertineSand, localization.string(for: "floor.tile.travertine_sand"))
                                ],
                                onSelect: { activeSectionId = "demo.floor" }
                            )
                            Divider()
                            FairQInlineMenuPickerRow(
                                title: localization.string(for: "floor.fountain.label"),
                                selection: $coordinator.sandboxViewModel.waterFountainStyle,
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
                                onSelect: { activeSectionId = "demo.floor" }
                            )
                            Divider()
                            FairQInlineMenuPickerRow(
                                title: localization.string(for: "floor.altar.label"),
                                selection: $coordinator.sandboxViewModel.ongDiaAltarStyle,
                                options: [
                                    (.none, localization.string(for: "floor.altar.none")),
                                    (.rosewood, localization.string(for: "floor.altar.rosewood")),
                                    (.honeyOak, localization.string(for: "floor.altar.honey_oak")),
                                    (.creamWalnut, localization.string(for: "floor.altar.cream_walnut"))
                                ],
                                onSelect: { activeSectionId = "demo.floor" }
                            )
                            Divider()
                            FairQInlineMenuPickerRow(
                                title: localization.string(for: "settings.salon.seasonal.label"),
                                selection: $coordinator.sandboxViewModel.seasonalTheme,
                                options: [
                                    (.none, localization.string(for: "settings.salon.seasonal.none")),
                                    (.newYear, localization.string(for: "settings.salon.seasonal.new_year")),
                                    (.lunarNewYear, localization.string(for: "settings.salon.seasonal.lunar_new_year")),
                                    (.summer, localization.string(for: "settings.salon.seasonal.summer")),
                                    (.fall, localization.string(for: "settings.salon.seasonal.fall")),
                                    (.halloween, localization.string(for: "settings.salon.seasonal.halloween")),
                                    (.winter, localization.string(for: "settings.salon.seasonal.winter"))
                                ],
                                onSelect: { activeSectionId = "demo.floor" }
                            )
                        }
                    }

                    Button {
                        coordinator.resetSandbox()
                        dismiss()
                    } label: {
                        HStack {
                            Spacer()
                            Label("Reset Demo Salon", systemImage: "arrow.clockwise")
                                .font(.subheadline.bold())
                            Spacer()
                        }
                        .foregroundColor(.white)
                        .frame(minHeight: 46)
                        .background(FairQTheme.sageTeal)
                        .cornerRadius(10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
            }
        }
    }
}

/// Real `.fairqbackup` Safe Restore sheet presented from the Quick Start modal.
private struct QuickStartRestoreBackupSheet: View {
    @ObservedObject var coordinator: OnboardingCoordinator
    @EnvironmentObject private var localization: LocalizationManager
    let modalWidth: CGFloat
    let onRestoreCompleted: (SafeRestoreOutcome) -> Void

    @State private var selectedFileURL: URL?
    @State private var backupPassword: String = ""
    @State private var revealPassword: Bool = false
    @State private var showFileImporter: Bool = false
    @State private var isRestoring: Bool = false
    @State private var activeSectionId: String? = "restore.file"
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            // Persistent Header matching Salon Settings
            HStack {
                Text(localization.string(for: "onboarding.quick_start.restore_backup"))
                    .font(.headline)
                    .foregroundColor(FairQTheme.espresso)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        coordinator.showRestoreBackupSheet = false
                    }
                } label: {
                    Text(localization.string(for: "common.cancel"))
                        .font(.subheadline.bold())
                        .foregroundColor(FairQTheme.espresso)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(FairQTheme.chromeSurface)
                        .cornerRadius(9)
                        .frame(minWidth: 44, minHeight: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(FairQTheme.cardSurface)

            Divider().background(FairQTheme.borderWarm)

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SalonSettingsSectionCard(
                        id: "restore.file",
                        title: "Encrypted Backup File (.fairqbackup)",
                        activeSection: $activeSectionId
                    ) {
                        Button {
                            activeSectionId = "restore.file"
                            showFileImporter = true
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "doc.badge.arrow.up")
                                    .font(.title3.weight(.semibold))
                                    .foregroundColor(FairQTheme.sageTeal)
                                Text(selectedFileURL?.lastPathComponent ?? "Choose .fairqbackup File")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(selectedFileURL == nil ? FairQTheme.sageTeal : FairQTheme.espresso)
                                    .lineLimit(1)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.bold())
                                    .foregroundColor(FairQTheme.espressoSecondary)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .background(FairQTheme.ivoryBackground)
                            .cornerRadius(10)
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(FairQTheme.borderWarm, lineWidth: 1)
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }

                    SalonSettingsSectionCard(
                        id: "restore.password",
                        title: "Backup Password",
                        activeSection: $activeSectionId
                    ) {
                        HStack(spacing: 8) {
                            Group {
                                if revealPassword {
                                    TextField("Enter Backup Password", text: $backupPassword)
                                } else {
                                    SecureField("Enter Backup Password", text: $backupPassword)
                                }
                            }
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled(true)

                            Button {
                                activeSectionId = "restore.password"
                                revealPassword.toggle()
                            } label: {
                                Image(systemName: revealPassword ? "eye.slash" : "eye")
                                    .foregroundColor(FairQTheme.espressoSecondary)
                                    .frame(minWidth: 44, minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(FairQTheme.ivoryBackground)
                        .cornerRadius(10)
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(FairQTheme.borderWarm, lineWidth: 1)
                        )
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.red)
                    }

                    let canRestore = selectedFileURL != nil && TextNormalizer.normalizeBackupPassword(backupPassword) != nil && !isRestoring
                    Button {
                        Task { await performRestore() }
                    } label: {
                        HStack {
                            Spacer()
                            if isRestoring {
                                ProgressView()
                                    .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            } else {
                                Text("Restore Salon")
                                    .font(.headline.bold())
                                    .foregroundColor(.white)
                            }
                            Spacer()
                        }
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(canRestore ? FairQTheme.sageTeal : FairQTheme.espressoSecondary.opacity(0.35))
                        .cornerRadius(12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!canRestore)
                }
                .padding(16)
                .frame(width: modalWidth)
            }
            .background(FairQTheme.ivoryBackground)
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.fairqBackup, .data],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                selectedFileURL = urls.first
                errorMessage = nil
            case .failure(let error):
                errorMessage = error.localizedDescription
            }
        }
    }

    @MainActor
    private func performRestore() async {
        guard let url = selectedFileURL,
              let normalizedPassword = TextNormalizer.normalizeBackupPassword(backupPassword) else {
            return
        }
        isRestoring = true
        errorMessage = nil
        defer { isRestoring = false }

        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }

        do {
            let archiveData = try Data(contentsOf: url)
            let restoreCoordinator = SafeRestoreCoordinator(
                keychain: coordinator.keychainStore,
                storeAdapter: coordinator.storeAdapter,
                clock: coordinator.clock
            )
            var categoryCCache = CategoryCEntitlementCache()
            let todayLocal = coordinator.clock.todayLocalDateString(timeZone: .current)
            let outcome = try await restoreCoordinator.executeSafeRestore(
                archiveData: archiveData,
                secret: normalizedPassword,
                todayLocalDate: todayLocal,
                initiatedFromOwnerHub: false,
                categoryCCache: &categoryCCache
            )
            onRestoreCompleted(outcome)
        } catch {
            errorMessage = "Could not restore backup. Please verify the file and password."
        }
    }
}

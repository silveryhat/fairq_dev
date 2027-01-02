import SwiftUI

/// Responsive Live Queue Screen matching `shared/concept_salon.png` and Section 5B:
/// - Tablet (`>= 768pt` shortest side): Left 2.5D Floor Canvas + Right Roster (Compact/Normal/Full)
/// - Smartphone Portrait (`< 768pt`): Top Roster (~42%) + Bottom Floor Canvas (`>= 240pt`)
/// - Smartphone Landscape (`< 768pt`): Left Roster (~42%) + Right Floor Canvas (~58%)
public struct LiveQueueScreen: View {
    @ObservedObject public var viewModel: LiveQueueViewModel
    @ObservedObject var themeManager = FairQThemeManager.shared
    @EnvironmentObject var localization: LocalizationManager
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    enum TabletWidthBucket: Equatable {
        case compactTablet
        case largeTablet
    }

    enum PresentedSheet: Identifiable {
        case modal(QueueActiveModal)
        case auth(AdaptiveAuthRequest)

        var id: String {
            switch self {
            case .modal(let m): return "modal_\(m.id)"
            case .auth(let req): return "auth_\(req.id.uuidString)"
            }
        }
    }

    @State var isFloorExpandedInPortrait: Bool = true
    @State var expandedBusyTechId: String?
    @State var expandDismissTask: Task<Void, Never>?
    @State var lastTabletWidthBucket: TabletWidthBucket?
    @State var presentedSheet: PresentedSheet?
    @State var lastPresentedSheet: PresentedSheet?
    public var customHeaderTitle: String?
    public var liveDisplayManager: LiveDisplayManager?
    public var adProvider: (any BannerAdProvider)?
    public var showSponsorsBanner: Bool
    public var onOpenOwnerHub: (() -> Void)?
    public var onOpenTechPortal: (() -> Void)?
    public var onOpenUpgradeToPro: (() -> Void)?
    public var onOpenDemoSettings: (() -> Void)?
    public var onDemoCTA: (() -> Void)?

    public init(
        viewModel: LiveQueueViewModel,
        customHeaderTitle: String? = nil,
        liveDisplayManager: LiveDisplayManager? = nil,
        adProvider: (any BannerAdProvider)? = nil,
        showSponsorsBanner: Bool = false,
        onOpenOwnerHub: (() -> Void)? = nil,
        onOpenTechPortal: (() -> Void)? = nil,
        onOpenUpgradeToPro: (() -> Void)? = nil,
        onOpenDemoSettings: (() -> Void)? = nil,
        onDemoCTA: (() -> Void)? = nil
    ) {
        self.viewModel = viewModel
        self.customHeaderTitle = customHeaderTitle
        self.liveDisplayManager = liveDisplayManager
        self.adProvider = adProvider
        self.showSponsorsBanner = showSponsorsBanner
        self.onOpenOwnerHub = onOpenOwnerHub
        self.onOpenTechPortal = onOpenTechPortal
        self.onOpenUpgradeToPro = onOpenUpgradeToPro
        self.onOpenDemoSettings = onOpenDemoSettings
        self.onDemoCTA = onDemoCTA
    }

    public var body: some View {
        GeometryReader { geo in
            let shortestSide = min(geo.size.width, geo.size.height)
            let isTablet = shortestSide >= 768
            let isPortrait = geo.size.height > geo.size.width

            VStack(spacing: 0) {
                if isTablet || !isPortrait {
                    topQuickControlBar(isTablet: isTablet)
                    statsBar(isSmartphonePortrait: false)
                    Divider().background(FairQTheme.borderWarm)
                }

                if let queueError = viewModel.lastErrorMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundColor(.red)
                        Text(queueError)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(FairQTheme.espresso)
                            .lineLimit(2)
                        Spacer()
                        Button {
                            viewModel.lastErrorMessage = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.subheadline)
                                .foregroundColor(FairQTheme.espressoSecondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(FairQTheme.lateAmberBg)
                    Divider().background(FairQTheme.borderWarm)
                }

                // Core Responsive Workspace
                if isTablet {
                    tabletWorkspace(size: geo.size)
                } else if isPortrait {
                    smartphonePortraitWorkspace(availableHeight: max(360, geo.size.height - 96))
                } else {
                    smartphoneLandscapeWorkspace(size: geo.size)
                }

                if isTablet && showSponsorsBanner && onDemoCTA == nil, let adProvider {
                    SponsorsAdCardView(
                        title: localization.string(for: "ads.sponsors.title"),
                        placeholderText: localization.string(for: "ads.sponsors.placeholder"),
                        provider: adProvider,
                        adUnitID: "fairq-full-mode-banner",
                        isAllowed: true,
                        compact: true
                    )
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                }

                Divider().background(FairQTheme.borderWarm)
                bottomTipBar(isTablet: isTablet)
            }
            .background(FairQTheme.ivoryBackground.ignoresSafeArea())
            .overlay(alignment: .top) {
                if !isTablet && isPortrait && geo.safeAreaInsets.top > 0 {
                    ZStack {
                        Rectangle()
                            .fill(.ultraThinMaterial)
                        LinearGradient(
                            colors: [
                                FairQTheme.ivoryBackground,
                                FairQTheme.ivoryBackground.opacity(0.84),
                                FairQTheme.ivoryBackground.opacity(0.38)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                    .frame(height: geo.safeAreaInsets.top)
                    .offset(y: -geo.safeAreaInsets.top)
                    .allowsHitTesting(false)
                }
            }
            .onAppear {
                applyDefaultRosterDensityIfNeeded(width: geo.size.width, isTablet: isTablet)
                syncPresentedSheet()
            }
            .onDisappear {
                expandDismissTask?.cancel()
                expandDismissTask = nil
            }
            .onChange(of: geo.size.width) { newWidth in
                applyDefaultRosterDensityIfNeeded(width: newWidth, isTablet: min(newWidth, geo.size.height) >= 768)
            }
            .onChange(of: geo.size.height) { newHeight in
                applyDefaultRosterDensityIfNeeded(width: geo.size.width, isTablet: min(geo.size.width, newHeight) >= 768)
            }
        }
        .onChange(of: viewModel.activeModal) { _ in
            syncPresentedSheet()
        }
        .onChange(of: viewModel.activeAuthRequest?.id) { _ in
            syncPresentedSheet()
        }
        .sheet(item: $presentedSheet, onDismiss: {
            if let dismissed = lastPresentedSheet {
                lastPresentedSheet = nil
                switch dismissed {
                case .modal(let m):
                    if viewModel.activeModal == m {
                        viewModel.activeModal = nil
                    }
                case .auth(let req):
                    if viewModel.activeAuthRequest?.id == req.id {
                        viewModel.activeAuthRequest = nil
                    }
                }
            }
            // Immediately present any queued sheet (e.g., Owner Auth after LiveDisplayQR -> Upgrade).
            syncPresentedSheetAfterDismiss()
        }) { sheet in
            switch sheet {
            case .modal(let modal):
                modalContent(for: modal)
                    .environmentObject(localization)
            case .auth(let req):
                AdaptiveAuthModalView(
                    request: req,
                    authService: viewModel.authService,
                    onDismiss: {
                        viewModel.activeAuthRequest = nil
                        presentedSheet = nil
                    }
                )
                .environmentObject(localization)
            }
        }
    }

    func syncPresentedSheet() {
        // If a sheet is currently presented, dismiss it first whenever its backing source changed or auth took priority.
        if let current = presentedSheet {
            switch current {
            case .modal(let m):
                if viewModel.activeModal != m || viewModel.activeAuthRequest != nil {
                    presentedSheet = nil
                }
            case .auth(let req):
                if viewModel.activeAuthRequest?.id != req.id {
                    presentedSheet = nil
                }
            }
            return
        }
        if let req = viewModel.activeAuthRequest {
            let next = PresentedSheet.auth(req)
            lastPresentedSheet = next
            presentedSheet = next
        } else if let modal = viewModel.activeModal {
            let next = PresentedSheet.modal(modal)
            lastPresentedSheet = next
            presentedSheet = next
        }
    }

    func syncPresentedSheetAfterDismiss() {
        guard presentedSheet == nil else { return }
        if let req = viewModel.activeAuthRequest {
            let next = PresentedSheet.auth(req)
            lastPresentedSheet = next
            presentedSheet = next
        } else if let modal = viewModel.activeModal {
            let next = PresentedSheet.modal(modal)
            lastPresentedSheet = next
            presentedSheet = next
        }
    }

    // MARK: - Top Quick Control Bar

    func topQuickControlBar(isTablet: Bool) -> some View {
        let headerText = customHeaderTitle ?? viewModel.salonName
        return HStack(spacing: 10) {
            DefaultSalonLogoView(size: isTablet ? 32 : 28)

            Text(headerText)
                .font(.system(size: isTablet ? 25 : 22, weight: .semibold, design: .serif))
                .tracking(0.3)
                .foregroundColor(FairQTheme.espresso)
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer()

            if let onDemoCTA {
                demoTopCTAPill(action: onDemoCTA)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(FairQTheme.cardSurface)
    }

    var rosterDensityTogglePill: some View {
        HStack(spacing: 2) {
            pillToggle(
                localization.string(for: "queue.density.full"),
                isSelected: viewModel.rosterDensity == .full,
                cornerRadius: 6,
                verticalPadding: 7,
                minHeight: 32
            ) {
                viewModel.rosterDensity = .full
            }
            pillToggle(
                localization.string(for: "queue.density.normal"),
                isSelected: viewModel.rosterDensity == .normal,
                cornerRadius: 6,
                verticalPadding: 7,
                minHeight: 32
            ) {
                viewModel.rosterDensity = .normal
            }
            pillToggle(
                localization.string(for: "queue.density.compact"),
                isSelected: viewModel.rosterDensity == .compact,
                cornerRadius: 6,
                verticalPadding: 7,
                minHeight: 32
            ) {
                viewModel.rosterDensity = .compact
            }
        }
        .padding(3)
        .background(FairQTheme.chromeSurface)
        .cornerRadius(8)
    }

    func pillToggle(
        _ title: String,
        isSelected: Bool,
        cornerRadius: CGFloat? = nil,
        verticalPadding: CGFloat = 6,
        minHeight: CGFloat? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundColor(isSelected ? .white : FairQTheme.espresso)
                .padding(.horizontal, 12)
                .padding(.vertical, verticalPadding)
                .frame(minHeight: minHeight)
                .background(
                    Group {
                        if let cornerRadius {
                            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                                .fill(isSelected ? FairQTheme.sageTeal : Color.clear)
                        } else {
                            Capsule()
                                .fill(isSelected ? FairQTheme.sageTeal : Color.clear)
                        }
                    }
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Stats Bar

    func statsBar(isSmartphonePortrait: Bool) -> some View {
        let snap = viewModel.rosterSnapshot
        let lateCount = (snap.idle + snap.busy).filter(\.isLateActive).count
        let servedText = localization.string(for: "queue.stats.served", params: ["count": "\(snap.totalServedClients)"])
        let busyText = localization.string(for: "queue.stats.busy", params: ["count": "\(snap.busy.count)"])
        let idleText = localization.string(for: "queue.stats.idle", params: ["count": "\(snap.idle.count)"])
        let lateText = localization.string(for: "queue.stats.late", params: ["count": "\(lateCount)"])

        return Group {
            if isSmartphonePortrait {
                // On small portrait screens, hide the redundant UP NEXT pill (already shown on the top roster card)
                HStack(spacing: 5) {
                    statChip(servedText)
                    statChip(busyText, bg: FairQTheme.upNextCoralBg, fg: FairQTheme.upNextCoralText)
                    statChip(idleText, bg: FairQTheme.statIdleBg, fg: FairQTheme.statIdleText)
                    statChip(lateText, bg: FairQTheme.statLateGrayBg, fg: FairQTheme.statLateGrayText)
                    Spacer(minLength: 4)
                    bellToggleButton
                }
            } else {
                HStack(spacing: 8) {
                    statChip(servedText)
                    statChip(busyText, bg: FairQTheme.upNextCoralBg, fg: FairQTheme.upNextCoralText)
                    statChip(idleText, bg: FairQTheme.statIdleBg, fg: FairQTheme.statIdleText)
                    statChip(lateText, bg: FairQTheme.statLateGrayBg, fg: FairQTheme.statLateGrayText)
                    upNextPill
                    Spacer()
                    bellToggleButton
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, isSmartphonePortrait ? 5 : 7)
        .background(FairQTheme.ivoryBackground)
    }

    func statChip(
        _ text: String,
        bg: Color = FairQTheme.chromeSurface,
        fg: Color = FairQTheme.espresso
    ) -> some View {
        Text(text)
            .font(.caption.weight(.medium).monospacedDigit())
            .foregroundColor(fg)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(bg)
            .clipShape(Capsule())
    }

    var localizedUpNextMessage: String {
        let snap = viewModel.rosterSnapshot
        if let firstIdle = snap.idle.first {
            return localization.string(for: "queue.status.up_next_name", params: ["name": firstIdle.displayName])
        }
        if snap.idle.isEmpty && snap.busy.isEmpty && snap.onBreak.isEmpty {
            return localization.string(for: "queue.status.ready_to_start")
        }
        if snap.idle.isEmpty && snap.busy.isEmpty {
            let allDone = snap.onBreak.allSatisfy { $0.breakRemark == .doneForTheDay }
            return localization.string(for: allDone ? "queue.status.all_done" : "queue.status.all_on_break")
        }
        return localization.string(for: "queue.status.everyone_busy")
    }

    var upNextPill: some View {
        Text(localizedUpNextMessage)
            .font(.caption.weight(.semibold))
            .foregroundColor(FairQTheme.upNextGoldText)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .padding(.horizontal, 11)
            .padding(.vertical, 4)
            .background(FairQTheme.upNextGoldBg)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(FairQTheme.highlightGlow.opacity(0.75), lineWidth: 0.8))
            .shadow(color: FairQTheme.highlightGlow.opacity(0.65), radius: 5, x: 0, y: 0)
    }

    var bellToggleButton: some View {
        Button {
            viewModel.bellChimeEnabled.toggle()
        } label: {
            Image(systemName: viewModel.bellChimeEnabled ? "bell.fill" : "bell.slash")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(viewModel.bellChimeEnabled ? FairQTheme.sageTeal : FairQTheme.espressoSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(FairQTheme.cardSurface)
                .overlay(Capsule().stroke(FairQTheme.borderWarm, lineWidth: 1))
                .clipShape(Capsule())
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Bell Chime")
        .accessibilityValue(viewModel.bellChimeEnabled ? "On" : "Off")
    }

    // MARK: - Responsive Workspaces

    func applyDefaultRosterDensityIfNeeded(width: CGFloat, isTablet: Bool) {
        guard isTablet else { return }
        let bucket: TabletWidthBucket
        if width > 600 && width < 900 {
            bucket = .compactTablet
        } else if width >= 900 {
            bucket = .largeTablet
        } else {
            return
        }
        guard lastTabletWidthBucket != bucket else { return }
        let isInitialAppearance = (lastTabletWidthBucket == nil)
        lastTabletWidthBucket = bucket
        // Preserve a saved `.full` roster density on cold launch; only auto-switch on initial non-full launch or bucket crossing.
        if isInitialAppearance && viewModel.rosterDensity == .full {
            return
        }
        let target: RosterDensity = (bucket == .compactTablet) ? .compact : .normal
        if viewModel.rosterDensity != target {
            viewModel.rosterDensity = target
        }
    }

    func tabletWorkspace(size: CGSize) -> some View {
        let isFullMode = viewModel.rosterDensity == .full
        let fullModeColumns = size.width < 900 ? 2 : 3
        return HStack(spacing: 0) {
            if !isFullMode {
                floorCanvas
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Divider().background(FairQTheme.borderWarm)
            }
            rosterPanel(isCompactAvatar: viewModel.rosterDensity == .compact, columns: isFullMode ? fullModeColumns : 1)
                .frame(width: isFullMode ? size.width : (viewModel.rosterDensity == .compact ? 270 : 360))
        }
    }

    func smartphonePortraitWorkspace(availableHeight: CGFloat) -> some View {
        let floorHeight = max(290, availableHeight * 0.54)
        return ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: true) {
                LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                    // Non-sticky Salon Name Header (scrolls naturally out of view)
                    topQuickControlBar(isTablet: false)
                    Divider().background(FairQTheme.borderWarm)

                    // Sticky Stats Bar + Assign/Clock-In Bar pinned during vertical scrolling on small portrait screens
                    Section(header: portraitPinnedHeader) {
                        rosterCardsStack(isCompactAvatar: true)
                            .padding(.top, 4)

                        // Collapsible Salon Floor Toggle
                        Button {
                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
                                isFloorExpandedInPortrait.toggle()
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Rectangle().fill(FairQTheme.borderWarm).frame(height: 1)
                                Label(
                                    localization.string(for: "queue.header.floor_title"),
                                    systemImage: isFloorExpandedInPortrait ? "chevron.up" : "chevron.down"
                                )
                                .font(.caption.weight(.semibold))
                                .foregroundColor(FairQTheme.espressoSecondary)
                                Rectangle().fill(FairQTheme.borderWarm).frame(height: 1)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(FairQTheme.ivoryBackground)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if isFloorExpandedInPortrait {
                            floorCanvas
                                .frame(height: floorHeight)
                        }
                    }
                }
            }
            .onChange(of: viewModel.scrollToTechEventToken) { _ in
                if let targetId = viewModel.scrollToTechId {
                    let rowId = rosterRowId(for: targetId)
                    if reduceMotion {
                        proxy.scrollTo(rowId, anchor: .center)
                    } else {
                        withAnimation(.easeInOut(duration: 0.35)) {
                            proxy.scrollTo(rowId, anchor: .center)
                        }
                    }
                }
            }
        }
        .background(FairQTheme.ivoryBackground)
    }

    var portraitPinnedHeader: some View {
        VStack(spacing: 0) {
            statsBar(isSmartphonePortrait: true)
            Divider().background(FairQTheme.borderWarm)
            pinnedActionHeader
        }
        .background(FairQTheme.ivoryBackground)
    }

    var pinnedActionHeader: some View {
        let snap = viewModel.rosterSnapshot
        let hasAssignableTechs = !(snap.idle.isEmpty && snap.busy.isEmpty)

        return GeometryReader { geo in
            let spacing: CGFloat = 10
            let usableWidth = max(0, geo.size.width - (hasAssignableTechs ? spacing : 0))
            let assignWidth = usableWidth * (1.2 / 2.2)
            let clockInWidth = hasAssignableTechs ? usableWidth * (1.0 / 2.2) : geo.size.width

            HStack(spacing: hasAssignableTechs ? spacing : 0) {
                if hasAssignableTechs {
                    Button {
                        FairQKeypadFeedback.buttonTap()
                        viewModel.activeModal = .assign
                    } label: {
                        Label(localization.string(for: "queue.action.assign"), systemImage: "person.2.fill")
                            .font(.callout.weight(.semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .frame(width: assignWidth, height: 52)
                            .background(FairQTheme.sageTeal)
                            .cornerRadius(10)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    FairQKeypadFeedback.buttonTap()
                    viewModel.activeModal = .clockIn
                } label: {
                    Label(localization.string(for: "queue.action.clock_in"), systemImage: "plus")
                        .font(.callout.weight(.semibold))
                        .foregroundColor(FairQTheme.espresso)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .frame(width: clockInWidth, height: 52)
                        .background(RoundedRectangle(cornerRadius: 10).fill(FairQTheme.cardSurface))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(FairQTheme.sageTeal, lineWidth: 1.5))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(height: 52)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(FairQTheme.ivoryBackground)
        .overlay(Divider(), alignment: .bottom)
    }

    func smartphoneLandscapeWorkspace(size: CGSize) -> some View {
        // Floor canvas on the LEFT, Roster on the RIGHT (consistent with iPad & concept_salon.png)
        HStack(spacing: 0) {
            floorCanvas
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider().background(FairQTheme.borderWarm)
            rosterPanel(isCompactAvatar: true)
                .frame(width: max(260, size.width * 0.42))
        }
    }

    var floorCanvas: some View {
        SalonFloorView(
            activeTechnicianCount: viewModel.activeTechnicianCount,
            renderMode: viewModel.renderMode,
            isObscured: viewModel.isFloorObscured,
            isShopClosed: !viewModel.hasClockedInTechnician,
            seasonalTheme: viewModel.seasonalTheme,
            floorTileStyle: viewModel.floorTileStyle,
            wallSlatStyle: viewModel.wallSlatStyle,
            ongDiaAltarStyle: viewModel.ongDiaAltarStyle,
            waterFountainStyle: viewModel.waterFountainStyle,
            uniformMode: viewModel.uniformMode,
            uniformColorHex: viewModel.uniformColorHex,
            salonName: viewModel.salonName,
            technicians: viewModel.floorTechRenderStates,
            waitingClientPresetIds: viewModel.waitingClientPresetIds,
            furnitureStore: viewModel.furnitureStore,
            characterCache: viewModel.characterCache,
            aquarium: viewModel.aquarium,
            onTapIdleTechnician: { techId in
                viewModel.triggerTapReaction(for: techId)
            }
        )
        .overlay(alignment: .bottomLeading) {
            if viewModel.hasClockedInTechnician {
                floatingRenderModePill
                    .padding(.leading, 12)
                    .padding(.bottom, 34)
            }
        }
    }

    var floatingRenderModePill: some View {
        HStack(spacing: 2) {
            pillToggle(localization.string(for: "queue.floor.mode.live"), isSelected: viewModel.renderMode == .live) {
                viewModel.renderMode = .live
            }
            pillToggle(localization.string(for: "queue.floor.mode.static"), isSelected: viewModel.renderMode == .staticMode) {
                viewModel.renderMode = .staticMode
            }
        }
        .padding(3)
        .background(FairQTheme.cardSurface.opacity(0.92))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(FairQTheme.borderWarm, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.08), radius: 4, y: 2)
    }

    // MARK: - Bottom Tip Bar

    func bottomTipBar(isTablet: Bool) -> some View {
        HStack(spacing: 8) {
            if onDemoCTA == nil {
                tipBarButton(icon: "building.2", label: localization.string(for: "queue.tip.salon_portal"), showLabel: isTablet) {
                    onOpenOwnerHub?()
                }
                if viewModel.activeTechnicianCount > 0 {
                    tipBarButton(icon: "person.crop.circle", label: localization.string(for: "queue.tip.tech_portal"), showLabel: isTablet) {
                        onOpenTechPortal?()
                    }
                }
            }
            tipBarButton(icon: "list.bullet.rectangle", label: localization.string(for: "queue.tip.event_log"), showLabel: isTablet) {
                viewModel.activeModal = .eventLog
            }
            if let liveDisplayManager {
                LiveDisplayTipBarButton(
                    manager: liveDisplayManager,
                    label: localization.string(for: "queue.tip.live_display"),
                    showLabel: isTablet
                ) {
                    viewModel.activeModal = .liveDisplay
                }
            }
            if let onOpenDemoSettings {
                tipBarButton(icon: "slider.horizontal.3", label: localization.string(for: "queue.tip.demo_settings"), showLabel: isTablet) {
                    onOpenDemoSettings()
                }
            }

            Spacer()

            if isTablet {
                rosterDensityTogglePill
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(FairQTheme.cardSurface)
    }

    func demoTopCTAPill(action: @escaping () -> Void) -> some View {
        DemoTopCTAPillView(
            title: localization.string(for: "demo.banner.cta"),
            reduceMotion: reduceMotion,
            action: action
        )
    }

    func tipBarButton(icon: String, label: String, showLabel: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                if showLabel {
                    Text(label)
                        .font(.caption.weight(.semibold))
                }
            }
            .foregroundColor(FairQTheme.espresso)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(FairQTheme.chromeSurface)
            .cornerRadius(8)
            .frame(minWidth: 38, minHeight: 38)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    // MARK: - Modal Routing

    @ViewBuilder
    func modalContent(for modal: QueueActiveModal) -> some View {
        switch modal {
        case .clockIn:
            ClockInModalView(viewModel: viewModel)
        case .assign:
            AssignServiceModalView(viewModel: viewModel)
        case .finish(let techId):
            FinishServiceModalView(viewModel: viewModel, techId: techId)
        case .modify(let techId):
            ModifyServiceModalView(viewModel: viewModel, techId: techId)
        case .transfer(let techId):
            TransferServiceModalView(viewModel: viewModel, sourceTechId: techId)
        case .breakPrompt(let techId):
            BreakPromptModalView(viewModel: viewModel, techId: techId)
        case .eventLog:
            EventLogModalView(viewModel: viewModel)
        case .liveDisplay:
            if let liveDisplayManager {
                LiveDisplayQRModalView(
                    manager: liveDisplayManager,
                    onUpgradeToPro: onOpenUpgradeToPro
                )
            }
        }
    }
}

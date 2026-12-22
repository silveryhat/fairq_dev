import SwiftUI

/// Responsive Live Queue Screen matching `shared/concept_salon.png` and Section 5B:
/// - Tablet (`>= 768pt` shortest side): Left 2.5D Floor Canvas + Right Roster (Compact/Normal/Full)
/// - Smartphone Portrait (`< 768pt`): Top Roster (~42%) + Bottom Floor Canvas (`>= 240pt`)
/// - Smartphone Landscape (`< 768pt`): Left Roster (~42%) + Right Floor Canvas (~58%)
public struct LiveQueueScreen: View {
    @ObservedObject public var viewModel: LiveQueueViewModel
    @ObservedObject private var themeManager = FairQThemeManager.shared
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private enum TabletWidthBucket: Equatable {
        case compactTablet
        case largeTablet
    }

    @State private var isFloorExpandedInPortrait: Bool = true
    @State private var demoShimmerPhase: CGFloat = -1.2
    @State private var demoSparklePulse: Bool = false
    @State private var expandedBusyTechId: String?
    @State private var expandDismissTask: Task<Void, Never>?
    @State private var lastTabletWidthBucket: TabletWidthBucket?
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
            }
            .onChange(of: geo.size.width) { newWidth in
                applyDefaultRosterDensityIfNeeded(width: newWidth, isTablet: min(newWidth, geo.size.height) >= 768)
            }
            .onChange(of: geo.size.height) { newHeight in
                applyDefaultRosterDensityIfNeeded(width: geo.size.width, isTablet: min(geo.size.width, newHeight) >= 768)
            }
        }
        .sheet(item: $viewModel.activeModal) { modal in
            modalContent(for: modal)
                .environmentObject(localization)
        }
        .sheet(item: $viewModel.activeAuthRequest) { req in
            AdaptiveAuthModalView(
                request: req,
                authService: viewModel.authService,
                onDismiss: { viewModel.activeAuthRequest = nil }
            )
            .environmentObject(localization)
        }
    }

    // MARK: - Top Quick Control Bar

    private func topQuickControlBar(isTablet: Bool) -> some View {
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

    private var rosterDensityTogglePill: some View {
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

    private func pillToggle(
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

    private func statsBar(isSmartphonePortrait: Bool) -> some View {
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

    private func statChip(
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

    private var localizedUpNextMessage: String {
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

    private var upNextPill: some View {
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

    private var bellToggleButton: some View {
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

    private func applyDefaultRosterDensityIfNeeded(width: CGFloat, isTablet: Bool) {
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
        lastTabletWidthBucket = bucket
        let target: RosterDensity = (bucket == .compactTablet) ? .compact : .normal
        if viewModel.rosterDensity != target {
            viewModel.rosterDensity = target
        }
    }

    private func tabletWorkspace(size: CGSize) -> some View {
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

    private func smartphonePortraitWorkspace(availableHeight: CGFloat) -> some View {
        let floorHeight = max(290, availableHeight * 0.54)
        return ScrollView(.vertical, showsIndicators: true) {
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
        .background(FairQTheme.ivoryBackground)
    }

    private var portraitPinnedHeader: some View {
        VStack(spacing: 0) {
            statsBar(isSmartphonePortrait: true)
            Divider().background(FairQTheme.borderWarm)
            pinnedActionHeader
        }
        .background(FairQTheme.ivoryBackground)
    }

    private var pinnedActionHeader: some View {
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

    private func smartphoneLandscapeWorkspace(size: CGSize) -> some View {
        // Floor canvas on the LEFT, Roster on the RIGHT (consistent with iPad & concept_salon.png)
        HStack(spacing: 0) {
            floorCanvas
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider().background(FairQTheme.borderWarm)
            rosterPanel(isCompactAvatar: true)
                .frame(width: max(260, size.width * 0.42))
        }
    }

    private var floorCanvas: some View {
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
            floatingRenderModePill
                .padding(.leading, 12)
                .padding(.bottom, 34)
        }
    }

    private var floatingRenderModePill: some View {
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

    // MARK: - Roster Panel

    private func rosterPanel(isCompactAvatar: Bool, columns: Int = 1) -> some View {
        return VStack(spacing: 0) {
            pinnedActionHeader

            // Scrollable Idle / Busy / On Break Sections
            ScrollViewReader { proxy in
                ScrollView {
                    rosterCardsStack(isCompactAvatar: isCompactAvatar, columns: columns)
                }
                .onChange(of: viewModel.scrollToTechId) { targetId in
                    if let targetId {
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
        }
        .background(FairQTheme.ivoryBackground)
    }

    private func rosterRowId(techId: String, state: TechnicianQueueState) -> String {
        "\(techId)_\(state.rawValue)"
    }

    private func rosterRowId(for techId: String) -> String {
        let state = viewModel.shiftState.technicians[techId]?.queueState ?? .idle
        return rosterRowId(techId: techId, state: state)
    }

    private func rosterCardsStack(isCompactAvatar: Bool, columns: Int = 1) -> some View {
        let snap = viewModel.rosterSnapshot
        return VStack(spacing: 10) {
            if !snap.idle.isEmpty {
                sectionHeader(localization.string(for: "queue.status.available"))
                rosterSectionRows(items: snap.idle, columns: columns) { idx, tech in
                    let rowId = rosterRowId(techId: tech.id, state: .idle)
                    idleCard(tech: tech, isUpNext: idx == 0, avatarSize: isCompactAvatar ? 36 : 44, isCompact: isCompactAvatar)
                        .id(rowId)
                }
            }

            if !snap.busy.isEmpty {
                sectionHeader(localization.string(for: "queue.status.busy"))
                rosterSectionRows(items: snap.busy, columns: columns) { _, tech in
                    let rowId = rosterRowId(techId: tech.id, state: .busy)
                    busyCard(tech: tech, avatarSize: isCompactAvatar ? 36 : 44)
                        .id(rowId)
                }
            }

            if !snap.onBreak.isEmpty {
                sectionHeader(localization.string(for: "queue.status.on_break"))
                rosterSectionRows(items: snap.onBreak, columns: columns) { _, tech in
                    let rowId = rosterRowId(techId: tech.id, state: .onBreak)
                    onBreakCard(tech: tech, avatarSize: isCompactAvatar ? 36 : 44)
                        .id(rowId)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 14)
    }

    @ViewBuilder
    private func rosterSectionRows<CardContent: View>(
        items: [QueuedTechnician],
        columns: Int,
        @ViewBuilder card: @escaping (Int, QueuedTechnician) -> CardContent
    ) -> some View {
        if columns <= 1 {
            ForEach(Array(items.enumerated()), id: \.element.id) { idx, tech in
                card(idx, tech)
            }
        } else {
            let rowCount = (items.count + columns - 1) / columns
            VStack(spacing: 10) {
                ForEach(0..<rowCount, id: \.self) { rowIdx in
                    HStack(alignment: .top, spacing: 10) {
                        ForEach(0..<columns, id: \.self) { colIdx in
                            let itemIdx = rowIdx * columns + colIdx
                            if itemIdx < items.count {
                                card(itemIdx, items[itemIdx])
                                    .frame(maxWidth: .infinity)
                            } else {
                                Color.clear
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 1)
                            }
                        }
                    }
                }
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        HStack(spacing: 8) {
            Rectangle().fill(FairQTheme.espressoSecondary.opacity(0.4)).frame(height: 1.5)
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(FairQTheme.espresso.opacity(0.85))
            Rectangle().fill(FairQTheme.espressoSecondary.opacity(0.4)).frame(height: 1.5)
        }
        .padding(.top, 6)
        .padding(.bottom, 2)
    }

    private func idleCard(tech: QueuedTechnician, isUpNext: Bool, avatarSize: CGFloat, isCompact: Bool) -> some View {
        let isHighlighted = viewModel.highlightedTechIds.contains(tech.id)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                BustAvatarView(presetId: tech.presetId, displayName: tech.displayName, size: avatarSize, cache: viewModel.characterCache)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(tech.displayName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(FairQTheme.espresso)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        if tech.isLateActive {
                            Text(localization.string(for: "queue.badge.late"))
                                .font(.caption2.weight(.bold))
                                .foregroundColor(FairQTheme.lateAmberText)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(FairQTheme.lateAmberBg)
                                .clipShape(Capsule())
                        }
                    }
                    Text("\(QueueMath.formatTenths(tech.turnPointsTenths)) \(localization.string(for: "queue.unit.pts"))")
                        .font(.caption.weight(.medium).monospacedDigit())
                        .foregroundColor(FairQTheme.espressoSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }

                Spacer(minLength: 6)

                if isUpNext && !isCompact {
                    upNextPill(fullWidth: false)
                }

                Button {
                    viewModel.activeModal = .breakPrompt(techId: tech.id)
                } label: {
                    Text(localization.string(for: "queue.action.break"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(FairQTheme.espresso)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 14)
                        .frame(minWidth: 64, minHeight: 33)
                        .background(RoundedRectangle(cornerRadius: 8).fill(FairQTheme.cardSurface))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(FairQTheme.borderWarm, lineWidth: 1))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .layoutPriority(2)
            }

            if isUpNext && isCompact {
                upNextPill(fullWidth: true)
            }
        }
        .padding(10)
        .background(FairQTheme.cardSurface)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(
                    isHighlighted ? FairQTheme.highlightGlow : (isUpNext ? FairQTheme.highlightGlow.opacity(0.8) : FairQTheme.borderWarm),
                    lineWidth: (isHighlighted || isUpNext) ? 2 : 1
                )
        )
        .shadow(color: isHighlighted ? FairQTheme.highlightGlow.opacity(0.45) : .clear, radius: 6)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.4), value: isHighlighted)
        .contentShape(Rectangle())
        .onTapGesture { dismissExpandedBusyCard() }
    }

    private func upNextPill(fullWidth: Bool) -> some View {
        Text(localization.string(for: "queue.badge.up_next"))
            .font(.caption2.weight(.bold))
            .foregroundColor(FairQTheme.upNextGoldText)
            .padding(.horizontal, 8)
            .padding(.vertical, fullWidth ? 5 : 4)
            .frame(maxWidth: fullWidth ? .infinity : nil)
            .background(FairQTheme.upNextGoldBg)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(FairQTheme.highlightGlow.opacity(0.75), lineWidth: 0.8))
            .shadow(color: FairQTheme.highlightGlow.opacity(0.65), radius: 5, x: 0, y: 0)
            .fixedSize(horizontal: !fullWidth, vertical: true)
    }

    private func busyCard(tech: QueuedTechnician, avatarSize: CGFloat) -> some View {
        let isHighlighted = viewModel.highlightedTechIds.contains(tech.id)
        let isExpanded = expandedBusyTechId == tech.id
        let isGlowing = isExpanded || isHighlighted
        let activeSvc = viewModel.activeService(for: tech.id)
        let qCount = viewModel.queuedCount(for: tech.id)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                BustAvatarView(presetId: tech.presetId, displayName: tech.displayName, size: avatarSize, cache: viewModel.characterCache)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(tech.displayName)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(FairQTheme.espresso)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        if tech.isLateActive {
                            Text(localization.string(for: "queue.badge.late"))
                                .font(.caption2.weight(.bold))
                                .foregroundColor(FairQTheme.lateAmberText)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(FairQTheme.lateAmberBg)
                                .clipShape(Capsule())
                        }
                        Spacer()
                        if qCount > 0 {
                            Text(localization.string(for: "queue.badge.queue_count", params: ["count": "\(qCount)"]))
                                .font(.caption2.weight(.semibold).monospacedDigit())
                                .foregroundColor(FairQTheme.lateAmberText)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(FairQTheme.lateAmberBg)
                                .clipShape(Capsule())
                        }
                    }
                    Text("\(activeSvc?.serviceName ?? "Service") • \(QueueMath.formatTenths(tech.turnPointsTenths)) \(localization.string(for: "queue.unit.pts"))")
                        .font(.caption.weight(.medium).monospacedDigit())
                        .foregroundColor(FairQTheme.espressoSecondary)
                        .lineLimit(1)
                }
            }

            if isExpanded {
                HStack(spacing: 8) {
                    compactActionButton(localization.string(for: "queue.action.finish")) {
                        dismissExpandedBusyCard()
                        viewModel.activeModal = .finish(techId: tech.id)
                    }
                    compactActionButton(localization.string(for: "queue.action.modify")) {
                        dismissExpandedBusyCard()
                        viewModel.activeModal = .modify(techId: tech.id)
                    }
                    compactActionButton(localization.string(for: "queue.action.transfer")) {
                        dismissExpandedBusyCard()
                        viewModel.activeModal = .transfer(techId: tech.id)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(10)
        .background(FairQTheme.busyCardSurface)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isGlowing ? FairQTheme.highlightGlow : FairQTheme.borderWarm, lineWidth: isGlowing ? 2 : 1)
        )
        .shadow(color: isGlowing ? FairQTheme.highlightGlow.opacity(0.55) : .clear, radius: 8, x: 0, y: 0)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: isExpanded)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.4), value: isHighlighted)
        .contentShape(Rectangle())
        .onTapGesture { toggleBusyCardSelection(tech.id) }
    }

    private func onBreakCard(tech: QueuedTechnician, avatarSize: CGFloat) -> some View {
        HStack(spacing: 10) {
            BustAvatarView(presetId: tech.presetId, displayName: tech.displayName, size: avatarSize, cache: viewModel.characterCache)
                .opacity(0.65)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(tech.displayName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(FairQTheme.espressoSecondary)
                Text(tech.breakRemark == .doneForTheDay
                     ? localization.string(for: "queue.status.done_for_day")
                     : localization.string(for: "queue.status.on_break"))
                    .font(.caption.weight(.medium))
                    .foregroundColor(FairQTheme.espressoSecondary)
            }
            Spacer()
            Button {
                if let storedHash = viewModel.pinHashesByTechId[tech.id], !storedHash.isEmpty {
                    viewModel.activeAuthRequest = AdaptiveAuthRequest(
                        title: "\(tech.displayName) — \(localization.string(for: "queue.action.return"))",
                        mode: .techPinOnly(techId: tech.id, techName: tech.displayName, storedHash: storedHash),
                        onAuthorized: {
                            viewModel.returnFromBreak(techId: tech.id)
                        }
                    )
                } else {
                    viewModel.returnFromBreak(techId: tech.id)
                }
            } label: {
                Text(localization.string(for: "queue.action.return"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(FairQTheme.espresso)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 14)
                    .frame(minWidth: 64, minHeight: 33)
                    .background(RoundedRectangle(cornerRadius: 8).fill(FairQTheme.cardSurface))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(FairQTheme.borderWarm, lineWidth: 1))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .layoutPriority(2)
        }
        .padding(10)
        .background(FairQTheme.onBreakCardSurface)
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(FairQTheme.borderWarm, lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture { dismissExpandedBusyCard() }
    }

    private func toggleBusyCardSelection(_ techId: String) {
        expandDismissTask?.cancel()
        expandDismissTask = nil
        let willSelect = (expandedBusyTechId != techId)
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
            expandedBusyTechId = willSelect ? techId : nil
        }
        guard willSelect else { return }
        expandDismissTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 10_000_000_000)
            guard !Task.isCancelled, expandedBusyTechId == techId else { return }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.28)) {
                expandedBusyTechId = nil
            }
        }
    }

    private func dismissExpandedBusyCard() {
        guard expandedBusyTechId != nil else { return }
        expandDismissTask?.cancel()
        expandDismissTask = nil
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
            expandedBusyTechId = nil
        }
    }

    private func compactActionButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(FairQTheme.espresso)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity, minHeight: 33)
                .background(RoundedRectangle(cornerRadius: 8).fill(FairQTheme.cardSurface))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(FairQTheme.borderWarm, lineWidth: 1))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Bottom Tip Bar

    private func bottomTipBar(isTablet: Bool) -> some View {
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

    private func demoTopCTAPill(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 200 / 255, green: 122 / 255, blue: 90 / 255),
                        Color(red: 179 / 255, green: 102 / 255, blue: 74 / 255)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )

                if !reduceMotion {
                    GeometryReader { geo in
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.0),
                                Color.white.opacity(0.22),
                                Color.white.opacity(0.0)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .frame(width: max(48, geo.size.width * 0.35))
                        .offset(x: demoShimmerPhase * geo.size.width)
                    }
                    .clipped()
                    .allowsHitTesting(false)
                }

                HStack(spacing: 5) {
                    Image(systemName: "sparkles")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(FairQTheme.highlightGlow)
                        .scaleEffect(reduceMotion ? 1.0 : (demoSparklePulse ? 1.14 : 0.94))

                    Text(localization.string(for: "demo.banner.cta"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(Color.white.opacity(0.88))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
            .frame(minHeight: 40)
            .fixedSize(horizontal: true, vertical: true)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                demoSparklePulse = true
            }
            withAnimation(.linear(duration: 3.4).repeatForever(autoreverses: false)) {
                demoShimmerPhase = 1.6
            }
        }
    }

    private func tipBarButton(icon: String, label: String, showLabel: Bool, action: @escaping () -> Void) -> some View {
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
    private func modalContent(for modal: QueueActiveModal) -> some View {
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

private struct LiveDisplayTipBarButton: View {
    @ObservedObject var manager: LiveDisplayManager
    let label: String
    let showLabel: Bool
    let action: () -> Void

    var body: some View {
        if manager.shouldShowBottomBarButton {
            Button(action: action) {
                HStack(spacing: 5) {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "tv.and.mediabox")
                            .font(.subheadline.weight(.semibold))
                        Circle()
                            .fill(manager.status.isRunning ? FairQTheme.statIdleText : FairQTheme.lateAmberText)
                            .frame(width: 7, height: 7)
                            .offset(x: 3, y: -2)
                    }
                    if showLabel {
                        Text(label)
                            .font(.caption.weight(.semibold))
                    }
                    if manager.connectedViewerCount > 0 {
                        Text("\(manager.connectedViewerCount)/\(manager.viewerLimit)")
                            .font(.caption2.bold().monospacedDigit())
                            .foregroundColor(manager.isAtViewerLimit ? FairQTheme.upNextCoralText : FairQTheme.statIdleText)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(manager.isAtViewerLimit ? FairQTheme.upNextCoralBg : FairQTheme.statIdleBg)
                            .cornerRadius(999)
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
    }
}

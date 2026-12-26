import SwiftUI

extension LiveQueueScreen {
    // MARK: - Roster Panel

    func rosterPanel(isCompactAvatar: Bool, columns: Int = 1) -> some View {
        return VStack(spacing: 0) {
            pinnedActionHeader

            // Scrollable Idle / Busy / On Break Sections
            ScrollViewReader { proxy in
                ScrollView {
                    rosterCardsStack(isCompactAvatar: isCompactAvatar, columns: columns)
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
        }
        .background(FairQTheme.ivoryBackground)
    }

    func rosterRowId(techId: String, state: TechnicianQueueState) -> String {
        "\(techId)_\(state.rawValue)"
    }

    func rosterRowId(for techId: String) -> String {
        let state = viewModel.shiftState.technicians[techId]?.queueState ?? .idle
        return rosterRowId(techId: techId, state: state)
    }

    func rosterCardsStack(isCompactAvatar: Bool, columns: Int = 1) -> some View {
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
    func rosterSectionRows<CardContent: View>(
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

    func sectionHeader(_ title: String) -> some View {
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

    func idleCard(tech: QueuedTechnician, isUpNext: Bool, avatarSize: CGFloat, isCompact: Bool) -> some View {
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

    func upNextPill(fullWidth: Bool) -> some View {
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

    func busyCard(tech: QueuedTechnician, avatarSize: CGFloat) -> some View {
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

    func onBreakCard(tech: QueuedTechnician, avatarSize: CGFloat) -> some View {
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

    func toggleBusyCardSelection(_ techId: String) {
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

    func dismissExpandedBusyCard() {
        guard expandedBusyTechId != nil else { return }
        expandDismissTask?.cancel()
        expandDismissTask = nil
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
            expandedBusyTechId = nil
        }
    }

    func compactActionButton(_ title: String, action: @escaping () -> Void) -> some View {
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
}

struct DemoTopCTAPillView: View {
    let title: String
    let reduceMotion: Bool
    let action: () -> Void

    @State private var shimmerPhase: CGFloat = -1.2
    @State private var sparklePulse: Bool = false

    var body: some View {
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
                        .offset(x: shimmerPhase * geo.size.width)
                    }
                    .clipped()
                    .allowsHitTesting(false)
                }

                HStack(spacing: 5) {
                    Image(systemName: "sparkles")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(FairQTheme.highlightGlow)
                        .scaleEffect(reduceMotion ? 1.0 : (sparklePulse ? 1.14 : 0.94))

                    Text(title)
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
            shimmerPhase = -1.2
            sparklePulse = false
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                sparklePulse = true
            }
            withAnimation(.linear(duration: 3.4).repeatForever(autoreverses: false)) {
                shimmerPhase = 1.6
            }
        }
        .onDisappear {
            shimmerPhase = -1.2
            sparklePulse = false
        }
    }
}

struct LiveDisplayTipBarButton: View {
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

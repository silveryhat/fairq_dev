import SwiftUI

/// Dedicated Salon Portal tab for Live Queue Display:
/// - Free tier: visual explanation + plan comparison; toggling on directs straight to Membership tab.
/// - Standard ($8, up to 2 devices) & Pro ($15, up to 5 devices): Salon Live Stream card
///   with Enable Streaming Server switch above Streaming Status, Viewer(s), and (when switched on)
///   Viewer Screen Layout and Privacy & Security sections.
public struct LiveDisplaySettingsTabView: View {
    @ObservedObject public var manager: LiveDisplayManager
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    public var sponsorsBanner: AnyView?
    public var onOpenMembership: () -> Void

    @State private var showRotateConfirmation: Bool = false
    @State private var activeSectionId: String?

    public init(
        manager: LiveDisplayManager,
        sponsorsBanner: AnyView? = nil,
        onOpenMembership: @escaping () -> Void
    ) {
        self.manager = manager
        self.sponsorsBanner = sponsorsBanner
        self.onOpenMembership = onOpenMembership
    }

    public var body: some View {
        if manager.isFeatureUnlocked {
            paidSettingsForm
        } else {
            freePreviewForm
        }
    }

    // MARK: - Free Tier Preview & Upgrade Prompt

    private var freePreviewForm: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if let sponsorsBanner {
                    sponsorsBanner
                }

                SalonSettingsSectionCard(
                    id: "live.free.overview",
                    title: localization.string(for: "live_display.title"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 10) {
                            Image(systemName: "tv.and.mediabox")
                                .font(.title2.weight(.semibold))
                                .foregroundColor(FairQTheme.sageTeal)
                            Text(localization.string(for: "live_display.free.badge"))
                                .font(.caption.weight(.semibold))
                                .foregroundColor(FairQTheme.upNextCoralText)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(FairQTheme.upNextCoralBg)
                                .cornerRadius(6)
                        }

                        visualDiagramCard

                        Text(localization.string(for: "live_display.free.description"))
                            .font(.subheadline)
                            .foregroundColor(FairQTheme.espressoSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        VStack(alignment: .leading, spacing: 6) {
                            featureBullet(icon: "wifi", text: localization.string(for: "live_display.free.bullet_wifi"))
                            featureBullet(icon: "eye.fill", text: localization.string(for: "live_display.free.bullet_readonly"))
                            featureBullet(icon: "sparkles.tv", text: localization.string(for: "live_display.free.bullet_modes"))
                        }
                    }
                }

                SalonSettingsSectionCard(
                    id: "live.free.plans",
                    title: localization.string(for: "live_display.free.plans_header"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(localization.string(for: "live_display.plan.standard_label"))
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(FairQTheme.espresso)
                            Spacer()
                            Text(localization.string(for: "live_display.plan.standard_cap"))
                                .font(.subheadline.bold())
                                .foregroundColor(FairQTheme.sageTeal)
                        }
                        Divider()
                        HStack {
                            Text(localization.string(for: "live_display.plan.pro_label"))
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(FairQTheme.espresso)
                            Spacer()
                            Text(localization.string(for: "live_display.plan.pro_cap"))
                                .font(.subheadline.bold())
                                .foregroundColor(FairQTheme.sageTeal)
                        }
                    }
                }

                SalonSettingsSectionCard(
                    id: "live.free.controls",
                    title: localization.string(for: "live_display.section.status"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        Toggle(
                            localization.string(for: "live_display.toggle.enable"),
                            isOn: Binding(
                                get: { false },
                                set: { turnedOn in
                                    activeSectionId = "live.free.controls"
                                    if turnedOn {
                                        onOpenMembership()
                                    }
                                }
                            )
                        )
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(FairQTheme.espresso)
                        .tint(FairQTheme.sageTeal)

                        Button {
                            activeSectionId = "live.free.controls"
                            onOpenMembership()
                        } label: {
                            HStack {
                                Spacer()
                                Label(localization.string(for: "live_display.free.cta"), systemImage: "crown.fill")
                                    .font(.subheadline.bold())
                                    .foregroundColor(.white)
                                Spacer()
                            }
                            .padding(.vertical, 12)
                            .background(FairQTheme.sageTeal)
                            .cornerRadius(10)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(16)
        }
        .background(FairQTheme.ivoryBackground)
    }

    private var visualDiagramCard: some View {
        HStack(spacing: 10) {
            diagramNode(
                icon: "ipad.landscape",
                title: localization.string(for: "live_display.diagram.front_desk"),
                accent: FairQTheme.sageTeal
            )
            Image(systemName: "arrow.right")
                .font(.caption.bold())
                .foregroundColor(FairQTheme.espressoSecondary)
            diagramNode(
                icon: "qrcode",
                title: localization.string(for: "live_display.diagram.qr_wifi"),
                accent: FairQTheme.espresso
            )
            Image(systemName: "arrow.right")
                .font(.caption.bold())
                .foregroundColor(FairQTheme.espressoSecondary)
            diagramNode(
                icon: "tv.and.mediabox",
                title: localization.string(for: "live_display.diagram.viewers"),
                accent: FairQTheme.upNextCoralText
            )
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(FairQTheme.chromeSurface)
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(FairQTheme.borderWarm, lineWidth: 1)
        )
    }

    private func diagramNode(icon: String, title: String, accent: Color) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.title3.weight(.semibold))
                .foregroundColor(accent)
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundColor(FairQTheme.espresso)
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity)
    }

    private func featureBullet(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
                .foregroundColor(FairQTheme.sageTeal)
                .frame(width: 18, alignment: .center)
                .padding(.top, 2)
            Text(text)
                .font(.caption)
                .foregroundColor(FairQTheme.espresso)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Paid Tier Configuration (Standard / Pro)

    private var paidSettingsForm: some View {
        GeometryReader { geo in
            let twoColumnUsableWidth = max(280, geo.size.width - 32 - 36 - 16)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                if let sponsorsBanner {
                    sponsorsBanner
                }

                // TODO(PRE-RELEASE REMOVE): Remove this QA testing banner along with `isQABypassActive`.
                if manager.isQABypassActive {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(FairQTheme.lateAmberText)
                        Text("QA Testing Bypass Active — Restrictions temporarily unlocked for pre-App Store testing. Remove before production release.")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(FairQTheme.lateAmberText)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(FairQTheme.lateAmberBg)
                    .cornerRadius(12)
                }

                SalonSettingsSectionCard(
                    id: "live.status",
                    title: localization.string(for: "live_display.section.status"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(localization.string(for: "live_display.status.label"))
                                .foregroundColor(FairQTheme.espresso)
                            Spacer()
                            statusPill
                        }

                        Divider()

                        HStack {
                            Text(localization.string(for: "live_display.connected.label"))
                                .foregroundColor(FairQTheme.espresso)
                            Spacer()
                            Text("\(manager.connectedViewerCount) / \(manager.viewerLimit)")
                                .font(.subheadline.bold().monospacedDigit())
                                .foregroundColor(manager.isAtViewerLimit ? FairQTheme.upNextCoralText : FairQTheme.espressoSecondary)
                        }

                        if manager.canUpgradeToProForMoreViewers {
                            Divider()
                            Button {
                                activeSectionId = "live.status"
                                onOpenMembership()
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "arrow.up.circle.fill")
                                        .foregroundColor(FairQTheme.sageTeal)
                                    Text(localization.string(for: "live_display.upgrade_pro_hint"))
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(FairQTheme.sageTeal)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption2.weight(.bold))
                                        .foregroundColor(FairQTheme.espressoSecondary)
                                }
                            }
                            .buttonStyle(.plain)
                        }

                        Divider()

                        Toggle(
                            localization.string(for: "live_display.toggle.enable"),
                            isOn: Binding(
                                get: { manager.isEnabled },
                                set: { newVal in
                                    activeSectionId = "live.status"
                                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) {
                                        _ = manager.setEnabled(newVal)
                                    }
                                }
                            )
                        )
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(FairQTheme.espresso)
                        .tint(FairQTheme.sageTeal)

                        if manager.isEnabled {
                            Divider()

                            FairQGlowingNoticeBanner(
                                systemImage: "sun.max.fill",
                                text: localization.string(for: "live_display.awake.notice"),
                                reduceMotion: reduceMotion
                            )
                            .transition(.opacity.combined(with: .move(edge: .top)))

                            Divider()

                            // Viewer Screen Layout subsection (60% left: options + preview, 40% right: QR code)
                            VStack(alignment: .leading, spacing: 10) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(localization.string(for: "live_display.section.layout"))
                                        .font(.subheadline.bold())
                                        .foregroundColor(FairQTheme.espresso)
                                    Text(localization.string(for: "live_display.mode.footer"))
                                        .font(.caption)
                                        .foregroundColor(FairQTheme.espressoSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }

                                Group {
                                    if horizontalSizeClass == .regular {
                                        HStack(alignment: .top, spacing: 16) {
                                            VStack(alignment: .leading, spacing: 12) {
                                                viewerLayoutToggleColumn
                                                viewerLayoutPreviewColumn
                                            }
                                            .frame(width: twoColumnUsableWidth * 0.60, alignment: .topLeading)

                                            viewerQRColumn
                                                .frame(width: twoColumnUsableWidth * 0.40, alignment: .top)
                                        }
                                    } else {
                                        VStack(alignment: .leading, spacing: 12) {
                                            viewerLayoutToggleColumn
                                            viewerLayoutPreviewColumn
                                            viewerQRColumn
                                        }
                                    }
                                }
                            }
                            .transition(.opacity.combined(with: .move(edge: .top)))

                            Divider()

                            // Privacy & Security subsection (under Viewer Screen Layout, hidden when OFF)
                            VStack(alignment: .leading, spacing: 10) {
                                Text(localization.string(for: "live_display.section.security"))
                                    .font(.subheadline.bold())
                                    .foregroundColor(FairQTheme.espresso)

                                Button(role: .destructive) {
                                    activeSectionId = "live.status"
                                    showRotateConfirmation = true
                                } label: {
                                    HStack {
                                        Spacer()
                                        Label(
                                            localization.string(for: "live_display.action.disconnect_rotate"),
                                            systemImage: "arrow.triangle.2.circlepath"
                                        )
                                        .font(.subheadline.bold())
                                        Spacer()
                                    }
                                    .foregroundColor(.white)
                                    .frame(minHeight: 44)
                                    .background(Color.red)
                                    .cornerRadius(10)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                }
                }
                .padding(16)
            }
        }
        .background(FairQTheme.ivoryBackground)
        .onAppear {
            if manager.isEnabled {
                manager.refreshNetworkAndStatus()
            }
        }
        .alert(localization.string(for: "live_display.rotate.confirm_title"), isPresented: $showRotateConfirmation) {
            Button(localization.string(for: "common.cancel"), role: .cancel) {}
            Button(localization.string(for: "live_display.action.disconnect_rotate"), role: .destructive) {
                manager.disconnectAllAndRotateQR()
            }
        } message: {
            Text(localization.string(for: "live_display.rotate.confirm_message"))
        }
    }

    private var viewerLayoutToggleColumn: some View {
        VStack(spacing: 8) {
            ForEach(LiveDisplayMode.allCases, id: \.self) { mode in
                let isSelected = (manager.displayMode == mode)
                Button {
                    activeSectionId = "live.controls"
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                        manager.displayMode = mode
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(isSelected ? .white : FairQTheme.espressoSecondary)
                        Text(localization.string(for: mode.localizationKey))
                            .font(.subheadline.weight(isSelected ? .bold : .medium))
                            .foregroundColor(isSelected ? .white : FairQTheme.espresso)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(isSelected ? FairQTheme.sageTeal : FairQTheme.ivoryBackground)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(isSelected ? FairQTheme.sageTeal : FairQTheme.borderWarm, lineWidth: 1)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var viewerLayoutPreviewColumn: some View {
        LiveDisplayLayoutPreviewCard(
            displayMode: manager.displayMode,
            liveQueue: manager.previewLiveQueue,
            uniformMode: manager.previewUniformMode,
            uniformColorHex: manager.previewUniformColorHex
        )
    }

    private var viewerQRColumn: some View {
        VStack(spacing: 10) {
            if let urlString = manager.displayURL, let qrImage = manager.makeQRCodeImage(dimension: 240) {
                Text(localization.string(for: "live_display.modal.scan_prompt"))
                    .font(.caption.weight(.semibold))
                    .foregroundColor(FairQTheme.espresso)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Image(uiImage: qrImage)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 180, maxHeight: 180)
                    .padding(10)
                    .background(Color.white)
                    .cornerRadius(14)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(FairQTheme.borderWarm, lineWidth: 1)
                    )
                    .shadow(color: FairQTheme.espresso.opacity(0.06), radius: 6, y: 2)

                Text(urlString)
                    .font(.system(.caption2, design: .monospaced).weight(.semibold))
                    .foregroundColor(FairQTheme.espresso)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
                    .background(FairQTheme.chromeSurface)
                    .cornerRadius(8)
            } else {
                VStack(spacing: 8) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.title2.weight(.semibold))
                        .foregroundColor(FairQTheme.lateAmberText)
                    Text(localization.string(for: "live_display.modal.no_wifi_title"))
                        .font(.caption.bold())
                        .foregroundColor(FairQTheme.espresso)
                        .multilineTextAlignment(.center)
                    Text(localization.string(for: "live_display.modal.no_wifi_body"))
                        .font(.caption2)
                        .foregroundColor(FairQTheme.espressoSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 16)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(FairQTheme.ivoryBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(FairQTheme.borderWarm, lineWidth: 1)
        )
    }

    private var statusPill: some View {
        let label: String
        let bg: Color
        let fg: Color
        switch manager.status {
        case .running:
            label = localization.string(for: "live_display.status.active")
            bg = FairQTheme.statIdleBg
            fg = FairQTheme.statIdleText
        case .waitingForWifi:
            label = localization.string(for: "live_display.status.waiting_wifi")
            bg = FairQTheme.lateAmberBg
            fg = FairQTheme.lateAmberText
        case .disabled:
            label = localization.string(for: "live_display.status.off")
            bg = FairQTheme.statLateGrayBg
            fg = FairQTheme.statLateGrayText
        case .failed:
            label = localization.string(for: "live_display.status.error")
            bg = FairQTheme.upNextCoralBg
            fg = FairQTheme.upNextCoralText
        }
        return Text(label)
            .font(.caption.bold())
            .foregroundColor(fg)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(bg)
            .cornerRadius(999)
    }
}

private struct LiveDisplayLayoutPreviewCard: View {
    let displayMode: LiveDisplayMode
    let liveQueue: LiveQueueViewModel?
    let uniformMode: UniformMode
    let uniformColorHex: String
    @EnvironmentObject private var localization: LocalizationManager

    var body: some View {
        VStack(alignment: .center, spacing: 6) {
            VStack(spacing: 0) {
                // Mini Viewer Browser / TV Header Bar
                HStack(spacing: 6) {
                    Circle()
                        .fill(FairQTheme.statIdleText)
                        .frame(width: 6, height: 6)
                    Text(liveQueue?.salonName ?? "Salon")
                        .font(.system(size: 9, weight: .semibold, design: .serif))
                        .foregroundColor(FairQTheme.espresso)
                        .lineLimit(1)
                    Spacer()
                    Text(localization.string(for: "live_display.web.live_badge"))
                        .font(.system(size: 7, weight: .bold))
                        .foregroundColor(FairQTheme.statIdleText)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(FairQTheme.statIdleBg)
                        .clipShape(Capsule())
                    Text(localization.string(for: "live_display.web.view_only"))
                        .font(.system(size: 7, weight: .bold))
                        .foregroundColor(FairQTheme.espressoSecondary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(FairQTheme.chromeSurface)
                        .clipShape(Capsule())
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(FairQTheme.cardSurface)

                Divider()

                if displayMode == .floorAndRoster {
                    floorAndRosterPreviewBody
                } else {
                    rosterOnlyPreviewBody
                }
            }
            .aspectRatio(1.55, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .background(FairQTheme.ivoryBackground)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(FairQTheme.espresso.opacity(0.28), lineWidth: 2)
            )
            .shadow(color: Color.black.opacity(0.06), radius: 6, y: 2)

            Text(localization.string(for: displayMode.localizationKey))
                .font(.caption.weight(.medium))
                .foregroundColor(FairQTheme.espressoSecondary)
                .multilineTextAlignment(.center)
        }
    }

    private var floorAndRosterPreviewBody: some View {
        HStack(spacing: 0) {
            Group {
                if let liveQueue {
                    SalonFloorView(
                        activeTechnicianCount: max(1, liveQueue.activeTechnicianCount),
                        renderMode: .staticMode,
                        isObscured: false,
                        isInteractionEnabled: false,
                        seasonalTheme: liveQueue.seasonalTheme,
                        floorTileStyle: liveQueue.floorTileStyle,
                        wallSlatStyle: liveQueue.wallSlatStyle,
                        ongDiaAltarStyle: liveQueue.ongDiaAltarStyle,
                        waterFountainStyle: liveQueue.waterFountainStyle,
                        uniformMode: uniformMode,
                        uniformColorHex: uniformColorHex,
                        salonName: liveQueue.salonName,
                        technicians: liveQueue.floorTechRenderStates,
                        waitingClientPresetIds: liveQueue.waitingClientPresetIds,
                        furnitureStore: liveQueue.furnitureStore,
                        characterCache: liveQueue.characterCache,
                        aquarium: liveQueue.aquarium
                    )
                } else {
                    FairQTheme.ivoryBackground
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()

            Divider()

            VStack(alignment: .leading, spacing: 5) {
                miniSectionTag(localization.string(for: "queue.status.available"))
                miniTechRow(name: "Anna", badge: localization.string(for: "queue.badge.up_next"), isGold: true)
                miniTechRow(name: "Mai", badge: nil, isGold: false)
                miniSectionTag(localization.string(for: "queue.status.busy"))
                miniTechRow(name: "Linh", badge: localization.string(for: "live_display.web.station_nail"), isGold: false)
                Spacer(minLength: 0)
            }
            .padding(6)
            .frame(width: 108)
            .background(FairQTheme.cardSurface.opacity(0.7))
        }
    }

    private var rosterOnlyPreviewBody: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 5) {
                miniSectionTag(localization.string(for: "queue.status.available"))
                miniTechRow(name: "Anna", badge: localization.string(for: "queue.badge.up_next"), isGold: true)
                miniTechRow(name: "Mai", badge: nil, isGold: false)
                miniSectionTag(localization.string(for: "queue.status.busy"))
                miniTechRow(name: "Linh", badge: localization.string(for: "live_display.web.station_nail"), isGold: false)
                miniTechRow(name: "Vy", badge: localization.string(for: "live_display.web.station_pedi"), isGold: false)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Divider()

            VStack(alignment: .leading, spacing: 5) {
                miniSectionTag(localization.string(for: "live_display.web.waiting_list"))
                miniWaitingRow(label: "\(localization.string(for: "live_display.web.waiting_client_prefix")) 1")
                miniWaitingRow(label: "\(localization.string(for: "live_display.web.waiting_client_prefix")) 2")
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(8)
    }

    private func miniSectionTag(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 7.5, weight: .bold))
            .foregroundColor(FairQTheme.espressoSecondary)
            .lineLimit(1)
    }

    private func miniTechRow(name: String, badge: String?, isGold: Bool) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(isGold ? FairQTheme.highlightGlow : FairQTheme.sageTeal.opacity(0.45))
                .frame(width: 8, height: 8)
            Text(name)
                .font(.system(size: 8.5, weight: .semibold))
                .foregroundColor(FairQTheme.espresso)
                .lineLimit(1)
            Spacer(minLength: 0)
            if let badge {
                Text(badge)
                    .font(.system(size: 6.5, weight: .bold))
                    .foregroundColor(isGold ? FairQTheme.upNextGoldText : FairQTheme.espressoSecondary)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1.5)
                    .background(isGold ? FairQTheme.upNextGoldBg : FairQTheme.chromeSurface)
                    .clipShape(Capsule())
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 4)
        .background(FairQTheme.cardSurface)
        .cornerRadius(5)
        .overlay(
            RoundedRectangle(cornerRadius: 5)
                .stroke(isGold ? FairQTheme.highlightGlow : FairQTheme.borderWarm, lineWidth: isGold ? 1 : 0.6)
        )
    }

    private func miniWaitingRow(label: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "person.fill")
                .font(.system(size: 7))
                .foregroundColor(FairQTheme.sageTeal)
            Text(label)
                .font(.system(size: 8.5, weight: .medium))
                .foregroundColor(FairQTheme.espresso)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 4)
        .background(FairQTheme.cardSurface)
        .cornerRadius(5)
        .overlay(
            RoundedRectangle(cornerRadius: 5)
                .stroke(FairQTheme.borderWarm, lineWidth: 0.6)
        )
    }
}

import SwiftUI

/// Dedicated Salon Portal tab for Live Queue Display:
/// - Free tier: visual explanation + plan comparison; toggling on directs straight to Membership tab.
/// - Standard ($12, up to 2 devices) & Pro ($18, up to 5 devices): screen-awake acknowledgement,
///   master enable toggle, Display Mode picker (2.5D Floor + Roster vs. Roster Only), and Disconnect All / Rotate QR.
public struct LiveDisplaySettingsTabView: View {
    @ObservedObject public var manager: LiveDisplayManager
    @EnvironmentObject private var localization: LocalizationManager
    public var onOpenMembership: () -> Void

    @State private var showRotateConfirmation: Bool = false
    @State private var activeSectionId: String?

    public init(
        manager: LiveDisplayManager,
        onOpenMembership: @escaping () -> Void
    ) {
        self.manager = manager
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
                    title: localization.string(for: "live_display.section.controls"),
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
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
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
                    VStack(alignment: .leading, spacing: 10) {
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
                    }
                }

                SalonSettingsSectionCard(
                    id: "live.controls",
                    title: localization.string(for: "live_display.section.controls"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        Button {
                            activeSectionId = "live.controls"
                            manager.hasAcknowledgedScreenAwake.toggle()
                        } label: {
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: manager.hasAcknowledgedScreenAwake ? "checkmark.square.fill" : "square")
                                    .font(.title3)
                                    .foregroundColor(manager.hasAcknowledgedScreenAwake ? FairQTheme.sageTeal : FairQTheme.espressoSecondary)
                                Text(localization.string(for: "live_display.awake.acknowledge"))
                                    .font(.subheadline)
                                    .foregroundColor(FairQTheme.espresso)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.vertical, 2)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Divider()

                        Toggle(
                            localization.string(for: "live_display.toggle.enable"),
                            isOn: Binding(
                                get: { manager.isEnabled },
                                set: { newVal in
                                    activeSectionId = "live.controls"
                                    _ = manager.setEnabled(newVal)
                                }
                            )
                        )
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(FairQTheme.espresso)
                        .tint(FairQTheme.sageTeal)
                        .disabled(!manager.isQABypassActive && !manager.hasAcknowledgedScreenAwake)

                        Text(localization.string(for: "live_display.awake.footer"))
                            .font(.caption)
                            .foregroundColor(FairQTheme.espressoSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                SalonSettingsSectionCard(
                    id: "live.layout",
                    title: localization.string(for: "live_display.section.layout"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        FairQSegmentedControl(
                            selection: $manager.displayMode,
                            options: LiveDisplayMode.allCases.map { ($0, localization.string(for: $0.localizationKey)) },
                            onSelect: { activeSectionId = "live.layout" }
                        )

                        Text(localization.string(for: "live_display.mode.footer"))
                            .font(.caption)
                            .foregroundColor(FairQTheme.espressoSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                SalonSettingsSectionCard(
                    id: "live.security",
                    title: localization.string(for: "live_display.section.security"),
                    activeSection: $activeSectionId
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        Button(role: .destructive) {
                            activeSectionId = "live.security"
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
                            .foregroundColor(manager.isEnabled ? .white : FairQTheme.espressoSecondary)
                            .frame(minHeight: 44)
                            .background(manager.isEnabled ? Color.red : FairQTheme.borderWarm.opacity(0.6))
                            .cornerRadius(10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(!manager.isEnabled)

                        VStack(alignment: .leading, spacing: 6) {
                            featureBullet(icon: "lock.shield", text: localization.string(for: "live_display.security.note_readonly"))
                            featureBullet(icon: "checkmark.shield", text: localization.string(for: "live_display.security.note_privacy"))
                            featureBullet(icon: "moon.zzz", text: localization.string(for: "live_display.security.note_daily_lock"))
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(FairQTheme.ivoryBackground)
        .alert(localization.string(for: "live_display.rotate.confirm_title"), isPresented: $showRotateConfirmation) {
            Button(localization.string(for: "common.cancel"), role: .cancel) {}
            Button(localization.string(for: "live_display.action.disconnect_rotate"), role: .destructive) {
                manager.disconnectAllAndRotateQR()
            }
        } message: {
            Text(localization.string(for: "live_display.rotate.confirm_message"))
        }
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

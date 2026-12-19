import SwiftUI

/// Modal presented from the bottom tip bar next to Event Log when Live Queue Display is active.
/// Shows connected device count vs. plan cap (2 on Standard, 5 on Pro), native QR code + local URL,
/// "Disconnect All & New QR", and step-by-step instructions for non-tech-savvy salon staff.
public struct LiveDisplayQRModalView: View {
    @ObservedObject public var manager: LiveDisplayManager
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss
    public var onUpgradeToPro: (() -> Void)?

    @State private var showRotateAlert: Bool = false

    public init(
        manager: LiveDisplayManager,
        onUpgradeToPro: (() -> Void)? = nil
    ) {
        self.manager = manager
        self.onUpgradeToPro = onUpgradeToPro
    }

    public var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    statusHeaderCard

                    if manager.isAtViewerLimit && manager.canUpgradeToProForMoreViewers {
                        upgradeToProBanner
                    }

                    qrSectionCard

                    instructionsCard
                }
                .padding(16)
            }
            .background(FairQTheme.ivoryBackground.ignoresSafeArea())
            .navigationTitle(localization.string(for: "live_display.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(localization.string(for: "common.close")) {
                        dismiss()
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
        .onAppear {
            manager.refreshNetworkAndStatus()
        }
        .alert(localization.string(for: "live_display.rotate.confirm_title"), isPresented: $showRotateAlert) {
            Button(localization.string(for: "common.cancel"), role: .cancel) {}
            Button(localization.string(for: "live_display.action.disconnect_rotate"), role: .destructive) {
                manager.disconnectAllAndRotateQR()
            }
        } message: {
            Text(localization.string(for: "live_display.rotate.confirm_message"))
        }
    }

    // MARK: - Status & Viewer Count Card

    private var statusHeaderCard: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(manager.status.isRunning ? FairQTheme.statIdleText : FairQTheme.lateAmberText)
                        .frame(width: 9, height: 9)
                    Text(statusText)
                        .font(.subheadline.bold())
                        .foregroundColor(FairQTheme.espresso)
                }

                Spacer()

                Text(
                    localization.string(
                        for: "live_display.connected.pill",
                        params: [
                            "active": "\(manager.connectedViewerCount)",
                            "limit": "\(manager.viewerLimit)"
                        ]
                    )
                )
                .font(.caption.bold().monospacedDigit())
                .foregroundColor(manager.isAtViewerLimit ? FairQTheme.upNextCoralText : FairQTheme.statIdleText)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(manager.isAtViewerLimit ? FairQTheme.upNextCoralBg : FairQTheme.statIdleBg)
                .cornerRadius(999)
            }

            HStack {
                Label(
                    localization.string(for: manager.displayMode.localizationKey),
                    systemImage: manager.displayMode == .floorAndRoster ? "sparkles.tv" : "list.bullet.rectangle"
                )
                .font(.caption.weight(.semibold))
                .foregroundColor(FairQTheme.espressoSecondary)
                Spacer()
                Text(localization.string(for: "live_display.web.view_only"))
                    .font(.caption2.bold())
                    .foregroundColor(FairQTheme.espressoSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(FairQTheme.chromeSurface)
                    .cornerRadius(6)
            }
        }
        .padding(14)
        .background(FairQTheme.cardSurface)
        .cornerRadius(14)
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(FairQTheme.borderWarm, lineWidth: 1)
        )
    }

    private var statusText: String {
        switch manager.status {
        case .running:
            return localization.string(for: "live_display.status.active")
        case .waitingForWifi:
            return localization.string(for: "live_display.status.waiting_wifi")
        case .disabled:
            return localization.string(for: "live_display.status.off")
        case .failed:
            return localization.string(for: "live_display.status.error")
        }
    }

    // MARK: - Upgrade to Pro Banner (when Standard hits 2/2)

    private var upgradeToProBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "crown.fill")
                .font(.title3)
                .foregroundColor(FairQTheme.upNextGoldText)

            VStack(alignment: .leading, spacing: 2) {
                Text(localization.string(for: "live_display.modal.limit_reached_title"))
                    .font(.subheadline.bold())
                    .foregroundColor(FairQTheme.espresso)
                Text(localization.string(for: "live_display.upgrade_pro_hint"))
                    .font(.caption)
                    .foregroundColor(FairQTheme.espressoSecondary)
            }

            Spacer()

            if let onUpgradeToPro {
                Button {
                    dismiss()
                    onUpgradeToPro()
                } label: {
                    Text(localization.string(for: "live_display.modal.upgrade_btn"))
                        .font(.caption.bold())
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(FairQTheme.sageTeal)
                        .cornerRadius(8)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(FairQTheme.upNextGoldBg)
        .cornerRadius(14)
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(FairQTheme.borderWarm, lineWidth: 1)
        )
    }

    // MARK: - QR Code / No Wi-Fi Card

    private var qrSectionCard: some View {
        VStack(spacing: 14) {
            if let urlString = manager.displayURL, let qrImage = manager.makeQRCodeImage(dimension: 240) {
                Text(localization.string(for: "live_display.modal.scan_prompt"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(FairQTheme.espresso)
                    .multilineTextAlignment(.center)

                Image(uiImage: qrImage)
                    .interpolation(.none)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 220, height: 220)
                    .padding(14)
                    .background(Color.white)
                    .cornerRadius(16)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(FairQTheme.borderWarm, lineWidth: 1.5)
                    )
                    .shadow(color: FairQTheme.espresso.opacity(0.08), radius: 8, y: 3)

                VStack(spacing: 4) {
                    Text(localization.string(for: "live_display.modal.tv_url_label"))
                        .font(.caption.weight(.semibold))
                        .foregroundColor(FairQTheme.espressoSecondary)
                    Text(urlString)
                        .font(.system(.footnote, design: .monospaced).weight(.semibold))
                        .foregroundColor(FairQTheme.espresso)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(FairQTheme.chromeSurface)
                        .cornerRadius(8)
                }

                Button {
                    showRotateAlert = true
                } label: {
                    Label(
                        localization.string(for: "live_display.action.disconnect_rotate"),
                        systemImage: "arrow.triangle.2.circlepath"
                    )
                    .font(.caption.bold())
                    .foregroundColor(FairQTheme.upNextCoralText)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(FairQTheme.upNextCoralBg)
                    .cornerRadius(9)
                }
                .buttonStyle(.plain)
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 38, weight: .semibold))
                        .foregroundColor(FairQTheme.lateAmberText)
                    Text(localization.string(for: "live_display.modal.no_wifi_title"))
                        .font(.headline)
                        .foregroundColor(FairQTheme.espresso)
                        .multilineTextAlignment(.center)
                    Text(localization.string(for: "live_display.modal.no_wifi_body"))
                        .font(.subheadline)
                        .foregroundColor(FairQTheme.espressoSecondary)
                        .multilineTextAlignment(.center)
                    Button {
                        manager.refreshNetworkAndStatus()
                    } label: {
                        Label(localization.string(for: "live_display.modal.retry_wifi"), systemImage: "arrow.clockwise")
                            .font(.subheadline.bold())
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(FairQTheme.sageTeal)
                            .cornerRadius(10)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                }
                .padding(.vertical, 12)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(18)
        .background(FairQTheme.cardSurface)
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(FairQTheme.borderWarm, lineWidth: 1)
        )
    }

    // MARK: - Step-by-Step Setup Instructions

    private var instructionsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(localization.string(for: "live_display.instructions.title"))
                .font(.subheadline.bold())
                .foregroundColor(FairQTheme.espresso)

            instructionRow(
                number: "1",
                title: localization.string(for: "live_display.instructions.step1_title"),
                detail: localization.string(for: "live_display.instructions.step1_body")
            )
            instructionRow(
                number: "2",
                title: localization.string(for: "live_display.instructions.step2_title"),
                detail: localization.string(for: "live_display.instructions.step2_body")
            )
            instructionRow(
                number: "3",
                title: localization.string(for: "live_display.instructions.step3_title"),
                detail: localization.string(for: "live_display.instructions.step3_body")
            )
            instructionRow(
                number: "4",
                title: localization.string(for: "live_display.instructions.step4_title"),
                detail: localization.string(for: "live_display.instructions.step4_body")
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(FairQTheme.cardSurface)
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(FairQTheme.borderWarm, lineWidth: 1)
        )
    }

    private func instructionRow(number: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number)
                .font(.caption.bold())
                .foregroundColor(.white)
                .frame(width: 24, height: 24)
                .background(FairQTheme.sageTeal)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(FairQTheme.espresso)
                Text(detail)
                    .font(.caption)
                    .foregroundColor(FairQTheme.espressoSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

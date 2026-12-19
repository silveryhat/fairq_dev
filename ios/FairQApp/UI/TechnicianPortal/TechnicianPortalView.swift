import SwiftUI
import UIKit

/// Root flow for Role 3 — Technician Self-Service Portal:
/// 1. Unauthenticated 2D Avatar Picker (`active` + `paused_downgrade`, excluding `deleted`) — NO ads.
/// 2. Per-technician 4-digit PIN modal (`AdaptiveAuthModalView`, 15s inactivity timeout, 30s lockout).
/// 3. Authenticated Technician Portal (My Profile, 2.5D Character Preset Picker, My Records 30/60/90d)
///    with Free-tier online-only `BannerAdSlotView` governed by `AdVisibilityPolicy`.
public struct TechnicianPortalFlowView: View {
    @ObservedObject public var viewModel: TechnicianPortalViewModel
    @EnvironmentObject private var localization: LocalizationManager
    public var isOnline: Bool
    public var onClose: () -> Void

    public init(
        viewModel: TechnicianPortalViewModel,
        isOnline: Bool = true,
        onClose: @escaping () -> Void
    ) {
        self.viewModel = viewModel
        self.isOnline = isOnline
        self.onClose = onClose
    }

    public var body: some View {
        Group {
            if let tech = viewModel.authenticatedTechnician {
                AuthenticatedTechnicianPortalView(
                    viewModel: viewModel,
                    technician: tech,
                    isOnline: isOnline,
                    onClose: {
                        viewModel.signOut()
                        onClose()
                    }
                )
            } else {
                TechnicianAvatarPickerView(
                    viewModel: viewModel,
                    onClose: onClose
                )
            }
        }
        .sheet(item: $viewModel.pendingAuthRequest) { req in
            AdaptiveAuthModalView(
                request: req,
                authService: viewModel.liveQueue.authService,
                onDismiss: { viewModel.pendingAuthRequest = nil }
            )
            .environmentObject(localization)
        }
    }
}

// MARK: - 1. 2D Avatar Picker (Unauthenticated, Zero Ads)

public struct TechnicianAvatarPickerView: View {
    @ObservedObject public var viewModel: TechnicianPortalViewModel
    @EnvironmentObject private var localization: LocalizationManager
    public var onClose: () -> Void

    private let columns = [GridItem(.adaptive(minimum: 112), spacing: 14)]

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(localization.string(for: "portal.title"))
                    .font(.headline)
                    .foregroundColor(FairQTheme.espresso)
                Spacer()
                Button {
                    onClose()
                } label: {
                    Text(localization.string(for: "common.close"))
                        .font(.subheadline.bold())
                        .foregroundColor(FairQTheme.espresso)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(FairQTheme.chromeSurface)
                        .cornerRadius(8)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(FairQTheme.cardSurface)

            Divider().background(FairQTheme.borderWarm)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(localization.string(for: "portal.picker.title"))
                            .font(.title3.bold())
                            .foregroundColor(FairQTheme.espresso)
                        Text(localization.string(for: "portal.picker.subtitle"))
                            .font(.subheadline)
                            .foregroundColor(FairQTheme.espressoSecondary)
                    }

                    if let err = viewModel.errorMessage {
                        Text(err)
                            .font(.caption.bold())
                            .foregroundColor(.red)
                    }

                    if viewModel.eligibleTechnicians.isEmpty {
                        Text("No technicians available.")
                            .font(.subheadline)
                            .foregroundColor(FairQTheme.espressoSecondary)
                            .padding(.top, 20)
                    } else {
                        LazyVGrid(columns: columns, spacing: 14) {
                            ForEach(viewModel.eligibleTechnicians, id: \.id) { tech in
                                Button {
                                    viewModel.requestAccess(for: tech.id)
                                } label: {
                                    VStack(spacing: 8) {
                                        BustAvatarView(
                                            presetId: tech.presetId,
                                            displayName: tech.displayName,
                                            size: 64,
                                            cache: viewModel.liveQueue.characterCache
                                        )
                                        .accessibilityHidden(true)

                                        Text(tech.displayName)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundColor(FairQTheme.espresso)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)

                                        if tech.activeStatus == .pausedDowngrade {
                                            Text(localization.string(for: "portal.picker.paused_badge"))
                                                .font(.caption2.bold())
                                                .foregroundColor(FairQTheme.lateAmberText)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 2)
                                                .background(FairQTheme.lateAmberBg)
                                                .clipShape(Capsule())
                                        }
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(12)
                                    .background(FairQTheme.cardSurface)
                                    .cornerRadius(14)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 14)
                                            .stroke(FairQTheme.borderWarm, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(16)
            }
        }
        .background(FairQTheme.ivoryBackground.ignoresSafeArea())
    }
}

// MARK: - 2. Authenticated Technician Portal

private struct AuthenticatedTechnicianPortalView: View {
    @ObservedObject var viewModel: TechnicianPortalViewModel
    let technician: QueuedTechnician
    let isOnline: Bool
    let onClose: () -> Void

    @EnvironmentObject private var localization: LocalizationManager
    @State private var draftDisplayName: String = ""
    @State private var newPinInput: String = ""
    @State private var confirmPinInput: String = ""
    @State private var previewAnim: String = "idle"

    var body: some View {
        VStack(spacing: 0) {
            // Persistent Portal Header
            HStack(spacing: 12) {
                BustAvatarView(
                    presetId: technician.presetId,
                    displayName: technician.displayName,
                    size: 40,
                    cache: viewModel.liveQueue.characterCache
                )
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(technician.displayName)
                            .font(.headline)
                            .foregroundColor(FairQTheme.espresso)
                        if technician.activeStatus == .pausedDowngrade {
                            Text(localization.string(for: "portal.picker.paused_badge"))
                                .font(.caption2.bold())
                                .foregroundColor(FairQTheme.lateAmberText)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(FairQTheme.lateAmberBg)
                                .clipShape(Capsule())
                        }
                    }
                    Text(localization.string(for: "portal.title"))
                        .font(.caption)
                        .foregroundColor(FairQTheme.espressoSecondary)
                }

                Spacer()

                Button {
                    onClose()
                } label: {
                    Label(localization.string(for: "common.done"), systemImage: "arrow.uturn.left")
                        .font(.subheadline.bold())
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(FairQTheme.sageTeal)
                        .cornerRadius(9)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(FairQTheme.cardSurface)

            // Tab Strip
            HStack(spacing: 8) {
                portalTabButton(.profile, title: localization.string(for: "portal.tab.profile"))
                portalTabButton(.character, title: localization.string(for: "portal.tab.character"))
                portalTabButton(.records, title: localization.string(for: "portal.tab.records"))
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(FairQTheme.ivoryBackground)

            Divider().background(FairQTheme.borderWarm)

            // Tab Content
            Group {
                switch viewModel.selectedTab {
                case .profile: profileTab
                case .character: characterPresetTab
                case .records: recordsTab
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Free-tier online-only Banner Ad Slot (hidden when paid, offline, or PIN form open)
            BannerAdSlotView(
                provider: viewModel.adProvider,
                adUnitID: "fairq-tech-portal-banner",
                isAllowed: viewModel.shouldShowBannerAd(isOnline: isOnline)
            )
        }
        .background(FairQTheme.ivoryBackground.ignoresSafeArea())
        .onAppear {
            draftDisplayName = technician.displayName
        }
        .onChange(of: technician.displayName) { updated in
            draftDisplayName = updated
        }
    }

    private func portalTabButton(_ tab: TechnicianPortalTab, title: String) -> some View {
        let selected = (viewModel.selectedTab == tab)
        return Button {
            viewModel.selectedTab = tab
            if tab != .profile {
                viewModel.isChangePinFormOpen = false
            }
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

    // MARK: - Tab 1: My Profile

    private var profileTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let err = viewModel.errorMessage {
                    Text(err)
                        .font(.caption.bold())
                        .foregroundColor(.red)
                }
                if let status = viewModel.statusMessage {
                    Text(status)
                        .font(.caption.bold())
                        .foregroundColor(FairQTheme.sageTeal)
                }

                // Display Name Card
                VStack(alignment: .leading, spacing: 10) {
                    Text(localization.string(for: "portal.profile.display_name"))
                        .font(.subheadline.bold())
                        .foregroundColor(FairQTheme.espresso)

                    HStack(spacing: 10) {
                        TextField(localization.string(for: "portal.profile.display_name"), text: $draftDisplayName)
                            .textFieldStyle(.roundedBorder)
                            .disableAutocorrection(true)

                        Button {
                            viewModel.updateDisplayName(draftDisplayName)
                        } label: {
                            Text(localization.string(for: "common.save"))
                                .font(.subheadline.bold())
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(FairQTheme.sageTeal)
                                .cornerRadius(8)
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(14)
                .background(FairQTheme.cardSurface)
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(FairQTheme.borderWarm, lineWidth: 1))

                // Change 4-Digit PIN Card (toggled form; no 15s inactivity timeout; hides banner ads when open)
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(localization.string(for: "portal.profile.change_pin"))
                            .font(.subheadline.bold())
                            .foregroundColor(FairQTheme.espresso)
                        Spacer()
                        Button {
                            viewModel.isChangePinFormOpen.toggle()
                            newPinInput = ""
                            confirmPinInput = ""
                        } label: {
                            Text(viewModel.isChangePinFormOpen
                                 ? localization.string(for: "common.cancel")
                                 : localization.string(for: "portal.profile.change_pin"))
                                .font(.caption.bold())
                                .foregroundColor(FairQTheme.sageTeal)
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }

                    if viewModel.isChangePinFormOpen {
                        SecureField(localization.string(for: "portal.profile.new_pin"), text: $newPinInput)
                            .keyboardType(.numberPad)
                            .textInputAutocapitalization(.never)
                            .textFieldStyle(.roundedBorder)
                            .autocorrectionDisabled(true)

                        SecureField(localization.string(for: "portal.profile.confirm_pin"), text: $confirmPinInput)
                            .keyboardType(.numberPad)
                            .textInputAutocapitalization(.never)
                            .textFieldStyle(.roundedBorder)
                            .autocorrectionDisabled(true)

                        Button {
                            if viewModel.changePin(newPin: newPinInput, confirmPin: confirmPinInput) {
                                newPinInput = ""
                                confirmPinInput = ""
                            }
                        } label: {
                            Text(localization.string(for: "common.save"))
                                .font(.subheadline.bold())
                                .foregroundColor(.white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 9)
                                .background(FairQTheme.sageTeal)
                                .cornerRadius(8)
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(14)
                .background(FairQTheme.cardSurface)
                .cornerRadius(12)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(FairQTheme.borderWarm, lineWidth: 1))
            }
            .padding(16)
        }
    }

    // MARK: - Tab 2: 2.5D Curated Character Preset Picker

    private var characterPresetTab: some View {
        let filteredPresets = CuratedCharacterPreset.allPresets.filter {
            $0.gender == viewModel.selectedGenderFilter
        }
        let gridColumns = [GridItem(.adaptive(minimum: 104), spacing: 12)]

        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(localization.string(for: "portal.character.title"))
                    .font(.headline)
                    .foregroundColor(FairQTheme.espresso)

                if viewModel.isUniformModeActive {
                    HStack(spacing: 10) {
                        Circle()
                            .fill(Color.fromHex(viewModel.uniformColorHex))
                            .frame(width: 18, height: 18)
                            .overlay(Circle().stroke(FairQTheme.borderWarm, lineWidth: 1))
                        Text("\(localization.string(for: "portal.character.uniform_notice")) (\(viewModel.uniformColorHex))")
                            .font(.caption.weight(.medium))
                            .foregroundColor(FairQTheme.espresso)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(FairQTheme.chromeSurface)
                    .cornerRadius(10)
                }

                // Live Animated 2.5D Preview + Matching 2D Bust Portrait Preview
                HStack(spacing: 16) {
                    VStack(spacing: 8) {
                        AnimatedPresetPreviewView(
                            presetId: technician.presetId,
                            anim: previewAnim,
                            cache: viewModel.liveQueue.characterCache
                        )
                        .frame(width: 128, height: 148)
                        .background(FairQTheme.ivoryBackground)
                        .cornerRadius(12)
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(FairQTheme.borderWarm, lineWidth: 1))

                        HStack(spacing: 6) {
                            animPill("Idle", anim: "idle")
                            animPill("Wave", anim: "wave")
                            animPill("Work", anim: "seated_work")
                        }
                    }

                    VStack(spacing: 8) {
                        BustAvatarView(
                            presetId: technician.presetId,
                            displayName: technician.displayName,
                            size: 84,
                            cache: viewModel.liveQueue.characterCache
                        )
                        .accessibilityHidden(true)
                        Text("2D Roster Portrait")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(FairQTheme.espressoSecondary)
                        Text(technician.presetId)
                            .font(.caption2.monospaced())
                            .foregroundColor(FairQTheme.espressoSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(14)
                .background(FairQTheme.cardSurface)
                .cornerRadius(14)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(FairQTheme.borderWarm, lineWidth: 1))

                // Female / Male Gender Filter
                Picker("", selection: $viewModel.selectedGenderFilter) {
                    Text(localization.string(for: "portal.character.female")).tag(CharacterPresetGender.female)
                    Text(localization.string(for: "portal.character.male")).tag(CharacterPresetGender.male)
                }
                .pickerStyle(.segmented)

                // Curated Presets Grid
                LazyVGrid(columns: gridColumns, spacing: 12) {
                    ForEach(filteredPresets) { preset in
                        let isSelected = (technician.presetId == preset.presetId)
                        Button {
                            viewModel.selectCharacterPreset(preset.presetId)
                        } label: {
                            VStack(spacing: 6) {
                                BustAvatarView(
                                    presetId: preset.presetId,
                                    displayName: preset.displayLabel,
                                    size: 56,
                                    cache: viewModel.liveQueue.characterCache
                                )
                                .accessibilityHidden(true)
                                Text(preset.displayLabel)
                                    .font(.caption.bold())
                                    .foregroundColor(FairQTheme.espresso)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(10)
                            .background(isSelected ? FairQTheme.sageTeal.opacity(0.16) : FairQTheme.cardSurface)
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(isSelected ? FairQTheme.sageTeal : FairQTheme.borderWarm, lineWidth: isSelected ? 2 : 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(16)
        }
    }

    private func animPill(_ label: String, anim: String) -> some View {
        let selected = (previewAnim == anim)
        return Button {
            previewAnim = anim
        } label: {
            Text(label)
                .font(.caption2.bold())
                .foregroundColor(selected ? .white : FairQTheme.espresso)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(selected ? FairQTheme.sageTeal : FairQTheme.chromeSurface)
                .clipShape(Capsule())
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: - Tab 3: My Records (30 / 60 / 90 Days)

    private var recordsTab: some View {
        let summary = viewModel.recordsSummary()

        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Picker("", selection: $viewModel.recordsWindow) {
                    ForEach(TechnicianRecordsWindow.allCases) { window in
                        Text(localization.string(for: window.localizationKey)).tag(window)
                    }
                }
                .pickerStyle(.segmented)

                // Personal Totals (TURN pts & Turn Count only — never salon revenue)
                HStack(spacing: 12) {
                    metricCard(
                        title: localization.string(for: "portal.records.total_turns"),
                        value: "\(summary.totalTurns)"
                    )
                    metricCard(
                        title: localization.string(for: "portal.records.total_points"),
                        value: "\(QueueMath.formatTenths(summary.totalTenths)) pts"
                    )
                }

                if summary.entries.isEmpty {
                    Text(localization.string(for: "portal.records.empty"))
                        .font(.subheadline)
                        .foregroundColor(FairQTheme.espressoSecondary)
                        .padding(.top, 12)
                } else {
                    VStack(spacing: 8) {
                        ForEach(summary.entries) { entry in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.localizedEventText(techName: technician.displayName, localization: localization))
                                        .font(.subheadline)
                                        .foregroundColor(FairQTheme.espresso)
                                    Text(formattedTimestamp(entry.timestampMs))
                                        .font(.caption2)
                                        .foregroundColor(FairQTheme.espressoSecondary)
                                }
                                Spacer()
                                Text("+\(QueueMath.formatTenths(entry.creditedTenths)) pts")
                                    .font(.caption.bold().monospacedDigit())
                                    .foregroundColor(FairQTheme.sageTeal)
                            }
                            .padding(12)
                            .background(FairQTheme.cardSurface)
                            .cornerRadius(10)
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(FairQTheme.borderWarm, lineWidth: 1))
                        }
                    }
                }
            }
            .padding(16)
        }
    }

    private func metricCard(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundColor(FairQTheme.espressoSecondary)
            Text(value)
                .font(.title3.bold().monospacedDigit())
                .foregroundColor(FairQTheme.espresso)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(FairQTheme.cardSurface)
        .cornerRadius(12)
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(FairQTheme.borderWarm, lineWidth: 1))
    }

    private func formattedTimestamp(_ ms: Int64) -> String {
        let date = Date(timeIntervalSince1970: Double(ms) / 1000.0)
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

private struct AnimatedPresetPreviewView: View {
    let presetId: String
    let anim: String
    let cache: CharacterSpriteSheetCache?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if reduceMotion {
            frameView(at: Date(timeIntervalSinceReferenceDate: 0))
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 12.0)) { context in
                frameView(at: context.date)
            }
        }
    }

    @ViewBuilder
    private func frameView(at date: Date) -> some View {
        let sheet = cache?.techSheet(presetId: presetId, anim: anim, angle: .se)
            ?? cache?.techSheet(presetId: presetId, anim: "idle", angle: .se)
        if let sheet {
            let fps = max(1, sheet.fps)
            let frameIndex = reduceMotion
                ? 0
                : Int(date.timeIntervalSinceReferenceDate * Double(fps)) % max(1, sheet.frameCount)
            if let frameCG = sheet.croppedFrame(at: frameIndex) {
                Image(decorative: frameCG, scale: 2.0)
                    .resizable()
                    .scaledToFit()
                    .padding(6)
            }
        } else {
            Image(systemName: "figure.stand")
                .font(.system(size: 44))
                .foregroundColor(FairQTheme.sageTeal)
        }
    }
}

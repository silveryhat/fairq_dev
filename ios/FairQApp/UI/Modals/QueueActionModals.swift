import SwiftUI

// MARK: - Clock-In Modal

public struct ClockInModalView: View {
    @ObservedObject var viewModel: LiveQueueViewModel
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    @State private var activeSectionId: String? = "modal.clock_in"

    public var body: some View {
        let unclocked = viewModel.unclockedActiveTechs()
        let hasAnyActive = !viewModel.shiftState.technicians.values.filter({ $0.activeStatus == .active }).isEmpty

        FairQModalScaffold(
            title: localization.string(for: "queue.action.clock_in"),
            headerTrailing: {
                FairQHeaderPillButton(localization.string(for: "common.close"), style: .secondary) {
                    dismiss()
                }
            }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SalonSettingsSectionCard(
                        id: "modal.clock_in",
                        title: localization.string(for: "queue.action.clock_in"),
                        activeSection: $activeSectionId
                    ) {
                        if !hasAnyActive {
                            Text(localization.string(for: "queue.modal.clock_in.none"))
                                .font(.subheadline)
                                .foregroundColor(FairQTheme.espressoSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        } else if unclocked.isEmpty {
                            Text(localization.string(for: "queue.modal.clock_in.all_in"))
                                .font(.subheadline)
                                .foregroundColor(FairQTheme.espressoSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        } else {
                            VStack(spacing: 0) {
                                ForEach(Array(unclocked.enumerated()), id: \.element.id) { idx, tech in
                                    Button {
                                        FairQKeypadFeedback.buttonTap()
                                        activeSectionId = "modal.clock_in"
                                        handleClockInTap(tech)
                                    } label: {
                                        HStack(spacing: 12) {
                                            BustAvatarView(
                                                presetId: tech.presetId,
                                                displayName: tech.displayName,
                                                size: 44,
                                                cache: viewModel.characterCache
                                            )
                                            Text(tech.displayName)
                                                .font(.subheadline.bold())
                                                .foregroundColor(FairQTheme.espresso)
                                            Spacer()
                                            Text(localization.string(for: "queue.action.clock_in"))
                                                .font(.caption.bold())
                                                .foregroundColor(.white)
                                                .padding(.horizontal, 12)
                                                .padding(.vertical, 7)
                                                .background(FairQTheme.sageTeal)
                                                .cornerRadius(8)
                                        }
                                        .padding(.vertical, 8)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)

                                    if idx < unclocked.count - 1 {
                                        Divider()
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }
        }
    }

    private func handleClockInTap(_ tech: QueuedTechnician) {
        if let storedHash = viewModel.pinHashesByTechId[tech.id], !storedHash.isEmpty {
            let title = "\(tech.displayName) — \(localization.string(for: "queue.action.clock_in"))"
            viewModel.activeAuthRequest = AdaptiveAuthRequest(
                title: title,
                mode: .techPinOnly(techId: tech.id, techName: tech.displayName, storedHash: storedHash),
                onAuthorized: {
                    viewModel.clockIn(techId: tech.id)
                }
            )
            viewModel.activeModal = nil
        } else {
            viewModel.clockIn(techId: tech.id)
            dismiss()
        }
    }
}

// MARK: - Assign Service Modal (Catalog + Custom + Manual Override + Appointment Reduction Preview)

public struct AssignServiceModalView: View {
    @ObservedObject var viewModel: LiveQueueViewModel
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTechId: String = ""
    @State private var isAppointment: Bool = false
    @State private var selectedCatalogIds: Set<String> = []
    @State private var sameClient: Bool = true
    @State private var activeSectionId: String? = "assign.tech"

    // Custom Service & Manual pts Override
    @State private var useCustomService: Bool = false
    @State private var customName: String = ""
    @State private var customPriceDollars: String = "35"
    @State private var customStation: StationType = .nailDesk
    @State private var saveCustomToCatalog: Bool = false
    @State private var useManualOverride: Bool = false
    @State private var overrideDeltaTenths: Int = 0

    public var body: some View {
        let snap = viewModel.rosterSnapshot
        let eligibleTechs = snap.idle + snap.busy
        let ptsUnit = localization.string(for: "queue.unit.pts")

        FairQModalScaffold(
            title: localization.string(for: "queue.action.assign"),
            headerLeading: {
                FairQHeaderPillButton(localization.string(for: "common.cancel"), style: .secondary) {
                    dismiss()
                }
            },
            headerTrailing: {
                FairQHeaderPillButton(localization.string(for: "common.confirm"), style: .primary, isEnabled: canSubmit) {
                    FairQKeypadFeedback.buttonTap()
                    submit()
                }
            }
        ) {
            GeometryReader { geo in
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                    if eligibleTechs.isEmpty {
                        SalonSettingsSectionCard(
                            id: "assign.empty",
                            title: localization.string(for: "queue.action.assign"),
                            activeSection: $activeSectionId
                        ) {
                            Text(localization.string(for: "queue.modal.assign.no_clocked_in"))
                                .font(.subheadline)
                                .foregroundColor(FairQTheme.espressoSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        SalonSettingsSectionCard(
                            id: "assign.tech",
                            title: localization.string(for: "queue.modal.assign.assign_to"),
                            activeSection: $activeSectionId
                        ) {
                            VStack(alignment: .leading, spacing: 12) {
                                FairQSegmentedControl(
                                    selection: $isAppointment,
                                    options: [
                                        (false, localization.string(for: "queue.modal.assign.walk_in")),
                                        (true, localization.string(for: "queue.modal.assign.appointment"))
                                    ],
                                    onSelect: { activeSectionId = "assign.tech" }
                                )

                                if isAppointment && viewModel.appointmentReductionPct > 0 {
                                    Text(
                                        localization.string(
                                            for: "queue.modal.assign.appt_reduction",
                                            params: ["pct": "\(viewModel.appointmentReductionPct)"]
                                        )
                                    )
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(FairQTheme.sageTeal)
                                }

                                if snap.idle.isEmpty {
                                    Text(localization.string(for: "queue.modal.assign.all_busy_queued"))
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(FairQTheme.upNextCoralText)
                                }

                                Divider()

                                FairQTechnicianCardGridView(
                                    availableTechs: snap.idle,
                                    busyTechs: snap.busy,
                                    upNextTechId: snap.idle.first?.id,
                                    selectedTechId: $selectedTechId,
                                    availableWidth: geo.size.width,
                                    ptsUnit: ptsUnit,
                                    characterCache: viewModel.characterCache,
                                    onSelect: { activeSectionId = "assign.tech" }
                                )
                            }
                        }

                        let hasSelectedTech = !selectedTechId.isEmpty && eligibleTechs.contains(where: { $0.id == selectedTechId })
                        if hasSelectedTech {
                        SalonSettingsSectionCard(
                            id: "assign.services",
                            title: localization.string(for: "queue.modal.assign.service_selection"),
                            activeSection: $activeSectionId
                        ) {
                            VStack(alignment: .leading, spacing: 12) {
                                if !useCustomService {
                                    VStack(spacing: 0) {
                                        ForEach(Array(viewModel.catalogServices.enumerated()), id: \.element.id) { idx, svc in
                                            let isSelected = selectedCatalogIds.contains(svc.id)
                                            Button {
                                                activeSectionId = "assign.services"
                                                if isSelected { selectedCatalogIds.remove(svc.id) } else { selectedCatalogIds.insert(svc.id) }
                                            } label: {
                                                HStack(spacing: 10) {
                                                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                                        .foregroundColor(isSelected ? FairQTheme.sageTeal : FairQTheme.espressoSecondary)
                                                    StationIconPhotoView(
                                                        stationType: svc.stationType,
                                                        furnitureStore: viewModel.furnitureStore,
                                                        size: 28
                                                    )
                                                    Text(svc.name)
                                                        .font(.subheadline.weight(.medium))
                                                        .foregroundColor(FairQTheme.espresso)
                                                    Spacer()
                                                    Text(formatPrice(cents: svc.priceCents))
                                                        .font(.subheadline.monospacedDigit())
                                                        .foregroundColor(FairQTheme.espressoSecondary)
                                                }
                                                .padding(.vertical, 8)
                                                .contentShape(Rectangle())
                                            }
                                            .buttonStyle(.plain)

                                            if idx < viewModel.catalogServices.count - 1 {
                                                Divider()
                                            }
                                        }
                                    }

                                    if selectedCatalogIds.count >= 2 {
                                        Divider()
                                        Toggle(localization.string(for: "queue.modal.assign.same_client"), isOn: $sameClient)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundColor(FairQTheme.espresso)
                                            .tint(FairQTheme.sageTeal)
                                    }
                                    Divider()
                                }

                                Toggle(localization.string(for: "queue.modal.assign.custom_service"), isOn: $useCustomService)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(FairQTheme.espresso)
                                    .tint(FairQTheme.sageTeal)

                                if useCustomService {
                                    TextField(localization.string(for: "settings.services.field.name"), text: $customName)
                                        .autocorrectionDisabled(true)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 10)
                                        .background(FairQTheme.ivoryBackground)
                                        .cornerRadius(9)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                .stroke(FairQTheme.borderWarm, lineWidth: 1)
                                        )

                                    TextField(localization.string(for: "settings.services.field.price"), text: $customPriceDollars)
                                        .keyboardType(.decimalPad)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 10)
                                        .background(FairQTheme.ivoryBackground)
                                        .cornerRadius(9)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                .stroke(FairQTheme.borderWarm, lineWidth: 1)
                                        )

                                    if TextNormalizer.parsePriceCents(customPriceDollars) == nil {
                                        Text(localization.string(for: "settings.services.field.price_error"))
                                            .font(.caption)
                                            .foregroundColor(.red)
                                    }

                                    StationPhotoSegmentedControl(
                                        selection: $customStation,
                                        furnitureStore: viewModel.furnitureStore,
                                        onSelect: { activeSectionId = "assign.services" }
                                    )

                                    Toggle(localization.string(for: "queue.modal.assign.save_to_catalog"), isOn: $saveCustomToCatalog)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundColor(FairQTheme.espresso)
                                        .tint(FairQTheme.sageTeal)
                                }
                            }
                        }

                        if isSingleServiceSelected {
                            let techName = viewModel.shiftState.technicians[selectedTechId]?.displayName
                                ?? eligibleTechs.first?.displayName
                                ?? ""
                            SalonSettingsSectionCard(
                                id: "assign.override",
                                title: localization.string(for: "queue.modal.assign.override_section"),
                                activeSection: $activeSectionId
                            ) {
                                VStack(alignment: .leading, spacing: 12) {
                                    Toggle(localization.string(for: "queue.modal.assign.override_toggle"), isOn: $useManualOverride)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundColor(FairQTheme.espresso)
                                        .tint(FairQTheme.sageTeal)

                                    if useManualOverride {
                                        HStack(spacing: 12) {
                                            Button {
                                                activeSectionId = "assign.override"
                                                if naturalBaseTenths + overrideDeltaTenths > 0 {
                                                    overrideDeltaTenths -= 1
                                                }
                                            } label: {
                                                Image(systemName: "minus")
                                                    .font(.headline)
                                                    .foregroundColor(naturalBaseTenths + overrideDeltaTenths > 0 ? FairQTheme.espresso : FairQTheme.espressoSecondary.opacity(0.4))
                                                    .frame(width: 48, height: 40)
                                                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(FairQTheme.ivoryBackground))
                                                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(FairQTheme.borderWarm, lineWidth: 1))
                                                    .contentShape(Rectangle())
                                            }
                                            .buttonStyle(.plain)
                                            .disabled(naturalBaseTenths + overrideDeltaTenths <= 0)

                                            Spacer()

                                            Text(formatDeltaTenths(overrideDeltaTenths, unit: ptsUnit))
                                                .font(.headline.monospacedDigit())
                                                .foregroundColor(overrideDeltaTenths == 0 ? FairQTheme.espressoSecondary : FairQTheme.espresso)
                                                .multilineTextAlignment(.center)

                                            Spacer()

                                            Button {
                                                activeSectionId = "assign.override"
                                                if naturalBaseTenths + overrideDeltaTenths < 500 {
                                                    overrideDeltaTenths += 1
                                                }
                                            } label: {
                                                Image(systemName: "plus")
                                                    .font(.headline)
                                                    .foregroundColor(naturalBaseTenths + overrideDeltaTenths < 500 ? FairQTheme.espresso : FairQTheme.espressoSecondary.opacity(0.4))
                                                    .frame(width: 48, height: 40)
                                                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(FairQTheme.ivoryBackground))
                                                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(FairQTheme.borderWarm, lineWidth: 1))
                                                    .contentShape(Rectangle())
                                            }
                                            .buttonStyle(.plain)
                                            .disabled(naturalBaseTenths + overrideDeltaTenths >= 500)
                                        }

                                        let preview = previewTenths
                                        Text(
                                            localization.string(
                                                for: "queue.modal.assign.override_preview",
                                                params: [
                                                    "name": techName,
                                                    "final": QueueMath.formatTenths(preview.final),
                                                    "base": QueueMath.formatTenths(naturalBaseTenths),
                                                    "unit": ptsUnit
                                                ]
                                            )
                                        )
                                        .font(.caption.bold())
                                        .foregroundColor(FairQTheme.espresso)
                                    }
                                }
                            }
                        }
                        }
                    }
                }
                .padding(16)
                }
            }
        }
        .onAppear {
            reconcileSelectedTech(eligibleIds: eligibleTechs.map(\.id))
        }
        .onChange(of: eligibleTechs.map(\.id)) { ids in
            reconcileSelectedTech(eligibleIds: ids)
        }
        .onChange(of: selectedCatalogIds) { newSelection in
            overrideDeltaTenths = 0
            if newSelection.count != 1 && !useCustomService {
                useManualOverride = false
            }
        }
        .onChange(of: useCustomService) { _ in
            overrideDeltaTenths = 0
        }
        .onChange(of: customPriceDollars) { _ in
            overrideDeltaTenths = 0
        }
        .onChange(of: useManualOverride) { isOn in
            if !isOn {
                overrideDeltaTenths = 0
            }
        }
    }

    private func reconcileSelectedTech(eligibleIds: [String]) {
        if !selectedTechId.isEmpty && !eligibleIds.contains(selectedTechId) {
            selectedTechId = ""
        }
    }

    private var isSingleServiceSelected: Bool {
        useCustomService || selectedCatalogIds.count == 1
    }

    private var naturalBaseTenths: Int {
        if useCustomService {
            let cents = TextNormalizer.parsePriceCents(customPriceDollars) ?? 0
            return QueueMath.baseTenths(priceCents: cents)
        }
        guard selectedCatalogIds.count == 1,
              let id = selectedCatalogIds.first,
              let svc = viewModel.catalogServices.first(where: { $0.id == id }) else {
            return 0
        }
        return svc.baseTenths
    }

    private func formatDeltaTenths(_ delta: Int, unit: String) -> String {
        if delta > 0 {
            return "+\(QueueMath.formatTenths(delta)) \(unit)"
        } else if delta < 0 {
            return "-\(QueueMath.formatTenths(-delta)) \(unit)"
        }
        return "0.0 \(unit)"
    }

    private func formatPrice(cents: Int) -> String {
        FairQCurrencyFormat.dollars(cents: cents)
    }

    private var previewTenths: (base: Int, final: Int) {
        let items = buildInputs()
        let base = items.reduce(0) { $0 + $1.resolvedBaseTenths }
        let final = items.reduce(0) { $0 + $1.resolvedFinalTenths }
        return (base, final)
    }

    private var canSubmit: Bool {
        let snap = viewModel.rosterSnapshot
        let eligibleIds = Set((snap.idle + snap.busy).map(\.id))
        guard !selectedTechId.isEmpty, eligibleIds.contains(selectedTechId) else { return false }
        if useCustomService {
            return TextNormalizer.normalizeSingleLine(customName) != nil &&
                TextNormalizer.parsePriceCents(customPriceDollars) != nil
        }
        return !selectedCatalogIds.isEmpty
    }

    private func buildInputs() -> [AssignServiceInput] {
        let redPct = isAppointment ? viewModel.appointmentReductionPct : 0
        if useCustomService {
            let cents = TextNormalizer.parsePriceCents(customPriceDollars) ?? 0
            let base = QueueMath.baseTenths(priceCents: cents)
            let overridden = max(0, min(500, base + overrideDeltaTenths))
            return [
                AssignServiceInput(
                    serviceName: TextNormalizer.normalizeSingleLine(customName) ?? "Custom",
                    priceCents: cents,
                    stationType: customStation,
                    customBaseTenths: useManualOverride ? overridden : nil,
                    reductionPct: redPct,
                    isAppointment: isAppointment
                )
            ]
        }
        return viewModel.catalogServices
            .filter { selectedCatalogIds.contains($0.id) }
            .map { svc in
                let overridden = max(0, min(500, svc.baseTenths + overrideDeltaTenths))
                return AssignServiceInput(
                    serviceName: svc.name,
                    priceCents: svc.priceCents,
                    stationType: svc.stationType,
                    customBaseTenths: (isSingleServiceSelected && useManualOverride) ? overridden : svc.customBaseTenths,
                    reductionPct: redPct,
                    isAppointment: isAppointment
                )
            }
    }

    private func submit() {
        let inputs = buildInputs()
        guard !inputs.isEmpty else { return }
        viewModel.assign(
            to: selectedTechId,
            items: inputs,
            sameClient: sameClient,
            saveCustomToCatalog: useCustomService && saveCustomToCatalog
        )
        dismiss()
    }
}

// MARK: - Shared Responsive Technician Card Grid (Assign & Transfer Modals)

struct FairQTechnicianCardGridView: View {
    let availableTechs: [QueuedTechnician]
    let busyTechs: [QueuedTechnician]
    let upNextTechId: String?
    @Binding var selectedTechId: String
    let availableWidth: CGFloat
    let ptsUnit: String
    let characterCache: CharacterSpriteSheetCache?
    var onSelect: (() -> Void)? = nil

    @EnvironmentObject private var localization: LocalizationManager

    private var columns: [GridItem] {
        let innerWidth = max(260, availableWidth - 60)
        let columnsCount = max(2, min(5, Int(innerWidth / 92)))
        return Array(repeating: GridItem(.flexible(), spacing: 8), count: columnsCount)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !availableTechs.isEmpty {
                sectionHeader(localization.string(for: "queue.status.available"))
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(availableTechs, id: \.id) { tech in
                        technicianCard(
                            tech: tech,
                            isUpNext: tech.id == upNextTechId,
                            isSelected: selectedTechId == tech.id
                        )
                    }
                }
            }

            if !busyTechs.isEmpty {
                sectionHeader(localization.string(for: "queue.status.busy"))
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(busyTechs, id: \.id) { tech in
                        technicianCard(
                            tech: tech,
                            isUpNext: false,
                            isSelected: selectedTechId == tech.id
                        )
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
        .padding(.top, 2)
    }

    @ViewBuilder
    private func technicianCard(
        tech: QueuedTechnician,
        isUpNext: Bool,
        isSelected: Bool
    ) -> some View {
        Button {
            FairQKeypadFeedback.buttonTap()
            selectedTechId = isSelected ? "" : tech.id
            onSelect?()
        } label: {
            VStack(spacing: 5) {
                BustAvatarView(
                    presetId: tech.presetId,
                    displayName: tech.displayName,
                    size: 40,
                    cache: characterCache
                )
                .accessibilityHidden(true)

                HStack(spacing: 4) {
                    Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(isSelected ? FairQTheme.sageTeal : FairQTheme.espressoSecondary.opacity(0.7))
                    Text(tech.displayName)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(FairQTheme.espresso)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }

                Text("\(QueueMath.formatTenths(tech.turnPointsTenths)) \(ptsUnit)")
                    .font(.caption2.weight(.medium).monospacedDigit())
                    .foregroundColor(FairQTheme.espressoSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                if isUpNext {
                    Text(localization.string(for: "queue.badge.up_next"))
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(FairQTheme.upNextGoldText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(FairQTheme.upNextGoldBg)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(FairQTheme.highlightGlow.opacity(0.75), lineWidth: 0.7))
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(
                        isSelected
                            ? FairQTheme.sageTeal.opacity(0.14)
                            : (isUpNext ? FairQTheme.upNextGoldBg.opacity(0.45) : FairQTheme.ivoryBackground)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(
                        isSelected
                            ? FairQTheme.sageTeal
                            : (isUpNext ? FairQTheme.highlightGlow.opacity(0.85) : FairQTheme.borderWarm),
                        lineWidth: (isSelected || isUpNext) ? 2 : 1
                    )
            )
            .shadow(
                color: isUpNext ? FairQTheme.highlightGlow.opacity(0.5) : .clear,
                radius: isUpNext ? 6 : 0,
                x: 0,
                y: 0
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

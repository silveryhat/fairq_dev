import SwiftUI

// MARK: - Clock-In Modal

public struct ClockInModalView: View {
    @ObservedObject var viewModel: LiveQueueViewModel
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    @State private var activeSectionId: String? = "modal.clock_in"
    @State private var pendingAuthRequest: AdaptiveAuthRequest?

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
        .sheet(item: $pendingAuthRequest) { req in
            AdaptiveAuthModalView(
                request: req,
                authService: viewModel.authService,
                onDismiss: { pendingAuthRequest = nil }
            )
            .environmentObject(localization)
        }
    }

    private func handleClockInTap(_ tech: QueuedTechnician) {
        if let storedHash = viewModel.pinHashesByTechId[tech.id], !storedHash.isEmpty {
            pendingAuthRequest = AdaptiveAuthRequest(
                title: "\(tech.displayName) — \(localization.string(for: "queue.action.clock_in"))",
                mode: .techPinOnly(techId: tech.id, techName: tech.displayName, storedHash: storedHash),
                onAuthorized: {
                    viewModel.clockIn(techId: tech.id)
                    dismiss()
                }
            )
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
        let busyTag = localization.string(for: "queue.status.busy")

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
                                    Text("Appointment Reduction: -\(viewModel.appointmentReductionPct)% pts")
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(FairQTheme.sageTeal)
                                }

                                if snap.idle.isEmpty {
                                    Text("All technicians currently busy — service will be queued")
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(FairQTheme.upNextCoralText)
                                }

                                Divider()

                                FairQInlineMenuPickerRow(
                                    title: localization.string(for: "queue.modal.assign.technician"),
                                    selection: $selectedTechId,
                                    options: eligibleTechs.map { tech in
                                        let baseLabel = "\(tech.displayName) (\(QueueMath.formatTenths(tech.turnPointsTenths)) \(ptsUnit))"
                                        let fullLabel = tech.queueState == .busy ? "\(baseLabel) • \(busyTag)" : baseLabel
                                        return (tech.id, fullLabel)
                                    },
                                    isBoldTitle: true,
                                    onSelect: { activeSectionId = "assign.tech" }
                                )
                            }
                        }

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

                                    Toggle("Save to Salon Services (Add-ons / Custom)", isOn: $saveCustomToCatalog)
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
                .padding(16)
            }
        }
        .onAppear {
            if selectedTechId.isEmpty, let first = eligibleTechs.first {
                selectedTechId = first.id
            }
        }
        .onChange(of: selectedCatalogIds) { newSelection in
            overrideDeltaTenths = 0
            if newSelection.count != 1 && !useCustomService {
                useManualOverride = false
            }
        }
        .onChange(of: useManualOverride) { isOn in
            if !isOn {
                overrideDeltaTenths = 0
            }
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
        let dollars = Double(cents) / 100.0
        if cents % 100 == 0 {
            return String(format: "$%.0f", dollars)
        }
        return String(format: "$%.2f", dollars)
    }

    private var previewTenths: (base: Int, final: Int) {
        let items = buildInputs()
        let base = items.reduce(0) { $0 + $1.resolvedBaseTenths }
        let final = items.reduce(0) { $0 + $1.resolvedFinalTenths }
        return (base, final)
    }

    private var canSubmit: Bool {
        guard !selectedTechId.isEmpty else { return false }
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

// MARK: - Finish Service Modal

public struct FinishServiceModalView: View {
    @ObservedObject var viewModel: LiveQueueViewModel
    public let techId: String
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    @State private var activeSectionId: String? = "modal.finish"
    @State private var pendingAuthRequest: AdaptiveAuthRequest?

    public var body: some View {
        let tech = viewModel.shiftState.technicians[techId]
        let active = viewModel.activeService(for: techId)

        FairQModalScaffold(
            title: localization.string(for: "queue.modal.finish.title"),
            headerTrailing: {
                FairQHeaderPillButton(localization.string(for: "common.cancel"), style: .secondary) {
                    dismiss()
                }
            }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SalonSettingsSectionCard(
                        id: "modal.finish",
                        title: localization.string(for: "queue.modal.finish.prompt"),
                        activeSection: $activeSectionId
                    ) {
                        VStack(alignment: .leading, spacing: 14) {
                            if let tech, let active {
                                HStack(spacing: 12) {
                                    BustAvatarView(
                                        presetId: tech.presetId,
                                        displayName: tech.displayName,
                                        size: 46,
                                        cache: viewModel.characterCache
                                    )
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(tech.displayName)
                                            .font(.subheadline.bold())
                                            .foregroundColor(FairQTheme.espresso)
                                        Text("\(active.serviceName) • \(QueueMath.formatTenths(active.finalTenths)) \(localization.string(for: "queue.unit.pts"))")
                                            .font(.caption.weight(.medium))
                                            .foregroundColor(FairQTheme.espressoSecondary)
                                    }
                                    Spacer()
                                }
                            }

                            Button {
                                activeSectionId = "modal.finish"
                                confirmFinish(tech: tech)
                            } label: {
                                HStack {
                                    Spacer()
                                    Text(localization.string(for: "queue.modal.finish.confirm"))
                                        .font(.subheadline.bold())
                                    Spacer()
                                }
                                .foregroundColor(.white)
                                .frame(minHeight: 48)
                                .background(FairQTheme.sageTeal)
                                .cornerRadius(10)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(16)
            }
        }
        .sheet(item: $pendingAuthRequest) { req in
            AdaptiveAuthModalView(
                request: req,
                authService: viewModel.authService,
                onDismiss: { pendingAuthRequest = nil }
            )
            .environmentObject(localization)
        }
    }

    private func confirmFinish(tech: QueuedTechnician?) {
        if let tech,
           let storedHash = viewModel.pinHashesByTechId[tech.id],
           !storedHash.isEmpty {
            pendingAuthRequest = AdaptiveAuthRequest(
                title: "\(tech.displayName) — \(localization.string(for: "queue.action.finish"))",
                mode: .techPinOnly(techId: tech.id, techName: tech.displayName, storedHash: storedHash),
                onAuthorized: {
                    viewModel.finishActiveService(for: techId)
                    dismiss()
                }
            )
        } else {
            viewModel.finishActiveService(for: techId)
            dismiss()
        }
    }
}

// MARK: - Modify Service Modal (Void with Owner 6-Digit PIN Gate)

public struct ModifyServiceModalView: View {
    @ObservedObject var viewModel: LiveQueueViewModel
    public let techId: String
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    @State private var activeSectionId: String? = "modal.modify"
    @State private var pendingVoidAuthRequest: AdaptiveAuthRequest?

    public var body: some View {
        let unfinished = FairTurnQueueEngine.unfinishedServices(for: techId, in: viewModel.shiftState)
        let techName = viewModel.shiftState.technicians[techId]?.displayName ?? localization.string(for: "queue.modal.modify.title")

        FairQModalScaffold(
            title: localization.string(for: "queue.modal.modify.title"),
            headerTrailing: {
                FairQHeaderPillButton(localization.string(for: "common.close"), style: .secondary) {
                    dismiss()
                }
            }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SalonSettingsSectionCard(
                        id: "modal.modify",
                        title: techName,
                        activeSection: $activeSectionId
                    ) {
                        if unfinished.isEmpty {
                            Text("No active or queued services.")
                                .font(.subheadline)
                                .foregroundColor(FairQTheme.espressoSecondary)
                        } else {
                            VStack(spacing: 0) {
                                ForEach(Array(unfinished.enumerated()), id: \.element.id) { idx, svc in
                                    VStack(alignment: .leading, spacing: 10) {
                                        HStack {
                                            StationIconPhotoView(
                                                stationType: svc.stationType,
                                                furnitureStore: viewModel.furnitureStore,
                                                size: 32
                                            )
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(svc.serviceName)
                                                    .font(.subheadline.bold())
                                                    .foregroundColor(FairQTheme.espresso)
                                                Text("\(QueueMath.formatTenths(svc.finalTenths)) \(localization.string(for: "queue.unit.pts"))")
                                                    .font(.caption.monospacedDigit())
                                                    .foregroundColor(FairQTheme.espressoSecondary)
                                            }
                                            Spacer()
                                            Text(
                                                svc.status == .active
                                                    ? localization.string(for: "queue.modal.modify.active")
                                                    : localization.string(for: "queue.modal.modify.queued")
                                            )
                                            .font(.caption2.bold())
                                            .foregroundColor(FairQTheme.sageTeal)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 3)
                                            .background(FairQTheme.statIdleBg)
                                            .clipShape(Capsule())
                                        }

                                        Button(role: .destructive) {
                                            activeSectionId = "modal.modify"
                                            requestVoidService(svc.id)
                                        } label: {
                                            HStack {
                                                Spacer()
                                                Label(localization.string(for: "queue.modal.modify.void"), systemImage: "xmark.circle")
                                                    .font(.subheadline.bold())
                                                Spacer()
                                            }
                                            .foregroundColor(.red)
                                            .frame(minHeight: 40)
                                            .background(Color.red.opacity(0.08))
                                            .cornerRadius(9)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                                    .stroke(Color.red.opacity(0.25), lineWidth: 1)
                                            )
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    .padding(.vertical, 10)

                                    if idx < unfinished.count - 1 {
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
        .sheet(item: $pendingVoidAuthRequest) { req in
            AdaptiveAuthModalView(
                request: req,
                authService: viewModel.authService,
                onDismiss: { pendingVoidAuthRequest = nil }
            )
            .environmentObject(localization)
        }
    }

    private func requestVoidService(_ serviceId: String) {
        if viewModel.hasOwnerCredentialConfigured {
            pendingVoidAuthRequest = AdaptiveAuthRequest(
                title: localization.string(for: "queue.modal.modify.void"),
                mode: .ownerOnly(ownerMode: viewModel.ownerAuthMode, context: .ownerOverride),
                onAuthorized: {
                    viewModel.modifyVoid(serviceId: serviceId)
                    dismiss()
                }
            )
        } else {
            viewModel.modifyVoid(serviceId: serviceId)
            dismiss()
        }
    }
}

// MARK: - Transfer Service Modal (with 0.1 pt Split Sliders + Receiving Tech PIN)

public struct TransferServiceModalView: View {
    @ObservedObject var viewModel: LiveQueueViewModel
    public let sourceTechId: String
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    @State private var recipientTechId: String = ""
    @State private var selectedServiceIds: Set<String> = []
    @State private var keptTenthsByServiceId: [String: Double] = [:]
    @State private var activeSectionId: String? = "transfer.recipient"
    @State private var pendingTransferAuthRequest: AdaptiveAuthRequest?

    public var body: some View {
        let snap = viewModel.rosterSnapshot
        let recipients = (snap.idle + snap.busy).filter { $0.id != sourceTechId }
        let sourceServices = FairTurnQueueEngine.unfinishedServices(for: sourceTechId, in: viewModel.shiftState)
        let sourceName = viewModel.shiftState.technicians[sourceTechId]?.displayName ?? "Source"
        let recipientName = viewModel.shiftState.technicians[recipientTechId]?.displayName ?? "Recipient"
        let ptsUnit = localization.string(for: "queue.unit.pts")
        let busyTag = localization.string(for: "queue.status.busy")
        let activeTag = localization.string(for: "queue.modal.modify.active")
        let queuedTag = localization.string(for: "queue.modal.modify.queued")
        let canTransfer = !recipientTechId.isEmpty && !selectedServiceIds.isEmpty

        FairQModalScaffold(
            title: localization.string(for: "queue.modal.transfer.title"),
            headerLeading: {
                FairQHeaderPillButton(localization.string(for: "common.cancel"), style: .secondary) {
                    dismiss()
                }
            },
            headerTrailing: {
                FairQHeaderPillButton(localization.string(for: "queue.action.transfer"), style: .primary, isEnabled: canTransfer) {
                    requestRecipientPinAndTransfer()
                }
            }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if recipients.isEmpty {
                        SalonSettingsSectionCard(
                            id: "transfer.empty",
                            title: localization.string(for: "queue.modal.transfer.title"),
                            activeSection: $activeSectionId
                        ) {
                            Text(localization.string(for: "queue.modal.transfer.no_recipients"))
                                .font(.subheadline)
                                .foregroundColor(FairQTheme.espressoSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        SalonSettingsSectionCard(
                            id: "transfer.recipient",
                            title: localization.string(for: "queue.modal.transfer.recipient"),
                            activeSection: $activeSectionId
                        ) {
                            FairQInlineMenuPickerRow(
                                title: localization.string(for: "queue.modal.transfer.recipient"),
                                selection: $recipientTechId,
                                options: recipients.map { tech in
                                    let baseLabel = "\(tech.displayName) (\(QueueMath.formatTenths(tech.turnPointsTenths)) \(ptsUnit))"
                                    let fullLabel = tech.queueState == .busy ? "\(baseLabel) • \(busyTag)" : baseLabel
                                    return (tech.id, fullLabel)
                                },
                                isBoldTitle: true,
                                onSelect: { activeSectionId = "transfer.recipient" }
                            )
                        }

                        SalonSettingsSectionCard(
                            id: "transfer.split",
                            title: localization.string(for: "queue.modal.transfer.revenue_splitting"),
                            activeSection: $activeSectionId
                        ) {
                            VStack(spacing: 0) {
                                ForEach(Array(sourceServices.enumerated()), id: \.element.id) { idx, svc in
                                    let isSelected = selectedServiceIds.contains(svc.id)
                                    let held = svc.heldTenths(for: sourceTechId)
                                    VStack(alignment: .leading, spacing: 8) {
                                        Button {
                                            activeSectionId = "transfer.split"
                                            if isSelected { selectedServiceIds.remove(svc.id) } else { selectedServiceIds.insert(svc.id) }
                                        } label: {
                                            HStack(spacing: 10) {
                                                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                                    .foregroundColor(isSelected ? FairQTheme.sageTeal : FairQTheme.espressoSecondary)
                                                Text("\(svc.serviceName) (\(svc.status == .active ? activeTag : queuedTag))")
                                                    .font(.subheadline.weight(.semibold))
                                                    .foregroundColor(FairQTheme.espresso)
                                                Spacer()
                                            }
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)

                                        if isSelected && held > 0 {
                                            let kept = Int((keptTenthsByServiceId[svc.id] ?? 0).rounded())
                                            let heldCents = svc.finalTenths > 0
                                                ? Int((Double(svc.priceCents) * Double(held) / Double(svc.finalTenths)).rounded())
                                                : svc.priceCents
                                            let keptCents = Int((Double(heldCents) * Double(kept) / Double(held)).rounded())
                                            let transferredCents = max(0, heldCents - keptCents)
                                            Slider(
                                                value: Binding(
                                                    get: { keptTenthsByServiceId[svc.id] ?? 0 },
                                                    set: {
                                                        activeSectionId = "transfer.split"
                                                        keptTenthsByServiceId[svc.id] = $0
                                                    }
                                                ),
                                                in: 0...Double(held),
                                                step: 1
                                            )
                                            .tint(FairQTheme.sageTeal)

                                            Text(
                                                localization.string(
                                                    for: "queue.modal.transfer.split_summary",
                                                    params: [
                                                        "source": sourceName,
                                                        "kept": formatDollars(cents: keptCents),
                                                        "recipient": recipientName,
                                                        "transferred": formatDollars(cents: transferredCents)
                                                    ]
                                                )
                                            )
                                            .font(.caption)
                                            .foregroundColor(FairQTheme.espressoSecondary)
                                        }
                                    }
                                    .padding(.vertical, 10)

                                    if idx < sourceServices.count - 1 {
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
        .onAppear {
            if recipientTechId.isEmpty, let first = recipients.first {
                recipientTechId = first.id
            }
            if selectedServiceIds.isEmpty, let active = sourceServices.first {
                selectedServiceIds.insert(active.id)
            }
        }
        .sheet(item: $pendingTransferAuthRequest) { req in
            AdaptiveAuthModalView(
                request: req,
                authService: viewModel.authService,
                onDismiss: { pendingTransferAuthRequest = nil }
            )
            .environmentObject(localization)
        }
    }

    private func requestRecipientPinAndTransfer() {
        let recipient = viewModel.shiftState.technicians[recipientTechId]
        if let storedHash = viewModel.pinHashesByTechId[recipientTechId], !storedHash.isEmpty {
            pendingTransferAuthRequest = AdaptiveAuthRequest(
                title: "\(recipient?.displayName ?? "Recipient") — \(localization.string(for: "queue.action.transfer"))",
                mode: .techPinOnly(
                    techId: recipientTechId,
                    techName: recipient?.displayName ?? "Technician",
                    storedHash: storedHash
                ),
                onAuthorized: {
                    performTransfer()
                }
            )
        } else {
            performTransfer()
        }
    }

    private func performTransfer() {
        let keptMap = selectedServiceIds.reduce(into: [String: Int]()) { dict, id in
            dict[id] = Int((keptTenthsByServiceId[id] ?? 0).rounded())
        }
        viewModel.transfer(
            serviceIds: Array(selectedServiceIds),
            from: sourceTechId,
            to: recipientTechId,
            keptTenthsByServiceId: keptMap
        )
        dismiss()
    }

    private func formatDollars(cents: Int) -> String {
        let dollars = Double(cents) / 100.0
        if cents % 100 == 0 {
            return String(format: "$%.0f", dollars)
        }
        return String(format: "$%.2f", dollars)
    }
}

// MARK: - Break / Done for the Day Modal

public struct BreakPromptModalView: View {
    @ObservedObject var viewModel: LiveQueueViewModel
    public let techId: String
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    @State private var activeSectionId: String? = "modal.step_away"

    public var body: some View {
        let techName = viewModel.shiftState.technicians[techId]?.displayName ?? localization.string(for: "queue.modal.step_away.title")

        FairQModalScaffold(
            title: localization.string(for: "queue.modal.step_away.title"),
            headerTrailing: {
                FairQHeaderPillButton(localization.string(for: "common.cancel"), style: .secondary) {
                    dismiss()
                }
            }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    SalonSettingsSectionCard(
                        id: "modal.step_away",
                        title: techName,
                        activeSection: $activeSectionId
                    ) {
                        VStack(spacing: 12) {
                            Button {
                                activeSectionId = "modal.step_away"
                                viewModel.goOnBreak(techId: techId, remark: .onBreak)
                                dismiss()
                            } label: {
                                HStack {
                                    Spacer()
                                    Label(localization.string(for: "queue.status.on_break"), systemImage: "cup.and.saucer.fill")
                                        .font(.subheadline.bold())
                                    Spacer()
                                }
                                .foregroundColor(.white)
                                .frame(minHeight: 48)
                                .background(FairQTheme.sageTeal)
                                .cornerRadius(10)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            Button {
                                activeSectionId = "modal.step_away"
                                viewModel.goOnBreak(techId: techId, remark: .doneForTheDay)
                                dismiss()
                            } label: {
                                HStack {
                                    Spacer()
                                    Label(localization.string(for: "queue.status.done_for_day"), systemImage: "moon.stars.fill")
                                        .font(.subheadline.bold())
                                    Spacer()
                                }
                                .foregroundColor(FairQTheme.espresso)
                                .frame(minHeight: 48)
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
                    }
                }
                .padding(16)
            }
        }
    }
}

// MARK: - Event Log Modal

public struct EventLogModalView: View {
    @ObservedObject var viewModel: LiveQueueViewModel
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    private static let isoDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    public var body: some View {
        FairQModalScaffold(
            title: localization.string(for: "queue.tip.event_log"),
            headerTrailing: {
                FairQHeaderPillButton(localization.string(for: "common.done"), style: .primary) {
                    dismiss()
                }
            }
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 0) {
                        if viewModel.eventLog.isEmpty {
                            Text("No events recorded yet.")
                                .font(.subheadline)
                                .foregroundColor(FairQTheme.espressoSecondary)
                                .padding(.vertical, 12)
                        } else {
                            ForEach(Array(viewModel.eventLog.enumerated()), id: \.element.id) { idx, entry in
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(renderedEventText(for: entry))
                                        .font(.subheadline)
                                        .foregroundColor(FairQTheme.espresso)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Text(entry.timestamp, style: .time)
                                        .font(.caption)
                                        .foregroundColor(FairQTheme.espressoSecondary)
                                }
                                .padding(.vertical, 10)

                                if idx < viewModel.eventLog.count - 1 {
                                    Divider()
                                        .background(FairQTheme.borderWarm.opacity(0.85))
                                }
                            }
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(FairQTheme.cardSurface)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(FairQTheme.borderWarm, lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.14), radius: 10, x: 5, y: 6)
                }
                .padding(16)
            }
        }
    }

    private func renderedEventText(for entry: LiveQueueEventEntry) -> String {
        if entry.event.type == .midnightReset, entry.event.parameters["date"] == nil {
            let fallbackDate = Self.isoDateFormatter.string(from: entry.timestamp)
            var params = entry.event.parameters
            params["date"] = fallbackDate
            return localization.renderEvent(StructuredEventPayload(type: .midnightReset, parameters: params))
        }
        return localization.renderEvent(entry.event)
    }
}

import SwiftUI

// MARK: - Clock-In Modal

public struct ClockInModalView: View {
    @ObservedObject var viewModel: LiveQueueViewModel
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    public var body: some View {
        let unclocked = viewModel.unclockedActiveTechs()
        NavigationView {
            Group {
                if viewModel.shiftState.technicians.values.filter({ $0.activeStatus == .active }).isEmpty {
                    Text(localization.string(for: "queue.modal.clock_in.none"))
                        .foregroundColor(FairQTheme.espressoSecondary)
                        .multilineTextAlignment(.center)
                        .padding()
                } else if unclocked.isEmpty {
                    Text(localization.string(for: "queue.modal.clock_in.all_in"))
                        .foregroundColor(FairQTheme.espressoSecondary)
                        .padding()
                } else {
                    List(unclocked, id: \.id) { tech in
                        Button {
                            viewModel.clockIn(techId: tech.id)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                BustAvatarView(presetId: tech.presetId, displayName: tech.displayName, size: 40, cache: viewModel.characterCache)
                                Text(tech.displayName)
                                    .font(.headline)
                                    .foregroundColor(FairQTheme.espresso)
                                Spacer()
                                Text(localization.string(for: "queue.action.clock_in"))
                                    .font(.subheadline.bold())
                                    .foregroundColor(FairQTheme.sageTeal)
                            }
                        }
                    }
                }
            }
            .navigationTitle(localization.string(for: "queue.action.clock_in"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(localization.string(for: "common.close")) { dismiss() }
                }
            }
        }
        .navigationViewStyle(.stack)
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

        NavigationView {
            Form {
                if eligibleTechs.isEmpty {
                    Text(localization.string(for: "queue.modal.assign.no_clocked_in"))
                        .foregroundColor(FairQTheme.espressoSecondary)
                } else {
                    Section {
                        visitTypeSegmentedToggle
                            .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))

                        if isAppointment && viewModel.appointmentReductionPct > 0 {
                            Text("Appointment Reduction: -\(viewModel.appointmentReductionPct)% pts")
                                .font(.caption)
                                .foregroundColor(FairQTheme.sageTeal)
                        }

                        if snap.idle.isEmpty {
                            Text("All technicians currently busy — service will be queued")
                                .font(.caption)
                                .foregroundColor(FairQTheme.upNextCoralText)
                        }

                        Picker(localization.string(for: "queue.modal.assign.assign_to"), selection: $selectedTechId) {
                            let ptsUnit = localization.string(for: "queue.unit.pts")
                            let busyTag = localization.string(for: "queue.status.busy")
                            ForEach(eligibleTechs, id: \.id) { tech in
                                let baseLabel = "\(tech.displayName) (\(QueueMath.formatTenths(tech.turnPointsTenths)) \(ptsUnit))"
                                Text(tech.queueState == .busy ? "\(baseLabel) • \(busyTag)" : baseLabel)
                                    .tag(tech.id)
                            }
                        }
                    }

                    Section(header: Text(localization.string(for: "queue.modal.assign.service_selection"))) {
                        if !useCustomService {
                            ForEach(viewModel.catalogServices) { svc in
                                let isSelected = selectedCatalogIds.contains(svc.id)
                                Button {
                                    if isSelected { selectedCatalogIds.remove(svc.id) } else { selectedCatalogIds.insert(svc.id) }
                                } label: {
                                    HStack {
                                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                            .foregroundColor(isSelected ? FairQTheme.sageTeal : FairQTheme.espressoSecondary)
                                        Text(svc.name).foregroundColor(FairQTheme.espresso)
                                        Spacer()
                                        Text(formatPrice(cents: svc.priceCents))
                                            .font(.subheadline)
                                            .foregroundColor(FairQTheme.espressoSecondary)
                                    }
                                }
                            }
                            if selectedCatalogIds.count >= 2 {
                                Toggle(localization.string(for: "queue.modal.assign.same_client"), isOn: $sameClient)
                            }
                        }

                        Toggle(localization.string(for: "queue.modal.assign.custom_service"), isOn: $useCustomService)
                        if useCustomService {
                            TextField("Service Name", text: $customName)
                            TextField("Price ($)", text: $customPriceDollars)
                                .keyboardType(.decimalPad)
                            if TextNormalizer.parsePriceCents(customPriceDollars) == nil {
                                Text("Enter a valid non-negative price (e.g. 35 or 35.50).")
                                    .font(.caption)
                                    .foregroundColor(.red)
                            }
                            Picker("Station", selection: $customStation) {
                                Text("Nail Desk").tag(StationType.nailDesk)
                                Text("Pedicure Chair").tag(StationType.pedicure)
                            }
                            Toggle("Save to Salon Services (Add-ons / Custom)", isOn: $saveCustomToCatalog)
                        }
                    }

                    if isSingleServiceSelected {
                        let ptsUnit = localization.string(for: "queue.unit.pts")
                        let techName = viewModel.shiftState.technicians[selectedTechId]?.displayName
                            ?? eligibleTechs.first?.displayName
                            ?? ""
                        Section(header: Text(localization.string(for: "queue.modal.assign.override_section"))) {
                            Toggle(localization.string(for: "queue.modal.assign.override_toggle"), isOn: $useManualOverride)
                            if useManualOverride {
                                HStack(spacing: 12) {
                                    Button {
                                        if naturalBaseTenths + overrideDeltaTenths > 0 {
                                            overrideDeltaTenths -= 1
                                        }
                                    } label: {
                                        Image(systemName: "minus")
                                            .font(.headline)
                                            .foregroundColor(naturalBaseTenths + overrideDeltaTenths > 0 ? FairQTheme.espresso : FairQTheme.espressoSecondary.opacity(0.4))
                                            .frame(width: 48, height: 40)
                                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color(red: 0.949, green: 0.949, blue: 0.969)))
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
                                        if naturalBaseTenths + overrideDeltaTenths < 500 {
                                            overrideDeltaTenths += 1
                                        }
                                    } label: {
                                        Image(systemName: "plus")
                                            .font(.headline)
                                            .foregroundColor(naturalBaseTenths + overrideDeltaTenths < 500 ? FairQTheme.espresso : FairQTheme.espressoSecondary.opacity(0.4))
                                            .frame(width: 48, height: 40)
                                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color(red: 0.949, green: 0.949, blue: 0.969)))
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .disabled(naturalBaseTenths + overrideDeltaTenths >= 500)
                                }
                                .padding(.vertical, 2)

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
            .navigationTitle(localization.string(for: "queue.action.assign"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(localization.string(for: "common.cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(localization.string(for: "common.confirm")) { submit() }
                        .disabled(!canSubmit)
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
        .navigationViewStyle(.stack)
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

    private var visitTypeSegmentedToggle: some View {
        HStack(spacing: 4) {
            visitTypeSegmentButton(
                title: localization.string(for: "queue.modal.assign.walk_in"),
                selected: !isAppointment
            ) {
                withAnimation(.easeInOut(duration: 0.16)) { isAppointment = false }
            }
            visitTypeSegmentButton(
                title: localization.string(for: "queue.modal.assign.appointment"),
                selected: isAppointment
            ) {
                withAnimation(.easeInOut(duration: 0.16)) { isAppointment = true }
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(red: 0.949, green: 0.949, blue: 0.969))
        )
    }

    private func visitTypeSegmentButton(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(selected ? .semibold : .medium))
                .foregroundColor(selected ? FairQTheme.espresso : FairQTheme.espressoSecondary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(selected ? Color.white : Color.clear)
                        .shadow(color: selected ? Color.black.opacity(0.08) : .clear, radius: 2, y: 1)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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

    public var body: some View {
        let tech = viewModel.shiftState.technicians[techId]
        let active = viewModel.activeService(for: techId)
        NavigationView {
            VStack(spacing: 16) {
                Text(localization.string(for: "queue.modal.finish.prompt"))
                    .font(.headline)
                    .foregroundColor(FairQTheme.espresso)
                if let tech, let active {
                    Text("\(tech.displayName) — \(active.serviceName) (\(QueueMath.formatTenths(active.finalTenths)) pts)")
                        .font(.subheadline)
                        .foregroundColor(FairQTheme.espressoSecondary)
                }
                Button {
                    viewModel.finishActiveService(for: techId)
                    dismiss()
                } label: {
                    Text(localization.string(for: "queue.modal.finish.confirm"))
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(FairQTheme.sageTeal)
                        .cornerRadius(12)
                }
                .padding(.horizontal)
                Spacer()
            }
            .padding(.top, 24)
            .navigationTitle(localization.string(for: "queue.modal.finish.title"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(localization.string(for: "common.cancel")) { dismiss() }
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}

// MARK: - Modify Service Modal (Void / Replace)

public struct ModifyServiceModalView: View {
    @ObservedObject var viewModel: LiveQueueViewModel
    public let techId: String
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    public var body: some View {
        let unfinished = FairTurnQueueEngine.unfinishedServices(for: techId, in: viewModel.shiftState)
        NavigationView {
            List {
                ForEach(unfinished, id: \.id) { svc in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(svc.serviceName).font(.headline).foregroundColor(FairQTheme.espresso)
                            Spacer()
                            Text(svc.status == .active
                                 ? localization.string(for: "queue.modal.modify.active")
                                 : localization.string(for: "queue.modal.modify.queued"))
                                .font(.caption.bold())
                                .foregroundColor(FairQTheme.sageTeal)
                        }
                        Text("\(QueueMath.formatTenths(svc.finalTenths)) pts")
                            .font(.caption)
                            .foregroundColor(FairQTheme.espressoSecondary)
                        HStack(spacing: 10) {
                            Button(localization.string(for: "queue.modal.modify.void"), role: .destructive) {
                                viewModel.modifyVoid(serviceId: svc.id)
                                dismiss()
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(localization.string(for: "queue.modal.modify.title"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(localization.string(for: "common.close")) { dismiss() }
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}

// MARK: - Transfer Service Modal (with 0.1 pt Split Sliders)

public struct TransferServiceModalView: View {
    @ObservedObject var viewModel: LiveQueueViewModel
    public let sourceTechId: String
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    @State private var recipientTechId: String = ""
    @State private var selectedServiceIds: Set<String> = []
    @State private var keptTenthsByServiceId: [String: Double] = [:]

    public var body: some View {
        let snap = viewModel.rosterSnapshot
        let recipients = (snap.idle + snap.busy).filter { $0.id != sourceTechId }
        let sourceServices = FairTurnQueueEngine.unfinishedServices(for: sourceTechId, in: viewModel.shiftState)

        NavigationView {
            transferForm
                .navigationTitle(localization.string(for: "queue.modal.transfer.title"))
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(localization.string(for: "common.cancel")) { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(localization.string(for: "queue.action.transfer")) {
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
                        .disabled(recipientTechId.isEmpty || selectedServiceIds.isEmpty)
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
        }
        .navigationViewStyle(.stack)
    }

    @ViewBuilder
    private var transferForm: some View {
        let baseForm = Form {
            let snap = viewModel.rosterSnapshot
            let recipients = (snap.idle + snap.busy).filter { $0.id != sourceTechId }
            let sourceServices = FairTurnQueueEngine.unfinishedServices(for: sourceTechId, in: viewModel.shiftState)
            let sourceName = viewModel.shiftState.technicians[sourceTechId]?.displayName ?? "Source"
            let recipientName = viewModel.shiftState.technicians[recipientTechId]?.displayName ?? "Recipient"

            if recipients.isEmpty {
                Text(localization.string(for: "queue.modal.transfer.no_recipients"))
                    .foregroundColor(FairQTheme.espressoSecondary)
            } else {
                Section {
                    Picker(localization.string(for: "queue.modal.transfer.recipient"), selection: $recipientTechId) {
                        let ptsUnit = localization.string(for: "queue.unit.pts")
                        let busyTag = localization.string(for: "queue.status.busy")
                        ForEach(recipients, id: \.id) { tech in
                            let baseLabel = "\(tech.displayName) (\(QueueMath.formatTenths(tech.turnPointsTenths)) \(ptsUnit))"
                            Text(tech.queueState == .busy ? "\(baseLabel) • \(busyTag)" : baseLabel)
                                .tag(tech.id)
                        }
                    }
                }

                Section(header: Text(localization.string(for: "queue.modal.transfer.revenue_splitting"))) {
                    let activeTag = localization.string(for: "queue.modal.modify.active")
                    let queuedTag = localization.string(for: "queue.modal.modify.queued")
                    ForEach(sourceServices, id: \.id) { svc in
                        let isSelected = selectedServiceIds.contains(svc.id)
                        let held = svc.heldTenths(for: sourceTechId)
                        VStack(alignment: .leading, spacing: 6) {
                            Button {
                                if isSelected { selectedServiceIds.remove(svc.id) } else { selectedServiceIds.insert(svc.id) }
                            } label: {
                                HStack {
                                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                        .foregroundColor(isSelected ? FairQTheme.sageTeal : FairQTheme.espressoSecondary)
                                    Text("\(svc.serviceName) (\(svc.status == .active ? activeTag : queuedTag))")
                                        .foregroundColor(FairQTheme.espresso)
                                }
                            }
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
                                        set: { keptTenthsByServiceId[svc.id] = $0 }
                                    ),
                                    in: 0...Double(held),
                                    step: 1
                                )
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
                    }
                }
            }
        }
        if #available(iOS 17.0, *) {
            baseForm.contentMargins(.top, 8, for: .scrollContent)
        } else {
            baseForm
        }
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

    public var body: some View {
        NavigationView {
            VStack(spacing: 14) {
                Button {
                    viewModel.goOnBreak(techId: techId, remark: .onBreak)
                    dismiss()
                } label: {
                    Text(localization.string(for: "queue.status.on_break"))
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(FairQTheme.sageTeal)
                        .cornerRadius(12)
                }

                Button {
                    viewModel.goOnBreak(techId: techId, remark: .doneForTheDay)
                    dismiss()
                } label: {
                    Text(localization.string(for: "queue.status.done_for_day"))
                        .font(.headline)
                        .foregroundColor(FairQTheme.espresso)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(FairQTheme.chromeSurface)
                        .cornerRadius(12)
                }
                Spacer()
            }
            .padding(20)
            .navigationTitle(localization.string(for: "queue.modal.step_away.title"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(localization.string(for: "common.cancel")) { dismiss() }
                }
            }
        }
        .navigationViewStyle(.stack)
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
        VStack(spacing: 0) {
            // Persistent Header matching Salon Settings
            HStack {
                Text(localization.string(for: "queue.tip.event_log"))
                    .font(.headline)
                    .foregroundColor(FairQTheme.espresso)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Text(localization.string(for: "common.done"))
                        .font(.subheadline.bold())
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(FairQTheme.sageTeal)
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
                    .shadow(color: Color.black.opacity(0.03), radius: 4, y: 1)
                }
                .padding(16)
            }
            .background(FairQTheme.ivoryBackground)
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

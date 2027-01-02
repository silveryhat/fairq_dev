import SwiftUI

// MARK: - Finish Service Modal

public struct FinishServiceModalView: View {
    @ObservedObject var viewModel: LiveQueueViewModel
    public let techId: String
    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.dismiss) private var dismiss

    @State private var activeSectionId: String? = "modal.finish"
    @State private var pendingAuthRequest: AdaptiveAuthRequest?
    @State private var shouldDismissAfterAuth: Bool = false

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
        .sheet(item: $pendingAuthRequest, onDismiss: {
            if shouldDismissAfterAuth {
                shouldDismissAfterAuth = false
                dismiss()
            }
        }) { req in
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
                    shouldDismissAfterAuth = true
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
    @State private var shouldDismissAfterAuth: Bool = false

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
                            Text(localization.string(for: "queue.modal.modify.empty"))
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
        .sheet(item: $pendingVoidAuthRequest, onDismiss: {
            if shouldDismissAfterAuth {
                shouldDismissAfterAuth = false
                dismiss()
            }
        }) { req in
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
                    shouldDismissAfterAuth = true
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
    @State private var shouldDismissAfterAuth: Bool = false

    public var body: some View {
        let snap = viewModel.rosterSnapshot
        let availableRecipients = snap.idle.filter { $0.id != sourceTechId }
        let busyRecipients = snap.busy.filter { $0.id != sourceTechId }
        let recipients = availableRecipients + busyRecipients
        let sourceServices = FairTurnQueueEngine.unfinishedServices(for: sourceTechId, in: viewModel.shiftState)
        let validSourceIds = Set(sourceServices.map(\.id))
        let validRecipientIds = Set(recipients.map(\.id))
        let hasSelectedRecipient = validRecipientIds.contains(recipientTechId)
        let sourceName = viewModel.shiftState.technicians[sourceTechId]?.displayName ?? "Source"
        let recipientName = viewModel.shiftState.technicians[recipientTechId]?.displayName ?? "Recipient"
        let ptsUnit = localization.string(for: "queue.unit.pts")
        let activeTag = localization.string(for: "queue.modal.modify.active")
        let queuedTag = localization.string(for: "queue.modal.modify.queued")
        let validSelectedIds = selectedServiceIds.intersection(validSourceIds)
        let canTransfer = hasSelectedRecipient && !validSelectedIds.isEmpty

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
            GeometryReader { geo in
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
                                FairQTechnicianCardGridView(
                                    availableTechs: availableRecipients,
                                    busyTechs: busyRecipients,
                                    upNextTechId: snap.idle.first?.id,
                                    selectedTechId: $recipientTechId,
                                    availableWidth: geo.size.width,
                                    ptsUnit: ptsUnit,
                                    characterCache: viewModel.characterCache,
                                    onSelect: { activeSectionId = "transfer.recipient" }
                                )
                            }

                            if hasSelectedRecipient {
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
                }
                .padding(16)
                }
            }
        }
        .onAppear {
            reconcileTransferSelection(recipientIds: recipients.map(\.id), sourceServiceIds: sourceServices.map(\.id))
        }
        .onChange(of: recipients.map(\.id)) { ids in
            reconcileTransferSelection(recipientIds: ids, sourceServiceIds: sourceServices.map(\.id))
        }
        .onChange(of: sourceServices.map(\.id)) { ids in
            reconcileTransferSelection(recipientIds: recipients.map(\.id), sourceServiceIds: ids)
        }
        .sheet(item: $pendingTransferAuthRequest, onDismiss: {
            if shouldDismissAfterAuth {
                shouldDismissAfterAuth = false
                dismiss()
            }
        }) { req in
            AdaptiveAuthModalView(
                request: req,
                authService: viewModel.authService,
                onDismiss: { pendingTransferAuthRequest = nil }
            )
            .environmentObject(localization)
        }
    }

    private func reconcileTransferSelection(recipientIds: [String], sourceServiceIds: [String]) {
        if !recipientTechId.isEmpty && !recipientIds.contains(recipientTechId) {
            recipientTechId = ""
        }
        let validSet = Set(sourceServiceIds)
        selectedServiceIds = selectedServiceIds.intersection(validSet)
        if selectedServiceIds.isEmpty, let first = sourceServiceIds.first {
            selectedServiceIds.insert(first)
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
                    performTransfer(dismissImmediately: false)
                    shouldDismissAfterAuth = true
                }
            )
        } else {
            performTransfer(dismissImmediately: true)
        }
    }

    private func performTransfer(dismissImmediately: Bool) {
        let validSourceIds = Set(FairTurnQueueEngine.unfinishedServices(for: sourceTechId, in: viewModel.shiftState).map(\.id))
        let validSelected = selectedServiceIds.intersection(validSourceIds)
        guard !validSelected.isEmpty else { return }
        let keptMap = validSelected.reduce(into: [String: Int]()) { dict, id in
            dict[id] = Int((keptTenthsByServiceId[id] ?? 0).rounded())
        }
        viewModel.transfer(
            serviceIds: Array(validSelected),
            from: sourceTechId,
            to: recipientTechId,
            keptTenthsByServiceId: keptMap
        )
        if dismissImmediately {
            dismiss()
        }
    }

    private func formatDollars(cents: Int) -> String {
        FairQCurrencyFormat.dollars(cents: cents)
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
        let tech = viewModel.shiftState.technicians[techId]
        let techName = tech?.displayName ?? localization.string(for: "queue.modal.step_away.title")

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
                        HStack(spacing: 12) {
                            Button {
                                activeSectionId = "modal.step_away"
                                viewModel.goOnBreak(techId: techId, remark: .onBreak)
                                dismiss()
                            } label: {
                                HStack(spacing: 6) {
                                    Spacer(minLength: 0)
                                    Label(localization.string(for: "queue.modal.step_away.take_break"), systemImage: "cup.and.saucer.fill")
                                        .font(.subheadline.bold())
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                    Spacer(minLength: 0)
                                }
                                .foregroundColor(.white)
                                .padding(.horizontal, 10)
                                .frame(maxWidth: .infinity, minHeight: 48)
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
                                HStack(spacing: 6) {
                                    Spacer(minLength: 0)
                                    Label(localization.string(for: "queue.status.done_for_day"), systemImage: "moon.stars.fill")
                                        .font(.subheadline.bold())
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                    Spacer(minLength: 0)
                                }
                                .foregroundColor(FairQTheme.espresso)
                                .padding(.horizontal, 10)
                                .frame(maxWidth: .infinity, minHeight: 48)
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
                    .overlay(alignment: .topTrailing) {
                        if let tech {
                            BustAvatarView(
                                presetId: tech.presetId,
                                displayName: tech.displayName,
                                size: 38,
                                cache: viewModel.characterCache
                            )
                            .padding(.top, 10)
                            .padding(.trailing, 18)
                            .accessibilityHidden(true)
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
                            Text(localization.string(for: "queue.modal.event_log.empty"))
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

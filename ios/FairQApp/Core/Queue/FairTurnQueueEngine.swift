import Foundation

/// Pure, deterministic Fair Turn Queue Engine implementing Section 4 and Section 5B rules:
/// - Exact integer-tenth math & deterministic roster sorting
/// - Client grouping (`client_group_id` / `root_client_group_id`) & Split Ledger merging
/// - Late Rule state machine (Early Blocker snapshotting, satisfaction, Break preservation,
///   Void/Replace/0-pt Transfer reversion, Finish permanence, mid-day toggle)
public enum FairTurnQueueEngine {

    // MARK: - Deterministic Roster Snapshot & Unified Waiting Area Invariant

    public static func rosterSnapshot(from state: ShiftState) -> RosterSnapshot {
        let clockedIn = state.technicians.values.filter { $0.isClockedIn && $0.activeStatus == .active }

        let idle = clockedIn
            .filter { $0.queueState == .idle }
            .sorted(by: activeRosterComparator)

        let busy = clockedIn
            .filter { $0.queueState == .busy }
            .sorted(by: activeRosterComparator)

        let onBreak = clockedIn
            .filter { $0.queueState == .onBreak }
            .sorted(by: onBreakComparator)

        // Unified Waiting Area Invariant: up to 4 earliest-queued distinct root_client_group_id
        // having >= 1 Queued service and 0 Active services.
        let activeShiftServices = state.services.values.filter { $0.shiftSessionId == state.shiftSessionId }
        let activeRootGroups = Set(
            activeShiftServices
                .filter { $0.status == .active }
                .map { $0.rootClientGroupId }
        )

        var earliestQueuedByRoot: [String: (createdAtMs: Int64, seq: Int)] = [:]
        for svc in activeShiftServices where svc.status == .queued && !activeRootGroups.contains(svc.rootClientGroupId) {
            let candidate = (svc.createdAtMs, svc.serviceSequenceId)
            if let existing = earliestQueuedByRoot[svc.rootClientGroupId] {
                if candidate.0 < existing.createdAtMs || (candidate.0 == existing.createdAtMs && candidate.1 < existing.seq) {
                    earliestQueuedByRoot[svc.rootClientGroupId] = candidate
                }
            } else {
                earliestQueuedByRoot[svc.rootClientGroupId] = candidate
            }
        }

        let waitingChairRoots = earliestQueuedByRoot
            .sorted { lhs, rhs in
                if lhs.value.createdAtMs != rhs.value.createdAtMs {
                    return lhs.value.createdAtMs < rhs.value.createdAtMs
                }
                return lhs.value.seq < rhs.value.seq
            }
            .prefix(4)
            .map { $0.key }

        // Total Served Clients: distinct root_client_group_id with >= 1 Finished (or auto-closed) service in shift.
        let servedRoots = Set(
            activeShiftServices
                .filter { $0.status == .finished || $0.status == .autoClosed }
                .map { $0.rootClientGroupId }
        )

        return RosterSnapshot(
            idle: idle,
            busy: busy,
            onBreak: onBreak,
            waitingChairRootClientGroupIds: waitingChairRoots,
            upNextTechId: idle.first?.id,
            totalServedClients: servedRoots.count
        )
    }

    private static func activeRosterComparator(_ a: QueuedTechnician, _ b: QueuedTechnician) -> Bool {
        if a.isLateActive != b.isLateActive {
            return !a.isLateActive && b.isLateActive // false (non-late) before true (late)
        }
        if a.turnPointsTenths != b.turnPointsTenths {
            return a.turnPointsTenths < b.turnPointsTenths
        }
        let aTime = a.clockInTimeMs ?? Int64.max
        let bTime = b.clockInTimeMs ?? Int64.max
        if aTime != bTime {
            return aTime < bTime
        }
        return a.sequenceId < b.sequenceId
    }

    private static func onBreakComparator(_ a: QueuedTechnician, _ b: QueuedTechnician) -> Bool {
        let aBreak = a.breakStartedAtMs ?? Int64.max
        let bBreak = b.breakStartedAtMs ?? Int64.max
        if aBreak != bBreak {
            return aBreak < bBreak
        }
        let aTime = a.clockInTimeMs ?? Int64.max
        let bTime = b.clockInTimeMs ?? Int64.max
        if aTime != bTime {
            return aTime < bTime
        }
        return a.sequenceId < b.sequenceId
    }

    // MARK: - Clock-In & Late Rule Trigger

    /// Clocks in an eligible `active` technician and evaluates the Late Rule against `dayOfWeek` (1=Mon..7=Sun)
    /// and `localMinutesSinceMidnight`.
    public static func clockIn(
        techId: String,
        dayOfWeek: Int,
        localMinutesSinceMidnight: Int,
        nowMs: Int64,
        state: inout ShiftState
    ) throws {
        guard var tech = state.technicians[techId] else {
            throw QueueEngineError.technicianNotFound
        }
        guard tech.activeStatus == .active else {
            throw QueueEngineError.technicianNotEligibleToClockIn
        }
        guard !tech.isClockedIn else {
            throw QueueEngineError.technicianAlreadyClockedIn
        }

        // Snapshot eligible early blockers BEFORE marking this tech clocked in.
        let earlyBlockers: Set<String> = Set(
            state.technicians.values
                .filter {
                    $0.isClockedIn &&
                    $0.activeStatus == .active &&
                    ($0.queueState == .idle || $0.queueState == .busy) &&
                    !$0.isLateActive
                }
                .map { $0.id }
        )

        var shouldTriggerLate = false
        if state.lateRule.enabled,
           let dayHours = state.hoursByDay[dayOfWeek],
           dayHours.isOpen,
           dayHours.openMinutes < dayHours.closeMinutes {
            let cutoffMinutes = dayHours.openMinutes + state.lateRule.graceMinutes
            if localMinutesSinceMidnight > cutoffMinutes && !earlyBlockers.isEmpty {
                shouldTriggerLate = true
            }
        }

        tech.isClockedIn = true
        tech.queueState = .idle
        tech.clockInTimeMs = nowMs
        tech.sequenceId = state.nextTechSequenceId
        state.nextTechSequenceId += 1
        tech.breakStartedAtMs = nil
        tech.breakRemark = nil

        if shouldTriggerLate {
            tech.isLateActive = true
            tech.latePermanentlyCleared = false
            tech.lateSinceMs = nowMs
            tech.earlyBlockerIds = earlyBlockers
            tech.satisfiedBlockerIds = []
        } else {
            tech.isLateActive = false
            tech.latePermanentlyCleared = false
            tech.lateSinceMs = nil
            tech.earlyBlockerIds = []
            tech.satisfiedBlockerIds = []
        }

        state.technicians[techId] = tech
    }

    // MARK: - Assign Services

    @discardableResult
    public static func assignServices(
        to techId: String,
        items: [AssignServiceInput],
        sameClient: Bool,
        nowMs: Int64,
        clientGroupIdGenerator: () -> String = { UUID().uuidString },
        state: inout ShiftState
    ) throws -> [QueueServiceItem] {
        guard !items.isEmpty else {
            throw QueueEngineError.emptyServiceBatch
        }
        guard var tech = state.technicians[techId],
              tech.isClockedIn,
              tech.activeStatus == .active,
              tech.queueState == .idle || tech.queueState == .busy else {
            throw QueueEngineError.technicianNotClockedIn
        }

        let sharedClientGroupId = sameClient ? clientGroupIdGenerator() : nil
        let existingUnfinished = unfinishedServices(for: techId, in: state)
        var nextQueueOrder = (existingUnfinished.map(\.queueOrder).max() ?? -1) + 1
        let techWasIdle = (tech.queueState == .idle && existingUnfinished.isEmpty)

        var created: [QueueServiceItem] = []
        var anyPositivePoints = false

        for (index, input) in items.enumerated() {
            let base = input.resolvedBaseTenths
            let final = input.resolvedFinalTenths
            let groupId = sharedClientGroupId ?? clientGroupIdGenerator()
            let status: AssignmentStatus = (techWasIdle && index == 0) ? .active : .queued
            let earnedWhileLate = (tech.lateSinceMs != nil && !tech.latePermanentlyCleared && final > 0)

            let service = QueueServiceItem(
                id: input.id,
                shiftSessionId: state.shiftSessionId,
                assignedTechId: techId,
                clientGroupId: groupId,
                rootClientGroupId: groupId,
                serviceName: input.serviceName,
                priceCents: input.priceCents,
                stationType: input.stationType,
                baseTenths: base,
                reductionPct: input.isAppointment ? input.reductionPct : 0,
                finalTenths: final,
                isAppointment: input.isAppointment,
                status: status,
                queueOrder: nextQueueOrder,
                createdAtMs: nowMs,
                serviceSequenceId: state.nextServiceSequenceId,
                finishedAtMs: nil,
                splitLedger: [
                    SplitLedgerEntry(
                        techId: techId,
                        creditedTenths: final,
                        earnedWhileLate: earnedWhileLate
                    )
                ]
            )
            state.nextServiceSequenceId += 1
            nextQueueOrder += 1
            state.services[service.id] = service
            created.append(service)

            tech.turnPointsTenths += final
            if final > 0 {
                anyPositivePoints = true
            }
        }

        tech.queueState = .busy
        state.technicians[techId] = tech

        if anyPositivePoints {
            handlePositivePointsCredited(to: techId, state: &state)
        }

        return created
    }

    // MARK: - Finish Active Service

    @discardableResult
    public static func finishActiveService(
        for techId: String,
        nowMs: Int64,
        state: inout ShiftState
    ) throws -> QueueServiceItem {
        guard let tech = state.technicians[techId], tech.isClockedIn else {
            throw QueueEngineError.technicianNotClockedIn
        }
        guard var active = activeService(for: techId, in: state) else {
            throw QueueEngineError.serviceNotFound
        }

        active.status = .finished
        active.finishedAtMs = nowMs
        state.services[active.id] = active

        // Finishing any > 0 pt service earned since becoming late permanently locks is_late_active cleared
        // for all techs holding > 0 pts on it.
        for entry in active.splitLedger where entry.creditedTenths > 0 && entry.earnedWhileLate {
            if var creditedTech = state.technicians[entry.techId] {
                creditedTech.isLateActive = false
                creditedTech.latePermanentlyCleared = true
                state.technicians[entry.techId] = creditedTech
            }
        }

        promoteNextOrIdle(for: tech.id, state: &state)
        return active
    }

    // MARK: - Modify -> Void

    public static func modifyVoid(
        serviceId: String,
        state: inout ShiftState
    ) throws {
        guard var service = state.services[serviceId] else {
            throw QueueEngineError.serviceNotFound
        }
        guard service.status == .active || service.status == .queued else {
            throw QueueEngineError.serviceNotModifiable
        }

        let wasActive = (service.status == .active)
        let holderTechId = service.assignedTechId
        var affectedPositiveTechIds: [String] = []

        // Revert all Split Ledger shares
        for entry in service.splitLedger {
            if entry.creditedTenths > 0 {
                affectedPositiveTechIds.append(entry.techId)
            }
            if var t = state.technicians[entry.techId] {
                t.turnPointsTenths -= entry.creditedTenths
                state.technicians[entry.techId] = t
            }
        }

        service.status = .voided
        state.services[serviceId] = service

        // Evaluate Late Rule reversion for every tech who held > 0 pts on this service
        evaluateLateReversion(for: affectedPositiveTechIds, state: &state)

        if wasActive {
            promoteNextOrIdle(for: holderTechId, state: &state)
        }
    }

    // MARK: - Modify -> Add

    @discardableResult
    public static func modifyAdd(
        to techId: String,
        items: [AssignServiceInput],
        targetClientGroupId: String?,
        nowMs: Int64,
        clientGroupIdGenerator: () -> String = { UUID().uuidString },
        state: inout ShiftState
    ) throws -> [QueueServiceItem] {
        guard !items.isEmpty else {
            throw QueueEngineError.emptyServiceBatch
        }
        guard var tech = state.technicians[techId],
              tech.isClockedIn,
              tech.activeStatus == .active,
              tech.queueState == .idle || tech.queueState == .busy else {
            throw QueueEngineError.technicianNotClockedIn
        }

        let unfinished = unfinishedServices(for: techId, in: state)
        var insertionQueueOrder: Int
        var resolvedGroupId: String?
        var resolvedRootGroupId: String?

        if let targetGroup = targetClientGroupId,
           let lastInGroup = unfinished.filter({ $0.clientGroupId == targetGroup }).max(by: { $0.queueOrder < $1.queueOrder }) {
            // Same Client: insert immediately after that group's services, shifting later queued services up.
            insertionQueueOrder = lastInGroup.queueOrder + 1
            resolvedGroupId = lastInGroup.clientGroupId
            resolvedRootGroupId = lastInGroup.rootClientGroupId

            for var svc in unfinished where svc.queueOrder >= insertionQueueOrder {
                svc.queueOrder += items.count
                state.services[svc.id] = svc
            }
        } else {
            // Separate Clients: append to end of queue_order
            insertionQueueOrder = (unfinished.map(\.queueOrder).max() ?? -1) + 1
        }

        let techWasIdle = (tech.queueState == .idle && unfinished.isEmpty)
        var created: [QueueServiceItem] = []
        var anyPositivePoints = false

        for (index, input) in items.enumerated() {
            let base = input.resolvedBaseTenths
            let final = input.resolvedFinalTenths
            let groupId = resolvedGroupId ?? clientGroupIdGenerator()
            let rootId = resolvedRootGroupId ?? groupId
            let status: AssignmentStatus = (techWasIdle && index == 0) ? .active : .queued
            let earnedWhileLate = (tech.lateSinceMs != nil && !tech.latePermanentlyCleared && final > 0)

            let service = QueueServiceItem(
                id: input.id,
                shiftSessionId: state.shiftSessionId,
                assignedTechId: techId,
                clientGroupId: groupId,
                rootClientGroupId: rootId,
                serviceName: input.serviceName,
                priceCents: input.priceCents,
                stationType: input.stationType,
                baseTenths: base,
                reductionPct: input.isAppointment ? input.reductionPct : 0,
                finalTenths: final,
                isAppointment: input.isAppointment,
                status: status,
                queueOrder: insertionQueueOrder + index,
                createdAtMs: nowMs,
                serviceSequenceId: state.nextServiceSequenceId,
                finishedAtMs: nil,
                splitLedger: [
                    SplitLedgerEntry(
                        techId: techId,
                        creditedTenths: final,
                        earnedWhileLate: earnedWhileLate
                    )
                ]
            )
            state.nextServiceSequenceId += 1
            state.services[service.id] = service
            created.append(service)

            tech.turnPointsTenths += final
            if final > 0 {
                anyPositivePoints = true
            }
        }

        tech.queueState = .busy
        state.technicians[techId] = tech

        if anyPositivePoints {
            handlePositivePointsCredited(to: techId, state: &state)
        }

        return created
    }

    // MARK: - Modify -> Replace (1-for-1)

    @discardableResult
    public static func modifyReplace(
        serviceId: String,
        replacement: AssignServiceInput,
        state: inout ShiftState
    ) throws -> QueueServiceItem {
        guard var service = state.services[serviceId] else {
            throw QueueEngineError.serviceNotFound
        }
        guard service.status == .active || service.status == .queued else {
            throw QueueEngineError.serviceNotModifiable
        }

        let currentHolderId = service.assignedTechId
        var priorPositiveTechIds: [String] = []

        // 1. Revert all prior Split Ledger shares
        for entry in service.splitLedger {
            if entry.creditedTenths > 0 {
                priorPositiveTechIds.append(entry.techId)
            }
            if var t = state.technicians[entry.techId] {
                t.turnPointsTenths -= entry.creditedTenths
                state.technicians[entry.techId] = t
            }
        }

        // Clear prior split ledger on the service before evaluating late reversion
        service.splitLedger = []
        state.services[serviceId] = service

        // 2. Evaluate Late Rule reversion PRIOR to crediting replacement pts (per Section 4)
        evaluateLateReversion(for: priorPositiveTechIds, state: &state)

        // 3. Apply replacement preserving queue_order, client_group_id, root_client_group_id, createdAtMs, serviceSequenceId, status
        let newBase = replacement.resolvedBaseTenths
        let newFinal = replacement.resolvedFinalTenths
        guard let holderTech = state.technicians[currentHolderId] else {
            throw QueueEngineError.technicianNotFound
        }
        let earnedWhileLate = (holderTech.lateSinceMs != nil && !holderTech.latePermanentlyCleared && newFinal > 0)

        service.serviceName = replacement.serviceName
        service.priceCents = replacement.priceCents
        service.stationType = replacement.stationType
        service.baseTenths = newBase
        service.reductionPct = replacement.isAppointment ? replacement.reductionPct : 0
        service.finalTenths = newFinal
        service.isAppointment = replacement.isAppointment
        service.splitLedger = [
            SplitLedgerEntry(
                techId: currentHolderId,
                creditedTenths: newFinal,
                earnedWhileLate: earnedWhileLate
            )
        ]
        state.services[serviceId] = service

        if var holder = state.technicians[currentHolderId] {
            holder.turnPointsTenths += newFinal
            state.technicians[currentHolderId] = holder
        }

        if newFinal > 0 {
            handlePositivePointsCredited(to: currentHolderId, state: &state)
        }

        return service
    }

    // MARK: - Transfer Services (with Split Ledger Merging & Client Group Detachment)

    public static func transferServices(
        serviceIds: [String],
        from sourceTechId: String,
        to recipientTechId: String,
        keptTenthsByServiceId: [String: Int] = [:],
        clientGroupIdGenerator: () -> String = { UUID().uuidString },
        state: inout ShiftState
    ) throws {
        guard !serviceIds.isEmpty else {
            throw QueueEngineError.emptyServiceBatch
        }
        guard sourceTechId != recipientTechId,
              let sourceTech = state.technicians[sourceTechId],
              let recipientTech = state.technicians[recipientTechId],
              sourceTech.isClockedIn,
              recipientTech.isClockedIn,
              recipientTech.activeStatus == .active,
              recipientTech.queueState == .idle || recipientTech.queueState == .busy else {
            throw QueueEngineError.invalidTransferTarget
        }

        let selectedSet = Set(serviceIds)
        let sourceUnfinished = unfinishedServices(for: sourceTechId, in: state)
        let toTransfer = sourceUnfinished.filter { selectedSet.contains($0.id) }
        guard toTransfer.count == selectedSet.count else {
            throw QueueEngineError.serviceNotModifiable
        }

        // Pre-validate all split amounts BEFORE mutating state so any error leaves `state` completely untouched.
        for origSvc in toTransfer {
            let sourceHeld = origSvc.heldTenths(for: sourceTechId)
            let kept = keptTenthsByServiceId[origSvc.id] ?? 0
            guard kept >= 0 && kept <= sourceHeld else {
                throw QueueEngineError.invalidSplitAmount
            }
        }

        // Mutate a local copy and commit atomically on success.
        var working = state

        // Determine Client Group Detachment:
        // Assign a new client_group_id per split group ONLY when >= 1 sibling of that client_group_id stays with source.
        let stayingGroups = Set(sourceUnfinished.filter { !selectedSet.contains($0.id) }.map { $0.clientGroupId })
        var detachedGroupMap: [String: String] = [:]
        for svc in toTransfer where stayingGroups.contains(svc.clientGroupId) {
            if detachedGroupMap[svc.clientGroupId] == nil {
                detachedGroupMap[svc.clientGroupId] = clientGroupIdGenerator()
            }
        }

        let recipientUnfinished = unfinishedServices(for: recipientTechId, in: working)
        let recipientWasIdle = (recipientTech.queueState == .idle && recipientUnfinished.isEmpty)
        var nextRecipientOrder = (recipientUnfinished.map(\.queueOrder).max() ?? -1) + 1
        var movedActiveFromSource = false
        var recipientReceivedPositive = false
        var sourceDroppedToZeroOnPositiveService = false

        for (index, origSvc) in toTransfer.enumerated() {
            var svc = origSvc
            if svc.status == .active {
                movedActiveFromSource = true
            }

            let sourceHeld = svc.heldTenths(for: sourceTechId)
            let kept = keptTenthsByServiceId[svc.id] ?? 0 // default full transfer (keeps 0)
            let transferred = sourceHeld - kept

            // Update Split Ledger (merging by tech_id across chained/cyclic transfers)
            if transferred > 0 {
                recipientReceivedPositive = true
                if kept == 0 {
                    sourceDroppedToZeroOnPositiveService = true
                }

                // Update source entry
                if let srcIdx = svc.splitLedger.firstIndex(where: { $0.techId == sourceTechId }) {
                    if kept == 0 {
                        svc.splitLedger.remove(at: srcIdx)
                    } else {
                        svc.splitLedger[srcIdx].creditedTenths = kept
                    }
                }

                // Merge into recipient entry
                guard let currentRecipient = working.technicians[recipientTechId] else {
                    throw QueueEngineError.invalidTransferTarget
                }
                let recipientEarnedWhileLate = (currentRecipient.lateSinceMs != nil && !currentRecipient.latePermanentlyCleared)
                if let recIdx = svc.splitLedger.firstIndex(where: { $0.techId == recipientTechId }) {
                    svc.splitLedger[recIdx].creditedTenths += transferred
                    if recipientEarnedWhileLate {
                        svc.splitLedger[recIdx].earnedWhileLate = true
                    }
                } else {
                    svc.splitLedger.append(
                        SplitLedgerEntry(
                            techId: recipientTechId,
                            creditedTenths: transferred,
                            earnedWhileLate: recipientEarnedWhileLate
                        )
                    )
                }

                // Adjust TURN points
                if var src = working.technicians[sourceTechId] {
                    src.turnPointsTenths -= transferred
                    working.technicians[sourceTechId] = src
                }
                if var rec = working.technicians[recipientTechId] {
                    rec.turnPointsTenths += transferred
                    working.technicians[recipientTechId] = rec
                }
            } else if sourceHeld == 0 && svc.finalTenths == 0 {
                // 0-pt service moves holder entry cleanly
                svc.splitLedger = [SplitLedgerEntry(techId: recipientTechId, creditedTenths: 0, earnedWhileLate: false)]
            }

            // Reassign holder, client_group_id (if detached), status, and queue_order
            svc.assignedTechId = recipientTechId
            if let detachedId = detachedGroupMap[svc.clientGroupId] {
                svc.clientGroupId = detachedId
            }
            svc.status = (recipientWasIdle && index == 0) ? .active : .queued
            svc.queueOrder = nextRecipientOrder
            nextRecipientOrder += 1
            working.services[svc.id] = svc
        }

        if var rec = working.technicians[recipientTechId] {
            rec.queueState = .busy
            working.technicians[recipientTechId] = rec
        }

        if movedActiveFromSource {
            promoteNextOrIdle(for: sourceTechId, state: &working)
        } else if unfinishedServices(for: sourceTechId, in: working).isEmpty {
            if var src = working.technicians[sourceTechId] {
                src.queueState = .idle
                working.technicians[sourceTechId] = src
            }
        }

        // Late Rule order on Transfer (Section 4):
        // 1) Satisfy recipient Early Blocker obligations & tentatively clear recipient first.
        if recipientReceivedPositive {
            handlePositivePointsCredited(to: recipientTechId, state: &working)
        }
        // 2) Evaluate source Late Rule reversion AFTER recipient blocker satisfaction.
        if sourceDroppedToZeroOnPositiveService {
            evaluateLateReversion(for: [sourceTechId], state: &working)
        }

        state = working
    }

    // MARK: - Break / Return & Soft-Delete

    public static func goOnBreak(
        techId: String,
        remark: BreakRemark,
        nowMs: Int64,
        state: inout ShiftState
    ) throws {
        guard var tech = state.technicians[techId], tech.isClockedIn else {
            throw QueueEngineError.technicianNotClockedIn
        }
        guard tech.queueState == .idle && unfinishedServices(for: techId, in: state).isEmpty else {
            throw QueueEngineError.technicianNotIdle
        }

        tech.queueState = .onBreak
        tech.breakStartedAtMs = nowMs
        tech.breakRemark = remark
        // Preserves clockInTimeMs, sequenceId, turnPointsTenths, and isLateActive
        state.technicians[techId] = tech

        // Going on Break / Done for the Day satisfies Early Blocker obligations for latecomers.
        satisfyEarlyBlocker(blockerTechId: techId, state: &state)
    }

    public static func returnFromBreak(
        techId: String,
        state: inout ShiftState
    ) throws {
        guard var tech = state.technicians[techId], tech.isClockedIn else {
            throw QueueEngineError.technicianNotClockedIn
        }
        guard tech.queueState == .onBreak else {
            throw QueueEngineError.technicianNotOnBreak
        }

        tech.queueState = .idle
        tech.breakStartedAtMs = nil
        tech.breakRemark = nil
        // Preserves clockInTimeMs, sequenceId, and isLateActive without re-evaluating Late Rule
        state.technicians[techId] = tech
    }

    public static func softDeleteTechnician(
        techId: String,
        state: inout ShiftState
    ) throws {
        guard var tech = state.technicians[techId] else {
            throw QueueEngineError.technicianNotFound
        }
        guard unfinishedServices(for: techId, in: state).isEmpty else {
            throw QueueEngineError.technicianHasActiveOrQueuedServices
        }

        let wasClockedIn = tech.isClockedIn
        tech.activeStatus = .deleted
        tech.isClockedIn = false
        tech.queueState = .idle
        tech.isLateActive = false
        state.technicians[techId] = tech

        if wasClockedIn {
            satisfyEarlyBlocker(blockerTechId: techId, state: &state)
        }
    }

    // MARK: - Mid-Day Late Rule Toggle

    public static func setLateRuleEnabled(_ enabled: Bool, state: inout ShiftState) {
        state.lateRule.enabled = enabled
        if !enabled {
            // Disabling Late Rule mid-day immediately clears all active is_late_active flags & tracking.
            for (id, var tech) in state.technicians {
                tech.isLateActive = false
                tech.latePermanentlyCleared = false
                tech.lateSinceMs = nil
                tech.earlyBlockerIds = []
                tech.satisfiedBlockerIds = []
                state.technicians[id] = tech
            }
        }
    }

    // MARK: - Internal Helpers

    public static func unfinishedServices(for techId: String, in state: ShiftState) -> [QueueServiceItem] {
        state.services.values
            .filter {
                $0.shiftSessionId == state.shiftSessionId &&
                $0.assignedTechId == techId &&
                ($0.status == .active || $0.status == .queued)
            }
            .sorted { $0.queueOrder < $1.queueOrder }
    }

    public static func activeService(for techId: String, in state: ShiftState) -> QueueServiceItem? {
        state.services.values.first {
            $0.shiftSessionId == state.shiftSessionId &&
            $0.assignedTechId == techId &&
            $0.status == .active
        }
    }

    private static func promoteNextOrIdle(for techId: String, state: inout ShiftState) {
        let queued = state.services.values
            .filter {
                $0.shiftSessionId == state.shiftSessionId &&
                $0.assignedTechId == techId &&
                $0.status == .queued
            }
            .sorted { $0.queueOrder < $1.queueOrder }

        if var next = queued.first {
            next.status = .active
            state.services[next.id] = next
            if var tech = state.technicians[techId] {
                tech.queueState = .busy
                state.technicians[techId] = tech
            }
        } else {
            if var tech = state.technicians[techId] {
                tech.queueState = .idle
                state.technicians[techId] = tech
            }
        }
    }

    private static func handlePositivePointsCredited(to techId: String, state: inout ShiftState) {
        // 1. Satisfy Early Blocker obligations where `techId` was snapshotted
        satisfyEarlyBlocker(blockerTechId: techId, state: &state)

        // 2. Tentatively clear `techId.isLateActive` if they were late
        if var tech = state.technicians[techId], tech.isLateActive {
            tech.isLateActive = false
            state.technicians[techId] = tech
        }
    }

    private static func satisfyEarlyBlocker(blockerTechId: String, state: inout ShiftState) {
        for (id, var tech) in state.technicians {
            guard tech.earlyBlockerIds.contains(blockerTechId) else { continue }
            tech.satisfiedBlockerIds.insert(blockerTechId)
            if !tech.hasUnsatisfiedEarlyBlockers {
                // Permanently clears even if late tech is currently On Break
                tech.isLateActive = false
                tech.latePermanentlyCleared = true
            }
            state.technicians[id] = tech
        }
    }

    private static func evaluateLateReversion(for techIds: [String], state: inout ShiftState) {
        let uniqueIds = Set(techIds)
        for techId in uniqueIds {
            guard var tech = state.technicians[techId],
                  tech.lateSinceMs != nil,
                  !tech.latePermanentlyCleared,
                  tech.hasUnsatisfiedEarlyBlockers else {
                continue
            }

            // Check if tech still has ANY remaining > 0 effective pt Split Ledger share
            // earned since becoming late on any active/queued/finished service in this shift.
            let hasRemainingLateShare = state.services.values.contains { svc in
                svc.shiftSessionId == state.shiftSessionId &&
                (svc.status == .active || svc.status == .queued || svc.status == .finished) &&
                svc.splitLedger.contains { entry in
                    entry.techId == techId && entry.creditedTenths > 0 && entry.earnedWhileLate
                }
            }

            if !hasRemainingLateShare {
                tech.isLateActive = true
                state.technicians[techId] = tech
            }
        }
    }
}

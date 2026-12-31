import XCTest
@testable import FairQApp

final class QueueEngineTests: XCTestCase {
    private struct QueueVectorsFile: Decodable {
        struct MathVector: Decodable {
            let label: String
            let priceCents: Int
            let customBaseTenths: Int?
            let reductionPct: Int
            let isAppointment: Bool
            let expectedBaseTenths: Int
            let expectedFinalTenths: Int
            let expectedFormatted: String

            enum CodingKeys: String, CodingKey {
                case label
                case priceCents = "price_cents"
                case customBaseTenths = "custom_base_tenths"
                case reductionPct = "reduction_pct"
                case isAppointment = "is_appointment"
                case expectedBaseTenths = "expected_base_tenths"
                case expectedFinalTenths = "expected_final_tenths"
                case expectedFormatted = "expected_formatted"
            }
        }

        struct RosterVector: Decodable {
            struct TechSpec: Decodable {
                let id: String
                let queueState: String
                let isLateActive: Bool
                let turnPointsTenths: Int
                let clockInTimeMs: Int64
                let sequenceId: Int
                let breakStartedAtMs: Int64?

                enum CodingKeys: String, CodingKey {
                    case id
                    case queueState = "queue_state"
                    case isLateActive = "is_late_active"
                    case turnPointsTenths = "turn_points_tenths"
                    case clockInTimeMs = "clock_in_time_ms"
                    case sequenceId = "sequence_id"
                    case breakStartedAtMs = "break_started_at_ms"
                }
            }

            let technicians: [TechSpec]
            let expectedIdleIds: [String]
            let expectedBusyIds: [String]
            let expectedOnBreakIds: [String]
            let expectedUpNextId: String?

            enum CodingKeys: String, CodingKey {
                case technicians
                case expectedIdleIds = "expected_idle_ids"
                case expectedBusyIds = "expected_busy_ids"
                case expectedOnBreakIds = "expected_on_break_ids"
                case expectedUpNextId = "expected_up_next_id"
            }
        }

        let version: Int
        let mathVectors: [MathVector]
        let rosterSortingVector: RosterVector

        enum CodingKeys: String, CodingKey {
            case version
            case mathVectors = "math_vectors"
            case rosterSortingVector = "roster_sorting_vector"
        }
    }

    private func loadQueueVectors() throws -> QueueVectorsFile {
        let bundle = Bundle(for: QueueEngineTests.self)
        let url = bundle.url(forResource: "queue_vectors", withExtension: "json", subdirectory: "test_vectors/queue")
            ?? bundle.url(forResource: "queue_vectors", withExtension: "json")
        let resolved = try XCTUnwrap(url, "queue_vectors.json not found in test bundle")
        let data = try Data(contentsOf: resolved)
        return try JSONDecoder().decode(QueueVectorsFile.self, from: data)
    }

    private func makeOpenState(lateRuleEnabled: Bool = true, graceMinutes: Int = 30) -> ShiftState {
        var hours: [Int: SalonDayHours] = [:]
        for day in 1...7 {
            hours[day] = SalonDayHours(dayOfWeek: day, isOpen: true, openMinutes: 540, closeMinutes: 1140) // 09:00-19:00
        }
        return ShiftState(
            shiftSessionId: "shift-1",
            shiftDate: "2026-12-16",
            lastResetDate: "2026-12-16",
            lastUnlockedDate: "2026-12-16",
            lateRule: LateRuleConfig(enabled: lateRuleEnabled, graceMinutes: graceMinutes),
            hoursByDay: hours,
            technicians: [
                "early1": QueuedTechnician(id: "early1", displayName: "Early 1"),
                "early2": QueuedTechnician(id: "early2", displayName: "Early 2"),
                "late1": QueuedTechnician(id: "late1", displayName: "Late 1"),
                "late2": QueuedTechnician(id: "late2", displayName: "Late 2"),
                "paused1": QueuedTechnician(id: "paused1", displayName: "Paused 1", activeStatus: .pausedDowngrade)
            ]
        )
    }

    // MARK: - Golden Vectors: Math & Roster Sorting

    func testGoldenQueueMathAndRosterSortingVectors() throws {
        let vectors = try loadQueueVectors()

        for v in vectors.mathVectors {
            let input = AssignServiceInput(
                serviceName: v.label,
                priceCents: v.priceCents,
                customBaseTenths: v.customBaseTenths,
                reductionPct: v.reductionPct,
                isAppointment: v.isAppointment
            )
            XCTAssertEqual(input.resolvedBaseTenths, v.expectedBaseTenths, "baseTenths mismatch for \(v.label)")
            XCTAssertEqual(input.resolvedFinalTenths, v.expectedFinalTenths, "finalTenths mismatch for \(v.label)")
            XCTAssertEqual(QueueMath.formatTenths(input.resolvedFinalTenths), v.expectedFormatted, "format mismatch for \(v.label)")
        }

        var state = ShiftState()
        for t in vectors.rosterSortingVector.technicians {
            state.technicians[t.id] = QueuedTechnician(
                id: t.id,
                displayName: t.id,
                activeStatus: .active,
                isClockedIn: true,
                queueState: TechnicianQueueState(rawValue: t.queueState)!,
                turnPointsTenths: t.turnPointsTenths,
                clockInTimeMs: t.clockInTimeMs,
                sequenceId: t.sequenceId,
                breakStartedAtMs: t.breakStartedAtMs,
                isLateActive: t.isLateActive
            )
        }

        let snapshot = FairTurnQueueEngine.rosterSnapshot(from: state)
        XCTAssertEqual(snapshot.idle.map(\.id), vectors.rosterSortingVector.expectedIdleIds)
        XCTAssertEqual(snapshot.busy.map(\.id), vectors.rosterSortingVector.expectedBusyIds)
        XCTAssertEqual(snapshot.onBreak.map(\.id), vectors.rosterSortingVector.expectedOnBreakIds)
        XCTAssertEqual(snapshot.upNextTechId, vectors.rosterSortingVector.expectedUpNextId)
    }

    // MARK: - Eligibility & 0-Point Service Preservation

    func testClockInEligibilityAndZeroPointServicePreservesPriority() throws {
        var state = makeOpenState(lateRuleEnabled: false)

        // paused_downgrade cannot clock in
        XCTAssertThrowsError(
            try FairTurnQueueEngine.clockIn(techId: "paused1", dayOfWeek: 3, localMinutesSinceMidnight: 540, nowMs: 1000, state: &state)
        ) { error in
            XCTAssertEqual(error as? QueueEngineError, .technicianNotEligibleToClockIn)
        }

        try FairTurnQueueEngine.clockIn(techId: "early1", dayOfWeek: 3, localMinutesSinceMidnight: 540, nowMs: 1000, state: &state)
        try FairTurnQueueEngine.clockIn(techId: "early2", dayOfWeek: 3, localMinutesSinceMidnight: 545, nowMs: 2000, state: &state)
        XCTAssertEqual(FairTurnQueueEngine.rosterSnapshot(from: state).upNextTechId, "early1")

        // Assign 0-pt service to early1 -> becomes Busy, then Finish -> returns to #1 ahead of early2!
        try FairTurnQueueEngine.assignServices(
            to: "early1",
            items: [AssignServiceInput(id: "svc-zero", serviceName: "Polish Fix", priceCents: 0)],
            sameClient: true,
            nowMs: 3000,
            state: &state
        )
        XCTAssertEqual(state.technicians["early1"]?.queueState, .busy)
        XCTAssertEqual(state.technicians["early1"]?.turnPointsTenths, 0)

        try FairTurnQueueEngine.finishActiveService(for: "early1", nowMs: 4000, state: &state)
        XCTAssertEqual(state.technicians["early1"]?.queueState, .idle)
        XCTAssertEqual(FairTurnQueueEngine.rosterSnapshot(from: state).idle.map(\.id), ["early1", "early2"])
    }

    // MARK: - Late Rule: Trigger, Cutoff, Closed Day, Early Blocker Satisfaction, Break Preservation

    func testLateRuleTriggerCutoffAndEarlyBlockerSatisfaction() throws {
        var state = makeOpenState(lateRuleEnabled: true, graceMinutes: 30) // open 540, cutoff 570

        // Early1 clocks in at exact cutoff (570) -> NOT late (must be strictly > cutoff)
        try FairTurnQueueEngine.clockIn(techId: "early1", dayOfWeek: 3, localMinutesSinceMidnight: 570, nowMs: 1000, state: &state)
        XCTAssertEqual(state.technicians["early1"]?.isLateActive, false)

        // Late1 clocks in at 571 -> LATE, snapshots early1 as Early Blocker
        try FairTurnQueueEngine.clockIn(techId: "late1", dayOfWeek: 3, localMinutesSinceMidnight: 571, nowMs: 2000, state: &state)
        XCTAssertEqual(state.technicians["late1"]?.isLateActive, true)
        XCTAssertEqual(state.technicians["late1"]?.earlyBlockerIds, ["early1"])

        // Late2 clocks in at 575 -> snapshots ONLY early1 (active late1 does NOT block later arrivals)
        try FairTurnQueueEngine.clockIn(techId: "late2", dayOfWeek: 3, localMinutesSinceMidnight: 575, nowMs: 3000, state: &state)
        XCTAssertEqual(state.technicians["late2"]?.isLateActive, true)
        XCTAssertEqual(state.technicians["late2"]?.earlyBlockerIds, ["early1"])

        // Late1 goes on Break -> preserves isLateActive
        try FairTurnQueueEngine.goOnBreak(techId: "late1", remark: .onBreak, nowMs: 4000, state: &state)
        XCTAssertEqual(state.technicians["late1"]?.isLateActive, true)

        // Early1 gets a 0.0 pt service -> NEVER satisfies blockers
        try FairTurnQueueEngine.assignServices(
            to: "early1",
            items: [AssignServiceInput(id: "s0", serviceName: "Free Fix", priceCents: 0)],
            sameClient: true,
            nowMs: 4500,
            state: &state
        )
        XCTAssertEqual(state.technicians["late1"]?.isLateActive, true)
        XCTAssertEqual(state.technicians["late2"]?.isLateActive, true)

        // Early1 gets a > 0 pt service -> satisfies early1 -> clears BOTH late1 (even mid-break!) and late2 permanently
        try FairTurnQueueEngine.assignServices(
            to: "early1",
            items: [AssignServiceInput(id: "s1", serviceName: "Manicure", priceCents: 3000)],
            sameClient: true,
            nowMs: 5000,
            state: &state
        )
        XCTAssertEqual(state.technicians["late1"]?.isLateActive, false)
        XCTAssertEqual(state.technicians["late1"]?.latePermanentlyCleared, true)
        XCTAssertEqual(state.technicians["late2"]?.isLateActive, false)
        XCTAssertEqual(state.technicians["late2"]?.latePermanentlyCleared, true)

        // Late1 returns from Break -> does NOT re-trigger Late Rule
        try FairTurnQueueEngine.returnFromBreak(techId: "late1", state: &state)
        XCTAssertEqual(state.technicians["late1"]?.isLateActive, false)
    }

    func testLateRuleReversionOnVoidReplaceTransferAndFinishPermanence() throws {
        var state = makeOpenState(lateRuleEnabled: true, graceMinutes: 30)
        try FairTurnQueueEngine.clockIn(techId: "early1", dayOfWeek: 3, localMinutesSinceMidnight: 540, nowMs: 1000, state: &state)
        try FairTurnQueueEngine.clockIn(techId: "late1", dayOfWeek: 3, localMinutesSinceMidnight: 600, nowMs: 2000, state: &state)
        try FairTurnQueueEngine.clockIn(techId: "late2", dayOfWeek: 3, localMinutesSinceMidnight: 605, nowMs: 2500, state: &state)

        // 1. Late1 receives > 0 service -> tentatively clears isLateActive
        try FairTurnQueueEngine.assignServices(
            to: "late1",
            items: [AssignServiceInput(id: "svcA", serviceName: "Gel", priceCents: 4500)],
            sameClient: true,
            nowMs: 3000,
            state: &state
        )
        XCTAssertEqual(state.technicians["late1"]?.isLateActive, false)
        XCTAssertEqual(state.technicians["late1"]?.latePermanentlyCleared, false)

        // Voiding svcA leaves 0 remaining > 0 pt shares earned while late -> restores isLateActive = true!
        try FairTurnQueueEngine.modifyVoid(serviceId: "svcA", state: &state)
        XCTAssertEqual(state.technicians["late1"]?.isLateActive, true)
        XCTAssertEqual(state.technicians["late1"]?.turnPointsTenths, 0)

        // 2. Assign svcB (4.5 pts) -> Replace with 0.0 pt service -> restores isLateActive = true!
        try FairTurnQueueEngine.assignServices(
            to: "late1",
            items: [AssignServiceInput(id: "svcB", serviceName: "Gel", priceCents: 4500)],
            sameClient: true,
            nowMs: 4000,
            state: &state
        )
        XCTAssertEqual(state.technicians["late1"]?.isLateActive, false)
        try FairTurnQueueEngine.modifyReplace(
            serviceId: "svcB",
            replacement: AssignServiceInput(id: "svcB-rep", serviceName: "Free Fix", priceCents: 0),
            state: &state
        )
        XCTAssertEqual(state.technicians["late1"]?.isLateActive, true)
        try FairTurnQueueEngine.finishActiveService(for: "late1", nowMs: 4500, state: &state)

        // 3. Assign svcC to late1 -> Transfer keeping 0.0 pts to non-blocker late2 -> late1 reverts to late!
        try FairTurnQueueEngine.assignServices(
            to: "late1",
            items: [AssignServiceInput(id: "svcC", serviceName: "Pedi", priceCents: 5000)],
            sameClient: true,
            nowMs: 5000,
            state: &state
        )
        XCTAssertEqual(state.technicians["late1"]?.isLateActive, false)
        try FairTurnQueueEngine.transferServices(
            serviceIds: ["svcC"],
            from: "late1",
            to: "late2",
            keptTenthsByServiceId: ["svcC": 0],
            state: &state
        )
        XCTAssertEqual(state.technicians["late1"]?.isLateActive, true)
        XCTAssertEqual(state.technicians["late2"]?.isLateActive, false) // late2 tentatively cleared

        // 4. Transfer svcC from late2 keeping 0.0 pts to Early Blocker early1 ->
        //    early1 satisfies late2's blocker FIRST -> late2 permanently cleared (does NOT revert!)
        try FairTurnQueueEngine.transferServices(
            serviceIds: ["svcC"],
            from: "late2",
            to: "early1",
            keptTenthsByServiceId: ["svcC": 0],
            state: &state
        )
        XCTAssertEqual(state.technicians["late2"]?.isLateActive, false)
        XCTAssertEqual(state.technicians["late2"]?.latePermanentlyCleared, true)
        XCTAssertEqual(state.technicians["late1"]?.isLateActive, false)
        XCTAssertEqual(state.technicians["late1"]?.latePermanentlyCleared, true)
    }

    func testFinishLocksLateClearedPermanentlyAndMidDayDisableClearsAll() throws {
        var state = makeOpenState(lateRuleEnabled: true, graceMinutes: 30)
        try FairTurnQueueEngine.clockIn(techId: "early1", dayOfWeek: 3, localMinutesSinceMidnight: 540, nowMs: 1000, state: &state)
        try FairTurnQueueEngine.clockIn(techId: "late1", dayOfWeek: 3, localMinutesSinceMidnight: 600, nowMs: 2000, state: &state)
        try FairTurnQueueEngine.clockIn(techId: "late2", dayOfWeek: 3, localMinutesSinceMidnight: 605, nowMs: 2100, state: &state)

        // Late1 finishes a > 0 pt service -> permanently locked cleared even though early1 is still unsatisfied
        try FairTurnQueueEngine.assignServices(
            to: "late1",
            items: [AssignServiceInput(id: "s1", serviceName: "Acrylic", priceCents: 6000)],
            sameClient: true,
            nowMs: 3000,
            state: &state
        )
        try FairTurnQueueEngine.finishActiveService(for: "late1", nowMs: 4000, state: &state)
        XCTAssertEqual(state.technicians["late1"]?.isLateActive, false)
        XCTAssertEqual(state.technicians["late1"]?.latePermanentlyCleared, true)
        XCTAssertEqual(state.technicians["late2"]?.isLateActive, true)

        // Mid-day Late Rule disable clears late2 immediately
        FairTurnQueueEngine.setLateRuleEnabled(false, state: &state)
        XCTAssertEqual(state.technicians["late2"]?.isLateActive, false)
        XCTAssertTrue(state.technicians["late2"]?.earlyBlockerIds.isEmpty ?? false)
    }

    // MARK: - Split Ledger Merging, Client Group Detachment & Waiting Area Invariant

    func testChainedSplitTransferMergesLedgerAndDetachesClientGroup() throws {
        var state = makeOpenState(lateRuleEnabled: false)
        try FairTurnQueueEngine.clockIn(techId: "early1", dayOfWeek: 3, localMinutesSinceMidnight: 540, nowMs: 1000, state: &state)
        try FairTurnQueueEngine.clockIn(techId: "early2", dayOfWeek: 3, localMinutesSinceMidnight: 541, nowMs: 1100, state: &state)

        // Assign 2 Same-Client services to early1
        var groupCounter = 0
        let genGroup = { () -> String in
            groupCounter += 1
            return "grp-\(groupCounter)"
        }
        let assigned = try FairTurnQueueEngine.assignServices(
            to: "early1",
            items: [
                AssignServiceInput(id: "s1", serviceName: "Mani", priceCents: 5000),
                AssignServiceInput(id: "s2", serviceName: "Pedi", priceCents: 5000)
            ],
            sameClient: true,
            nowMs: 2000,
            clientGroupIdGenerator: genGroup,
            state: &state
        )
        XCTAssertEqual(assigned[0].clientGroupId, "grp-1")
        XCTAssertEqual(assigned[1].clientGroupId, "grp-1")
        XCTAssertEqual(assigned[0].rootClientGroupId, "grp-1")

        // Transfer ONLY s2 to early2 keeping 20 tenths (early2 gets 30 tenths) -> detaches client_group_id, preserves root_client_group_id
        try FairTurnQueueEngine.transferServices(
            serviceIds: ["s2"],
            from: "early1",
            to: "early2",
            keptTenthsByServiceId: ["s2": 20],
            clientGroupIdGenerator: genGroup,
            state: &state
        )
        let s2AfterFirst = try XCTUnwrap(state.services["s2"])
        XCTAssertEqual(s2AfterFirst.clientGroupId, "grp-2")
        XCTAssertEqual(s2AfterFirst.rootClientGroupId, "grp-1")
        XCTAssertEqual(state.technicians["early1"]?.turnPointsTenths, 70) // 50 (s1) + 20 (s2)
        XCTAssertEqual(state.technicians["early2"]?.turnPointsTenths, 30)

        // Cyclic transfer: early2 transfers s2 BACK to early1 keeping 10 tenths (early1 gets +20 -> merges to 40 in single ledger row!)
        try FairTurnQueueEngine.transferServices(
            serviceIds: ["s2"],
            from: "early2",
            to: "early1",
            keptTenthsByServiceId: ["s2": 10],
            clientGroupIdGenerator: genGroup,
            state: &state
        )
        let s2AfterCyclic = try XCTUnwrap(state.services["s2"])
        XCTAssertEqual(s2AfterCyclic.splitLedger.count, 2)
        XCTAssertEqual(s2AfterCyclic.heldTenths(for: "early1"), 40)
        XCTAssertEqual(s2AfterCyclic.heldTenths(for: "early2"), 10)
        XCTAssertEqual(state.technicians["early1"]?.turnPointsTenths, 90)
        XCTAssertEqual(state.technicians["early2"]?.turnPointsTenths, 10)
    }

    // MARK: - Midnight Auto-Reset, Backward Clock Tampering & Timezone Change Guard

    func testMidnightAutoResetAndBackwardClockTamperingGuard() throws {
        var state = makeOpenState(lateRuleEnabled: true, graceMinutes: 30)
        try FairTurnQueueEngine.clockIn(techId: "early1", dayOfWeek: 3, localMinutesSinceMidnight: 540, nowMs: 1000, state: &state)
        try FairTurnQueueEngine.clockIn(techId: "late1", dayOfWeek: 3, localMinutesSinceMidnight: 600, nowMs: 2000, state: &state)
        try FairTurnQueueEngine.assignServices(
            to: "early1",
            items: [AssignServiceInput(id: "s1", serviceName: "Mani", priceCents: 4000)],
            sameClient: true,
            nowMs: 3000,
            state: &state
        )

        // 1. Backward clock tampering (today < last_reset_date): skips reset, preserves queue, flags mismatch
        let tampered = MidnightResetEngine.evaluateDateCheck(
            todayLocalDate: "2026-12-15",
            newShiftSessionId: "shift-bad",
            nowMs: 4000,
            state: &state
        )
        XCTAssertEqual(tampered, .backwardClockTamperingDetected)
        XCTAssertTrue(state.clockTamperingDetected)
        XCTAssertEqual(state.shiftSessionId, "shift-1")
        XCTAssertEqual(state.services["s1"]?.status, .active)

        // 2. Forward date (today > last_reset_date): auto-closes unfinished services, opens fresh shift, clears late state
        let reset = MidnightResetEngine.evaluateDateCheck(
            todayLocalDate: "2026-12-17",
            newShiftSessionId: "shift-2",
            nowMs: 5000,
            state: &state
        )
        XCTAssertEqual(
            reset,
            .resetExecuted(closedShiftSessionId: "shift-1", newShiftSessionId: "shift-2", autoClosedServiceCount: 1)
        )
        XCTAssertFalse(state.clockTamperingDetected)
        XCTAssertEqual(state.shiftSessionId, "shift-2")
        XCTAssertEqual(state.lastResetDate, "2026-12-17")
        XCTAssertEqual(state.services["s1"]?.status, .autoClosed)
        XCTAssertEqual(state.services["s1"]?.heldTenths(for: "early1"), 40) // History preserved
        XCTAssertEqual(state.technicians["early1"]?.isClockedIn, false)
        XCTAssertEqual(state.technicians["early1"]?.turnPointsTenths, 0)
        XCTAssertEqual(state.technicians["late1"]?.isLateActive, false)
        XCTAssertTrue(state.technicians["late1"]?.earlyBlockerIds.isEmpty ?? false)
    }

    func testTimezoneChangeGuardPreservesShiftAndHandlesUnlockAnchor() {
        // Case A: Already unlocked today -> re-anchors both lastResetDate and lastUnlockedDate
        var stateA = makeOpenState()
        stateA.lastResetDate = "2026-12-16"
        stateA.lastUnlockedDate = "2026-12-16"

        let outA = MidnightResetEngine.applyTimezoneChangeGuard(
            preChangeTodayLocalDate: "2026-12-16",
            postChangeTodayLocalDate: "2026-12-15",
            nowMs: 10_000,
            state: &stateA
        )
        XCTAssertFalse(outA.ranPreChangeMidnightReset)
        XCTAssertEqual(outA.preservedShiftSessionId, "shift-1")
        XCTAssertEqual(outA.reanchoredLastResetDate, "2026-12-15")
        XCTAssertEqual(outA.updatedLastUnlockedDate, "2026-12-15")
        XCTAssertFalse(outA.clockTamperingActive)

        // Case B: Midnight passed before timezone edit (Daily Lock engaged across midnight) ->
        //         runs Midnight Auto-Reset first, then explicitly clears lastUnlockedDate!
        var stateB = makeOpenState()
        stateB.lastResetDate = "2026-12-16"
        stateB.lastUnlockedDate = "2026-12-16"

        let outB = MidnightResetEngine.applyTimezoneChangeGuard(
            preChangeTodayLocalDate: "2026-12-17",
            postChangeTodayLocalDate: "2026-12-16",
            newShiftSessionIdIfReset: "shift-tz-2",
            nowMs: 20_000,
            state: &stateB
        )
        XCTAssertTrue(outB.ranPreChangeMidnightReset)
        XCTAssertEqual(outB.preservedShiftSessionId, "shift-tz-2")
        XCTAssertEqual(outB.reanchoredLastResetDate, "2026-12-16")
        XCTAssertNil(outB.updatedLastUnlockedDate) // Daily Lock stays engaged!
    }

    func testTransferServicesIsAtomicOnInvalidSplitAmount() throws {
        var state = makeOpenState()
        try FairTurnQueueEngine.clockIn(techId: "early1", dayOfWeek: 3, localMinutesSinceMidnight: 540, nowMs: 1000, state: &state)
        try FairTurnQueueEngine.clockIn(techId: "early2", dayOfWeek: 3, localMinutesSinceMidnight: 541, nowMs: 1100, state: &state)
        try FairTurnQueueEngine.assignServices(
            to: "early1",
            items: [
                AssignServiceInput(id: "svc-1", serviceName: "Mani", priceCents: 2500),
                AssignServiceInput(id: "svc-2", serviceName: "Pedi", priceCents: 3500)
            ],
            sameClient: true,
            nowMs: 2000,
            state: &state
        )

        let before = state
        // svc-1 split valid (10 <= 25), svc-2 split invalid (999 > 35) -> must throw AND leave `state` completely unchanged!
        XCTAssertThrowsError(
            try FairTurnQueueEngine.transferServices(
                serviceIds: ["svc-1", "svc-2"],
                from: "early1",
                to: "early2",
                keptTenthsByServiceId: ["svc-1": 10, "svc-2": 999],
                state: &state
            )
        ) { error in
            XCTAssertEqual(error as? QueueEngineError, .invalidSplitAmount)
        }
        XCTAssertEqual(state, before)
    }

    func testModifyAddRejectsOnBreakTechnician() throws {
        var state = makeOpenState()
        try FairTurnQueueEngine.clockIn(techId: "early1", dayOfWeek: 3, localMinutesSinceMidnight: 540, nowMs: 1000, state: &state)
        try FairTurnQueueEngine.goOnBreak(techId: "early1", remark: .onBreak, nowMs: 2000, state: &state)

        XCTAssertThrowsError(
            try FairTurnQueueEngine.modifyAdd(
                to: "early1",
                items: [AssignServiceInput(serviceName: "Polish Change", priceCents: 1500)],
                targetClientGroupId: nil,
                nowMs: 3000,
                state: &state
            )
        ) { error in
            XCTAssertEqual(error as? QueueEngineError, .technicianNotClockedIn)
        }
        XCTAssertEqual(state.technicians["early1"]?.queueState, .onBreak)
    }
}

import Foundation

public enum MidnightResetOutcome: Equatable, Sendable {
    case noResetNeeded
    case backwardClockTamperingDetected
    case resetExecuted(
        closedShiftSessionId: String,
        newShiftSessionId: String,
        autoClosedServiceCount: Int
    )
}

public struct TimezoneChangeOutcome: Equatable, Sendable {
    public let ranPreChangeMidnightReset: Bool
    public let preservedShiftSessionId: String
    public let reanchoredLastResetDate: String
    public let updatedLastUnlockedDate: String?
    public let clockTamperingActive: Bool
}

/// Offline Midnight Auto-Reset Engine + Backward Clock Tampering Guard + Timezone Change Guard
/// per Section 4 and Section 5D Tab 1.
public enum MidnightResetEngine {

    /// Evaluates `todayLocalDate` (YYYY-MM-DD in salon timezone) against `state.lastResetDate`.
    public static func evaluateDateCheck(
        todayLocalDate: String,
        newShiftSessionId: String = UUID().uuidString,
        nowMs: Int64,
        state: inout ShiftState
    ) -> MidnightResetOutcome {
        if todayLocalDate < state.lastResetDate {
            // Backward Clock Tampering Guard: skip reset, preserve queue state, flag mismatch banner.
            state.clockTamperingDetected = true
            return .backwardClockTamperingDetected
        }

        if todayLocalDate == state.lastResetDate {
            state.clockTamperingDetected = false
            return .noResetNeeded
        }

        // todayLocalDate > state.lastResetDate -> Execute Reset Sequence (Steps 1-2)
        let priorShiftId = state.shiftSessionId
        var autoClosedCount = 0

        // 1) Mark prior unfinished services [Auto-Closed at Midnight] preserving credited pts
        for (id, var svc) in state.services where svc.shiftSessionId == priorShiftId {
            if svc.status == .active || svc.status == .queued {
                svc.status = .autoClosed
                svc.finishedAtMs = nowMs
                state.services[id] = svc
                autoClosedCount += 1
            }
        }

        // 2) Close prior shift_session_id, open fresh shift_session_id with zero lingering late-rule state,
        //    update last_reset_date = today_local_date, reset live queue pts to 0.
        state.shiftSessionId = newShiftSessionId
        state.shiftDate = todayLocalDate
        state.lastResetDate = todayLocalDate
        state.clockTamperingDetected = false

        for (id, var tech) in state.technicians {
            tech.isClockedIn = false
            tech.queueState = .idle
            tech.turnPointsTenths = 0
            tech.clockInTimeMs = nil
            tech.breakStartedAtMs = nil
            tech.breakRemark = nil
            tech.isLateActive = false
            tech.latePermanentlyCleared = false
            tech.lateSinceMs = nil
            tech.earlyBlockerIds = []
            tech.satisfiedBlockerIds = []
            state.technicians[id] = tech
        }

        return .resetExecuted(
            closedShiftSessionId: priorShiftId,
            newShiftSessionId: newShiftSessionId,
            autoClosedServiceCount: autoClosedCount
        )
    }

    /// Section 5D Tab 1 Timezone Change Guard:
    /// 1) If `preChangeTodayLocalDate > lastResetDate`, runs Midnight Auto-Reset first.
    /// 2) Preserves active unclosed `shiftSessionId`.
    /// 3) Re-anchors `lastResetDate = postChangeTodayLocalDate` only if no Backward Clock Tampering
    ///    mismatch was active (`preChangeTodayLocalDate >= lastResetDate`).
    /// 4) Updates `lastUnlockedDate = postChangeTodayLocalDate` only if today was already unlocked
    ///    (`lastUnlockedDate == preChangeTodayLocalDate`); explicitly clears `lastUnlockedDate`
    ///    if Daily Lock was engaged across midnight.
    public static func applyTimezoneChangeGuard(
        preChangeTodayLocalDate: String,
        postChangeTodayLocalDate: String,
        newShiftSessionIdIfReset: String = UUID().uuidString,
        nowMs: Int64,
        state: inout ShiftState
    ) -> TimezoneChangeOutcome {
        var ranReset = false

        if preChangeTodayLocalDate > state.lastResetDate {
            let outcome = evaluateDateCheck(
                todayLocalDate: preChangeTodayLocalDate,
                newShiftSessionId: newShiftSessionIdIfReset,
                nowMs: nowMs,
                state: &state
            )
            if case .resetExecuted = outcome {
                ranReset = true
            }
        }

        let noBackwardTampering = (preChangeTodayLocalDate >= state.lastResetDate)
        if noBackwardTampering {
            state.lastResetDate = postChangeTodayLocalDate
            state.clockTamperingDetected = false
        } else {
            state.clockTamperingDetected = true
        }

        if state.lastUnlockedDate == preChangeTodayLocalDate {
            state.lastUnlockedDate = postChangeTodayLocalDate
        } else {
            state.lastUnlockedDate = nil
        }

        return TimezoneChangeOutcome(
            ranPreChangeMidnightReset: ranReset,
            preservedShiftSessionId: state.shiftSessionId,
            reanchoredLastResetDate: state.lastResetDate,
            updatedLastUnlockedDate: state.lastUnlockedDate,
            clockTamperingActive: state.clockTamperingDetected
        )
    }
}

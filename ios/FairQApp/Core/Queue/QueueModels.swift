import Foundation

public enum BreakRemark: String, Codable, Equatable, Sendable {
    case onBreak = "on_break"
    case doneForTheDay = "done_for_the_day"
}

public struct SalonDayHours: Codable, Equatable, Sendable {
    /// 1 = Monday .. 7 = Sunday
    public var dayOfWeek: Int
    public var isOpen: Bool
    /// Minutes since 00:00 local time (e.g., 540 = 09:00).
    public var openMinutes: Int
    public var closeMinutes: Int

    public init(dayOfWeek: Int, isOpen: Bool, openMinutes: Int, closeMinutes: Int) {
        self.dayOfWeek = dayOfWeek
        self.isOpen = isOpen
        self.openMinutes = openMinutes
        self.closeMinutes = closeMinutes
    }
}

public struct LateRuleConfig: Codable, Equatable, Sendable {
    public var enabled: Bool
    /// Grace period in minutes (0...120, default 30).
    public var graceMinutes: Int

    public init(enabled: Bool = false, graceMinutes: Int = 30) {
        self.enabled = enabled
        self.graceMinutes = min(max(graceMinutes, 0), 120)
    }
}

public struct QueuedTechnician: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var displayName: String
    public var presetId: String
    public var activeStatus: TechnicianActiveStatus
    public var isClockedIn: Bool
    public var queueState: TechnicianQueueState
    /// Exact integer tenths (`4.5 pts == 45`).
    public var turnPointsTenths: Int
    public var clockInTimeMs: Int64?
    public var sequenceId: Int
    public var breakStartedAtMs: Int64?
    public var breakRemark: BreakRemark?

    /// Persistent hire/creation metadata used for deterministic downgrade/auto-unlock ordering (`ORDER BY created_at ASC, id ASC`).
    public var createdAtMs: Int64
    public var creationSeq: Int

    // Late Rule tracking
    public var isLateActive: Bool
    public var latePermanentlyCleared: Bool
    public var lateSinceMs: Int64?
    public var earlyBlockerIds: Set<String>
    public var satisfiedBlockerIds: Set<String>

    public init(
        id: String,
        displayName: String,
        presetId: String = "tech_f_01",
        activeStatus: TechnicianActiveStatus = .active,
        isClockedIn: Bool = false,
        queueState: TechnicianQueueState = .idle,
        turnPointsTenths: Int = 0,
        clockInTimeMs: Int64? = nil,
        sequenceId: Int = 0,
        breakStartedAtMs: Int64? = nil,
        breakRemark: BreakRemark? = nil,
        createdAtMs: Int64 = 0,
        creationSeq: Int = 0,
        isLateActive: Bool = false,
        latePermanentlyCleared: Bool = false,
        lateSinceMs: Int64? = nil,
        earlyBlockerIds: Set<String> = [],
        satisfiedBlockerIds: Set<String> = []
    ) {
        self.id = id
        self.displayName = displayName
        self.presetId = presetId
        self.activeStatus = activeStatus
        self.isClockedIn = isClockedIn
        self.queueState = queueState
        self.turnPointsTenths = turnPointsTenths
        self.clockInTimeMs = clockInTimeMs
        self.sequenceId = sequenceId
        self.breakStartedAtMs = breakStartedAtMs
        self.breakRemark = breakRemark
        self.createdAtMs = createdAtMs
        self.creationSeq = creationSeq
        self.isLateActive = isLateActive
        self.latePermanentlyCleared = latePermanentlyCleared
        self.lateSinceMs = lateSinceMs
        self.earlyBlockerIds = earlyBlockerIds
        self.satisfiedBlockerIds = satisfiedBlockerIds
    }

    private enum CodingKeys: String, CodingKey {
        case id, displayName, presetId, activeStatus, isClockedIn, queueState
        case turnPointsTenths, clockInTimeMs, sequenceId, breakStartedAtMs, breakRemark
        case createdAtMs, creationSeq
        case isLateActive, latePermanentlyCleared, lateSinceMs, earlyBlockerIds, satisfiedBlockerIds
    }

    /// Backward-compatible decoder: v1 `.fairqbackup` payloads omit `createdAtMs` and `creationSeq`.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(String.self, forKey: .id)
        self.displayName = try c.decode(String.self, forKey: .displayName)
        self.presetId = try c.decode(String.self, forKey: .presetId)
        self.activeStatus = try c.decode(TechnicianActiveStatus.self, forKey: .activeStatus)
        self.isClockedIn = try c.decode(Bool.self, forKey: .isClockedIn)
        self.queueState = try c.decode(TechnicianQueueState.self, forKey: .queueState)
        self.turnPointsTenths = try c.decode(Int.self, forKey: .turnPointsTenths)
        self.clockInTimeMs = try c.decodeIfPresent(Int64.self, forKey: .clockInTimeMs)
        self.sequenceId = try c.decode(Int.self, forKey: .sequenceId)
        self.breakStartedAtMs = try c.decodeIfPresent(Int64.self, forKey: .breakStartedAtMs)
        self.breakRemark = try c.decodeIfPresent(BreakRemark.self, forKey: .breakRemark)
        self.createdAtMs = try c.decodeIfPresent(Int64.self, forKey: .createdAtMs) ?? 0
        self.creationSeq = try c.decodeIfPresent(Int.self, forKey: .creationSeq) ?? 0
        self.isLateActive = try c.decode(Bool.self, forKey: .isLateActive)
        self.latePermanentlyCleared = try c.decode(Bool.self, forKey: .latePermanentlyCleared)
        self.lateSinceMs = try c.decodeIfPresent(Int64.self, forKey: .lateSinceMs)
        self.earlyBlockerIds = try c.decode(Set<String>.self, forKey: .earlyBlockerIds)
        self.satisfiedBlockerIds = try c.decode(Set<String>.self, forKey: .satisfiedBlockerIds)
    }

    public var hasUnsatisfiedEarlyBlockers: Bool {
        !earlyBlockerIds.isSubset(of: satisfiedBlockerIds)
    }
}

public struct SplitLedgerEntry: Codable, Equatable, Sendable {
    public var techId: String
    /// Exact integer tenths credited to `techId` for this service.
    public var creditedTenths: Int
    /// True if any part of this tech's credited share on this service was earned after becoming late in the current shift.
    public var earnedWhileLate: Bool

    public init(techId: String, creditedTenths: Int, earnedWhileLate: Bool = false) {
        self.techId = techId
        self.creditedTenths = creditedTenths
        self.earnedWhileLate = earnedWhileLate
    }
}

public struct QueueServiceItem: Codable, Equatable, Sendable {
    public var id: String
    public var shiftSessionId: String
    public var assignedTechId: String
    public var clientGroupId: String
    public var rootClientGroupId: String
    public var serviceName: String
    public var priceCents: Int
    public var stationType: StationType
    public var baseTenths: Int
    public var reductionPct: Int
    public var finalTenths: Int
    public var isAppointment: Bool
    public var status: AssignmentStatus
    public var queueOrder: Int
    public var createdAtMs: Int64
    public var serviceSequenceId: Int
    public var finishedAtMs: Int64?
    public var splitLedger: [SplitLedgerEntry]

    public init(
        id: String,
        shiftSessionId: String,
        assignedTechId: String,
        clientGroupId: String,
        rootClientGroupId: String,
        serviceName: String,
        priceCents: Int,
        stationType: StationType,
        baseTenths: Int,
        reductionPct: Int,
        finalTenths: Int,
        isAppointment: Bool,
        status: AssignmentStatus,
        queueOrder: Int,
        createdAtMs: Int64,
        serviceSequenceId: Int,
        finishedAtMs: Int64? = nil,
        splitLedger: [SplitLedgerEntry]
    ) {
        self.id = id
        self.shiftSessionId = shiftSessionId
        self.assignedTechId = assignedTechId
        self.clientGroupId = clientGroupId
        self.rootClientGroupId = rootClientGroupId
        self.serviceName = serviceName
        self.priceCents = priceCents
        self.stationType = stationType
        self.baseTenths = baseTenths
        self.reductionPct = reductionPct
        self.finalTenths = finalTenths
        self.isAppointment = isAppointment
        self.status = status
        self.queueOrder = queueOrder
        self.createdAtMs = createdAtMs
        self.serviceSequenceId = serviceSequenceId
        self.finishedAtMs = finishedAtMs
        self.splitLedger = splitLedger
    }

    public func heldTenths(for techId: String) -> Int {
        splitLedger.first(where: { $0.techId == techId })?.creditedTenths ?? 0
    }
}

public struct AssignServiceInput: Equatable, Sendable {
    public var id: String
    public var serviceName: String
    public var priceCents: Int
    public var stationType: StationType
    public var customBaseTenths: Int?
    public var reductionPct: Int
    public var isAppointment: Bool

    public init(
        id: String = UUID().uuidString,
        serviceName: String,
        priceCents: Int,
        stationType: StationType = .nailDesk,
        customBaseTenths: Int? = nil,
        reductionPct: Int = 0,
        isAppointment: Bool = false
    ) {
        self.id = id
        self.serviceName = serviceName
        self.priceCents = priceCents
        self.stationType = stationType
        self.customBaseTenths = customBaseTenths
        self.reductionPct = reductionPct
        self.isAppointment = isAppointment
    }

    public var resolvedBaseTenths: Int {
        customBaseTenths ?? QueueMath.baseTenths(priceCents: priceCents)
    }

    public var resolvedFinalTenths: Int {
        QueueMath.finalTenths(
            baseTenths: resolvedBaseTenths,
            reductionPct: reductionPct,
            isAppointment: isAppointment
        )
    }
}

public struct ShiftState: Codable, Equatable, Sendable {
    public var shiftSessionId: String
    public var shiftDate: String
    public var lastResetDate: String
    public var lastUnlockedDate: String?
    public var lateRule: LateRuleConfig
    public var hoursByDay: [Int: SalonDayHours]
    public var technicians: [String: QueuedTechnician]
    public var services: [String: QueueServiceItem]
    public var nextTechSequenceId: Int
    public var nextServiceSequenceId: Int
    public var clockTamperingDetected: Bool

    public init(
        shiftSessionId: String = "shift-1",
        shiftDate: String? = nil,
        lastResetDate: String? = nil,
        lastUnlockedDate: String? = nil,
        lateRule: LateRuleConfig = LateRuleConfig(),
        hoursByDay: [Int: SalonDayHours] = [:],
        technicians: [String: QueuedTechnician] = [:],
        services: [String: QueueServiceItem] = [:],
        nextTechSequenceId: Int = 1,
        nextServiceSequenceId: Int = 1,
        clockTamperingDetected: Bool = false
    ) {
        let today = SystemClock().todayLocalDateString()
        let resolvedShiftDate = shiftDate ?? today
        let resolvedResetDate = lastResetDate ?? resolvedShiftDate
        self.shiftSessionId = shiftSessionId
        self.shiftDate = resolvedShiftDate
        self.lastResetDate = resolvedResetDate
        self.lastUnlockedDate = lastUnlockedDate
        self.lateRule = lateRule
        self.hoursByDay = hoursByDay
        self.technicians = technicians
        self.services = services
        self.nextTechSequenceId = nextTechSequenceId
        self.nextServiceSequenceId = nextServiceSequenceId
        self.clockTamperingDetected = clockTamperingDetected
    }
}

public struct RosterSnapshot: Equatable, Sendable {
    public let idle: [QueuedTechnician]
    public let busy: [QueuedTechnician]
    public let onBreak: [QueuedTechnician]
    /// Up to 4 earliest-queued distinct `rootClientGroupId`s with >= 1 Queued and 0 Active services.
    public let waitingChairRootClientGroupIds: [String]
    public let upNextTechId: String?
    public let totalServedClients: Int
}

public enum QueueEngineError: Error, Equatable {
    case technicianNotFound
    case technicianNotEligibleToClockIn
    case technicianAlreadyClockedIn
    case technicianNotClockedIn
    case technicianNotIdle
    case technicianNotOnBreak
    case technicianHasActiveOrQueuedServices
    case serviceNotFound
    case serviceNotModifiable
    case invalidTransferTarget
    case invalidSplitAmount
    case emptyServiceBatch
}

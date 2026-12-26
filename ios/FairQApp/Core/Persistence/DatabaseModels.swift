import Foundation
import GRDB

public enum SalonConstants {
    public static let protectedCategoryId = "protected_addons_custom"
    public static let protectedCategoryCanonicalName = "Add-ons / Custom"

    /// Deterministic 12 curated 2.5D character presets (6 Female, 6 Male).
    public static let starterPresetIds: [String] = [
        "tech_f_01", "tech_f_02", "tech_f_03", "tech_f_04", "tech_f_05", "tech_f_06",
        "tech_m_01", "tech_m_02", "tech_m_03", "tech_m_04", "tech_m_05", "tech_m_06"
    ]

    public static func starterPresetId(forCreationSeq seq: Int) -> String {
        let index = abs(seq) % starterPresetIds.count
        return starterPresetIds[index]
    }
}

public enum TechnicianActiveStatus: String, Codable, Sendable {
    case active
    case pausedDowngrade = "paused_downgrade"
    case deleted
}

public enum TechnicianQueueState: String, Codable, Sendable {
    case idle
    case busy
    case onBreak = "on_break"
}

public enum StationType: String, Codable, Sendable {
    case nailDesk = "nail_desk"
    case pedicure
}

public enum AssignmentStatus: String, Codable, Sendable {
    case active
    case queued
    case finished
    case voided
    case autoClosed = "auto_closed"
}

public enum ShiftSessionStatus: String, Codable, Sendable {
    case open
    case closed
    case autoClosed = "auto_closed"
}

// MARK: - Normalized SQLite Records (iOS GRDB <-> Android Room 1:1 Parity)

public struct SalonConfigRecord: Codable, FetchableRecord, PersistableRecord, Equatable, Sendable {
    public static let databaseTableName = "salon_config"

    public var id: Int64 = 1
    public var salonName: String
    public var salonAddress: String?
    public var timezoneIdentifier: String
    public var appLanguage: String
    public var floorPresetMode: String
    public var uiTheme: String
    public var seasonalTheme: String
    public var uniformMode: String
    public var uniformColorHex: String?
    public var lateRuleEnabled: Bool
    public var lateRuleGraceMinutes: Int
    public var ownerAuthMode: String
    public var ownerPinHash: String?
    public var cloudBackupEnabled: Bool
    public var cloudKeyMode: String
    public var sourcePlatform: String
    public var lastResetDate: String?
    public var cachedTier: String
    public var pendingDowngradeTier: String?
    public var appointmentReductionPct: Int = 0
    public var bellChimeEnabled: Bool = true
    public var rosterDensity: String = "normal"
    public var floorTileStyle: String = "oak_plank"
    public var wallSlatStyle: String = "warm_oak"
    public var ongDiaAltarStyle: String = "none"
    public var waterFountainStyle: String = "none"
    /// Extensible JSON dictionary (`[String: String]`) ensuring future settings persist in SQLite and backups automatically.
    public var extraSettingsJSON: String = "{}"
    public var createdAtMs: Int64
    public var updatedAtMs: Int64

    public init(
        id: Int64 = 1,
        salonName: String,
        salonAddress: String? = nil,
        timezoneIdentifier: String,
        appLanguage: String,
        floorPresetMode: String,
        uiTheme: String,
        seasonalTheme: String,
        uniformMode: String,
        uniformColorHex: String? = nil,
        lateRuleEnabled: Bool,
        lateRuleGraceMinutes: Int,
        ownerAuthMode: String,
        ownerPinHash: String? = nil,
        cloudBackupEnabled: Bool,
        cloudKeyMode: String,
        sourcePlatform: String,
        lastResetDate: String? = nil,
        cachedTier: String,
        pendingDowngradeTier: String? = nil,
        appointmentReductionPct: Int = 0,
        bellChimeEnabled: Bool = true,
        rosterDensity: String = "normal",
        floorTileStyle: String = "oak_plank",
        wallSlatStyle: String = "warm_oak",
        ongDiaAltarStyle: String = "none",
        waterFountainStyle: String = "none",
        extraSettingsJSON: String = "{}",
        createdAtMs: Int64,
        updatedAtMs: Int64
    ) {
        self.id = id
        self.salonName = salonName
        self.salonAddress = salonAddress
        self.timezoneIdentifier = timezoneIdentifier
        self.appLanguage = appLanguage
        self.floorPresetMode = floorPresetMode
        self.uiTheme = uiTheme
        self.seasonalTheme = seasonalTheme
        self.uniformMode = uniformMode
        self.uniformColorHex = uniformColorHex
        self.lateRuleEnabled = lateRuleEnabled
        self.lateRuleGraceMinutes = lateRuleGraceMinutes
        self.ownerAuthMode = ownerAuthMode
        self.ownerPinHash = ownerPinHash
        self.cloudBackupEnabled = cloudBackupEnabled
        self.cloudKeyMode = cloudKeyMode
        self.sourcePlatform = sourcePlatform
        self.lastResetDate = lastResetDate
        self.cachedTier = cachedTier
        self.pendingDowngradeTier = pendingDowngradeTier
        self.appointmentReductionPct = appointmentReductionPct
        self.bellChimeEnabled = bellChimeEnabled
        self.rosterDensity = rosterDensity
        self.floorTileStyle = floorTileStyle
        self.wallSlatStyle = wallSlatStyle
        self.ongDiaAltarStyle = ongDiaAltarStyle
        self.waterFountainStyle = waterFountainStyle
        self.extraSettingsJSON = extraSettingsJSON
        self.createdAtMs = createdAtMs
        self.updatedAtMs = updatedAtMs
    }

    enum CodingKeys: String, CodingKey {
        case id
        case salonName = "salon_name"
        case salonAddress = "salon_address"
        case timezoneIdentifier = "timezone_identifier"
        case appLanguage = "app_language"
        case floorPresetMode = "floor_preset_mode"
        case uiTheme = "ui_theme"
        case seasonalTheme = "seasonal_theme"
        case uniformMode = "uniform_mode"
        case uniformColorHex = "uniform_color_hex"
        case lateRuleEnabled = "late_rule_enabled"
        case lateRuleGraceMinutes = "late_rule_grace_minutes"
        case ownerAuthMode = "owner_auth_mode"
        case ownerPinHash = "owner_pin_hash"
        case cloudBackupEnabled = "cloud_backup_enabled"
        case cloudKeyMode = "cloud_key_mode"
        case sourcePlatform = "source_platform"
        case lastResetDate = "last_reset_date"
        case cachedTier = "cached_tier"
        case pendingDowngradeTier = "pending_downgrade_tier"
        case appointmentReductionPct = "appointment_reduction_pct"
        case bellChimeEnabled = "bell_chime_enabled"
        case rosterDensity = "roster_density"
        case floorTileStyle = "floor_tile_style"
        case wallSlatStyle = "wall_slat_style"
        case ongDiaAltarStyle = "ong_dia_altar_style"
        case waterFountainStyle = "water_fountain_style"
        case extraSettingsJSON = "extra_settings_json"
        case createdAtMs = "created_at_ms"
        case updatedAtMs = "updated_at_ms"
    }
}

public struct SalonHoursRecord: Codable, FetchableRecord, PersistableRecord, Equatable, Sendable {
    public static let databaseTableName = "salon_hours"

    /// 1 = Monday .. 7 = Sunday
    public var dayOfWeek: Int
    public var isOpen: Bool
    public var openMinutes: Int
    public var closeMinutes: Int

    enum CodingKeys: String, CodingKey {
        case dayOfWeek = "day_of_week"
        case isOpen = "is_open"
        case openMinutes = "open_minutes"
        case closeMinutes = "close_minutes"
    }
}

public struct TechnicianRecord: Codable, FetchableRecord, PersistableRecord, Equatable, Sendable {
    public static let databaseTableName = "technicians"

    public var id: String
    public var displayName: String
    public var presetId: String
    public var creationSeq: Int
    public var pinHash: String
    public var activeStatus: String
    public var isClockedIn: Bool
    public var queueState: String
    public var queueOrder: Int
    public var isLateActive: Bool
    public var latePermanentlyCleared: Bool
    public var clockedInAtMs: Int64?
    public var turnPointsTenths: Int = 0
    public var breakStartedAtMs: Int64?
    public var breakRemark: String?
    public var lateSinceMs: Int64?
    public var createdAtMs: Int64
    public var updatedAtMs: Int64

    public init(
        id: String,
        displayName: String,
        presetId: String,
        creationSeq: Int,
        pinHash: String,
        activeStatus: String,
        isClockedIn: Bool,
        queueState: String,
        queueOrder: Int,
        isLateActive: Bool,
        latePermanentlyCleared: Bool,
        clockedInAtMs: Int64? = nil,
        turnPointsTenths: Int = 0,
        breakStartedAtMs: Int64? = nil,
        breakRemark: String? = nil,
        lateSinceMs: Int64? = nil,
        createdAtMs: Int64,
        updatedAtMs: Int64
    ) {
        self.id = id
        self.displayName = displayName
        self.presetId = presetId
        self.creationSeq = creationSeq
        self.pinHash = pinHash
        self.activeStatus = activeStatus
        self.isClockedIn = isClockedIn
        self.queueState = queueState
        self.queueOrder = queueOrder
        self.isLateActive = isLateActive
        self.latePermanentlyCleared = latePermanentlyCleared
        self.clockedInAtMs = clockedInAtMs
        self.turnPointsTenths = turnPointsTenths
        self.breakStartedAtMs = breakStartedAtMs
        self.breakRemark = breakRemark
        self.lateSinceMs = lateSinceMs
        self.createdAtMs = createdAtMs
        self.updatedAtMs = updatedAtMs
    }

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
        case presetId = "preset_id"
        case creationSeq = "creation_seq"
        case pinHash = "pin_hash"
        case activeStatus = "active_status"
        case isClockedIn = "is_clocked_in"
        case queueState = "queue_state"
        case queueOrder = "queue_order"
        case isLateActive = "is_late_active"
        case latePermanentlyCleared = "late_permanently_cleared"
        case clockedInAtMs = "clocked_in_at_ms"
        case turnPointsTenths = "turn_points_tenths"
        case breakStartedAtMs = "break_started_at_ms"
        case breakRemark = "break_remark"
        case lateSinceMs = "late_since_ms"
        case createdAtMs = "created_at_ms"
        case updatedAtMs = "updated_at_ms"
    }
}

public struct ServiceCategoryRecord: Codable, FetchableRecord, PersistableRecord, Equatable, Sendable {
    public static let databaseTableName = "service_categories"

    public var id: String
    public var name: String
    public var isProtected: Bool
    public var isDeleted: Bool
    public var sortOrder: Int
    public var createdAtMs: Int64

    enum CodingKeys: String, CodingKey {
        case id
        case name
        case isProtected = "is_protected"
        case isDeleted = "is_deleted"
        case sortOrder = "sort_order"
        case createdAtMs = "created_at_ms"
    }
}

public struct ServiceRecord: Codable, FetchableRecord, PersistableRecord, Equatable, Sendable {
    public static let databaseTableName = "services"

    public var id: String
    public var categoryId: String
    public var name: String
    public var priceCents: Int
    public var customTenths: Int?
    public var stationType: String
    public var appointmentReductionPct: Int
    public var isDeleted: Bool
    public var createdAtMs: Int64

    enum CodingKeys: String, CodingKey {
        case id
        case categoryId = "category_id"
        case name
        case priceCents = "price_cents"
        case customTenths = "custom_tenths"
        case stationType = "station_type"
        case appointmentReductionPct = "appointment_reduction_pct"
        case isDeleted = "is_deleted"
        case createdAtMs = "created_at_ms"
    }
}

public struct ShiftSessionRecord: Codable, FetchableRecord, PersistableRecord, Equatable, Sendable {
    public static let databaseTableName = "shift_sessions"

    public var id: String
    public var shiftDate: String
    public var status: String
    public var openedAtMs: Int64
    public var closedAtMs: Int64?

    enum CodingKeys: String, CodingKey {
        case id
        case shiftDate = "shift_date"
        case status
        case openedAtMs = "opened_at_ms"
        case closedAtMs = "closed_at_ms"
    }
}

public struct ServiceAssignmentRecord: Codable, FetchableRecord, PersistableRecord, Equatable, Sendable {
    public static let databaseTableName = "service_assignments"

    public var id: String
    public var shiftSessionId: String
    public var clientGroupId: String
    public var rootClientGroupId: String
    public var serviceId: String?
    public var serviceNameSnapshot: String
    public var priceCentsSnapshot: Int
    public var stationType: String
    public var baseTenths: Int
    public var reductionPct: Int
    public var finalTenths: Int
    public var status: String
    public var isAppointment: Bool
    public var assignedTechId: String?
    public var queueOrder: Int = 0
    public var serviceSequenceId: Int = 0
    public var assignedAtMs: Int64
    public var finishedAtMs: Int64?

    public init(
        id: String,
        shiftSessionId: String,
        clientGroupId: String,
        rootClientGroupId: String,
        serviceId: String? = nil,
        serviceNameSnapshot: String,
        priceCentsSnapshot: Int,
        stationType: String,
        baseTenths: Int,
        reductionPct: Int,
        finalTenths: Int,
        status: String,
        isAppointment: Bool,
        assignedTechId: String? = nil,
        queueOrder: Int = 0,
        serviceSequenceId: Int = 0,
        assignedAtMs: Int64,
        finishedAtMs: Int64? = nil
    ) {
        self.id = id
        self.shiftSessionId = shiftSessionId
        self.clientGroupId = clientGroupId
        self.rootClientGroupId = rootClientGroupId
        self.serviceId = serviceId
        self.serviceNameSnapshot = serviceNameSnapshot
        self.priceCentsSnapshot = priceCentsSnapshot
        self.stationType = stationType
        self.baseTenths = baseTenths
        self.reductionPct = reductionPct
        self.finalTenths = finalTenths
        self.status = status
        self.isAppointment = isAppointment
        self.assignedTechId = assignedTechId
        self.queueOrder = queueOrder
        self.serviceSequenceId = serviceSequenceId
        self.assignedAtMs = assignedAtMs
        self.finishedAtMs = finishedAtMs
    }

    enum CodingKeys: String, CodingKey {
        case id
        case shiftSessionId = "shift_session_id"
        case clientGroupId = "client_group_id"
        case rootClientGroupId = "root_client_group_id"
        case serviceId = "service_id"
        case serviceNameSnapshot = "service_name_snapshot"
        case priceCentsSnapshot = "price_cents_snapshot"
        case stationType = "station_type"
        case baseTenths = "base_tenths"
        case reductionPct = "reduction_pct"
        case finalTenths = "final_tenths"
        case status
        case isAppointment = "is_appointment"
        case assignedTechId = "assigned_tech_id"
        case queueOrder = "queue_order"
        case serviceSequenceId = "service_sequence_id"
        case assignedAtMs = "assigned_at_ms"
        case finishedAtMs = "finished_at_ms"
    }
}

public struct SplitLedgerRecord: Codable, FetchableRecord, PersistableRecord, Equatable, Sendable {
    public static let databaseTableName = "split_ledger"

    public var id: String
    public var assignmentId: String
    public var techId: String
    public var creditedTenths: Int
    public var earnedWhileLate: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case assignmentId = "assignment_id"
        case techId = "tech_id"
        case creditedTenths = "credited_tenths"
        case earnedWhileLate = "earned_while_late"
    }
}

public struct StructuredEventRecord: Codable, FetchableRecord, PersistableRecord, Equatable, Sendable {
    public static let databaseTableName = "structured_events"

    public var id: String
    public var shiftSessionId: String
    public var eventType: String
    public var payloadJson: String
    public var occurredAtMs: Int64

    enum CodingKeys: String, CodingKey {
        case id
        case shiftSessionId = "shift_session_id"
        case eventType = "event_type"
        case payloadJson = "payload_json"
        case occurredAtMs = "occurred_at_ms"
    }
}

public struct EarlyBlockerRecord: Codable, FetchableRecord, PersistableRecord, Equatable, Sendable {
    public static let databaseTableName = "early_blockers"

    public var id: String
    public var shiftSessionId: String
    public var lateTechId: String
    public var blockerTechId: String
    public var isSatisfied: Bool
    public var satisfiedAtMs: Int64?
    public var createdAtMs: Int64

    enum CodingKeys: String, CodingKey {
        case id
        case shiftSessionId = "shift_session_id"
        case lateTechId = "late_tech_id"
        case blockerTechId = "blocker_tech_id"
        case isSatisfied = "is_satisfied"
        case satisfiedAtMs = "satisfied_at_ms"
        case createdAtMs = "created_at_ms"
    }
}

import Foundation
import GRDB
import Security

public struct SalonHydrationSnapshot: Equatable, Sendable {
    public let salonName: String
    public let salonAddress: String
    public let timezoneIdentifier: String
    public let appLanguage: AppLanguage
    public let ownerAuthMode: OwnerAuthMode
    public let renderMode: FloorRenderMode
    public let uiTheme: InterfaceTheme
    public let seasonalTheme: SeasonalFloorTheme
    public let uniformMode: UniformMode
    public let uniformColorHex: String
    public let floorTileStyle: FloorTileStyle
    public let wallSlatStyle: WallSlatStyle
    public let ongDiaAltarStyle: OngDiaAltarStyle
    public let waterFountainStyle: WaterFountainStyle
    public let extraSettings: [String: String]
    public let appointmentReductionPct: Int
    public let bellChimeEnabled: Bool
    public let rosterDensity: RosterDensity
    public let cachedTier: SubscriptionTier
    public let pendingDowngradeTier: SubscriptionTier?
    public let shiftState: ShiftState
    public let stationMap: StationAssignmentMap
    public let pinHashesByTechId: [String: String]
    public let catalogServices: [CatalogServiceOption]
    public let historicalServices: [QueueServiceItem]
    public let eventLog: [LiveQueueEventEntry]
    public let nextTechCreationSeq: Int
}

public struct SalonBackupExtras: Equatable, Sendable {
    public let salonSettings: BackupSalonSettings
    public let catalogServices: [CatalogServiceOption]
    public let historicalShifts: [BackupShiftSession]
    public let historicalServices: [QueueServiceItem]
    public let structuredEvents: [BackupStructuredEvent]
}

public struct SalonConfigUpdateSnapshot: Sendable {
    public let salonName: String?
    public let salonAddress: String?
    public let timezoneIdentifier: String
    public let appLanguage: AppLanguage
    public let ownerAuthMode: OwnerAuthMode?
    public let renderMode: FloorRenderMode
    public let uiTheme: InterfaceTheme
    public let seasonalTheme: SeasonalFloorTheme
    public let uniformMode: UniformMode
    public let uniformColorHex: String
    public let floorTileStyle: FloorTileStyle
    public let wallSlatStyle: WallSlatStyle
    public let ongDiaAltarStyle: OngDiaAltarStyle
    public let waterFountainStyle: WaterFountainStyle
    public let extraSettings: [String: String]
    public let lateRuleEnabled: Bool
    public let lateRuleGraceMinutes: Int
    public let appointmentReductionPct: Int
    public let bellChimeEnabled: Bool
    public let rosterDensity: RosterDensity
    public let lastResetDate: String
    public let cachedTier: SubscriptionTier
    public let pendingDowngradeTier: SubscriptionTier?

    public init(
        salonName: String?,
        salonAddress: String?,
        timezoneIdentifier: String,
        appLanguage: AppLanguage,
        ownerAuthMode: OwnerAuthMode? = nil,
        renderMode: FloorRenderMode,
        uiTheme: InterfaceTheme,
        seasonalTheme: SeasonalFloorTheme,
        uniformMode: UniformMode,
        uniformColorHex: String,
        floorTileStyle: FloorTileStyle = .oakPlank,
        wallSlatStyle: WallSlatStyle = .warmOak,
        ongDiaAltarStyle: OngDiaAltarStyle = .none,
        waterFountainStyle: WaterFountainStyle = .none,
        extraSettings: [String: String] = [:],
        lateRuleEnabled: Bool,
        lateRuleGraceMinutes: Int,
        appointmentReductionPct: Int,
        bellChimeEnabled: Bool,
        rosterDensity: RosterDensity,
        lastResetDate: String,
        cachedTier: SubscriptionTier,
        pendingDowngradeTier: SubscriptionTier?
    ) {
        self.salonName = salonName
        self.salonAddress = salonAddress
        self.timezoneIdentifier = timezoneIdentifier
        self.appLanguage = appLanguage
        self.ownerAuthMode = ownerAuthMode
        self.renderMode = renderMode
        self.uiTheme = uiTheme
        self.seasonalTheme = seasonalTheme
        self.uniformMode = uniformMode
        self.uniformColorHex = uniformColorHex
        self.floorTileStyle = floorTileStyle
        self.wallSlatStyle = wallSlatStyle
        self.ongDiaAltarStyle = ongDiaAltarStyle
        self.waterFountainStyle = waterFountainStyle
        self.extraSettings = extraSettings
        self.lateRuleEnabled = lateRuleEnabled
        self.lateRuleGraceMinutes = lateRuleGraceMinutes
        self.appointmentReductionPct = appointmentReductionPct
        self.bellChimeEnabled = bellChimeEnabled
        self.rosterDensity = rosterDensity
        self.lastResetDate = lastResetDate
        self.cachedTier = cachedTier
        self.pendingDowngradeTier = pendingDowngradeTier
    }
}

/// Bridges `LiveQueueViewModel`, `OwnerHubViewModel`, and `OnboardingCoordinator` to SQLite (`DatabaseManager`)
/// so all salon configuration, technicians, shifts, services, split ledgers, and events survive cold restarts.
public final class SalonDatabaseStore: @unchecked Sendable {
    public let databaseManager: DatabaseManager
    public var onError: (@Sendable (String) -> Void)?

    public init(databaseManager: DatabaseManager, onError: (@Sendable (String) -> Void)? = nil) {
        self.databaseManager = databaseManager
        self.onError = onError
    }

    private func reportPersistenceError(_ error: Error, context: String) {
        let message = "Failed to save \(context): \(error.localizedDescription)"
        NSLog("[FairQ Persistence] %@", message)
        onError?(message)
    }

    public func hasSavedSalon() -> Bool {
        guard !databaseManager.isDatabaseClosed else { return false }
        return (try? databaseManager.dbQueue.read { (db: Database) -> Bool in
            try SalonConfigRecord.fetchOne(db, key: 1) != nil
        }) ?? false
    }

    // MARK: - Cold-Launch Hydration

    public func loadHydrationSnapshot(
        keychainStore: KeychainStoring = KeychainStore(),
        clock: ClockProviding = SystemClock()
    ) throws -> SalonHydrationSnapshot? {
        guard !databaseManager.isDatabaseClosed else { return nil }
        let nowMs = Int64(clock.nowWallClock.timeIntervalSince1970 * 1000)

        return try databaseManager.dbQueue.write { (db: Database) -> SalonHydrationSnapshot? in
            guard let config = try SalonConfigRecord.fetchOne(db, key: 1) else {
                return nil
            }

            let tz = TimeZone(identifier: config.timezoneIdentifier) ?? .current
            let fallbackToday = clock.todayLocalDateString(timeZone: tz)
            let lastResetDate = config.lastResetDate ?? fallbackToday

            // Load or create an open ShiftSessionRecord (never attach new work to a closed/auto_closed shift)
            let activeSession: ShiftSessionRecord
            if let openSession = try ShiftSessionRecord
                .filter(Column("status") == ShiftSessionStatus.open.rawValue)
                .order(Column("opened_at_ms").desc)
                .fetchOne(db) {
                activeSession = openSession
            } else {
                let created = ShiftSessionRecord(
                    id: UUID().uuidString,
                    shiftDate: lastResetDate,
                    status: ShiftSessionStatus.open.rawValue,
                    openedAtMs: nowMs,
                    closedAtMs: nil
                )
                try created.insert(db)
                activeSession = created
            }

            // Load hours (seed defaults if missing)
            var hourRows = try SalonHoursRecord.fetchAll(db)
            if hourRows.isEmpty {
                for day in 1...7 {
                    let row = SalonHoursRecord(dayOfWeek: day, isOpen: true, openMinutes: 540, closeMinutes: 1140)
                    try row.save(db)
                    hourRows.append(row)
                }
            }
            var hoursByDay: [Int: SalonDayHours] = [:]
            for row in hourRows {
                hoursByDay[row.dayOfWeek] = SalonDayHours(
                    dayOfWeek: row.dayOfWeek,
                    isOpen: row.isOpen,
                    openMinutes: row.openMinutes,
                    closeMinutes: row.closeMinutes
                )
            }

            // Load Early Blockers for the active shift
            let blockerRows = try EarlyBlockerRecord
                .filter(Column("shift_session_id") == activeSession.id)
                .fetchAll(db)
            var earlyByLateTech: [String: Set<String>] = [:]
            var satisfiedByLateTech: [String: Set<String>] = [:]
            for blocker in blockerRows {
                earlyByLateTech[blocker.lateTechId, default: []].insert(blocker.blockerTechId)
                if blocker.isSatisfied {
                    satisfiedByLateTech[blocker.lateTechId, default: []].insert(blocker.blockerTechId)
                }
            }

            // Load Technicians + PIN Hashes
            let techRows = try TechnicianRecord
                .order(Column("creation_seq").asc)
                .fetchAll(db)
            var technicians: [String: QueuedTechnician] = [:]
            var pinHashesByTechId: [String: String] = [:]
            var maxCreationSeq = -1
            var maxTechSeqId = 0

            for row in techRows {
                maxCreationSeq = max(maxCreationSeq, row.creationSeq)
                maxTechSeqId = max(maxTechSeqId, row.queueOrder)
                if !row.pinHash.isEmpty {
                    pinHashesByTechId[row.id] = row.pinHash
                }
                let activeStatus = TechnicianActiveStatus(rawValue: row.activeStatus) ?? .active
                let queueState = TechnicianQueueState(rawValue: row.queueState) ?? .idle
                let breakRemark = row.breakRemark.flatMap(BreakRemark.init(rawValue:))

                technicians[row.id] = QueuedTechnician(
                    id: row.id,
                    displayName: row.displayName,
                    presetId: row.presetId,
                    activeStatus: activeStatus,
                    isClockedIn: row.isClockedIn,
                    queueState: queueState,
                    turnPointsTenths: row.turnPointsTenths,
                    clockInTimeMs: row.clockedInAtMs,
                    sequenceId: row.queueOrder,
                    breakStartedAtMs: row.breakStartedAtMs,
                    breakRemark: breakRemark,
                    createdAtMs: row.createdAtMs,
                    creationSeq: row.creationSeq,
                    isLateActive: row.isLateActive,
                    latePermanentlyCleared: row.latePermanentlyCleared,
                    lateSinceMs: row.lateSinceMs,
                    earlyBlockerIds: earlyByLateTech[row.id] ?? [],
                    satisfiedBlockerIds: satisfiedByLateTech[row.id] ?? []
                )
            }

            // Load Service Assignments & Split Ledgers
            let assignmentRows = try ServiceAssignmentRecord
                .order(Column("assigned_at_ms").asc, Column("service_sequence_id").asc)
                .fetchAll(db)
            let ledgerRows = try SplitLedgerRecord.fetchAll(db)
            let ledgerByAssignment = Dictionary(grouping: ledgerRows, by: \.assignmentId)

            var activeServices: [String: QueueServiceItem] = [:]
            var historicalServices: [QueueServiceItem] = []
            var maxServiceSeqId = 0

            for row in assignmentRows {
                maxServiceSeqId = max(maxServiceSeqId, row.serviceSequenceId)
                let entries = (ledgerByAssignment[row.id] ?? []).map {
                    SplitLedgerEntry(
                        techId: $0.techId,
                        creditedTenths: $0.creditedTenths,
                        earnedWhileLate: $0.earnedWhileLate
                    )
                }
                let holderId = row.assignedTechId ?? entries.first?.techId ?? ""
                let stationType = StationType(rawValue: row.stationType) ?? .nailDesk
                let status = AssignmentStatus(rawValue: row.status) ?? .finished

                let item = QueueServiceItem(
                    id: row.id,
                    shiftSessionId: row.shiftSessionId,
                    assignedTechId: holderId,
                    clientGroupId: row.clientGroupId,
                    rootClientGroupId: row.rootClientGroupId,
                    serviceName: row.serviceNameSnapshot,
                    priceCents: row.priceCentsSnapshot,
                    stationType: stationType,
                    baseTenths: row.baseTenths,
                    reductionPct: row.reductionPct,
                    finalTenths: row.finalTenths,
                    isAppointment: row.isAppointment,
                    status: status,
                    queueOrder: row.queueOrder,
                    createdAtMs: row.assignedAtMs,
                    serviceSequenceId: row.serviceSequenceId,
                    finishedAtMs: row.finishedAtMs,
                    splitLedger: entries
                )

                if row.shiftSessionId == activeSession.id {
                    activeServices[item.id] = item
                } else {
                    historicalServices.append(item)
                }
            }

            // Reconstruct station seats deterministically from active services
            var stationMap = StationAssignmentMap()
            let activeTechCount = max(1, technicians.values.filter { $0.activeStatus == .active }.count)
            let layout = SalonFloorLayout.build(activeTechnicianCount: activeTechCount)
            let orderedActive = activeServices.values
                .filter { $0.status == .active }
                .sorted {
                    if $0.createdAtMs != $1.createdAtMs { return $0.createdAtMs < $1.createdAtMs }
                    return $0.serviceSequenceId < $1.serviceSequenceId
                }
            for svc in orderedActive where !svc.assignedTechId.isEmpty {
                stationMap.seat(
                    techId: svc.assignedTechId,
                    stationType: svc.stationType,
                    nailStationCount: layout.nailStations.count,
                    pedicureChairCount: layout.pedicureStations.count
                )
            }

            // Load or seed Catalog Services
            let catalogServices = try Self.loadOrSeedCatalogServices(in: db, nowMs: nowMs)

            // Load Structured Events for active shift (newest first)
            let eventRows = try StructuredEventRecord
                .filter(Column("shift_session_id") == activeSession.id)
                .order(Column("occurred_at_ms").desc, Column.rowID.desc)
                .fetchAll(db)
            let decoder = JSONDecoder()
            let eventLog: [LiveQueueEventEntry] = eventRows.compactMap { row in
                guard let data = row.payloadJson.data(using: .utf8),
                      let payload = try? decoder.decode(StructuredEventPayload.self, from: data) else {
                    return nil
                }
                return LiveQueueEventEntry(
                    id: row.id,
                    event: payload,
                    timestamp: Date(timeIntervalSince1970: Double(row.occurredAtMs) / 1000.0)
                )
            }

            // Preserve nil lastUnlockedDate so Daily Interactive Lock is NEVER bypassed after restore or midnight reset.
            let storedUnlocked: String?
            do {
                storedUnlocked = try keychainStore.get(.lastUnlockedDate)
            } catch KeychainStoreError.unexpectedStatus(errSecMissingEntitlement) {
                storedUnlocked = nil
            } catch {
                NSLog("[FairQ Persistence] Keychain read for lastUnlockedDate failed (failing closed): %@", error.localizedDescription)
                storedUnlocked = nil
            }
            let shiftState = ShiftState(
                shiftSessionId: activeSession.id,
                shiftDate: activeSession.shiftDate,
                lastResetDate: lastResetDate,
                lastUnlockedDate: storedUnlocked,
                lateRule: LateRuleConfig(enabled: config.lateRuleEnabled, graceMinutes: config.lateRuleGraceMinutes),
                hoursByDay: hoursByDay,
                technicians: technicians,
                services: activeServices,
                nextTechSequenceId: max(1, maxTechSeqId + 1),
                nextServiceSequenceId: max(1, maxServiceSeqId + 1),
                clockTamperingDetected: false
            )

            let decodedExtraSettings = Self.decodeExtraSettings(config.extraSettingsJSON)

            return SalonHydrationSnapshot(
                salonName: config.salonName,
                salonAddress: config.salonAddress ?? "",
                timezoneIdentifier: config.timezoneIdentifier,
                appLanguage: AppLanguage(rawValue: config.appLanguage) ?? .en,
                ownerAuthMode: OwnerAuthMode(rawValue: config.ownerAuthMode) ?? .pin6,
                renderMode: FloorRenderMode(rawValue: config.floorPresetMode) ?? .live,
                uiTheme: InterfaceTheme(rawValue: config.uiTheme) ?? .warmSpa,
                seasonalTheme: SeasonalFloorTheme(rawValue: config.seasonalTheme) ?? .none,
                uniformMode: UniformMode(rawValue: config.uniformMode) ?? .presetColors,
                uniformColorHex: config.uniformColorHex ?? "#6F998E",
                floorTileStyle: FloorTileStyle(rawValue: config.floorTileStyle) ?? .oakPlank,
                wallSlatStyle: WallSlatStyle(rawValue: config.wallSlatStyle) ?? .warmOak,
                ongDiaAltarStyle: OngDiaAltarStyle(rawValue: config.ongDiaAltarStyle) ?? .none,
                waterFountainStyle: WaterFountainStyle(rawValue: config.waterFountainStyle) ?? .none,
                extraSettings: decodedExtraSettings,
                appointmentReductionPct: config.appointmentReductionPct,
                bellChimeEnabled: config.bellChimeEnabled,
                rosterDensity: RosterDensity(rawValue: config.rosterDensity) ?? .normal,
                cachedTier: SubscriptionTier(rawValue: config.cachedTier) ?? .free,
                pendingDowngradeTier: config.pendingDowngradeTier.flatMap(SubscriptionTier.init(rawValue:)),
                shiftState: shiftState,
                stationMap: stationMap,
                pinHashesByTechId: pinHashesByTechId,
                catalogServices: catalogServices,
                historicalServices: historicalServices,
                eventLog: eventLog,
                nextTechCreationSeq: maxCreationSeq + 1
            )
        }
    }

    /// Reads the complete persisted salon configuration, catalog, historical shifts/services, and structured events
    /// from SQLite so `.fairqbackup` exports capture every current and future setting automatically.
    public func loadBackupExtras(activeShiftSessionId: String) throws -> SalonBackupExtras? {
        guard let result = try databaseManager.readIfOpen({ (db: Database) -> SalonBackupExtras? in
            guard let config = try SalonConfigRecord.fetchOne(db, key: 1) else {
                return nil
            }
            let extraSettings = Self.decodeExtraSettings(config.extraSettingsJSON)
            let settings = BackupSalonSettings(
                salonAddress: config.salonAddress,
                timezoneIdentifier: config.timezoneIdentifier,
                floorPresetMode: config.floorPresetMode,
                uiTheme: config.uiTheme,
                seasonalTheme: config.seasonalTheme,
                uniformMode: config.uniformMode,
                uniformColorHex: config.uniformColorHex,
                floorTileStyle: config.floorTileStyle,
                wallSlatStyle: config.wallSlatStyle,
                ongDiaAltarStyle: config.ongDiaAltarStyle,
                waterFountainStyle: config.waterFountainStyle,
                appointmentReductionPct: config.appointmentReductionPct,
                bellChimeEnabled: config.bellChimeEnabled,
                rosterDensity: config.rosterDensity,
                extraSettings: extraSettings.isEmpty ? nil : extraSettings
            )

            let categories = try ServiceCategoryRecord.fetchAll(db)
            let categoryNameById = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0.name) })
            let serviceRows = try ServiceRecord
                .filter(Column("is_deleted") == false)
                .order(Column("created_at_ms").asc, Column.rowID.asc)
                .fetchAll(db)
            let catalog = serviceRows.map { row in
                CatalogServiceOption(
                    id: row.id,
                    categoryName: categoryNameById[row.categoryId] ?? SalonConstants.protectedCategoryCanonicalName,
                    name: row.name,
                    priceCents: row.priceCents,
                    customBaseTenths: row.customTenths,
                    stationType: StationType(rawValue: row.stationType) ?? .nailDesk
                )
            }

            let sessionRows = try ShiftSessionRecord
                .filter(Column("id") != activeShiftSessionId)
                .order(Column("opened_at_ms").asc)
                .fetchAll(db)
            let historicalShifts = sessionRows.map {
                BackupShiftSession(
                    id: $0.id,
                    shiftDate: $0.shiftDate,
                    status: $0.status,
                    openedAtMs: $0.openedAtMs,
                    closedAtMs: $0.closedAtMs
                )
            }

            let histAssignmentRows = try ServiceAssignmentRecord
                .filter(Column("shift_session_id") != activeShiftSessionId)
                .order(Column("assigned_at_ms").asc, Column("service_sequence_id").asc)
                .fetchAll(db)
            let histIds = histAssignmentRows.map(\.id)
            let histLedgerRows = histIds.isEmpty
                ? []
                : try SplitLedgerRecord.filter(histIds.contains(Column("assignment_id"))).fetchAll(db)
            let histLedgerByAssignment = Dictionary(grouping: histLedgerRows, by: \.assignmentId)
            let historicalServices = histAssignmentRows.map { row in
                let entries = (histLedgerByAssignment[row.id] ?? []).map {
                    SplitLedgerEntry(
                        techId: $0.techId,
                        creditedTenths: $0.creditedTenths,
                        earnedWhileLate: $0.earnedWhileLate
                    )
                }
                return QueueServiceItem(
                    id: row.id,
                    shiftSessionId: row.shiftSessionId,
                    assignedTechId: row.assignedTechId ?? entries.first?.techId ?? "",
                    clientGroupId: row.clientGroupId,
                    rootClientGroupId: row.rootClientGroupId,
                    serviceName: row.serviceNameSnapshot,
                    priceCents: row.priceCentsSnapshot,
                    stationType: StationType(rawValue: row.stationType) ?? .nailDesk,
                    baseTenths: row.baseTenths,
                    reductionPct: row.reductionPct,
                    finalTenths: row.finalTenths,
                    isAppointment: row.isAppointment,
                    status: AssignmentStatus(rawValue: row.status) ?? .finished,
                    queueOrder: row.queueOrder,
                    createdAtMs: row.assignedAtMs,
                    serviceSequenceId: row.serviceSequenceId,
                    finishedAtMs: row.finishedAtMs,
                    splitLedger: entries
                )
            }

            let eventRows = try StructuredEventRecord
                .order(Column("occurred_at_ms").asc, Column.rowID.asc)
                .fetchAll(db)
            let structuredEvents = eventRows.map {
                BackupStructuredEvent(
                    id: $0.id,
                    shiftSessionId: $0.shiftSessionId,
                    eventType: $0.eventType,
                    payloadJson: $0.payloadJson,
                    occurredAtMs: $0.occurredAtMs
                )
            }

            return SalonBackupExtras(
                salonSettings: settings,
                catalogServices: catalog,
                historicalShifts: historicalShifts,
                historicalServices: historicalServices,
                structuredEvents: structuredEvents
            )
        }) else {
            return nil
        }
        return result
    }

    private static func decodeExtraSettings(_ json: String) -> [String: String] {
        guard let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([String: String].self, from: data) else {
            return [:]
        }
        return decoded
    }

    private static func encodeExtraSettings(_ dict: [String: String]) -> String {
        guard !dict.isEmpty,
              let data = try? JSONEncoder().encode(dict),
              let json = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return json
    }

    // MARK: - Catalog Services

    public static func seedStarterCatalog(in db: Database, nowMs: Int64) throws {
        try DatabaseManager.ensureProtectedCategoryExists(in: db)
        let starter = LiveQueueViewModel.defaultStarterCatalog()
        for (idx, option) in starter.enumerated() {
            try upsertCatalogOption(option, sortOrder: idx, createdAtMs: nowMs + Int64(idx), in: db)
        }
    }

    private static func loadOrSeedCatalogServices(in db: Database, nowMs: Int64) throws -> [CatalogServiceOption] {
        let totalCount = try ServiceRecord.fetchCount(db)
        if totalCount == 0 {
            try seedStarterCatalog(in: db, nowMs: nowMs)
        }

        let categories = try ServiceCategoryRecord.fetchAll(db)
        let categoryNameById = Dictionary(uniqueKeysWithValues: categories.map { ($0.id, $0.name) })

        let serviceRows = try ServiceRecord
            .filter(Column("is_deleted") == false)
            .order(Column("created_at_ms").asc, Column.rowID.asc)
            .fetchAll(db)

        return serviceRows.map { row in
            CatalogServiceOption(
                id: row.id,
                categoryName: categoryNameById[row.categoryId] ?? SalonConstants.protectedCategoryCanonicalName,
                name: row.name,
                priceCents: row.priceCents,
                customBaseTenths: row.customTenths,
                stationType: StationType(rawValue: row.stationType) ?? .nailDesk
            )
        }
    }

    private static func upsertCatalogOption(
        _ option: CatalogServiceOption,
        sortOrder: Int,
        createdAtMs: Int64,
        in db: Database
    ) throws {
        let categoryId = try ensureCategoryId(named: option.categoryName, sortOrder: sortOrder, nowMs: createdAtMs, in: db)
        if var existing = try ServiceRecord.fetchOne(db, key: option.id) {
            existing.categoryId = categoryId
            existing.name = option.name
            existing.priceCents = option.priceCents
            existing.customTenths = option.customBaseTenths
            existing.stationType = option.stationType.rawValue
            existing.isDeleted = false
            try existing.update(db)
        } else {
            let record = ServiceRecord(
                id: option.id,
                categoryId: categoryId,
                name: option.name,
                priceCents: option.priceCents,
                customTenths: option.customBaseTenths,
                stationType: option.stationType.rawValue,
                appointmentReductionPct: 0,
                isDeleted: false,
                createdAtMs: createdAtMs
            )
            try record.insert(db)
        }
    }

    private static func ensureCategoryId(
        named categoryName: String,
        sortOrder: Int,
        nowMs: Int64,
        in db: Database
    ) throws -> String {
        let normalized = TextNormalizer.normalizeSingleLine(categoryName) ?? SalonConstants.protectedCategoryCanonicalName
        if normalized.caseInsensitiveCompare(SalonConstants.protectedCategoryCanonicalName) == .orderedSame {
            try DatabaseManager.ensureProtectedCategoryExists(in: db)
            return SalonConstants.protectedCategoryId
        }
        if let existing = try ServiceCategoryRecord.fetchOne(
            db,
            sql: "SELECT * FROM service_categories WHERE is_deleted = 0 AND name = ? COLLATE NOCASE LIMIT 1",
            arguments: [normalized]
        ) {
            return existing.id
        }
        let newId = "cat_\(UUID().uuidString)"
        let record = ServiceCategoryRecord(
            id: newId,
            name: normalized,
            isProtected: false,
            isDeleted: false,
            sortOrder: sortOrder,
            createdAtMs: nowMs
        )
        try record.insert(db)
        return newId
    }

    public func saveCatalogService(_ option: CatalogServiceOption, nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)) {
        guard !databaseManager.isDatabaseClosed else { return }
        do {
            try databaseManager.dbQueue.write { (db: Database) -> Void in
                let nextOrder = try ServiceCategoryRecord.fetchCount(db)
                try Self.upsertCatalogOption(option, sortOrder: nextOrder, createdAtMs: nowMs, in: db)
            }
        } catch {
            reportPersistenceError(error, context: "service catalog")
        }
    }

    public func deleteCatalogService(id: String) {
        guard !databaseManager.isDatabaseClosed else { return }
        do {
            try databaseManager.dbQueue.write { (db: Database) -> Void in
                if var existing = try ServiceRecord.fetchOne(db, key: id) {
                    existing.isDeleted = true
                    try existing.update(db)
                }
            }
        } catch {
            reportPersistenceError(error, context: "service deletion")
        }
    }

    // MARK: - Runtime State Persistence

    public func persistQueueState(
        _ state: ShiftState,
        pinHashesByTechId: [String: String],
        appendedEvent: LiveQueueEventEntry? = nil,
        nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        guard !databaseManager.isDatabaseClosed else { return }
        do {
            try databaseManager.dbQueue.write { (db: Database) -> Void in
                guard try SalonConfigRecord.fetchOne(db, key: 1) != nil else {
                    return
                }
                try Self.upsertShiftState(
                    state,
                    pinHashesByTechId: pinHashesByTechId,
                    nowMs: nowMs,
                    in: db
                )
                if let entry = appendedEvent {
                    try Self.insertEvent(entry, shiftSessionId: state.shiftSessionId, in: db)
                }
                try db.execute(
                    sql: "UPDATE salon_config SET last_reset_date = ?, updated_at_ms = ? WHERE id = 1",
                    arguments: [state.lastResetDate, nowMs]
                )
            }
        } catch {
            reportPersistenceError(error, context: "queue state")
        }
    }

    public func recordMidnightReset(
        closedShiftSessionId: String,
        newShiftSessionId: String,
        newShiftDate: String,
        state: ShiftState,
        pinHashesByTechId: [String: String],
        appendedEvent: LiveQueueEventEntry? = nil,
        nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        guard !databaseManager.isDatabaseClosed else { return }
        do {
            try databaseManager.dbQueue.write { (db: Database) -> Void in
                guard try SalonConfigRecord.fetchOne(db, key: 1) != nil else {
                    return
                }
                try db.execute(
                    sql: "UPDATE shift_sessions SET status = ?, closed_at_ms = ? WHERE id = ?",
                    arguments: [ShiftSessionStatus.autoClosed.rawValue, nowMs, closedShiftSessionId]
                )
                try db.execute(
                    sql: """
                    UPDATE service_assignments
                    SET status = ?, finished_at_ms = COALESCE(finished_at_ms, ?)
                    WHERE shift_session_id = ? AND status IN (?, ?)
                    """,
                    arguments: [
                        AssignmentStatus.autoClosed.rawValue,
                        nowMs,
                        closedShiftSessionId,
                        AssignmentStatus.active.rawValue,
                        AssignmentStatus.queued.rawValue
                    ]
                )
                if try ShiftSessionRecord.fetchOne(db, key: newShiftSessionId) == nil {
                    try ShiftSessionRecord(
                        id: newShiftSessionId,
                        shiftDate: newShiftDate,
                        status: ShiftSessionStatus.open.rawValue,
                        openedAtMs: nowMs,
                        closedAtMs: nil
                    ).insert(db)
                }
                try Self.upsertShiftState(
                    state,
                    pinHashesByTechId: pinHashesByTechId,
                    nowMs: nowMs,
                    in: db
                )
                // Clear early blockers for closed shift if any stale rows exist
                try EarlyBlockerRecord
                    .filter(Column("shift_session_id") == closedShiftSessionId)
                    .deleteAll(db)
                if let entry = appendedEvent {
                    try Self.insertEvent(entry, shiftSessionId: newShiftSessionId, in: db)
                }
                try db.execute(
                    sql: "UPDATE salon_config SET last_reset_date = ?, updated_at_ms = ? WHERE id = 1",
                    arguments: [state.lastResetDate, nowMs]
                )
            }
        } catch {
            reportPersistenceError(error, context: "midnight reset")
        }
    }

    public func updateSalonConfig(
        _ snapshot: SalonConfigUpdateSnapshot,
        nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        guard !databaseManager.isDatabaseClosed else { return }
        do {
            try databaseManager.dbQueue.write { (db: Database) -> Void in
                guard var config = try SalonConfigRecord.fetchOne(db, key: 1) else {
                    return
                }
                if let rawName = snapshot.salonName,
                   let normalized = TextNormalizer.normalizeSingleLine(rawName) {
                    config.salonName = normalized
                }
                if let rawAddress = snapshot.salonAddress {
                    config.salonAddress = TextNormalizer.normalizeSingleLine(rawAddress)
                }
                config.timezoneIdentifier = snapshot.timezoneIdentifier
                config.appLanguage = snapshot.appLanguage.rawValue
                if let authMode = snapshot.ownerAuthMode {
                    config.ownerAuthMode = authMode.rawValue
                }
                config.floorPresetMode = snapshot.renderMode.rawValue
                config.uiTheme = snapshot.uiTheme.rawValue
                config.seasonalTheme = snapshot.seasonalTheme.rawValue
                config.uniformMode = snapshot.uniformMode.rawValue
                config.uniformColorHex = snapshot.uniformColorHex
                config.floorTileStyle = snapshot.floorTileStyle.rawValue
                config.wallSlatStyle = snapshot.wallSlatStyle.rawValue
                config.ongDiaAltarStyle = snapshot.ongDiaAltarStyle.rawValue
                config.waterFountainStyle = snapshot.waterFountainStyle.rawValue
                config.extraSettingsJSON = Self.encodeExtraSettings(snapshot.extraSettings)
                config.lateRuleEnabled = snapshot.lateRuleEnabled
                config.lateRuleGraceMinutes = snapshot.lateRuleGraceMinutes
                config.appointmentReductionPct = snapshot.appointmentReductionPct
                config.bellChimeEnabled = snapshot.bellChimeEnabled
                config.rosterDensity = snapshot.rosterDensity.rawValue
                config.lastResetDate = snapshot.lastResetDate
                config.cachedTier = snapshot.cachedTier.rawValue
                config.pendingDowngradeTier = snapshot.pendingDowngradeTier?.rawValue
                config.updatedAtMs = nowMs
                try config.update(db)
            }
        } catch {
            reportPersistenceError(error, context: "salon settings")
        }
    }

    public func persistRestoredSalon(
        outcome: SafeRestoreOutcome,
        nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        let payload = outcome.restoredPayload
        let state = payload.shiftState
        let settings = payload.salonSettings
        do {
            let queue = try databaseManager.ensureOpen()
            try queue.write { (db: Database) -> Void in
                // Clear ALL existing salon tables (including services & categories) so prior salon data never leaks on overwrite.
                try EarlyBlockerRecord.deleteAll(db)
                try SplitLedgerRecord.deleteAll(db)
                try StructuredEventRecord.deleteAll(db)
                try ServiceAssignmentRecord.deleteAll(db)
                try ShiftSessionRecord.deleteAll(db)
                try ServiceRecord.deleteAll(db)
                try ServiceCategoryRecord.deleteAll(db)
                try TechnicianRecord.deleteAll(db)
                try SalonHoursRecord.deleteAll(db)
                try SalonConfigRecord.deleteAll(db)

                try DatabaseManager.ensureProtectedCategoryExists(in: db)

                let resolvedTimezone = settings?.timezoneIdentifier.flatMap { TimeZone(identifier: $0)?.identifier }
                    ?? TimeZone.current.identifier
                let resolvedFloorMode = settings?.floorPresetMode ?? FloorRenderMode.live.rawValue
                let resolvedTheme = settings?.uiTheme ?? InterfaceTheme.warmSpa.rawValue
                let resolvedSeasonal = settings?.seasonalTheme ?? SeasonalFloorTheme.none.rawValue
                let resolvedUniformMode = settings?.uniformMode ?? UniformMode.presetColors.rawValue
                let resolvedUniformHex = settings?.uniformColorHex ?? "#6F998E"
                let resolvedTile = settings?.floorTileStyle ?? FloorTileStyle.oakPlank.rawValue
                let resolvedSlat = settings?.wallSlatStyle ?? WallSlatStyle.warmOak.rawValue
                let resolvedAltar = settings?.ongDiaAltarStyle ?? OngDiaAltarStyle.none.rawValue
                let resolvedFountain = settings?.waterFountainStyle ?? WaterFountainStyle.none.rawValue
                let resolvedExtra = Self.encodeExtraSettings(settings?.extraSettings ?? [:])

                let config = SalonConfigRecord(
                    id: 1,
                    salonName: payload.salonName,
                    salonAddress: settings?.salonAddress,
                    timezoneIdentifier: resolvedTimezone,
                    appLanguage: payload.appLanguage,
                    floorPresetMode: resolvedFloorMode,
                    uiTheme: resolvedTheme,
                    seasonalTheme: resolvedSeasonal,
                    uniformMode: resolvedUniformMode,
                    uniformColorHex: resolvedUniformHex,
                    lateRuleEnabled: state.lateRule.enabled,
                    lateRuleGraceMinutes: state.lateRule.graceMinutes,
                    ownerAuthMode: payload.ownerAuthMode.rawValue,
                    ownerPinHash: nil, // Owner credential hash is sealed exclusively in Keychain Category (A)
                    cloudBackupEnabled: payload.cloudBackupEnabled,
                    cloudKeyMode: payload.cloudKeyMode == .recoveryKey ? "recovery_key" : "passphrase",
                    sourcePlatform: payload.sourcePlatform,
                    lastResetDate: state.lastResetDate,
                    cachedTier: outcome.finalSalonState.currentTier.rawValue,
                    pendingDowngradeTier: outcome.finalSalonState.pendingDowngradeTier?.rawValue,
                    appointmentReductionPct: settings?.appointmentReductionPct ?? 0,
                    bellChimeEnabled: settings?.bellChimeEnabled ?? true,
                    rosterDensity: settings?.rosterDensity ?? RosterDensity.normal.rawValue,
                    floorTileStyle: resolvedTile,
                    wallSlatStyle: resolvedSlat,
                    ongDiaAltarStyle: resolvedAltar,
                    waterFountainStyle: resolvedFountain,
                    extraSettingsJSON: resolvedExtra,
                    createdAtMs: nowMs,
                    updatedAtMs: nowMs
                )
                try config.insert(db)

                for day in 1...7 {
                    let hours = state.hoursByDay[day] ?? SalonDayHours(dayOfWeek: day, isOpen: true, openMinutes: 540, closeMinutes: 1140)
                    try SalonHoursRecord(
                        dayOfWeek: day,
                        isOpen: hours.isOpen,
                        openMinutes: hours.openMinutes,
                        closeMinutes: hours.closeMinutes
                    ).insert(db)
                }

                try Self.upsertShiftState(state, pinHashesByTechId: payload.pinHashesByTechId ?? [:], nowMs: nowMs, in: db)

                // Restore historical shifts, assignments, split ledgers, and structured events if present in backup
                if let histShifts = payload.historicalShifts {
                    for session in histShifts where try ShiftSessionRecord.fetchOne(db, key: session.id) == nil {
                        try ShiftSessionRecord(
                            id: session.id,
                            shiftDate: session.shiftDate,
                            status: session.status,
                            openedAtMs: session.openedAtMs,
                            closedAtMs: session.closedAtMs
                        ).insert(db)
                    }
                }
                if let histServices = payload.historicalServices {
                    for svc in histServices {
                        if try ShiftSessionRecord.fetchOne(db, key: svc.shiftSessionId) == nil {
                            try ShiftSessionRecord(
                                id: svc.shiftSessionId,
                                shiftDate: state.shiftDate,
                                status: ShiftSessionStatus.autoClosed.rawValue,
                                openedAtMs: svc.createdAtMs,
                                closedAtMs: svc.finishedAtMs ?? svc.createdAtMs
                            ).insert(db)
                        }
                        try ServiceAssignmentRecord(
                            id: svc.id,
                            shiftSessionId: svc.shiftSessionId,
                            clientGroupId: svc.clientGroupId,
                            rootClientGroupId: svc.rootClientGroupId,
                            serviceId: nil,
                            serviceNameSnapshot: svc.serviceName,
                            priceCentsSnapshot: svc.priceCents,
                            stationType: svc.stationType.rawValue,
                            baseTenths: svc.baseTenths,
                            reductionPct: svc.reductionPct,
                            finalTenths: svc.finalTenths,
                            status: svc.status.rawValue,
                            isAppointment: svc.isAppointment,
                            assignedTechId: svc.assignedTechId,
                            queueOrder: svc.queueOrder,
                            serviceSequenceId: svc.serviceSequenceId,
                            assignedAtMs: svc.createdAtMs,
                            finishedAtMs: svc.finishedAtMs
                        ).save(db)
                        for (index, entry) in svc.splitLedger.enumerated() where state.technicians[entry.techId] != nil {
                            try SplitLedgerRecord(
                                id: "\(svc.id)_split_\(index)_\(entry.techId)",
                                assignmentId: svc.id,
                                techId: entry.techId,
                                creditedTenths: entry.creditedTenths,
                                earnedWhileLate: entry.earnedWhileLate
                            ).save(db)
                        }
                    }
                }
                if let events = payload.structuredEvents {
                    for ev in events where try ShiftSessionRecord.fetchOne(db, key: ev.shiftSessionId) != nil {
                        try StructuredEventRecord(
                            id: ev.id,
                            shiftSessionId: ev.shiftSessionId,
                            eventType: ev.eventType,
                            payloadJson: ev.payloadJson,
                            occurredAtMs: ev.occurredAtMs
                        ).save(db)
                    }
                }

                // Restore custom catalog services (or seed starter catalog if restoring a v1 archive without catalogServices)
                if let restoredCatalog = payload.catalogServices, !restoredCatalog.isEmpty {
                    for (idx, option) in restoredCatalog.enumerated() {
                        try Self.upsertCatalogOption(option, sortOrder: idx, createdAtMs: nowMs + Int64(idx), in: db)
                    }
                } else {
                    _ = try Self.loadOrSeedCatalogServices(in: db, nowMs: nowMs)
                }
            }
        } catch {
            reportPersistenceError(error, context: "restored salon")
        }
    }

    // MARK: - Historical Shift Report Lookup

    public struct HistoricalShiftData: Equatable, Sendable {
        public let summary: ShiftMetricsSummary
        public let events: [LiveQueueEventEntry]
    }

    public func loadHistoricalShift(
        forShiftDate dateString: String,
        techNamesById: [String: String]
    ) -> HistoricalShiftData? {
        guard !databaseManager.isDatabaseClosed else { return nil }
        return try? databaseManager.dbQueue.read { (db: Database) -> HistoricalShiftData? in
            let sessions = try ShiftSessionRecord
                .filter(Column("shift_date") == dateString)
                .order(Column("opened_at_ms").desc)
                .fetchAll(db)
            guard let primarySession = sessions.first else {
                return nil
            }
            let sessionIds = sessions.map(\.id)
            let assignmentRows = try ServiceAssignmentRecord
                .filter(sessionIds.contains(Column("shift_session_id")))
                .order(Column("assigned_at_ms").asc, Column("service_sequence_id").asc)
                .fetchAll(db)
            let assignmentIds = assignmentRows.map(\.id)
            let ledgerRows = assignmentIds.isEmpty
                ? []
                : try SplitLedgerRecord
                    .filter(assignmentIds.contains(Column("assignment_id")))
                    .fetchAll(db)
            let ledgerByAssignment = Dictionary(grouping: ledgerRows, by: \.assignmentId)

            let services: [QueueServiceItem] = assignmentRows.map { row in
                let entries = (ledgerByAssignment[row.id] ?? []).map {
                    SplitLedgerEntry(
                        techId: $0.techId,
                        creditedTenths: $0.creditedTenths,
                        earnedWhileLate: $0.earnedWhileLate
                    )
                }
                let holderId = row.assignedTechId ?? entries.first?.techId ?? ""
                return QueueServiceItem(
                    id: row.id,
                    shiftSessionId: primarySession.id,
                    assignedTechId: holderId,
                    clientGroupId: row.clientGroupId,
                    rootClientGroupId: row.rootClientGroupId,
                    serviceName: row.serviceNameSnapshot,
                    priceCents: row.priceCentsSnapshot,
                    stationType: StationType(rawValue: row.stationType) ?? .nailDesk,
                    baseTenths: row.baseTenths,
                    reductionPct: row.reductionPct,
                    finalTenths: row.finalTenths,
                    isAppointment: row.isAppointment,
                    status: AssignmentStatus(rawValue: row.status) ?? .finished,
                    queueOrder: row.queueOrder,
                    createdAtMs: row.assignedAtMs,
                    serviceSequenceId: row.serviceSequenceId,
                    finishedAtMs: row.finishedAtMs,
                    splitLedger: entries
                )
            }

            let eventRows = try StructuredEventRecord
                .filter(sessionIds.contains(Column("shift_session_id")))
                .order(Column("occurred_at_ms").desc, Column.rowID.desc)
                .fetchAll(db)
            let decoder = JSONDecoder()
            let events: [LiveQueueEventEntry] = eventRows.compactMap { row in
                guard let data = row.payloadJson.data(using: .utf8),
                      let payload = try? decoder.decode(StructuredEventPayload.self, from: data) else {
                    return nil
                }
                return LiveQueueEventEntry(
                    id: row.id,
                    event: payload,
                    timestamp: Date(timeIntervalSince1970: Double(row.occurredAtMs) / 1000.0)
                )
            }

            let isOpen = sessions.contains { $0.status == ShiftSessionStatus.open.rawValue }
            let summary = ShiftMetricsCalculator.calculate(
                shiftSessionId: primarySession.id,
                shiftDate: dateString,
                isInProgress: isOpen,
                services: services,
                techNamesById: techNamesById
            )
            return HistoricalShiftData(summary: summary, events: events)
        }
    }

    // MARK: - Internal SQLite Helpers

    private static func ensureShiftSession(_ state: ShiftState, nowMs: Int64, in db: Database) throws {
        if try ShiftSessionRecord.fetchOne(db, key: state.shiftSessionId) == nil {
            try ShiftSessionRecord(
                id: state.shiftSessionId,
                shiftDate: state.shiftDate,
                status: ShiftSessionStatus.open.rawValue,
                openedAtMs: nowMs,
                closedAtMs: nil
            ).insert(db)
        }
    }

    private static func upsertShiftState(
        _ state: ShiftState,
        pinHashesByTechId: [String: String],
        nowMs: Int64,
        in db: Database
    ) throws {
        try ensureShiftSession(state, nowMs: nowMs, in: db)

        // 1) Technicians
        let existingTechs = try TechnicianRecord.fetchAll(db)
        let existingById = Dictionary(uniqueKeysWithValues: existingTechs.map { ($0.id, $0) })
        var nextCreationSeq = (existingTechs.map(\.creationSeq).max() ?? -1) + 1

        var usedCreationSeqs = Set(existingTechs.map(\.creationSeq))
        for (techId, tech) in state.technicians.sorted(by: { $0.key < $1.key }) {
            let existing = existingById[techId]
            let creationSeq: Int
            if let existingSeq = existing?.creationSeq {
                creationSeq = existingSeq
            } else if tech.creationSeq > 0 && !usedCreationSeqs.contains(tech.creationSeq) {
                creationSeq = tech.creationSeq
                usedCreationSeqs.insert(creationSeq)
                nextCreationSeq = max(nextCreationSeq, creationSeq + 1)
            } else {
                while usedCreationSeqs.contains(nextCreationSeq) {
                    nextCreationSeq += 1
                }
                creationSeq = nextCreationSeq
                usedCreationSeqs.insert(creationSeq)
                nextCreationSeq += 1
            }
            let createdAt = existing?.createdAtMs ?? (tech.createdAtMs > 0 ? tech.createdAtMs : nowMs)
            let resolvedPinHash = pinHashesByTechId[techId] ?? existing?.pinHash ?? ""

            let record = TechnicianRecord(
                id: tech.id,
                displayName: tech.displayName,
                presetId: tech.presetId,
                creationSeq: creationSeq,
                pinHash: resolvedPinHash,
                activeStatus: tech.activeStatus.rawValue,
                isClockedIn: tech.isClockedIn,
                queueState: tech.queueState.rawValue,
                queueOrder: tech.sequenceId,
                isLateActive: tech.isLateActive,
                latePermanentlyCleared: tech.latePermanentlyCleared,
                clockedInAtMs: tech.clockInTimeMs,
                turnPointsTenths: tech.turnPointsTenths,
                breakStartedAtMs: tech.breakStartedAtMs,
                breakRemark: tech.breakRemark?.rawValue,
                lateSinceMs: tech.lateSinceMs,
                createdAtMs: createdAt,
                updatedAtMs: nowMs
            )
            try record.save(db)
        }

        // 2) Early Blockers for active shift (preserve existing satisfied_at_ms timestamps)
        let existingBlockers = try EarlyBlockerRecord
            .filter(Column("shift_session_id") == state.shiftSessionId)
            .fetchAll(db)
        let existingBlockerById = Dictionary(uniqueKeysWithValues: existingBlockers.map { ($0.id, $0) })
        var activeBlockerIds: Set<String> = []

        for (lateTechId, tech) in state.technicians {
            for blockerTechId in tech.earlyBlockerIds where state.technicians[blockerTechId] != nil {
                let blockerId = "\(state.shiftSessionId)_\(lateTechId)_\(blockerTechId)"
                activeBlockerIds.insert(blockerId)
                let isSatisfied = tech.satisfiedBlockerIds.contains(blockerTechId)
                let prior = existingBlockerById[blockerId]
                let satisfiedAt: Int64? = isSatisfied ? (prior?.satisfiedAtMs ?? nowMs) : nil
                let blockerRecord = EarlyBlockerRecord(
                    id: blockerId,
                    shiftSessionId: state.shiftSessionId,
                    lateTechId: lateTechId,
                    blockerTechId: blockerTechId,
                    isSatisfied: isSatisfied,
                    satisfiedAtMs: satisfiedAt,
                    createdAtMs: prior?.createdAtMs ?? tech.lateSinceMs ?? nowMs
                )
                try blockerRecord.save(db)
            }
        }
        let staleBlockerIds = existingBlockers.map(\.id).filter { !activeBlockerIds.contains($0) }
        if !staleBlockerIds.isEmpty {
            try EarlyBlockerRecord
                .filter(staleBlockerIds.contains(Column("id")))
                .deleteAll(db)
        }

        // 3) Service Assignments & Split Ledgers
        var knownSessionIds: Set<String> = [state.shiftSessionId]
        for (_, svc) in state.services {
            if !knownSessionIds.contains(svc.shiftSessionId) {
                if try ShiftSessionRecord.fetchOne(db, key: svc.shiftSessionId) == nil {
                    try ShiftSessionRecord(
                        id: svc.shiftSessionId,
                        shiftDate: state.shiftDate,
                        status: ShiftSessionStatus.open.rawValue,
                        openedAtMs: svc.createdAtMs,
                        closedAtMs: nil
                    ).insert(db)
                }
                knownSessionIds.insert(svc.shiftSessionId)
            }

            let assignmentRecord = ServiceAssignmentRecord(
                id: svc.id,
                shiftSessionId: svc.shiftSessionId,
                clientGroupId: svc.clientGroupId,
                rootClientGroupId: svc.rootClientGroupId,
                serviceId: nil,
                serviceNameSnapshot: svc.serviceName,
                priceCentsSnapshot: svc.priceCents,
                stationType: svc.stationType.rawValue,
                baseTenths: svc.baseTenths,
                reductionPct: svc.reductionPct,
                finalTenths: svc.finalTenths,
                status: svc.status.rawValue,
                isAppointment: svc.isAppointment,
                assignedTechId: svc.assignedTechId,
                queueOrder: svc.queueOrder,
                serviceSequenceId: svc.serviceSequenceId,
                assignedAtMs: svc.createdAtMs,
                finishedAtMs: svc.finishedAtMs
            )
            try assignmentRecord.save(db)

            try SplitLedgerRecord
                .filter(Column("assignment_id") == svc.id)
                .deleteAll(db)

            for (index, entry) in svc.splitLedger.enumerated() where state.technicians[entry.techId] != nil {
                let ledgerRecord = SplitLedgerRecord(
                    id: "\(svc.id)_split_\(index)_\(entry.techId)",
                    assignmentId: svc.id,
                    techId: entry.techId,
                    creditedTenths: entry.creditedTenths,
                    earnedWhileLate: entry.earnedWhileLate
                )
                try ledgerRecord.insert(db)
            }
        }
    }

    private static func insertEvent(_ entry: LiveQueueEventEntry, shiftSessionId: String, in db: Database) throws {
        let data = try JSONEncoder().encode(entry.event)
        let json = String(data: data, encoding: .utf8) ?? "{}"
        let record = StructuredEventRecord(
            id: entry.id,
            shiftSessionId: shiftSessionId,
            eventType: entry.event.type.rawValue,
            payloadJson: json,
            occurredAtMs: Int64(entry.timestamp.timeIntervalSince1970 * 1000)
        )
        try record.save(db)
    }
}

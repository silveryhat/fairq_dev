import Foundation
import GRDB

/// Manages the local SQLite database inside a dedicated Application Support directory
/// with `NSURLIsExcludedFromBackupKey = true` enforced on the directory and SQLite/WAL/SHM files.
public final class DatabaseManager: @unchecked Sendable {
    public static let defaultDirectoryName = "FairQSalon"
    public static let databaseFileName = "fairq_salon.sqlite"

    public let directoryURL: URL
    public let databaseURL: URL
    public private(set) var dbQueue: DatabaseQueue
    private let stateLock = NSLock()
    private var _isClosed: Bool = false

    public var isDatabaseClosed: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return _isClosed
    }

    public static func defaultDirectoryURL(fileManager: FileManager = .default) throws -> URL {
        let appSupport = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return appSupport.appendingPathComponent(defaultDirectoryName, isDirectory: true)
    }

    private static func makeConfiguration() -> Configuration {
        var config = Configuration()
        config.foreignKeysEnabled = true
        config.prepareDatabase { db in
            try db.execute(sql: "PRAGMA journal_mode = WAL")
            try db.execute(sql: "PRAGMA synchronous = NORMAL")
        }
        return config
    }

    private static func openAndMigrate(
        directoryURL: URL,
        databaseURL: URL,
        fileManager: FileManager
    ) throws -> DatabaseQueue {
        try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        try applyBackupExclusion(to: directoryURL)

        let queue = try DatabaseQueue(path: databaseURL.path, configuration: makeConfiguration())
        try migrator.migrate(queue)
        try queue.write { db in
            try ensureProtectedCategoryExists(in: db)
        }
        return queue
    }

    public init(directoryURL: URL? = nil, fileManager: FileManager = .default) throws {
        let resolvedDir = try directoryURL ?? Self.defaultDirectoryURL(fileManager: fileManager)
        self.directoryURL = resolvedDir
        self.databaseURL = resolvedDir.appendingPathComponent(Self.databaseFileName)
        self.dbQueue = try Self.openAndMigrate(
            directoryURL: resolvedDir,
            databaseURL: self.databaseURL,
            fileManager: fileManager
        )
        try excludeDatabaseFilesFromBackup(fileManager: fileManager)
    }

    public enum DatabaseManagerError: Error, Equatable {
        case databaseClosed
    }

    /// Synchronized read helper preventing TOCTOU races against `closeForFactoryReset()` / `ensureOpen()`.
    public func readIfOpen<T>(_ block: (Database) throws -> T) throws -> T? {
        stateLock.lock()
        guard !_isClosed else {
            stateLock.unlock()
            return nil
        }
        let queue = dbQueue
        stateLock.unlock()
        return try queue.read(block)
    }

    /// Synchronized write helper preventing TOCTOU races against `closeForFactoryReset()` / `ensureOpen()`.
    public func writeIfOpen<T>(_ block: (Database) throws -> T) throws -> T? {
        stateLock.lock()
        guard !_isClosed else {
            stateLock.unlock()
            return nil
        }
        let queue = dbQueue
        stateLock.unlock()
        return try queue.write(block)
    }

    /// Closes the live `DatabaseQueue` before deleting SQLite/WAL/SHM files so a subsequent
    /// same-session restore or quick setup can reopen a clean database without SQLite I/O errors.
    public func closeForFactoryReset(fileManager: FileManager = .default) throws {
        stateLock.lock()
        defer { stateLock.unlock() }
        if !_isClosed {
            try dbQueue.close()
            _isClosed = true
        }
        try Self.deleteDatabaseFiles(at: directoryURL, fileManager: fileManager)
    }

    /// Ensures the SQLite database connection is open (reopening and migrating if previously closed
    /// by a same-session Factory Reset).
    @discardableResult
    public func ensureOpen(fileManager: FileManager = .default) throws -> DatabaseQueue {
        stateLock.lock()
        defer { stateLock.unlock() }
        if !_isClosed {
            return dbQueue
        }
        let reopened = try Self.openAndMigrate(
            directoryURL: directoryURL,
            databaseURL: databaseURL,
            fileManager: fileManager
        )
        self.dbQueue = reopened
        self._isClosed = false
        try excludeDatabaseFilesFromBackup(fileManager: fileManager)
        return reopened
    }

    /// Ensures `NSURLIsExcludedFromBackupKey = true` on the database directory and any
    /// existing `.sqlite`, `-wal`, and `-shm` files.
    public func excludeDatabaseFilesFromBackup(fileManager: FileManager = .default) throws {
        try Self.applyBackupExclusion(to: directoryURL)
        let candidateURLs = [
            databaseURL,
            URL(fileURLWithPath: databaseURL.path + "-wal"),
            URL(fileURLWithPath: databaseURL.path + "-shm")
        ]
        for url in candidateURLs where fileManager.fileExists(atPath: url.path) {
            try Self.applyBackupExclusion(to: url)
        }
    }

    private static func applyBackupExclusion(to url: URL) throws {
        var mutableURL = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try mutableURL.setResourceValues(values)
    }

    /// Auto-creates or repairs the protected `"Add-ons / Custom"` category if missing,
    /// soft-deleted, renamed, or stripped of its `is_protected` flag.
    public func ensureProtectedCategoryExists() throws {
        _ = try writeIfOpen { db in
            try Self.ensureProtectedCategoryExists(in: db)
        }
    }

    public static func ensureProtectedCategoryExists(in db: Database) throws {
        let nowMs = Int64(Date().timeIntervalSince1970 * 1000)
        if let existing = try ServiceCategoryRecord.fetchOne(db, key: SalonConstants.protectedCategoryId) {
            if existing.isDeleted || !existing.isProtected || existing.name != SalonConstants.protectedCategoryCanonicalName {
                var repaired = existing
                repaired.name = SalonConstants.protectedCategoryCanonicalName
                repaired.isProtected = true
                repaired.isDeleted = false
                try repaired.update(db)
            }
        } else {
            let record = ServiceCategoryRecord(
                id: SalonConstants.protectedCategoryId,
                name: SalonConstants.protectedCategoryCanonicalName,
                isProtected: true,
                isDeleted: false,
                sortOrder: 9999,
                createdAtMs: nowMs
            )
            try record.insert(db)
        }
    }

    /// Deletes the SQLite, WAL, and SHM files from disk (used by Factory Reset).
    public static func deleteDatabaseFiles(at directoryURL: URL, fileManager: FileManager = .default) throws {
        let base = directoryURL.appendingPathComponent(databaseFileName).path
        for path in [base, base + "-wal", base + "-shm"] where fileManager.fileExists(atPath: path) {
            try fileManager.removeItem(atPath: path)
        }
    }

    // MARK: - Migrations

    public static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()

        migrator.registerMigration("v1_initial_schema") { db in
            try db.create(table: "salon_config") { t in
                t.column("id", .integer).primaryKey().check { $0 == 1 }
                t.column("salon_name", .text).notNull()
                t.column("salon_address", .text)
                t.column("timezone_identifier", .text).notNull()
                t.column("app_language", .text).notNull().defaults(to: "en")
                t.column("floor_preset_mode", .text).notNull().defaults(to: "live")
                t.column("ui_theme", .text).notNull().defaults(to: "warm_spa")
                t.column("seasonal_theme", .text).notNull().defaults(to: "none")
                t.column("uniform_mode", .text).notNull().defaults(to: "preset_colors")
                t.column("uniform_color_hex", .text)
                t.column("late_rule_enabled", .boolean).notNull().defaults(to: true)
                t.column("late_rule_grace_minutes", .integer).notNull().defaults(to: 15)
                t.column("owner_auth_mode", .text).notNull().defaults(to: "pin6")
                t.column("owner_pin_hash", .text)
                t.column("cloud_backup_enabled", .boolean).notNull().defaults(to: false)
                t.column("cloud_key_mode", .text).notNull().defaults(to: "passphrase")
                t.column("source_platform", .text).notNull().defaults(to: "ios")
                t.column("last_reset_date", .text)
                t.column("cached_tier", .text).notNull().defaults(to: "free")
                t.column("pending_downgrade_tier", .text)
                t.column("created_at_ms", .integer).notNull()
                t.column("updated_at_ms", .integer).notNull()
            }

            try db.create(table: "salon_hours") { t in
                t.column("day_of_week", .integer).primaryKey()
                t.column("is_open", .boolean).notNull().defaults(to: true)
                t.column("open_minutes", .integer).notNull().defaults(to: 570)
                t.column("close_minutes", .integer).notNull().defaults(to: 1170)
            }

            try db.create(table: "technicians") { t in
                t.column("id", .text).primaryKey()
                t.column("display_name", .text).notNull()
                t.column("preset_id", .text).notNull()
                t.column("creation_seq", .integer).notNull().unique()
                t.column("pin_hash", .text).notNull()
                t.column("active_status", .text).notNull().defaults(to: "active")
                t.column("is_clocked_in", .boolean).notNull().defaults(to: false)
                t.column("queue_state", .text).notNull().defaults(to: "idle")
                t.column("queue_order", .integer).notNull().defaults(to: 0)
                t.column("is_late_active", .boolean).notNull().defaults(to: false)
                t.column("late_permanently_cleared", .boolean).notNull().defaults(to: false)
                t.column("clocked_in_at_ms", .integer)
                t.column("created_at_ms", .integer).notNull()
                t.column("updated_at_ms", .integer).notNull()
            }
            try db.create(index: "idx_technicians_status", on: "technicians", columns: ["active_status"])

            try db.create(table: "service_categories") { t in
                t.column("id", .text).primaryKey()
                t.column("name", .text).notNull()
                t.column("is_protected", .boolean).notNull().defaults(to: false)
                t.column("is_deleted", .boolean).notNull().defaults(to: false)
                t.column("sort_order", .integer).notNull().defaults(to: 0)
                t.column("created_at_ms", .integer).notNull()
            }

            try db.create(table: "services") { t in
                t.column("id", .text).primaryKey()
                t.column("category_id", .text).notNull().references("service_categories", onDelete: .restrict)
                t.column("name", .text).notNull()
                t.column("price_cents", .integer).notNull().defaults(to: 0)
                t.column("custom_tenths", .integer)
                t.column("station_type", .text).notNull().defaults(to: "nail_desk")
                t.column("appointment_reduction_pct", .integer).notNull().defaults(to: 0)
                t.column("is_deleted", .boolean).notNull().defaults(to: false)
                t.column("created_at_ms", .integer).notNull()
            }
            try db.create(index: "idx_services_category", on: "services", columns: ["category_id"])

            try db.create(table: "shift_sessions") { t in
                t.column("id", .text).primaryKey()
                t.column("shift_date", .text).notNull()
                t.column("status", .text).notNull().defaults(to: "open")
                t.column("opened_at_ms", .integer).notNull()
                t.column("closed_at_ms", .integer)
            }
            try db.create(index: "idx_shift_sessions_date", on: "shift_sessions", columns: ["shift_date"])

            try db.create(table: "service_assignments") { t in
                t.column("id", .text).primaryKey()
                t.column("shift_session_id", .text).notNull().references("shift_sessions", onDelete: .cascade)
                t.column("client_group_id", .text).notNull()
                t.column("root_client_group_id", .text).notNull()
                t.column("service_id", .text).references("services", onDelete: .setNull)
                t.column("service_name_snapshot", .text).notNull()
                t.column("price_cents_snapshot", .integer).notNull()
                t.column("station_type", .text).notNull()
                t.column("base_tenths", .integer).notNull()
                t.column("reduction_pct", .integer).notNull().defaults(to: 0)
                t.column("final_tenths", .integer).notNull()
                t.column("status", .text).notNull().defaults(to: "active")
                t.column("is_appointment", .boolean).notNull().defaults(to: false)
                t.column("assigned_at_ms", .integer).notNull()
                t.column("finished_at_ms", .integer)
            }
            try db.create(index: "idx_assignments_shift", on: "service_assignments", columns: ["shift_session_id"])
            try db.create(index: "idx_assignments_root_group", on: "service_assignments", columns: ["root_client_group_id"])

            try db.create(table: "split_ledger") { t in
                t.column("id", .text).primaryKey()
                t.column("assignment_id", .text).notNull().references("service_assignments", onDelete: .cascade)
                t.column("tech_id", .text).notNull().references("technicians", onDelete: .restrict)
                t.column("credited_tenths", .integer).notNull()
                t.column("earned_while_late", .boolean).notNull().defaults(to: false)
            }
            try db.create(index: "idx_split_ledger_assignment", on: "split_ledger", columns: ["assignment_id"])
            try db.create(index: "idx_split_ledger_tech", on: "split_ledger", columns: ["tech_id"])

            try db.create(table: "structured_events") { t in
                t.column("id", .text).primaryKey()
                t.column("shift_session_id", .text).notNull().references("shift_sessions", onDelete: .cascade)
                t.column("event_type", .text).notNull()
                t.column("payload_json", .text).notNull()
                t.column("occurred_at_ms", .integer).notNull()
            }
            try db.create(index: "idx_events_shift_time", on: "structured_events", columns: ["shift_session_id", "occurred_at_ms"])

            try db.create(table: "early_blockers") { t in
                t.column("id", .text).primaryKey()
                t.column("shift_session_id", .text).notNull().references("shift_sessions", onDelete: .cascade)
                t.column("late_tech_id", .text).notNull().references("technicians", onDelete: .cascade)
                t.column("blocker_tech_id", .text).notNull().references("technicians", onDelete: .cascade)
                t.column("is_satisfied", .boolean).notNull().defaults(to: false)
                t.column("satisfied_at_ms", .integer)
                t.column("created_at_ms", .integer).notNull()
            }
            try db.create(index: "idx_early_blockers_shift_late", on: "early_blockers", columns: ["shift_session_id", "late_tech_id"])

            try Self.ensureProtectedCategoryExists(in: db)
        }

        migrator.registerMigration("v2_runtime_persistence_columns") { db in
            try db.alter(table: "salon_config") { t in
                t.add(column: "appointment_reduction_pct", .integer).notNull().defaults(to: 0)
                t.add(column: "bell_chime_enabled", .boolean).notNull().defaults(to: true)
                t.add(column: "roster_density", .text).notNull().defaults(to: "normal")
            }

            try db.alter(table: "technicians") { t in
                t.add(column: "turn_points_tenths", .integer).notNull().defaults(to: 0)
                t.add(column: "break_started_at_ms", .integer)
                t.add(column: "break_remark", .text)
                t.add(column: "late_since_ms", .integer)
            }

            try db.alter(table: "service_assignments") { t in
                t.add(column: "assigned_tech_id", .text)
                t.add(column: "queue_order", .integer).notNull().defaults(to: 0)
                t.add(column: "service_sequence_id", .integer).notNull().defaults(to: 0)
            }
        }

        migrator.registerMigration("v3_decor_settings_and_indexes") { db in
            try db.alter(table: "salon_config") { t in
                t.add(column: "floor_tile_style", .text).notNull().defaults(to: "oak_plank")
                t.add(column: "wall_slat_style", .text).notNull().defaults(to: "warm_oak")
                t.add(column: "ong_dia_altar_style", .text).notNull().defaults(to: "none")
                t.add(column: "water_fountain_style", .text).notNull().defaults(to: "none")
                t.add(column: "extra_settings_json", .text).notNull().defaults(to: "{}")
            }

            try db.create(
                index: "idx_shift_sessions_status_opened",
                on: "shift_sessions",
                columns: ["status", "opened_at_ms"],
                ifNotExists: true
            )
            try db.create(
                index: "idx_assignments_shift_status",
                on: "service_assignments",
                columns: ["shift_session_id", "status"],
                ifNotExists: true
            )
            try db.create(
                index: "idx_services_deleted_created",
                on: "services",
                columns: ["is_deleted", "created_at_ms"],
                ifNotExists: true
            )
            try db.create(
                index: "idx_early_blockers_blocker",
                on: "early_blockers",
                columns: ["blocker_tech_id"],
                ifNotExists: true
            )
        }

        return migrator
    }
}

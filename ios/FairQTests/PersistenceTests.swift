import XCTest
import GRDB
@testable import FairQApp

private final class InMemoryKeychainStore: KeychainStoring, @unchecked Sendable {
    private var storage: [KeychainCategory: [String: String]] = [:]
    private let lock = NSLock()

    func setString(_ value: String, category: KeychainCategory, key: String) throws {
        lock.lock()
        defer { lock.unlock() }
        storage[category, default: [:]][key] = value
    }

    func getString(category: KeychainCategory, key: String) throws -> String? {
        lock.lock()
        defer { lock.unlock() }
        return storage[category]?[key]
    }

    func removeValue(category: KeychainCategory, key: String) throws {
        lock.lock()
        defer { lock.unlock() }
        storage[category]?[key] = nil
    }

    func purge(category: KeychainCategory) throws {
        lock.lock()
        defer { lock.unlock() }
        storage[category] = nil
    }
}

final class PersistenceTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("FairQTests_\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDownWithError() throws {
        if let tempDir, FileManager.default.fileExists(atPath: tempDir.path) {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    func testDatabaseMigrationsCreateAllTablesAndExcludeFromBackup() throws {
        let manager = try DatabaseManager(directoryURL: tempDir)

        // Verify directory and SQLite files have NSURLIsExcludedFromBackupKey = true
        let dirValues = try tempDir.resourceValues(forKeys: [.isExcludedFromBackupKey])
        XCTAssertEqual(dirValues.isExcludedFromBackup, true)

        let dbValues = try manager.databaseURL.resourceValues(forKeys: [.isExcludedFromBackupKey])
        XCTAssertEqual(dbValues.isExcludedFromBackup, true)

        // Trigger a write so WAL/SHM files exist, then re-verify backup exclusion
        try manager.dbQueue.write { db in
            try db.execute(
                sql: """
                INSERT INTO shift_sessions (id, shift_date, status, opened_at_ms)
                VALUES (?, ?, ?, ?)
                """,
                arguments: ["shift_1", "2026-12-16", "open", 1_700_000_000_000]
            )
        }
        try manager.excludeDatabaseFilesFromBackup()

        let walURL = URL(fileURLWithPath: manager.databaseURL.path + "-wal")
        if FileManager.default.fileExists(atPath: walURL.path) {
            let walValues = try walURL.resourceValues(forKeys: [.isExcludedFromBackupKey])
            XCTAssertEqual(walValues.isExcludedFromBackup, true)
        }

        // Verify all 10 schema tables exist
        let tables = try manager.dbQueue.read { db in
            try String.fetchAll(db, sql: "SELECT name FROM sqlite_master WHERE type='table'")
        }
        let expectedTables: Set<String> = [
            "salon_config",
            "salon_hours",
            "technicians",
            "service_categories",
            "services",
            "shift_sessions",
            "service_assignments",
            "split_ledger",
            "structured_events",
            "early_blockers"
        ]
        XCTAssertTrue(expectedTables.isSubset(of: Set(tables)))
    }

    func testProtectedCategoryCreatedAndAutoRepaired() throws {
        let manager = try DatabaseManager(directoryURL: tempDir)

        // 1. Created automatically on migration
        let initial = try manager.dbQueue.read { db in
            try ServiceCategoryRecord.fetchOne(db, key: SalonConstants.protectedCategoryId)
        }
        XCTAssertNotNil(initial)
        XCTAssertEqual(initial?.name, SalonConstants.protectedCategoryCanonicalName)
        XCTAssertEqual(initial?.isProtected, true)
        XCTAssertEqual(initial?.isDeleted, false)

        // 2. Corrupt it (rename, soft-delete, strip protection) -> verify auto-repair
        try manager.dbQueue.write { db in
            try db.execute(
                sql: "UPDATE service_categories SET name = 'Tampered', is_protected = 0, is_deleted = 1 WHERE id = ?",
                arguments: [SalonConstants.protectedCategoryId]
            )
        }
        try manager.ensureProtectedCategoryExists()

        let repaired = try manager.dbQueue.read { db in
            try ServiceCategoryRecord.fetchOne(db, key: SalonConstants.protectedCategoryId)
        }
        XCTAssertEqual(repaired?.name, SalonConstants.protectedCategoryCanonicalName)
        XCTAssertEqual(repaired?.isProtected, true)
        XCTAssertEqual(repaired?.isDeleted, false)

        // 3. Delete row completely -> verify auto-repair recreates it
        try manager.dbQueue.write { db in
            try db.execute(
                sql: "DELETE FROM service_categories WHERE id = ?",
                arguments: [SalonConstants.protectedCategoryId]
            )
        }
        try manager.ensureProtectedCategoryExists()

        let recreated = try manager.dbQueue.read { db in
            try ServiceCategoryRecord.fetchOne(db, key: SalonConstants.protectedCategoryId)
        }
        XCTAssertNotNil(recreated)
        XCTAssertEqual(recreated?.isProtected, true)
    }

    func testDeterministicStarterPresetCycling() {
        XCTAssertEqual(SalonConstants.starterPresetId(forCreationSeq: 0), "tech_f_01")
        XCTAssertEqual(SalonConstants.starterPresetId(forCreationSeq: 5), "tech_f_06")
        XCTAssertEqual(SalonConstants.starterPresetId(forCreationSeq: 6), "tech_m_01")
        XCTAssertEqual(SalonConstants.starterPresetId(forCreationSeq: 11), "tech_m_06")
        XCTAssertEqual(SalonConstants.starterPresetId(forCreationSeq: 12), "tech_f_01")
    }

    func testCleanInstallOrphanPurgeWipesAAndBRetainsC() throws {
        let keychain = InMemoryKeychainStore()
        try keychain.set("owner_hash_123", for: .ownerCredentialHash)
        try keychain.set("RECOVERY-KEY-ABC", for: .localRecoveryKey)
        try keychain.set("2026-12-15", for: .lastUnlockedDate)
        try keychain.set("true", for: .biometricsEnabled)
        try keychain.set("pro", for: .storeVerifiedTier)
        try keychain.set("2027-01-15T00:00:00Z", for: .expectedPeriodExpirationDate)

        // Launch when SQLite DB does NOT exist -> triggers Clean Install Orphan Purge
        let firstLaunch = try PersistenceBootstrap.launch(directoryURL: tempDir, keychainStore: keychain)
        XCTAssertTrue(firstLaunch.didRunOrphanPurge)

        // Category A and B must be wiped
        XCTAssertNil(try keychain.get(.ownerCredentialHash))
        XCTAssertNil(try keychain.get(.localRecoveryKey))
        XCTAssertNil(try keychain.get(.lastUnlockedDate))
        XCTAssertNil(try keychain.get(.biometricsEnabled))

        // Category C must be retained
        XCTAssertEqual(try keychain.get(.storeVerifiedTier), "pro")
        XCTAssertEqual(try keychain.get(.expectedPeriodExpirationDate), "2027-01-15T00:00:00Z")

        // Re-populate A and B now that SQLite DB exists, then relaunch -> must NOT purge
        try keychain.set("owner_hash_new", for: .ownerCredentialHash)
        try keychain.set("2026-12-16", for: .lastUnlockedDate)

        let secondLaunch = try PersistenceBootstrap.launch(directoryURL: tempDir, keychainStore: keychain)
        XCTAssertFalse(secondLaunch.didRunOrphanPurge)
        XCTAssertEqual(try keychain.get(.ownerCredentialHash), "owner_hash_new")
        XCTAssertEqual(try keychain.get(.lastUnlockedDate), "2026-12-16")
        XCTAssertEqual(try keychain.get(.storeVerifiedTier), "pro")
    }

    func testRealKeychainStorePartitioning() throws {
        let store = KeychainStore(servicePrefix: "com.fairq.tests.\(UUID().uuidString)")
        addTeardownBlock {
            try? store.purge(category: .portableA)
            try? store.purge(category: .deviceLocalB)
            try? store.purge(category: .entitlementC)
        }

        do {
            try store.set("hash_a", for: .ownerCredentialHash)
        } catch KeychainStoreError.unexpectedStatus(errSecMissingEntitlement) {
            throw XCTSkip("Keychain entitlements unavailable in unsigned simulator build (-34018)")
        }

        try store.set("locked_b", for: .lastUnlockedDate)
        try store.set("standard", for: .storeVerifiedTier)

        try store.performCleanInstallOrphanPurge()

        XCTAssertNil(try store.get(.ownerCredentialHash))
        XCTAssertNil(try store.get(.lastUnlockedDate))
        XCTAssertEqual(try store.get(.storeVerifiedTier), "standard")
    }
}

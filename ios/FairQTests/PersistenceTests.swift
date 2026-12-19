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

    @MainActor
    func testColdRestartPersistsSalonTechniciansServicesEventsAndMidnightReset() async throws {
        let keychain = InMemoryKeychainStore()
        let clock = MutablePersistenceClock()
        let storeAdapter = MockPersistenceStoreAdapter()

        // 1. First launch + Quick Setup for "Nails by Bebe"
        let launch1 = try PersistenceBootstrap.launch(directoryURL: tempDir, keychainStore: keychain)
        let coordinator1 = OnboardingCoordinator(
            databaseManager: launch1.databaseManager,
            keychainStore: keychain,
            storeAdapter: storeAdapter,
            clock: clock
        )
        _ = try await coordinator1.completeQuickSetup(
            QuickSetupInput(
                salonName: "Nails by Bebe",
                appLanguage: .en,
                timezoneIdentifier: "UTC",
                ownerPin6: "135790",
                recoveryKey: "ABCD-EF23-4567-GHIJ-KLMN-OPQR"
            )
        )

        let persistence1 = SalonDatabaseStore(databaseManager: launch1.databaseManager)
        let loc1 = LocalizationManager(initialLanguage: .en, packs: [.en: [:], .vi: [:]])
        let liveQueue1 = LiveQueueViewModel(furnitureStore: nil, characterCache: nil, persistenceStore: persistence1)
        let ownerHub1 = OwnerHubViewModel(
            liveQueue: liveQueue1,
            storeAdapter: storeAdapter,
            clock: clock,
            persistenceStore: persistence1,
            localization: loc1
        )
        let snapshot1 = try XCTUnwrap(persistence1.loadHydrationSnapshot(keychainStore: keychain, clock: clock))
        ownerHub1.hydrate(from: snapshot1)

        XCTAssertEqual(liveQueue1.salonName, "Nails by Bebe")
        XCTAssertEqual(liveQueue1.catalogServices.count, 6)

        // 2. Add 4 technicians, clock them in, and simulate a day of salon work
        let bebe = try XCTUnwrap(ownerHub1.addTechnician(displayName: "Bebe", pin4: "1111"))
        let tina = try XCTUnwrap(ownerHub1.addTechnician(displayName: "Tina", pin4: "2222"))
        let johnny = try XCTUnwrap(ownerHub1.addTechnician(displayName: "Johnny", pin4: "3333"))
        let kevin = try XCTUnwrap(ownerHub1.addTechnician(displayName: "Kevin", pin4: "4444"))

        liveQueue1.clockIn(techId: bebe.id, now: clock.nowWallClock)
        liveQueue1.clockIn(techId: tina.id, now: clock.nowWallClock.addingTimeInterval(10))
        liveQueue1.clockIn(techId: johnny.id, now: clock.nowWallClock.addingTimeInterval(20))
        liveQueue1.clockIn(techId: kevin.id, now: clock.nowWallClock.addingTimeInterval(30))

        liveQueue1.assign(
            to: bebe.id,
            items: [AssignServiceInput(serviceName: "Gel Manicure", priceCents: 4000, stationType: .nailDesk)],
            sameClient: true,
            now: clock.nowWallClock.addingTimeInterval(40)
        )
        liveQueue1.assign(
            to: tina.id,
            items: [AssignServiceInput(serviceName: "Classic Pedicure", priceCents: 3500, stationType: .pedicure)],
            sameClient: true,
            now: clock.nowWallClock.addingTimeInterval(50)
        )
        liveQueue1.finishActiveService(for: tina.id, now: clock.nowWallClock.addingTimeInterval(60))
        liveQueue1.goOnBreak(techId: tina.id, remark: .onBreak, now: clock.nowWallClock.addingTimeInterval(70))

        liveQueue1.assign(
            to: johnny.id,
            items: [AssignServiceInput(serviceName: "Cat Eye Gel", priceCents: 5000, stationType: .nailDesk)],
            sameClient: true,
            saveCustomToCatalog: true,
            now: clock.nowWallClock.addingTimeInterval(80)
        )
        liveQueue1.assign(
            to: kevin.id,
            items: [AssignServiceInput(serviceName: "Classic Manicure", priceCents: 2500, stationType: .nailDesk)],
            sameClient: true,
            now: clock.nowWallClock.addingTimeInterval(90)
        )

        ownerHub1.salonAddress = "123 Spa Blvd"
        liveQueue1.bellChimeEnabled = false
        ownerHub1.setLateRuleEnabled(true)
        ownerHub1.setLateRuleGraceMinutes(20)

        let expectedEventCount = liveQueue1.eventLog.count
        let expectedFirstEventType = liveQueue1.eventLog.first?.event.type

        // 3. Cold Restart: new DatabaseManager, SalonDatabaseStore, and ViewModels
        let launch2 = try PersistenceBootstrap.launch(directoryURL: tempDir, keychainStore: keychain)
        XCTAssertFalse(launch2.didRunOrphanPurge)
        let coordinator2 = OnboardingCoordinator(
            databaseManager: launch2.databaseManager,
            keychainStore: keychain,
            storeAdapter: storeAdapter,
            clock: clock
        )
        XCTAssertEqual(coordinator2.route, .liveQueue)

        let persistence2 = SalonDatabaseStore(databaseManager: launch2.databaseManager)
        let loc2 = LocalizationManager(initialLanguage: .en, packs: [.en: [:], .vi: [:]])
        let liveQueue2 = LiveQueueViewModel(furnitureStore: nil, characterCache: nil, persistenceStore: persistence2)
        let ownerHub2 = OwnerHubViewModel(
            liveQueue: liveQueue2,
            storeAdapter: storeAdapter,
            clock: clock,
            persistenceStore: persistence2,
            localization: loc2
        )
        let snapshot2 = try XCTUnwrap(persistence2.loadHydrationSnapshot(keychainStore: keychain, clock: clock))
        ownerHub2.hydrate(from: snapshot2)

        XCTAssertEqual(liveQueue2.salonName, "Nails by Bebe")
        XCTAssertEqual(ownerHub2.salonAddress, "123 Spa Blvd")
        XCTAssertFalse(liveQueue2.bellChimeEnabled)
        XCTAssertTrue(liveQueue2.shiftState.lateRule.enabled)
        XCTAssertEqual(liveQueue2.shiftState.lateRule.graceMinutes, 20)
        XCTAssertEqual(liveQueue2.shiftState.technicians.count, 4)
        XCTAssertEqual(liveQueue2.pinHashesByTechId.count, 4)
        XCTAssertEqual(liveQueue2.shiftState.technicians[bebe.id]?.turnPointsTenths, 40)
        XCTAssertEqual(liveQueue2.shiftState.technicians[tina.id]?.turnPointsTenths, 35)
        XCTAssertEqual(liveQueue2.shiftState.technicians[tina.id]?.queueState, .onBreak)
        XCTAssertEqual(liveQueue2.shiftState.technicians[tina.id]?.breakRemark, .onBreak)
        XCTAssertEqual(liveQueue2.shiftState.technicians[johnny.id]?.turnPointsTenths, 50)
        XCTAssertEqual(liveQueue2.shiftState.technicians[kevin.id]?.turnPointsTenths, 25)
        XCTAssertEqual(liveQueue2.rosterSnapshot.totalServedClients, 1)
        XCTAssertNotNil(liveQueue2.stationMap.seatsByTechId[bebe.id])
        XCTAssertNotNil(liveQueue2.stationMap.seatsByTechId[johnny.id])
        XCTAssertNotNil(liveQueue2.stationMap.seatsByTechId[kevin.id])
        XCTAssertNil(liveQueue2.stationMap.seatsByTechId[tina.id])
        XCTAssertEqual(liveQueue2.catalogServices.count, 7)
        XCTAssertTrue(liveQueue2.catalogServices.contains(where: { $0.name == "Cat Eye Gel" }))
        XCTAssertEqual(liveQueue2.eventLog.count, expectedEventCount)
        XCTAssertEqual(liveQueue2.eventLog.first?.event.type, expectedFirstEventType)
        XCTAssertEqual(ownerHub2.nextTechCreationSeq, 4)

        // 4. Advance clock +1 day -> Midnight Reset persists across next cold restart
        clock.nowWallClock = clock.nowWallClock.addingTimeInterval(86_400)
        let didReset = liveQueue2.runMidnightResetIfNeeded(clock: clock, timezoneIdentifier: ownerHub2.timezoneIdentifier)
        XCTAssertTrue(didReset)

        let launch3 = try PersistenceBootstrap.launch(directoryURL: tempDir, keychainStore: keychain)
        let persistence3 = SalonDatabaseStore(databaseManager: launch3.databaseManager)
        let liveQueue3 = LiveQueueViewModel(furnitureStore: nil, characterCache: nil, persistenceStore: persistence3)
        let ownerHub3 = OwnerHubViewModel(
            liveQueue: liveQueue3,
            storeAdapter: storeAdapter,
            clock: clock,
            persistenceStore: persistence3,
            localization: loc2
        )
        let snapshot3 = try XCTUnwrap(persistence3.loadHydrationSnapshot(keychainStore: keychain, clock: clock))
        ownerHub3.hydrate(from: snapshot3)

        XCTAssertEqual(liveQueue3.salonName, "Nails by Bebe")
        XCTAssertEqual(liveQueue3.shiftState.technicians.count, 4)
        XCTAssertTrue(liveQueue3.shiftState.technicians.values.allSatisfy { !$0.isClockedIn && $0.turnPointsTenths == 0 && $0.queueState == .idle })
        XCTAssertEqual(liveQueue3.historicalServices.count, 4)
        XCTAssertEqual(liveQueue3.historicalServices.filter { $0.status == .autoClosed }.count, 3)
        XCTAssertEqual(liveQueue3.historicalServices.filter { $0.status == .finished }.count, 1)
    }
}

private final class MockPersistenceStoreAdapter: StoreAdapter, @unchecked Sendable {
    var result: StoreFetchResult = .unreachable
    func fetchProducts() async throws -> [StoreProductInfo] { [] }
    func queryCurrentEntitlement() async -> StoreFetchResult { result }
    func restorePurchases() async -> StoreFetchResult { result }
    func purchase(productId: String) async -> StorePurchaseResult { .userCancelled }
}

private final class MutablePersistenceClock: ClockProviding, @unchecked Sendable {
    var nowWallClock: Date = Date(timeIntervalSince1970: 1_797_400_000)
    var monotonicUptimeSeconds: TimeInterval = 500
    var bootSessionId: String = "boot-test"
}

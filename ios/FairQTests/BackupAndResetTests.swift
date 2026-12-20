import XCTest
@testable import FairQApp

private final class MockT9Keychain: KeychainStoring, @unchecked Sendable {
    private var storage: [KeychainCategory: [String: String]] = [:]

    func setString(_ value: String, category: KeychainCategory, key: String) throws {
        storage[category, default: [:]][key] = value
    }

    func getString(category: KeychainCategory, key: String) throws -> String? {
        storage[category]?[key]
    }

    func removeValue(category: KeychainCategory, key: String) throws {
        storage[category]?[key] = nil
    }

    func purge(category: KeychainCategory) throws {
        storage[category] = nil
    }
}

private final class MockT9CloudProvider: CloudBackupProvider, @unchecked Sendable {
    var accountAvailable: Bool = true
    var uploadedBlobs: [Data] = []

    func isCloudAccountAvailable() async -> Bool { accountAvailable }
    func uploadEncryptedBackup(_ archiveData: Data) async throws {
        uploadedBlobs.append(archiveData)
    }
    func downloadLatestEncryptedBackup() async throws -> Data? {
        uploadedBlobs.last
    }
}

private final class MockT9StoreAdapter: StoreAdapter, @unchecked Sendable {
    var result: StoreFetchResult = .unreachable
    func fetchProducts() async throws -> [StoreProductInfo] { [] }
    func queryCurrentEntitlement() async -> StoreFetchResult { result }
    func restorePurchases() async -> StoreFetchResult { result }
    func purchase(productId: String) async -> StorePurchaseResult { .userCancelled }
}

private final class MockT9Clock: ClockProviding, @unchecked Sendable {
    var nowWallClock: Date = Date(timeIntervalSince1970: 1_800_000_000)
    var monotonicUptimeSeconds: TimeInterval = 2_000
    var bootSessionId: String = "boot-1"

    func advance(seconds: TimeInterval) {
        nowWallClock = nowWallClock.addingTimeInterval(seconds)
        monotonicUptimeSeconds += seconds
    }
}

final class BackupAndResetTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("FairQT9Tests_\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDownWithError() throws {
        OfflineBackupArchiveService.cleanupStagedBackupFiles()
        if let tempDir, FileManager.default.fileExists(atPath: tempDir.path) {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    private func makeSamplePayload(
        sourcePlatform: String = "ios",
        tier: SubscriptionTier = .pro,
        cloudEnabled: Bool = true,
        techCount: Int = 6
    ) throws -> PortableSalonBackupPayload {
        var shift = ShiftState(shiftSessionId: "shift-1", shiftDate: "2026-12-15", lastResetDate: "2026-12-15")
        for i in 1...techCount {
            shift.technicians["t\(i)"] = QueuedTechnician(
                id: "t\(i)",
                displayName: "Tech \(i)",
                presetId: SalonConstants.starterPresetId(forCreationSeq: i - 1),
                activeStatus: .active,
                isClockedIn: false,
                clockInTimeMs: Int64(i * 1000)
            )
        }
        let ownerHash = try CryptoEngine.hashCredential("123456", iterations: 1_000)
        return PortableSalonBackupPayload(
            sourcePlatform: sourcePlatform,
            salonName: "Royal Nail & Spa",
            appLanguage: "vi",
            lastResetDate: "2026-12-15",
            cachedTier: tier,
            cloudBackupEnabled: cloudEnabled,
            cloudKeyMode: .password,
            ownerAuthMode: .pin6,
            ownerCredentialHash: ownerHash,
            localRecoveryKey: "ABCDEF234567GHIJKLMNOPQR",
            shiftState: shift
        )
    }

    func testOfflineBackupArchiveStagingExcludesFromBackupAndRoundTrips() throws {
        let payload = try makeSamplePayload()
        let archive = try OfflineBackupArchiveService.exportArchive(
            payload: payload,
            password: "  Backup Pass 2026!  ",
            iterations: 1_000
        )

        let stagedURL = try OfflineBackupArchiveService.stageTemporaryBackupFile(
            archiveData: archive,
            salonName: payload.salonName,
            dateString: "2026-12-16"
        )
        XCTAssertTrue(stagedURL.lastPathComponent.hasSuffix(".fairqbackup"))
        let values = try stagedURL.resourceValues(forKeys: [.isExcludedFromBackupKey])
        XCTAssertEqual(values.isExcludedFromBackup, true)

        let (header, decoded) = try OfflineBackupArchiveService.inspectAndDecryptArchive(
            archiveData: try Data(contentsOf: stagedURL),
            secret: "  Backup Pass 2026!  ",
            iterations: 1_000
        )
        XCTAssertEqual(header.keyMode, .password)
        XCTAssertEqual(decoded.salonName, "Royal Nail & Spa")
        XCTAssertEqual(decoded.appLanguage, "vi")
    }

    func testCloudSyncOrchestratorStateMatrix1Through4() async throws {
        let keychain = MockT9Keychain()
        let provider = MockT9CloudProvider()
        let orchestrator = CloudSyncOrchestrator(provider: provider, keychain: keychain, pbkdf2Iterations: 1_000)
        let payload = try makeSamplePayload()

        // 1) Disabled -> skipped
        let d1 = try await orchestrator.evaluateAndSync(payload: payload, currentTier: .pro, pendingDowngradeTier: nil, isOnline: true)
        XCTAssertEqual(d1, .skippedDisabledOrUnlinked)

        // 1b) Enabled but Post-Restore Unlinked State -> skipped, no pending sync
        try orchestrator.saveState(CloudSyncRuntimeState(isEnabled: true, keyMode: .password, isPostRestoreUnlinked: true))
        let d1b = try await orchestrator.evaluateAndSync(payload: payload, currentTier: .pro, pendingDowngradeTier: nil, isOnline: true)
        XCTAssertEqual(d1b, .skippedDisabledOrUnlinked)
        XCTAssertFalse(orchestrator.loadState().hasPendingSync)

        // 2) Linked passphrase mode without cached passphrase -> awaitingManualPassphrase
        try orchestrator.saveState(CloudSyncRuntimeState(isEnabled: true, keyMode: .password, isPostRestoreUnlinked: false))
        let d2 = try await orchestrator.evaluateAndSync(payload: payload, currentTier: .pro, pendingDowngradeTier: nil, isOnline: true)
        XCTAssertEqual(d2, .awaitingManualPassphrase)

        // 3) Cached passphrase present, but Free tier or offline -> queuedPending
        try keychain.set("MyCloudPass", for: .cachedCloudPassphrase)
        let d3Free = try await orchestrator.evaluateAndSync(payload: payload, currentTier: .free, pendingDowngradeTier: nil, isOnline: true)
        XCTAssertEqual(d3Free, .queuedPending)
        let d3Offline = try await orchestrator.evaluateAndSync(payload: payload, currentTier: .pro, pendingDowngradeTier: nil, isOnline: false)
        XCTAssertEqual(d3Offline, .queuedPending)

        // 4) Ready (Pro + Online + Cloud Account + Cached Passphrase) -> uploaded!
        let d4 = try await orchestrator.evaluateAndSync(payload: payload, currentTier: .pro, pendingDowngradeTier: nil, isOnline: true)
        XCTAssertEqual(d4, .uploaded)
        XCTAssertEqual(provider.uploadedBlobs.count, 1)
        XCTAssertFalse(orchestrator.loadState().hasPendingSync)

        // Switching to recovery_key clears cached passphrase from Category (B)
        try orchestrator.setKeyMode(.recoveryKey)
        XCTAssertNil(try keychain.get(.cachedCloudPassphrase))
    }

    func testSafeRestoreSamePlatformOfflineAndCrossPlatformRules() async throws {
        let keychain = MockT9Keychain()
        let store = MockT9StoreAdapter()
        let clock = MockT9Clock()

        // 1. Same-platform offline restore (iOS -> iOS, Pro backup, 6 techs):
        //    sets restore_date for 7-day offline grace, enters Post-Restore Unlinked State, runs Phase 1 Midnight Reset!
        let iosPayload = try makeSamplePayload(sourcePlatform: "ios", tier: .pro, cloudEnabled: true, techCount: 6)
        let iosArchive = try OfflineBackupArchiveService.exportArchive(payload: iosPayload, password: "Pass123", iterations: 1_000)

        let coordinator = SafeRestoreCoordinator(targetPlatform: "ios", keychain: keychain, storeAdapter: store, clock: clock, pbkdf2Iterations: 1_000)
        var catC = CategoryCEntitlementCache()
        store.result = .unreachable

        let samePlatformOut = try await coordinator.executeSafeRestore(
            archiveData: iosArchive,
            secret: "Pass123",
            todayLocalDate: "2026-12-16",
            initiatedFromOwnerHub: true,
            categoryCCache: &catC
        )
        XCTAssertFalse(samePlatformOut.isCrossPlatformRestore)
        XCTAssertTrue(samePlatformOut.enteredPostRestoreUnlinkedState)
        XCTAssertEqual(samePlatformOut.resolvedTier, .pro)
        XCTAssertNotNil(catC.restoreDate)
        XCTAssertTrue(samePlatformOut.requiresPostRestoreOwnerAuthGate)
        if case .resetExecuted = samePlatformOut.phase1ResetOutcome {
            // Expected Phase 1 Midnight Auto-Reset because backup lastResetDate (2026-12-15) < today (2026-12-16)
        } else {
            XCTFail("Expected Phase 1 Midnight Auto-Reset")
        }

        // 2. Cross-platform offline restore (Android -> iOS, Pro backup, 6 techs):
        //    NEVER trusts foreign tier or restore_date -> resolves to Free (cap 4) & pauses excess 2 techs, resets cloud flags!
        let androidPayload = try makeSamplePayload(sourcePlatform: "android", tier: .pro, cloudEnabled: true, techCount: 6)
        let androidArchive = try OfflineBackupArchiveService.exportArchive(payload: androidPayload, password: "Pass123", iterations: 1_000)
        var freshCatC = CategoryCEntitlementCache()

        let crossPlatformOut = try await coordinator.executeSafeRestore(
            archiveData: androidArchive,
            secret: "Pass123",
            todayLocalDate: "2026-12-16",
            initiatedFromOwnerHub: false,
            categoryCCache: &freshCatC
        )
        XCTAssertTrue(crossPlatformOut.isCrossPlatformRestore)
        XCTAssertFalse(crossPlatformOut.enteredPostRestoreUnlinkedState)
        XCTAssertFalse(crossPlatformOut.restoredPayload.cloudBackupEnabled)
        XCTAssertEqual(crossPlatformOut.resolvedTier, .free)
        XCTAssertEqual(crossPlatformOut.finalSalonState.currentTier, .free)
        XCTAssertEqual(crossPlatformOut.finalSalonState.activeTechnicianCount, 4)
        XCTAssertNil(freshCatC.restoreDate)
    }

    func testImmediateFactoryResetValidatesInputsAndWipeRetainsCategoryC() throws {
        let db = try DatabaseManager(directoryURL: tempDir)
        XCTAssertTrue(FileManager.default.fileExists(atPath: db.databaseURL.path))

        let keychain = MockT9Keychain()
        let clock = MockT9Clock()
        let auth = AuthService(keychain: keychain, clock: clock, pbkdf2Iterations: 1_000)
        try auth.setOwnerCredential("654321", mode: .pin6)
        try keychain.set("pro", for: .storeVerifiedTier)
        try keychain.set("2026-12-16", for: .lastUnlockedDate)

        let resetMgr = FactoryResetManager(keychain: keychain)

        // Wrong salon name rejected
        XCTAssertThrowsError(
            try resetMgr.executeImmediateReset(
                enteredSalonName: "Wrong Salon",
                expectedSalonName: "Royal Nail & Spa",
                ownerCredential: "654321",
                authService: auth,
                databaseDirectoryURL: tempDir
            )
        ) { error in
            XCTAssertEqual(error as? FactoryResetError, .salonNameMismatch)
        }
        XCTAssertTrue(FileManager.default.fileExists(atPath: db.databaseURL.path))

        // Valid normalized salon name + Owner PIN immediately wipes SQLite DB + Category (A) + Category (B), RETAINING Category (C)!
        try resetMgr.executeImmediateReset(
            enteredSalonName: "  Royal Nail & Spa  ",
            expectedSalonName: "Royal Nail & Spa",
            ownerCredential: "654321",
            authService: auth,
            databaseDirectoryURL: tempDir
        )
        XCTAssertFalse(FileManager.default.fileExists(atPath: db.databaseURL.path))
        XCTAssertNil(try keychain.get(.ownerCredentialHash))
        XCTAssertNil(try keychain.get(.lastUnlockedDate))
        XCTAssertEqual(try keychain.get(.storeVerifiedTier), "pro")
    }

    @MainActor
    func testSameSessionFactoryResetFollowedByImmediateRestoreAndConfigSaveSucceeds() async throws {
        let db = try DatabaseManager(directoryURL: tempDir)
        let keychain = MockT9Keychain()
        let clock = MockT9Clock()
        let storeAdapter = MockT9StoreAdapter()

        let coordinator = OnboardingCoordinator(
            databaseManager: db,
            keychainStore: keychain,
            storeAdapter: storeAdapter,
            clock: clock
        )
        _ = try await coordinator.completeQuickSetup(
            QuickSetupInput(
                salonName: "Royal Nail & Spa",
                appLanguage: .en,
                timezoneIdentifier: "UTC",
                ownerPin6: "123456",
                recoveryKey: "ABCD-EF23-4567-GHIJ-KLMN-OPQR"
            )
        )

        let persistence = SalonDatabaseStore(databaseManager: db)
        let loc = LocalizationManager(initialLanguage: .en, packs: [.en: [:], .vi: [:]])
        let liveQueue = LiveQueueViewModel(furnitureStore: nil, characterCache: nil, persistenceStore: persistence)
        liveQueue.bellChimeEnabled = false
        let ownerHub = OwnerHubViewModel(
            liveQueue: liveQueue,
            storeAdapter: storeAdapter,
            clock: clock,
            persistenceStore: persistence,
            localization: loc
        )
        let initialSnapshot = try XCTUnwrap(persistence.loadHydrationSnapshot(keychainStore: keychain, clock: clock))
        ownerHub.hydrate(from: initialSnapshot)

        let tech = try XCTUnwrap(ownerHub.addTechnician(displayName: "Bebe", pin4: "4321"))
        let backupURL = try ownerHub.exportEncryptedBackup(password: "BackupPass2026!", language: .en, keychain: keychain)
        let archiveData = try Data(contentsOf: backupURL)

        // Execute Factory Reset in the live session (closing DB handles before deleting SQLite/WAL/SHM)
        let resetMgr = FactoryResetManager(keychain: keychain)
        try resetMgr.executeImmediateResetVerified(
            enteredSalonName: "Royal Nail & Spa",
            expectedSalonName: "Royal Nail & Spa",
            databaseManager: db
        )
        XCTAssertTrue(db.isDatabaseClosed)
        XCTAssertFalse(FileManager.default.fileExists(atPath: db.databaseURL.path))
        XCTAssertFalse(persistence.hasSavedSalon())

        liveQueue.resetInMemoryForFactoryReset()
        ownerHub.resetInMemoryForFactoryReset()

        // Immediately restore in the SAME session using the SAME DatabaseManager & SalonDatabaseStore
        let restoreCoord = SafeRestoreCoordinator(
            targetPlatform: "ios",
            keychain: keychain,
            storeAdapter: storeAdapter,
            clock: clock
        )
        var catC = CategoryCEntitlementCache()
        let todayLocal = clock.todayLocalDateString(timeZone: TimeZone(identifier: "UTC")!)
        let outcome = try await restoreCoord.executeSafeRestore(
            archiveData: archiveData,
            secret: "BackupPass2026!",
            todayLocalDate: todayLocal,
            initiatedFromOwnerHub: false,
            categoryCCache: &catC
        )

        persistence.persistRestoredSalon(outcome: outcome)
        XCTAssertFalse(db.isDatabaseClosed)
        XCTAssertNil(liveQueue.lastErrorMessage)

        let restoredSnapshot = try XCTUnwrap(persistence.loadHydrationSnapshot(keychainStore: keychain, clock: clock))
        ownerHub.hydrate(from: restoredSnapshot)

        // Verify saving settings & queue actions in the newly restored session works without SQLite disk I/O error
        ownerHub.salonAddress = "789 Restored Ave"
        liveQueue.clockIn(techId: tech.id, now: clock.nowWallClock)
        XCTAssertNil(liveQueue.lastErrorMessage)
        XCTAssertNotNil(liveQueue.pinHashesByTechId[tech.id])

        // Verify cold reload sees both the restored tech PIN and newly saved salon address
        let coldDb = try DatabaseManager(directoryURL: tempDir)
        let coldStore = SalonDatabaseStore(databaseManager: coldDb)
        let coldSnap = try XCTUnwrap(coldStore.loadHydrationSnapshot(keychainStore: keychain, clock: clock))
        XCTAssertEqual(coldSnap.salonAddress, "789 Restored Ave")
        XCTAssertEqual(coldSnap.shiftState.technicians[tech.id]?.isClockedIn, true)
        XCTAssertNotNil(coldSnap.pinHashesByTechId[tech.id])
    }
}

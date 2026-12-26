import XCTest
@testable import FairQApp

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
        let keychain = MockKeychainStore()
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
        let keychain = MockKeychainStore()
        let store = MockTestStoreAdapter()
        let clock = MockTestClock(wallClock: Date(timeIntervalSince1970: 1_800_000_000), monotonic: 2_000, bootSessionId: "boot-1")

        // 1. Same-platform offline restore (iOS -> iOS, Pro backup, 6 techs):
        //    sets restore_date for 7-day offline grace, enters Post-Restore Unlinked State, runs Phase 1 Midnight Reset!
        let iosPayload = try makeSamplePayload(sourcePlatform: "ios", tier: .pro, cloudEnabled: true, techCount: 6)
        let iosArchive = try OfflineBackupArchiveService.exportArchive(payload: iosPayload, password: "Pass123", iterations: 1_000)

        let coordinator = SafeRestoreCoordinator(targetPlatform: "ios", keychain: keychain, storeAdapter: store, clock: clock, pbkdf2Iterations: 1_000)
        var catC = CategoryCEntitlementCache()
        store.fetchResult = .unreachable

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
        //    NEVER trusts foreign tier or restore_date -> resolves to Free (cap 5) & pauses excess 1 tech, resets cloud flags!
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
        XCTAssertEqual(crossPlatformOut.finalSalonState.activeTechnicianCount, 5)
        XCTAssertNil(freshCatC.restoreDate)
    }

    func testImmediateFactoryResetValidatesInputsAndWipeRetainsCategoryC() throws {
        let db = try DatabaseManager(directoryURL: tempDir)
        XCTAssertTrue(FileManager.default.fileExists(atPath: db.databaseURL.path))

        let keychain = MockKeychainStore()
        let clock = MockTestClock(wallClock: Date(timeIntervalSince1970: 1_800_000_000), monotonic: 2_000, bootSessionId: "boot-1")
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
        let keychain = MockKeychainStore()
        let clock = MockTestClock(wallClock: Date(timeIntervalSince1970: 1_800_000_000), monotonic: 2_000, bootSessionId: "boot-1")
        let storeAdapter = MockTestStoreAdapter()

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

    @MainActor
    func testFullBackupRestorePreservesSettingsCatalogHistoryAuthModeAndEngagesDailyLock() async throws {
        let db = try DatabaseManager(directoryURL: tempDir)
        let keychain = MockKeychainStore()
        let clock = MockTestClock(wallClock: Date(timeIntervalSince1970: 1_800_000_000), monotonic: 2_000, bootSessionId: "boot-1")
        let storeAdapter = MockTestStoreAdapter()

        let coordinator = OnboardingCoordinator(
            databaseManager: db,
            keychainStore: keychain,
            storeAdapter: storeAdapter,
            clock: clock
        )
        _ = try await coordinator.completeQuickSetup(
            QuickSetupInput(
                salonName: "Lotus Luxe Nails",
                appLanguage: .vi,
                timezoneIdentifier: "America/Los_Angeles",
                ownerPin6: "123456",
                recoveryKey: "ABCD-EF23-4567-GHIJ-KLMN-OPQR"
            )
        )

        let persistence = SalonDatabaseStore(databaseManager: db)
        let loc = LocalizationManager(initialLanguage: .vi, packs: [.en: [:], .vi: [:]])
        let liveQueue = LiveQueueViewModel(furnitureStore: nil, characterCache: nil, persistenceStore: persistence)
        liveQueue.bellChimeEnabled = false
        let ownerHub = OwnerHubViewModel(
            liveQueue: liveQueue,
            storeAdapter: storeAdapter,
            clock: clock,
            keychainStore: keychain,
            persistenceStore: persistence,
            localization: loc
        )
        let initialSnapshot = try XCTUnwrap(persistence.loadHydrationSnapshot(keychainStore: keychain, clock: clock))
        ownerHub.hydrate(from: initialSnapshot)

        // Mutate rich settings, ownerAuthMode, custom catalog, and extensible extraSettings
        ownerHub.salonAddress = "500 Ocean View Dr"
        ownerHub.uniformMode = .salonUniform
        ownerHub.uniformColorHex = "#B8654B"
        liveQueue.ownerAuthMode = .passcode
        liveQueue.floorTileStyle = .creamMarble
        liveQueue.wallSlatStyle = .sageGreen
        liveQueue.ongDiaAltarStyle = .rosewood
        liveQueue.waterFountainStyle = .japaneseZen
        liveQueue.appointmentReductionPct = 50
        liveQueue.extraSettings["future_feature_flag"] = "enabled_v2"
        ownerHub.persistSalonConfig()

        XCTAssertTrue(ownerHub.addService(name: "Builder Gel Overlay", priceCents: 6500, stationType: .nailDesk, categoryName: "Gel/Dip"))
        let tech = try XCTUnwrap(ownerHub.addTechnician(displayName: "Bebe", pin4: "4321"))
        liveQueue.clockIn(techId: tech.id, now: clock.nowWallClock)
        liveQueue.assign(
            to: tech.id,
            items: [AssignServiceInput(serviceName: "Builder Gel Overlay", priceCents: 6500, stationType: .nailDesk)],
            sameClient: true,
            now: clock.nowWallClock.addingTimeInterval(60)
        )
        liveQueue.finishActiveService(for: tech.id, now: clock.nowWallClock.addingTimeInterval(120))

        // Export backup
        let backupURL = try ownerHub.exportEncryptedBackup(password: "StrongPass2026!", language: .vi, keychain: keychain)
        let archiveData = try Data(contentsOf: backupURL)

        // Mutate current salon with an unrelated service to verify overwrite restore clears Salon A's catalog!
        XCTAssertTrue(ownerHub.addService(name: "Leaked Salon A Service", priceCents: 9900, stationType: .pedicure, categoryName: "Spa"))

        // Restore into the same DB
        let restoreCoord = SafeRestoreCoordinator(
            targetPlatform: "ios",
            keychain: keychain,
            storeAdapter: storeAdapter,
            clock: clock
        )
        var catC = CategoryCEntitlementCache()
        let todayLocal = clock.todayLocalDateString(timeZone: TimeZone(identifier: "America/Los_Angeles")!)
        let outcome = try await restoreCoord.executeSafeRestore(
            archiveData: archiveData,
            secret: "StrongPass2026!",
            todayLocalDate: todayLocal,
            initiatedFromOwnerHub: true,
            categoryCCache: &catC
        )
        persistence.persistRestoredSalon(outcome: outcome)

        let restored = try XCTUnwrap(persistence.loadHydrationSnapshot(keychainStore: keychain, clock: clock))
        // Daily Interactive Lock MUST stay engaged (lastUnlockedDate == nil) after restore!
        XCTAssertNil(restored.shiftState.lastUnlockedDate)
        XCTAssertEqual(restored.salonAddress, "500 Ocean View Dr")
        XCTAssertEqual(restored.timezoneIdentifier, "America/Los_Angeles")
        XCTAssertEqual(restored.ownerAuthMode, .passcode)
        XCTAssertEqual(restored.uniformMode, .salonUniform)
        XCTAssertEqual(restored.uniformColorHex, "#B8654B")
        XCTAssertEqual(restored.floorTileStyle, .creamMarble)
        XCTAssertEqual(restored.wallSlatStyle, .sageGreen)
        XCTAssertEqual(restored.ongDiaAltarStyle, .rosewood)
        XCTAssertEqual(restored.waterFountainStyle, .japaneseZen)
        XCTAssertEqual(restored.appointmentReductionPct, 50)
        XCTAssertEqual(restored.extraSettings["future_feature_flag"], "enabled_v2")
        XCTAssertTrue(restored.catalogServices.contains(where: { $0.name == "Builder Gel Overlay" }))
        XCTAssertFalse(restored.catalogServices.contains(where: { $0.name == "Leaked Salon A Service" }))
    }

    func testSafeRestoreSyncsPhase3DowngradedTechnicianStatusesIntoRestoredPayload() async throws {
        let keychain = MockKeychainStore()
        let store = MockTestStoreAdapter()
        let clock = MockTestClock(wallClock: Date(timeIntervalSince1970: 1_800_000_000), monotonic: 2_000, bootSessionId: "boot-1")
        store.fetchResult = .unreachable

        // Build cross-platform Pro payload with 6 active techs ordered explicitly by createdAtMs
        var payload = try makeSamplePayload(sourcePlatform: "android", tier: .pro, cloudEnabled: false, techCount: 6)
        for i in 1...6 {
            payload.shiftState.technicians["t\(i)"]?.createdAtMs = Int64(10_000 + i * 1_000)
            payload.shiftState.technicians["t\(i)"]?.clockInTimeMs = nil
        }
        let archive = try OfflineBackupArchiveService.exportArchive(payload: payload, password: "Pass123", iterations: 1_000)

        let coordinator = SafeRestoreCoordinator(
            targetPlatform: "ios",
            keychain: keychain,
            storeAdapter: store,
            clock: clock,
            pbkdf2Iterations: 1_000
        )
        var catC = CategoryCEntitlementCache()
        let outcome = try await coordinator.executeSafeRestore(
            archiveData: archive,
            secret: "Pass123",
            todayLocalDate: "2026-12-16",
            initiatedFromOwnerHub: false,
            categoryCCache: &catC
        )

        // Newest tech (t6) must be persisted as .pausedDowngrade inside restoredPayload.shiftState.technicians!
        XCTAssertEqual(outcome.restoredPayload.shiftState.technicians["t6"]?.activeStatus, .pausedDowngrade)
        XCTAssertEqual(outcome.restoredPayload.shiftState.technicians["t1"]?.activeStatus, .active)
        XCTAssertEqual(
            outcome.restoredPayload.shiftState.technicians.values.filter { $0.activeStatus == .active }.count,
            5
        )
    }

    @MainActor
    func testExportBackupFailsLoudlyWhenKeychainCredentialsMissing() {
        let emptyKeychain = MockKeychainStore()
        let liveQueue = LiveQueueViewModel(furnitureStore: nil, characterCache: nil)
        let hub = OwnerHubViewModel(liveQueue: liveQueue, keychainStore: emptyKeychain)

        XCTAssertThrowsError(
            try hub.exportEncryptedBackup(password: "ValidPass2026!", language: .en, keychain: emptyKeychain)
        ) { error in
            XCTAssertEqual(error as? CryptoEngineError, .invalidSecret)
        }
    }
}

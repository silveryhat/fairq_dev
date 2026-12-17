import GRDB
import XCTest
@testable import FairQApp

@MainActor
final class TechnicianPortalTests: XCTestCase {
    private final class MutableClock: ClockProviding, @unchecked Sendable {
        var wall: Date
        var mono: TimeInterval
        var bootId: String = "boot-test"

        init(wall: Date = Date(timeIntervalSince1970: 1_750_000_000), mono: TimeInterval = 500) {
            self.wall = wall
            self.mono = mono
        }

        var nowWallClock: Date { wall }
        var monotonicUptimeSeconds: TimeInterval { mono }
        var bootSessionId: String { bootId }
    }

    private func makeTempDB() throws -> DatabaseManager {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("fairq_t10_\(UUID().uuidString)")
        return try DatabaseManager(directoryURL: dir)
    }

    private func makeTestFixture(
        clock: MutableClock = MutableClock(),
        tier: SubscriptionTier = .free,
        uniformMode: UniformMode = .presetColors,
        onMutation: (() -> Void)? = nil
    ) throws -> (LiveQueueViewModel, TechnicianPortalViewModel, DatabaseManager) {
        let db = try makeTempDB()
        let authService = AuthService(
            keychain: KeychainStore(servicePrefix: "com.fairq.tests.t10.\(UUID().uuidString)"),
            clock: clock,
            pbkdf2Iterations: 1_000
        )

        var state = ShiftState(shiftSessionId: "shift-live", shiftDate: "2025-06-15")
        let tActive = QueuedTechnician(id: "t1", displayName: "Anna", presetId: "tech_f_01", activeStatus: .active, isClockedIn: true)
        let tPaused = QueuedTechnician(id: "t2", displayName: "Minh", presetId: "tech_m_02", activeStatus: .pausedDowngrade, isClockedIn: false)
        let tDeleted = QueuedTechnician(id: "t3", displayName: "DeletedTech", presetId: "tech_f_03", activeStatus: .deleted, isClockedIn: false)
        state.technicians = [tActive.id: tActive, tPaused.id: tPaused, tDeleted.id: tDeleted]

        let liveQueue = LiveQueueViewModel(
            salonName: "Royal Nail & Spa",
            shiftState: state,
            furnitureStore: nil,
            characterCache: nil,
            authService: authService
        )

        let pinHash1 = try CryptoEngine.hashCredential("1234", iterations: 1_000)
        let pinHash2 = try CryptoEngine.hashCredential("5678", iterations: 1_000)
        liveQueue.pinHashesByTechId["t1"] = pinHash1
        liveQueue.pinHashesByTechId["t2"] = pinHash2

        let nowMs = Int64(clock.nowWallClock.timeIntervalSince1970 * 1000)
        try db.dbQueue.write { conn in
            try TechnicianRecord(
                id: "t1", displayName: "Anna", presetId: "tech_f_01", creationSeq: 0,
                pinHash: pinHash1, activeStatus: "active", isClockedIn: true, queueState: "idle",
                queueOrder: 0, isLateActive: false, latePermanentlyCleared: false,
                clockedInAtMs: nowMs, createdAtMs: nowMs, updatedAtMs: nowMs
            ).insert(conn)
            try TechnicianRecord(
                id: "t2", displayName: "Minh", presetId: "tech_m_02", creationSeq: 1,
                pinHash: pinHash2, activeStatus: "paused_downgrade", isClockedIn: false, queueState: "idle",
                queueOrder: 0, isLateActive: false, latePermanentlyCleared: false,
                clockedInAtMs: nil, createdAtMs: nowMs, updatedAtMs: nowMs
            ).insert(conn)
        }

        let portal = TechnicianPortalViewModel(
            liveQueue: liveQueue,
            databaseManager: db,
            clock: clock,
            currentTierProvider: { tier },
            uniformModeProvider: { uniformMode },
            uniformColorHexProvider: { "#6F998E" },
            onCategoryAMutation: onMutation,
            pbkdf2Iterations: 1_000
        )
        return (liveQueue, portal, db)
    }

    // MARK: - 1. 2D Avatar Picker Eligibility

    func testAvatarPickerIncludesActiveAndPausedExcludesDeleted() throws {
        let (_, portal, _) = try makeTestFixture()

        let eligibleIds = portal.eligibleTechnicians.map(\.id)
        XCTAssertEqual(eligibleIds, ["t1", "t2"])
        XCTAssertFalse(eligibleIds.contains("t3"))

        // Requesting access for active & paused_downgrade succeeds; deleted is blocked
        XCTAssertTrue(portal.requestAccess(for: "t1"))
        XCTAssertNotNil(portal.pendingAuthRequest)
        portal.pendingAuthRequest = nil

        XCTAssertTrue(portal.requestAccess(for: "t2"))
        XCTAssertNotNil(portal.pendingAuthRequest)
        portal.pendingAuthRequest = nil

        XCTAssertFalse(portal.requestAccess(for: "t3"))
        XCTAssertNil(portal.pendingAuthRequest)
    }

    // MARK: - 2. My Profile: Display Name Normalization & Persistence

    func testProfileUpdateDisplayNameNormalizationAndPersistence() throws {
        var mutationCount = 0
        let (liveQueue, portal, db) = try makeTestFixture(onMutation: { mutationCount += 1 })
        portal.authenticatedTechId = "t1"

        XCTAssertFalse(portal.updateDisplayName("   \n  "))
        XCTAssertEqual(mutationCount, 0)

        XCTAssertTrue(portal.updateDisplayName("  Anna\nNguyen  "))
        XCTAssertEqual(liveQueue.shiftState.technicians["t1"]?.displayName, "Anna Nguyen")
        XCTAssertEqual(mutationCount, 1)

        let dbName = try db.dbQueue.read { conn in
            try TechnicianRecord.fetchOne(conn, key: "t1")?.displayName
        }
        XCTAssertEqual(dbName, "Anna Nguyen")
    }

    // MARK: - 3. My Profile: Change 4-Digit PIN (No Cross-Tech Uniqueness Check)

    func testChangePinAllowsDuplicateAcrossTechsAndResetsLockout() throws {
        var mutationCount = 0
        let (liveQueue, portal, db) = try makeTestFixture(onMutation: { mutationCount += 1 })
        portal.authenticatedTechId = "t1"

        // Trigger a lockout for t1 first (5 wrong attempts)
        let origHash = try XCTUnwrap(liveQueue.pinHashesByTechId["t1"])
        for _ in 0..<5 {
            _ = liveQueue.authService.verifyTechPin(techId: "t1", pin: "0000", storedHash: origHash)
        }
        XCTAssertGreaterThan(liveQueue.authService.techLockoutRemainingSeconds(techId: "t1"), 0)

        // Validation failures
        XCTAssertFalse(portal.changePin(newPin: "123", confirmPin: "123"))
        XCTAssertFalse(portal.changePin(newPin: "5678", confirmPin: "9999"))

        // Explicitly allow setting t1's PIN to "5678" (identical to t2's PIN) per Section 5E
        XCTAssertTrue(portal.changePin(newPin: "5678", confirmPin: "5678"))
        XCTAssertEqual(mutationCount, 1)
        XCTAssertEqual(liveQueue.authService.techLockoutRemainingSeconds(techId: "t1"), 0)

        let updatedHash = try XCTUnwrap(liveQueue.pinHashesByTechId["t1"])
        XCTAssertTrue(try CryptoEngine.verifyCredential("5678", against: updatedHash))

        let dbHash = try db.dbQueue.read { conn in
            try TechnicianRecord.fetchOne(conn, key: "t1")?.pinHash
        }
        XCTAssertEqual(dbHash, updatedHash)
    }

    // MARK: - 4. 2.5D Curated Character Preset Picker (12 Presets + Uniform Notice)

    func testCharacterPresetPickerAll12PresetsAndUniformNotice() throws {
        var mutationCount = 0
        let (liveQueue, portal, db) = try makeTestFixture(
            uniformMode: .salonUniform,
            onMutation: { mutationCount += 1 }
        )
        portal.authenticatedTechId = "t1"

        XCTAssertEqual(CuratedCharacterPreset.allPresets.count, 12)
        XCTAssertEqual(CuratedCharacterPreset.allPresets.filter { $0.gender == .female }.count, 6)
        XCTAssertEqual(CuratedCharacterPreset.allPresets.filter { $0.gender == .male }.count, 6)
        XCTAssertTrue(portal.isUniformModeActive)

        // Reject unknown preset
        XCTAssertFalse(portal.selectCharacterPreset("invalid_preset"))

        // Switch to curated preset tech_m_05
        XCTAssertTrue(portal.selectCharacterPreset("tech_m_05"))
        XCTAssertEqual(liveQueue.shiftState.technicians["t1"]?.presetId, "tech_m_05")
        XCTAssertEqual(liveQueue.floorTechRenderStates.first(where: { $0.id == "t1" })?.presetId, "tech_m_05")
        XCTAssertEqual(mutationCount, 1)

        let dbPreset = try db.dbQueue.read { conn in
            try TechnicianRecord.fetchOne(conn, key: "t1")?.presetId
        }
        XCTAssertEqual(dbPreset, "tech_m_05")
    }

    // MARK: - 5. My Records (30 / 60 / 90 Days, Split Ledger > 0, Dynamic Localization)

    func testMyRecords30_60_90DayWindowsSplitLedgerAndLocalization() throws {
        let clock = MutableClock(wall: Date(timeIntervalSince1970: 1_750_000_000))
        let (liveQueue, portal, _) = try makeTestFixture(clock: clock)
        portal.authenticatedTechId = "t1"

        let nowMs = Int64(clock.nowWallClock.timeIntervalSince1970 * 1000)
        let dayMs: Int64 = 86_400_000

        // 1. Live in-progress shift service (10 days? No, today = 0 days ago), split ledger credits t1 25 tenths
        let sToday = QueueServiceItem(
            id: "s-today", shiftSessionId: "shift-live", assignedTechId: "t2",
            clientGroupId: "cg1", rootClientGroupId: "cg1",
            serviceName: "Gel Manicure", priceCents: 4000, stationType: .nailDesk,
            baseTenths: 40, reductionPct: 0, finalTenths: 40, isAppointment: false,
            status: .active, queueOrder: 0, createdAtMs: nowMs - 1_000, serviceSequenceId: 10,
            finishedAtMs: nil,
            splitLedger: [
                SplitLedgerEntry(techId: "t1", creditedTenths: 25),
                SplitLedgerEntry(techId: "t2", creditedTenths: 15)
            ]
        )
        liveQueue.shiftState.services[sToday.id] = sToday

        // 2. Historical finished 45 days ago (visible in 60d & 90d, excluded from 30d)
        let s45 = QueueServiceItem(
            id: "s-45d", shiftSessionId: "shift-45", assignedTechId: "t1",
            clientGroupId: "cg2", rootClientGroupId: "cg2",
            serviceName: "Classic Pedicure", priceCents: 3500, stationType: .pedicure,
            baseTenths: 35, reductionPct: 0, finalTenths: 35, isAppointment: false,
            status: .finished, queueOrder: 0, createdAtMs: nowMs - 45 * dayMs, serviceSequenceId: 2,
            finishedAtMs: nowMs - 45 * dayMs,
            splitLedger: [SplitLedgerEntry(techId: "t1", creditedTenths: 35)]
        )

        // 3. Historical finished 75 days ago (visible only in 90d)
        let s75 = QueueServiceItem(
            id: "s-75d", shiftSessionId: "shift-75", assignedTechId: "t1",
            clientGroupId: "cg3", rootClientGroupId: "cg3",
            serviceName: "Acrylic Full Set", priceCents: 5500, stationType: .nailDesk,
            baseTenths: 55, reductionPct: 0, finalTenths: 55, isAppointment: false,
            status: .autoClosed, queueOrder: 0, createdAtMs: nowMs - 75 * dayMs, serviceSequenceId: 1,
            finishedAtMs: nowMs - 75 * dayMs,
            splitLedger: [SplitLedgerEntry(techId: "t1", creditedTenths: 55)]
        )

        // 4. Historical finished 100 days ago (outside 90d window — must be excluded)
        let s100 = QueueServiceItem(
            id: "s-100d", shiftSessionId: "shift-100", assignedTechId: "t1",
            clientGroupId: "cg4", rootClientGroupId: "cg4",
            serviceName: "Old Service", priceCents: 5000, stationType: .nailDesk,
            baseTenths: 50, reductionPct: 0, finalTenths: 50, isAppointment: false,
            status: .finished, queueOrder: 0, createdAtMs: nowMs - 100 * dayMs, serviceSequenceId: 0,
            finishedAtMs: nowMs - 100 * dayMs,
            splitLedger: [SplitLedgerEntry(techId: "t1", creditedTenths: 50)]
        )

        // 5. Voided service within 30 days (must be excluded)
        let sVoided = QueueServiceItem(
            id: "s-voided", shiftSessionId: "shift-5", assignedTechId: "t1",
            clientGroupId: "cg5", rootClientGroupId: "cg5",
            serviceName: "Voided Service", priceCents: 4000, stationType: .nailDesk,
            baseTenths: 40, reductionPct: 0, finalTenths: 40, isAppointment: false,
            status: .voided, queueOrder: 0, createdAtMs: nowMs - 5 * dayMs, serviceSequenceId: 3,
            finishedAtMs: nowMs - 5 * dayMs,
            splitLedger: [SplitLedgerEntry(techId: "t1", creditedTenths: 40)]
        )

        // 6. 0-pt credited service within 30 days (must be excluded since creditedTenths == 0)
        let sZero = QueueServiceItem(
            id: "s-zero", shiftSessionId: "shift-2", assignedTechId: "t1",
            clientGroupId: "cg6", rootClientGroupId: "cg6",
            serviceName: "Polish Fix", priceCents: 0, stationType: .nailDesk,
            baseTenths: 0, reductionPct: 0, finalTenths: 0, isAppointment: false,
            status: .finished, queueOrder: 0, createdAtMs: nowMs - 2 * dayMs, serviceSequenceId: 4,
            finishedAtMs: nowMs - 2 * dayMs,
            splitLedger: [SplitLedgerEntry(techId: "t1", creditedTenths: 0)]
        )

        liveQueue.historicalServices = [s45, s75, s100, sVoided, sZero]

        // 30-day window: only sToday (25 tenths)
        let sum30 = portal.recordsSummary(for: .days30)
        XCTAssertEqual(sum30.totalTurns, 1)
        XCTAssertEqual(sum30.totalTenths, 25)

        // 60-day window: sToday + s45 (60 tenths)
        let sum60 = portal.recordsSummary(for: .days60)
        XCTAssertEqual(sum60.totalTurns, 2)
        XCTAssertEqual(sum60.totalTenths, 60)

        // 90-day window: sToday + s45 + s75 (115 tenths; s100, sVoided, sZero excluded)
        let sum90 = portal.recordsSummary(for: .days90)
        XCTAssertEqual(sum90.totalTurns, 3)
        XCTAssertEqual(sum90.totalTenths, 115)

        // Dynamic en / vi localization check
        let loc = LocalizationManager(initialLanguage: .en, bundle: Bundle(for: Self.self))
        let enText = try XCTUnwrap(sum30.entries.first?.localizedEventText(techName: "Anna", localization: loc))
        XCTAssertTrue(enText.contains("Anna"))
        XCTAssertTrue(enText.contains("2.5"))
        XCTAssertFalse(enText.contains("$"))

        loc.setLanguage(.vi)
        let viText = try XCTUnwrap(sum30.entries.first?.localizedEventText(techName: "Anna", localization: loc))
        XCTAssertTrue(viText.contains("Anna"))
        XCTAssertTrue(viText.contains("điểm"))
    }

    // MARK: - 6. Ad Visibility Policy inside Technician Portal

    func testAdVisibilityPolicyInTechnicianPortal() throws {
        let (_, freePortal, _) = try makeTestFixture(tier: .free)

        // Unauthenticated Avatar Picker -> NEVER show ads
        XCTAssertFalse(freePortal.shouldShowBannerAd(isOnline: true))

        // Authenticated on Free tier + online -> show ads
        freePortal.authenticatedTechId = "t1"
        XCTAssertTrue(freePortal.shouldShowBannerAd(isOnline: true))

        // Offline -> collapse with zero gap
        XCTAssertFalse(freePortal.shouldShowBannerAd(isOnline: false))

        // Sensitive Change PIN form open -> hide ads
        freePortal.isChangePinFormOpen = true
        XCTAssertFalse(freePortal.shouldShowBannerAd(isOnline: true))
        freePortal.isChangePinFormOpen = false
        XCTAssertTrue(freePortal.shouldShowBannerAd(isOnline: true))

        // Paid tier (Standard/Pro) -> NEVER show ads
        let (_, paidPortal, _) = try makeTestFixture(tier: .standard)
        paidPortal.authenticatedTechId = "t1"
        XCTAssertFalse(paidPortal.shouldShowBannerAd(isOnline: true))
    }
}

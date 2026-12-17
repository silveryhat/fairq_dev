import XCTest
import GRDB
@testable import FairQApp

private final class MockOnboardingKeychain: KeychainStoring, @unchecked Sendable {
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

private final class MockOnboardingStore: StoreAdapter, @unchecked Sendable {
    var result: StoreFetchResult = .unreachable
    func fetchProducts() async throws -> [StoreProductInfo] { [] }
    func queryCurrentEntitlement() async -> StoreFetchResult { result }
    func restorePurchases() async -> StoreFetchResult { result }
    func purchase(productId: String) async -> StorePurchaseResult { .userCancelled }
}

private final class FixedOnboardingClock: ClockProviding, @unchecked Sendable {
    var nowWallClock: Date = Date(timeIntervalSince1970: 1_797_400_000) // 2026-12-16
    var monotonicUptimeSeconds: TimeInterval = 500
    var bootSessionId: String = "boot-test"
}

@MainActor
final class OnboardingTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("FairQOnboardingTests_\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDownWithError() throws {
        if let tempDir, FileManager.default.fileExists(atPath: tempDir.path) {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    func testSandboxNeverLeaksToSQLiteOrKeychain() throws {
        let db = try DatabaseManager(directoryURL: tempDir)
        let keychain = MockOnboardingKeychain()
        let coordinator = OnboardingCoordinator(
            databaseManager: db,
            keychainStore: keychain,
            storeAdapter: MockOnboardingStore(),
            clock: FixedOnboardingClock()
        )

        XCTAssertEqual(coordinator.route, .quickStartOverSandbox)
        coordinator.route = .interactiveSandbox

        // Mutate Sandbox heavily (clock in, assign service, seasonal theme)
        coordinator.sandboxViewModel.seasonalTheme = .lunarNewYear
        coordinator.sandboxViewModel.clockIn(techId: "demo-5")
        coordinator.sandboxViewModel.assign(
            to: "demo-1",
            items: [AssignServiceInput(serviceName: "Sandbox Gel", priceCents: 4000)],
            sameClient: true
        )

        // Verify SQLite & Keychain remain completely untouched
        XCTAssertFalse(OnboardingCoordinator.hasSavedSalon(in: db))
        let shiftCount = try db.dbQueue.read { try Int.fetchOne($0, sql: "SELECT COUNT(*) FROM shift_sessions") }
        let techCount = try db.dbQueue.read { try Int.fetchOne($0, sql: "SELECT COUNT(*) FROM technicians") }
        XCTAssertEqual(shiftCount, 0)
        XCTAssertEqual(techCount, 0)
        XCTAssertNil(try keychain.get(.ownerCredentialHash))
        XCTAssertNil(try keychain.get(.lastUnlockedDate))
    }

    func testQuickSetupInitializesDatesDefaultsAndStoreTier() async throws {
        let db = try DatabaseManager(directoryURL: tempDir)
        let keychain = MockOnboardingKeychain()
        let store = MockOnboardingStore()
        let clock = FixedOnboardingClock()
        store.result = .online(
            StoreEntitlementSnapshot(
                tier: .standard,
                status: .subscribed,
                productId: FairQProductIDs.standardMonthly,
                verifiedAt: clock.nowWallClock
            )
        )

        let coordinator = OnboardingCoordinator(
            databaseManager: db,
            keychainStore: keychain,
            storeAdapter: store,
            clock: clock
        )

        let input = QuickSetupInput(
            salonName: "  Ti\u{00EA}m   Nail\nSpa  ",
            appLanguage: .vi,
            timezoneIdentifier: "UTC",
            ownerPin6: "135790",
            recoveryKey: "abcd-ef23-4567-ghij-klmn-opqr"
        )
        let config = try await coordinator.completeQuickSetup(input)
        let expectedToday = clock.todayLocalDateString(timeZone: TimeZone(identifier: "UTC")!)

        XCTAssertEqual(coordinator.route, .liveQueue)
        XCTAssertEqual(config.salonName, "Ti\u{00EA}m Nail Spa")
        XCTAssertEqual(config.appLanguage, "vi")
        XCTAssertEqual(config.lastResetDate, expectedToday)
        XCTAssertEqual(config.cachedTier, "standard")
        XCTAssertEqual(config.lateRuleEnabled, false)
        XCTAssertEqual(config.lateRuleGraceMinutes, 30)
        XCTAssertEqual(config.cloudBackupEnabled, false)

        // Both last_reset_date and last_unlocked_date initialized to today_local_date
        XCTAssertEqual(try keychain.get(.lastUnlockedDate), expectedToday)
        XCTAssertNotNil(try keychain.get(.ownerCredentialHash))
        XCTAssertEqual(try keychain.get(.localRecoveryKey), "ABCDEF234567GHIJKLMNOPQR")
        XCTAssertNil(try keychain.get(.biometricsEnabled))

        // Mon-Sun hours (7 rows, 09:00-19:00) and open shift session created
        let hoursCount = try await db.dbQueue.read { try SalonHoursRecord.fetchCount($0) }
        let shiftCount = try await db.dbQueue.read { try ShiftSessionRecord.fetchCount($0) }
        XCTAssertEqual(hoursCount, 7)
        XCTAssertEqual(shiftCount, 1)
    }

    func testQuickSetupRejectsInvalidNameOrPin() async throws {
        let db = try DatabaseManager(directoryURL: tempDir)
        let coordinator = OnboardingCoordinator(
            databaseManager: db,
            keychainStore: MockOnboardingKeychain(),
            storeAdapter: MockOnboardingStore(),
            clock: FixedOnboardingClock()
        )

        do {
            _ = try await coordinator.completeQuickSetup(
                QuickSetupInput(salonName: "   \n  ", ownerPin6: "123456", recoveryKey: "ABCD-EF23-4567-GHIJ-KLMN-OPQR")
            )
            XCTFail("Expected invalidSalonName")
        } catch let error as QuickSetupError {
            XCTAssertEqual(error, .invalidSalonName)
        }

        do {
            _ = try await coordinator.completeQuickSetup(
                QuickSetupInput(salonName: "FairQ", ownerPin6: "12345", recoveryKey: "ABCD-EF23-4567-GHIJ-KLMN-OPQR")
            )
            XCTFail("Expected invalidOwnerPin")
        } catch let error as QuickSetupError {
            XCTAssertEqual(error, .invalidOwnerPin)
        }
    }
}

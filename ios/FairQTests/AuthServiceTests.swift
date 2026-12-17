import XCTest
@testable import FairQApp

private final class MockKeychainStore: KeychainStoring, @unchecked Sendable {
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

private final class MockClock: ClockProviding, @unchecked Sendable {
    var nowWallClock: Date
    var monotonicUptimeSeconds: TimeInterval
    var bootSessionId: String

    init(
        wallClock: Date = Date(timeIntervalSince1970: 1_797_400_000), // 2026-12-16
        monotonic: TimeInterval = 1_000,
        bootSessionId: String = "boot-session-1"
    ) {
        self.nowWallClock = wallClock
        self.monotonicUptimeSeconds = monotonic
        self.bootSessionId = bootSessionId
    }

    func advance(seconds: TimeInterval) {
        nowWallClock = nowWallClock.addingTimeInterval(seconds)
        monotonicUptimeSeconds += seconds
    }
}

private final class MockBiometrics: BiometricAuthenticating, @unchecked Sendable {
    var domainState: Data? = Data([0x01, 0x02, 0x03])
    var nextResult: BiometricEvalResult = .success

    func currentPolicyDomainState() -> Data? {
        domainState
    }

    func evaluateOwnerBiometrics(reason: String, expectedDomainState: Data?) async -> BiometricEvalResult {
        if let expected = expectedDomainState, let current = domainState, expected != current {
            return .invalidatedOrRemoved
        }
        return nextResult
    }
}

final class AuthServiceTests: XCTestCase {
    private var keychain: MockKeychainStore!
    private var clock: MockClock!
    private var biometrics: MockBiometrics!
    private var auth: AuthService!

    override func setUp() {
        keychain = MockKeychainStore()
        clock = MockClock()
        biometrics = MockBiometrics()
        auth = AuthService(
            keychain: keychain,
            clock: clock,
            biometrics: biometrics,
            pbkdf2Iterations: 1_000
        )
    }

    func testCredentialValidationRules() {
        XCTAssertTrue(AuthService.validateOwnerCredential("123456", mode: .pin6))
        XCTAssertFalse(AuthService.validateOwnerCredential("12345", mode: .pin6))
        XCTAssertFalse(AuthService.validateOwnerCredential("12345a", mode: .pin6))

        XCTAssertTrue(AuthService.validateOwnerCredential("Abc123", mode: .passcode))
        XCTAssertTrue(AuthService.validateOwnerCredential(String(repeating: "A", count: 64), mode: .passcode))
        XCTAssertFalse(AuthService.validateOwnerCredential("Abc12", mode: .passcode))
        XCTAssertFalse(AuthService.validateOwnerCredential("Abc 123", mode: .passcode))
        XCTAssertFalse(AuthService.validateOwnerCredential("Abc!123", mode: .passcode))

        XCTAssertTrue(AuthService.validateTechPin("0482"))
        XCTAssertFalse(AuthService.validateTechPin("048"))
        XCTAssertFalse(AuthService.validateTechPin("048a"))
    }

    func testTechPinLockoutIsPerTechNonEscalatingAndResets() throws {
        let tech1Hash = try CryptoEngine.hashCredential("1111", iterations: 1_000)
        let tech2Hash = try CryptoEngine.hashCredential("2222", iterations: 1_000)

        for attempt in 1...4 {
            let res = auth.verifyTechPin(techId: "tech-1", pin: "9999", storedHash: tech1Hash)
            XCTAssertEqual(res, .invalidCredential(remainingAttemptsBeforeLockout: 5 - attempt))
        }

        // 5th failure triggers 30s lockout for tech-1 only
        let locked = auth.verifyTechPin(techId: "tech-1", pin: "9999", storedHash: tech1Hash)
        XCTAssertEqual(locked, .lockedOut(remainingSeconds: 30))

        // tech-2 is unaffected
        XCTAssertEqual(auth.verifyTechPin(techId: "tech-2", pin: "2222", storedHash: tech2Hash), .authenticated)

        // tech-1 still locked even with correct PIN while countdown active
        clock.advance(seconds: 10)
        XCTAssertEqual(auth.verifyTechPin(techId: "tech-1", pin: "1111", storedHash: tech1Hash), .lockedOut(remainingSeconds: 20))

        // After 30s expiration, counter resets (non-escalating)
        clock.advance(seconds: 21)
        XCTAssertEqual(auth.verifyTechPin(techId: "tech-1", pin: "9999", storedHash: tech1Hash), .invalidCredential(remainingAttemptsBeforeLockout: 4))

        // Owner-initiated PIN reset clears lockout immediately
        for _ in 1...4 {
            _ = auth.verifyTechPin(techId: "tech-1", pin: "9999", storedHash: tech1Hash)
        }
        XCTAssertEqual(auth.techLockoutRemainingSeconds(techId: "tech-1"), 30)
        auth.resetTechLockout(techId: "tech-1")
        XCTAssertEqual(auth.techLockoutRemainingSeconds(techId: "tech-1"), 0)
    }

    func testOwnerLockoutEscalationAndClampingAcrossReboot() throws {
        try auth.setOwnerCredential("654321", mode: .pin6)
        try auth.setLocalRecoveryKey("ABCD-EF23-4567-GHIJ-KLMN-OPQR")

        // 4 failures -> remaining attempts 4..1
        for attempt in 1...4 {
            let res = try auth.verifyOwnerCredential("000000")
            XCTAssertEqual(res, .invalidCredential(remainingAttemptsBeforeLockout: 5 - attempt))
        }
        // 5th failure -> Tier 1: 60s
        XCTAssertEqual(try auth.verifyOwnerCredential("000000"), .lockedOut(remainingSeconds: 60))

        // Recovery key is also blocked during active Owner lockout
        XCTAssertEqual(
            try auth.verifyLocalRecoveryKey("abcd-ef23-4567-ghij-klmn-opqr", mode: .standard),
            .lockedOut(remainingSeconds: 60)
        )

        // In-session backward wall-clock jump does NOT extend or bypass lockout (monotonic governs)
        clock.nowWallClock = clock.nowWallClock.addingTimeInterval(-3600)
        XCTAssertEqual(auth.ownerLockoutRemainingSeconds(), 60)

        // Advance past 60s -> next failure escalates to Tier 2: 5m (300s)
        clock.advance(seconds: 61)
        XCTAssertEqual(try auth.verifyOwnerCredential("000000"), .lockedOut(remainingSeconds: 300))

        // Simulate reboot + backward wall-clock tampering (-10 hours): remaining must clamp to <= 300s!
        clock.bootSessionId = "boot-session-2"
        clock.monotonicUptimeSeconds = 50
        clock.nowWallClock = clock.nowWallClock.addingTimeInterval(-36_000)
        XCTAssertEqual(auth.ownerLockoutRemainingSeconds(), 300)

        // Advance past wall-clock expiry -> next failure escalates to Tier 3 (15m = 900s), then Tier 4 cap (30m = 1800s)
        clock.nowWallClock = clock.nowWallClock.addingTimeInterval(36_301)
        XCTAssertEqual(try auth.verifyOwnerCredential("000000"), .lockedOut(remainingSeconds: 900))
        clock.advance(seconds: 901)
        XCTAssertEqual(try auth.verifyOwnerCredential("000000"), .lockedOut(remainingSeconds: 1800))
        clock.advance(seconds: 1801)
        XCTAssertEqual(try auth.verifyOwnerCredential("000000"), .lockedOut(remainingSeconds: 1800))

        // Valid post-countdown credential resets escalation tier completely
        clock.advance(seconds: 1801)
        XCTAssertEqual(try auth.verifyOwnerCredential("654321"), .authenticated)
        XCTAssertEqual(try auth.verifyOwnerCredential("000000"), .invalidCredential(remainingAttemptsBeforeLockout: 4))
    }

    func testRecoveryKeyFlowsAndBiometricsPolicies() async throws {
        try auth.setOwnerCredential("654321", mode: .pin6)
        try auth.setLocalRecoveryKey("ABCD-EF23-4567-GHIJ-KLMN-OPQR")
        try auth.setBiometricsEnabled(true)

        // Trigger active Owner lockout
        for _ in 1...5 {
            _ = try auth.verifyOwnerCredential("000000")
        }
        XCTAssertGreaterThan(auth.ownerLockoutRemainingSeconds(), 0)

        // Factory Reset initiation and Post-Restore Gate disallow biometrics
        let disallowed1 = try await auth.authenticateOwnerWithBiometrics(context: .factoryResetInitiation, reason: "Reset")
        XCTAssertEqual(disallowed1, .biometricsUnavailableOrDisabled)
        let disallowed2 = try await auth.authenticateOwnerWithBiometrics(context: .postRestoreGate, reason: "Restore")
        XCTAssertEqual(disallowed2, .biometricsUnavailableOrDisabled)

        // Valid biometrics on eligible prompt unlocks AND clears active Owner lockout
        let bioSuccess = try await auth.authenticateOwnerWithBiometrics(context: .dailyLockUnlock, reason: "Unlock")
        XCTAssertEqual(bioSuccess, .authenticated)
        XCTAssertEqual(auth.ownerLockoutRemainingSeconds(), 0)

        // Normal cancellation falls back without disabling biometrics
        biometrics.nextResult = .cancelledOrFailed
        let bioCancel = try await auth.authenticateOwnerWithBiometrics(context: .ownerHubLogin, reason: "Hub")
        XCTAssertEqual(bioCancel, .biometricsCancelledFallbackToCredential)
        XCTAssertTrue(auth.isBiometricsEnabled())

        // Invalidated biometryCurrentSet disables biometrics in Category (B)
        biometrics.domainState = Data([0x99, 0x88, 0x77])
        let bioInvalid = try await auth.authenticateOwnerWithBiometrics(context: .ownerHubLogin, reason: "Hub")
        XCTAssertEqual(bioInvalid, .biometricsInvalidatedFallbackToCredential)
        XCTAssertFalse(auth.isBiometricsEnabled())

        // Standard Recovery vs Restore Overwrite Bypass (case-insensitive, spaces/hyphens stripped)
        let stdRecovery = try auth.verifyLocalRecoveryKey("abcd ef23 4567 ghij klmn opqr", mode: .standard)
        XCTAssertEqual(stdRecovery, .recoveryVerifiedRequiresNewCredential)

        let bypassRecovery = try auth.verifyLocalRecoveryKey("ABCD-EF23-4567-GHIJ-KLMN-OPQR", mode: .restoreOverwriteBypass)
        XCTAssertEqual(bypassRecovery, .recoveryVerifiedRestoreOverwriteBypass)
    }

    func testDailyInteractiveLockAcrossMidnight() throws {
        let utc = TimeZone(secondsFromGMT: 0)!
        XCTAssertTrue(try auth.isDailyLocked(timeZone: utc))

        try auth.markUnlockedToday(timeZone: utc)
        XCTAssertFalse(try auth.isDailyLocked(timeZone: utc))

        // Advance 24 hours -> next local date -> locked again
        clock.advance(seconds: 86_400)
        XCTAssertTrue(try auth.isDailyLocked(timeZone: utc))

        // Explicit clear forces Daily Lock
        try auth.markUnlockedToday(timeZone: utc)
        XCTAssertFalse(try auth.isDailyLocked(timeZone: utc))
        try auth.clearDailyUnlock()
        XCTAssertTrue(try auth.isDailyLocked(timeZone: utc))
    }

    func testInactivityTimerResetsAndPausesForBiometricSheet() {
        let exp = expectation(description: "Inactivity timer fires after resume")
        let queue = DispatchQueue(label: "com.fairq.tests.inactivity")
        let timer = InactivityTimerController(timeoutSeconds: 0.15, queue: queue)
        var hasFired = false

        timer.start {
            hasFired = true
            exp.fulfill()
        }

        // Pause for OS biometric sheet -> must NOT fire while paused even past 0.15s
        timer.pauseForBiometricSheet()
        queue.asyncAfter(deadline: .now() + 0.25) {
            XCTAssertFalse(hasFired, "Timer must not fire while paused for biometric sheet")
            timer.resumeAfterBiometricSheet()
        }

        wait(for: [exp], timeout: 3.0)
        XCTAssertTrue(hasFired)
    }
}

import Foundation
import LocalAuthentication

public enum OwnerAuthMode: String, Codable, Equatable, Sendable {
    case pin6 = "pin6"
    case passcode = "passcode"
}

public enum AuthPromptContext: Equatable, Sendable {
    case dailyLockUnlock
    case ownerHubLogin
    case ownerOverride
    case dualPinOwner
    case tab6SecurityConfirmation
    case factoryResetCancellation
    case factoryResetInitiation
    case postRestoreGate

    /// Per Section 3: All Owner Auth prompts are biometric-eligible EXCEPT
    /// Tab 6 Factory Reset initiation and the Post-Restore Gate.
    public var allowsBiometrics: Bool {
        switch self {
        case .factoryResetInitiation, .postRestoreGate:
            return false
        case .dailyLockUnlock, .ownerHubLogin, .ownerOverride, .dualPinOwner,
             .tab6SecurityConfirmation, .factoryResetCancellation:
            return true
        }
    }
}

public enum RecoveryFlowMode: Equatable, Sendable {
    /// Standard recovery: clears lockout and requires setting a new Owner PIN/Passcode.
    case standard
    /// Destructive Restore Overwrite bypass: clears lockout and authorizes overwrite directly.
    case restoreOverwriteBypass
}

public enum BiometricEvalResult: Equatable, Sendable {
    case success
    case cancelledOrFailed
    case invalidatedOrRemoved
}

public protocol BiometricAuthenticating: Sendable {
    func currentPolicyDomainState() -> Data?
    func evaluateOwnerBiometrics(reason: String, expectedDomainState: Data?) async -> BiometricEvalResult
}

public final class LABiometricAuthenticator: BiometricAuthenticating, @unchecked Sendable {
    public init() {}

    public func currentPolicyDomainState() -> Data? {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
            return nil
        }
        return context.evaluatedPolicyDomainState
    }

    public func evaluateOwnerBiometrics(reason: String, expectedDomainState: Data?) async -> BiometricEvalResult {
        let context = LAContext()
        context.localizedFallbackTitle = ""

        var canEvalError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &canEvalError) else {
            if let laError = canEvalError as? LAError {
                switch laError.code {
                case .biometryNotEnrolled, .biometryNotAvailable, .passcodeNotSet:
                    return .invalidatedOrRemoved
                default:
                    return .cancelledOrFailed
                }
            }
            return .invalidatedOrRemoved
        }

        // Enforce biometryCurrentSet semantics: if enrolled biometry changed since opt-in, invalidate.
        if let expected = expectedDomainState,
           let current = context.evaluatedPolicyDomainState,
           expected != current {
            return .invalidatedOrRemoved
        }

        return await withCheckedContinuation { continuation in
            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason) { success, error in
                if success {
                    continuation.resume(returning: .success)
                } else if let laError = error as? LAError,
                          laError.code == .biometryNotEnrolled || laError.code == .biometryNotAvailable {
                    continuation.resume(returning: .invalidatedOrRemoved)
                } else {
                    continuation.resume(returning: .cancelledOrFailed)
                }
            }
        }
    }
}

public enum AuthResult: Equatable, Sendable {
    case authenticated
    case invalidCredential(remainingAttemptsBeforeLockout: Int)
    case lockedOut(remainingSeconds: TimeInterval)
    case recoveryVerifiedRequiresNewCredential
    case recoveryVerifiedRestoreOverwriteBypass
    case biometricsUnavailableOrDisabled
    case biometricsInvalidatedFallbackToCredential
    case biometricsCancelledFallbackToCredential
}

// MARK: - Category (B) Lockout Persistence Models

public struct ActiveLockoutAnchor: Codable, Equatable, Sendable {
    public var bootSessionId: String
    public var monotonicUnlockAt: TimeInterval
    public var wallUnlockAt: TimeInterval
    public var durationSeconds: TimeInterval
}

public struct OwnerLockoutState: Codable, Equatable, Sendable {
    public var consecutiveFailures: Int = 0
    /// 0 = never locked out; 1 = 1m; 2 = 5m; 3 = 15m; 4+ = 30m cap.
    public var escalationTier: Int = 0
    public var activeLockout: ActiveLockoutAnchor?
}

public struct TechLockoutState: Codable, Equatable, Sendable {
    public var consecutiveFailures: Int = 0
    public var activeLockout: ActiveLockoutAnchor?
}

public struct LockoutStoreState: Codable, Equatable, Sendable {
    public var owner: OwnerLockoutState = OwnerLockoutState()
    public var techs: [String: TechLockoutState] = [:]
}

private struct BiometricEnrollmentState: Codable, Equatable {
    var enabled: Bool
    var domainStateBase64: String?
}

/// Manages Owner & Technician authentication, brute-force lockout escalation with monotonic +
/// wall-clock clamping, OS biometrics (`biometryCurrentSet`), Local Recovery Key flows,
/// and Daily Interactive Lock (`today_local_date != last_unlocked_date`).
public final class AuthService: @unchecked Sendable {
    public static let initialFailureThreshold = 5
    public static let techLockoutDuration: TimeInterval = 30
    public static let ownerEscalationDurations: [TimeInterval] = [
        60,     // Tier 1: 1 minute
        300,    // Tier 2: 5 minutes
        900,    // Tier 3: 15 minutes
        1800    // Tier 4+: 30 minutes (cap)
    ]

    private let keychain: KeychainStoring
    private let clock: ClockProviding
    private let biometrics: BiometricAuthenticating
    private let pbkdf2Iterations: UInt32

    public init(
        keychain: KeychainStoring = KeychainStore(),
        clock: ClockProviding = SystemClock(),
        biometrics: BiometricAuthenticating = LABiometricAuthenticator(),
        pbkdf2Iterations: UInt32 = CryptoEngine.pbkdf2Iterations
    ) {
        self.keychain = keychain
        self.clock = clock
        self.biometrics = biometrics
        self.pbkdf2Iterations = pbkdf2Iterations
    }

    // MARK: - Credential Format Validation

    public static func validateOwnerCredential(_ input: String, mode: OwnerAuthMode) -> Bool {
        switch mode {
        case .pin6:
            return input.count == 6 && input.unicodeScalars.allSatisfy { $0.value >= 0x30 && $0.value <= 0x39 }
        case .passcode:
            guard input.count >= 6 && input.count <= 64 else { return false }
            return input.unicodeScalars.allSatisfy { scalar in
                (scalar.value >= 0x30 && scalar.value <= 0x39) || // 0-9
                (scalar.value >= 0x41 && scalar.value <= 0x5A) || // A-Z
                (scalar.value >= 0x61 && scalar.value <= 0x7A)    // a-z
            }
        }
    }

    public static func validateTechPin(_ input: String) -> Bool {
        input.count == 4 && input.unicodeScalars.allSatisfy { $0.value >= 0x30 && $0.value <= 0x39 }
    }

    // MARK: - Owner Credential & Recovery Key Setup

    public func setOwnerCredential(_ credential: String, mode: OwnerAuthMode) throws {
        guard Self.validateOwnerCredential(credential, mode: mode) else {
            throw CryptoEngineError.invalidSecret
        }
        let hash = try CryptoEngine.hashCredential(credential, iterations: pbkdf2Iterations)
        try keychain.set(hash, for: .ownerCredentialHash)
        try resetOwnerLockout()
    }

    public func setLocalRecoveryKey(_ recoveryKey: String) throws {
        guard let canonical = TextNormalizer.canonicalizeRecoveryKey(recoveryKey) else {
            throw CryptoEngineError.invalidSecret
        }
        try keychain.set(canonical, for: .localRecoveryKey)
    }

    // MARK: - Owner PIN / Passcode Verification

    public func verifyOwnerCredential(_ input: String) throws -> AuthResult {
        var state = loadLockoutState()
        if let remaining = remainingLockoutSeconds(for: state.owner.activeLockout), remaining > 0 {
            return .lockedOut(remainingSeconds: remaining)
        }
        // If lockout expired, clear the active anchor while retaining escalationTier until a valid unlock.
        if state.owner.activeLockout != nil {
            state.owner.activeLockout = nil
            saveLockoutState(state)
        }

        guard let storedHash = try keychain.get(.ownerCredentialHash) else {
            return .invalidCredential(remainingAttemptsBeforeLockout: Self.initialFailureThreshold)
        }

        let isValid = (try? CryptoEngine.verifyCredential(input, against: storedHash)) ?? false
        if isValid {
            state.owner = OwnerLockoutState()
            saveLockoutState(state)
            return .authenticated
        }

        return recordOwnerFailure(state: &state)
    }

    // MARK: - Local Recovery Key Verification

    public func verifyLocalRecoveryKey(_ input: String, mode: RecoveryFlowMode) throws -> AuthResult {
        var state = loadLockoutState()
        if let remaining = remainingLockoutSeconds(for: state.owner.activeLockout), remaining > 0 {
            return .lockedOut(remainingSeconds: remaining)
        }
        if state.owner.activeLockout != nil {
            state.owner.activeLockout = nil
            saveLockoutState(state)
        }

        guard let storedCanonical = try keychain.get(.localRecoveryKey),
              let inputCanonical = TextNormalizer.canonicalizeRecoveryKey(input),
              let storedData = storedCanonical.data(using: .utf8),
              let inputData = inputCanonical.data(using: .utf8) else {
            return recordOwnerFailure(state: &state)
        }

        if CryptoEngine.constantTimeEqual(storedData, inputData) {
            state.owner = OwnerLockoutState()
            saveLockoutState(state)
            switch mode {
            case .standard:
                return .recoveryVerifiedRequiresNewCredential
            case .restoreOverwriteBypass:
                return .recoveryVerifiedRestoreOverwriteBypass
            }
        }

        return recordOwnerFailure(state: &state)
    }

    // MARK: - Biometrics (Owner Only, biometryCurrentSet)

    public func isBiometricsEnabled() -> Bool {
        loadBiometricState()?.enabled ?? false
    }

    public func setBiometricsEnabled(_ enabled: Bool) throws {
        if enabled {
            let domainState = biometrics.currentPolicyDomainState()?.base64EncodedString()
            let state = BiometricEnrollmentState(enabled: true, domainStateBase64: domainState)
            let data = try JSONEncoder().encode(state)
            try keychain.set(String(decoding: data, as: UTF8.self), for: .biometricsEnabled)
        } else {
            try keychain.removeValue(category: .deviceLocalB, key: KeychainCategoryBKey.biometricsEnabled.rawValue)
        }
    }

    public func authenticateOwnerWithBiometrics(context: AuthPromptContext, reason: String) async throws -> AuthResult {
        guard context.allowsBiometrics, let bioState = loadBiometricState(), bioState.enabled else {
            return .biometricsUnavailableOrDisabled
        }

        let expectedDomain = bioState.domainStateBase64.flatMap { Data(base64Encoded: $0) }
        let eval = await biometrics.evaluateOwnerBiometrics(reason: reason, expectedDomainState: expectedDomain)
        switch eval {
        case .success:
            // Valid biometrics resets Owner lockout counter and escalation tier at any time.
            try resetOwnerLockout()
            return .authenticated
        case .invalidatedOrRemoved:
            // Disable app biometric setting until re-enabled in Tab 6.
            try setBiometricsEnabled(false)
            return .biometricsInvalidatedFallbackToCredential
        case .cancelledOrFailed:
            return .biometricsCancelledFallbackToCredential
        }
    }

    // MARK: - Technician 4-Digit PIN Verification

    public func verifyTechPin(techId: String, pin: String, storedHash: String) -> AuthResult {
        var state = loadLockoutState()
        var techState = state.techs[techId] ?? TechLockoutState()

        if let remaining = remainingLockoutSeconds(for: techState.activeLockout), remaining > 0 {
            return .lockedOut(remainingSeconds: remaining)
        }
        // Per Section 3: 30s expiration resets that tech's lockout counter.
        if techState.activeLockout != nil {
            techState = TechLockoutState()
            state.techs[techId] = techState
            saveLockoutState(state)
        }

        let isValid = (try? CryptoEngine.verifyCredential(pin, against: storedHash)) ?? false
        if isValid {
            state.techs.removeValue(forKey: techId)
            saveLockoutState(state)
            return .authenticated
        }

        techState.consecutiveFailures += 1
        if techState.consecutiveFailures >= Self.initialFailureThreshold {
            techState.consecutiveFailures = 0
            techState.activeLockout = makeLockoutAnchor(duration: Self.techLockoutDuration)
            state.techs[techId] = techState
            saveLockoutState(state)
            return .lockedOut(remainingSeconds: Self.techLockoutDuration)
        } else {
            state.techs[techId] = techState
            saveLockoutState(state)
            return .invalidCredential(remainingAttemptsBeforeLockout: Self.initialFailureThreshold - techState.consecutiveFailures)
        }
    }

    public func resetTechLockout(techId: String) {
        var state = loadLockoutState()
        state.techs.removeValue(forKey: techId)
        saveLockoutState(state)
    }

    public func resetOwnerLockout() throws {
        var state = loadLockoutState()
        state.owner = OwnerLockoutState()
        saveLockoutState(state)
    }

    // MARK: - Daily Interactive Lock

    public func isDailyLocked(timeZone: TimeZone = .current) throws -> Bool {
        let today = clock.todayLocalDateString(timeZone: timeZone)
        let lastUnlocked = try keychain.get(.lastUnlockedDate)
        return lastUnlocked != today
    }

    public func markUnlockedToday(timeZone: TimeZone = .current) throws {
        let today = clock.todayLocalDateString(timeZone: timeZone)
        try keychain.set(today, for: .lastUnlockedDate)
    }

    public func clearDailyUnlock() throws {
        try keychain.removeValue(category: .deviceLocalB, key: KeychainCategoryBKey.lastUnlockedDate.rawValue)
    }

    // MARK: - Lockout Helpers (Monotonic + Wall-Clock Clamping)

    public func ownerLockoutRemainingSeconds() -> TimeInterval {
        let state = loadLockoutState()
        return remainingLockoutSeconds(for: state.owner.activeLockout) ?? 0
    }

    public func techLockoutRemainingSeconds(techId: String) -> TimeInterval {
        let state = loadLockoutState()
        return remainingLockoutSeconds(for: state.techs[techId]?.activeLockout) ?? 0
    }

    private func recordOwnerFailure(state: inout LockoutStoreState) -> AuthResult {
        if state.owner.escalationTier == 0 {
            // Initial 5 failures -> Tier 1 (1 minute)
            state.owner.consecutiveFailures += 1
            if state.owner.consecutiveFailures >= Self.initialFailureThreshold {
                state.owner.escalationTier = 1
                state.owner.consecutiveFailures = 0
                let duration = Self.ownerEscalationDurations[0]
                state.owner.activeLockout = makeLockoutAnchor(duration: duration)
                saveLockoutState(state)
                return .lockedOut(remainingSeconds: duration)
            } else {
                saveLockoutState(state)
                return .invalidCredential(
                    remainingAttemptsBeforeLockout: Self.initialFailureThreshold - state.owner.consecutiveFailures
                )
            }
        } else {
            // Subsequent failure after expiry without a valid unlock escalates 5m -> 15m -> 30m (cap)
            state.owner.escalationTier = min(state.owner.escalationTier + 1, Self.ownerEscalationDurations.count)
            let duration = Self.ownerEscalationDurations[state.owner.escalationTier - 1]
            state.owner.activeLockout = makeLockoutAnchor(duration: duration)
            saveLockoutState(state)
            return .lockedOut(remainingSeconds: duration)
        }
    }

    private func makeLockoutAnchor(duration: TimeInterval) -> ActiveLockoutAnchor {
        ActiveLockoutAnchor(
            bootSessionId: clock.bootSessionId,
            monotonicUnlockAt: clock.monotonicUptimeSeconds + duration,
            wallUnlockAt: clock.nowWallClock.timeIntervalSince1970 + duration,
            durationSeconds: duration
        )
    }

    private func remainingLockoutSeconds(for anchor: ActiveLockoutAnchor?) -> TimeInterval? {
        guard let anchor else { return nil }
        if anchor.bootSessionId == clock.bootSessionId {
            let remaining = anchor.monotonicUnlockAt - clock.monotonicUptimeSeconds
            return max(0, remaining)
        } else {
            // Cross-reboot fallback: wall-clock remaining clamped to [0, durationSeconds]
            // so backward clock tampering cannot over-extend the lockout.
            let rawRemaining = anchor.wallUnlockAt - clock.nowWallClock.timeIntervalSince1970
            return min(anchor.durationSeconds, max(0, rawRemaining))
        }
    }

    private func loadLockoutState() -> LockoutStoreState {
        guard let json = try? keychain.get(.lockoutStateJSON),
              let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(LockoutStoreState.self, from: data) else {
            return LockoutStoreState()
        }
        return decoded
    }

    private func saveLockoutState(_ state: LockoutStoreState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? keychain.set(String(decoding: data, as: UTF8.self), for: .lockoutStateJSON)
    }

    private func loadBiometricState() -> BiometricEnrollmentState? {
        guard let json = try? keychain.get(.biometricsEnabled),
              let data = json.data(using: .utf8) else {
            return nil
        }
        return try? JSONDecoder().decode(BiometricEnrollmentState.self, from: data)
    }
}

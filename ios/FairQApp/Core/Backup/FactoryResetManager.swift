import Foundation

public struct FactoryResetAnchor: Codable, Equatable, Sendable {
    public let bootSessionId: String
    public let monotonicExecuteAt: TimeInterval
    public let wallExecuteAt: TimeInterval
}

public enum FactoryResetError: Error, Equatable {
    case alreadyActive
    case salonNameMismatch
    case ownerAuthFailed(AuthResult)
}

/// Implements Section 5D Tab 6's 1-Hour Factory Reset:
/// - Exact normalized Salon Name + explicit Owner Master PIN/Passcode (no biometric bypass)
/// - Monotonic in-session + wall-clock clamped (`[0, 1 hour]`) countdown across restarts
/// - Cross-screen banner (`ceil(remaining / 60)` -> `60` down to `1`) + Cancel Reset
/// - Full wipe of SQLite DB + Category (A) + Category (B), strictly retaining Category (C)
public final class FactoryResetManager: @unchecked Sendable {
    public static let gracePeriodSeconds: TimeInterval = 3600 // 1 hour

    private let keychain: KeychainStoring
    private let clock: ClockProviding

    public init(
        keychain: KeychainStoring = KeychainStore(),
        clock: ClockProviding = SystemClock()
    ) {
        self.keychain = keychain
        self.clock = clock
    }

    public var isResetPending: Bool {
        loadAnchor() != nil
    }

    public func initiateReset(
        enteredSalonName: String,
        expectedSalonName: String,
        ownerCredential: String,
        authService: AuthService
    ) throws {
        guard !isResetPending else {
            throw FactoryResetError.alreadyActive
        }
        guard let normEntered = TextNormalizer.normalizeSingleLine(enteredSalonName),
              let normExpected = TextNormalizer.normalizeSingleLine(expectedSalonName),
              normEntered == normExpected else {
            throw FactoryResetError.salonNameMismatch
        }

        let authResult = try authService.verifyOwnerCredential(ownerCredential)
        guard authResult == .authenticated else {
            throw FactoryResetError.ownerAuthFailed(authResult)
        }

        let anchor = FactoryResetAnchor(
            bootSessionId: clock.bootSessionId,
            monotonicExecuteAt: clock.monotonicUptimeSeconds + Self.gracePeriodSeconds,
            wallExecuteAt: clock.nowWallClock.timeIntervalSince1970 + Self.gracePeriodSeconds
        )
        let data = try JSONEncoder().encode(anchor)
        try keychain.set(String(decoding: data, as: UTF8.self), for: .factoryResetExecuteAt)
    }

    public func remainingSeconds() -> TimeInterval? {
        guard let anchor = loadAnchor() else { return nil }
        if anchor.bootSessionId == clock.bootSessionId {
            return max(0, anchor.monotonicExecuteAt - clock.monotonicUptimeSeconds)
        } else {
            // Across restarts: clamp remaining to [0, 1 hour] against backward clock tampering
            let raw = anchor.wallExecuteAt - clock.nowWallClock.timeIntervalSince1970
            return min(Self.gracePeriodSeconds, max(0, raw))
        }
    }

    /// Banner minutes (`60` down to `1`, or `nil` when inactive/expired).
    public func bannerMinutesRemaining() -> Int? {
        guard let rem = remainingSeconds(), rem > 0 else { return nil }
        return max(1, min(60, Int(ceil(rem / 60.0))))
    }

    public func cancelReset() throws {
        try keychain.removeValue(category: .deviceLocalB, key: KeychainCategoryBKey.factoryResetExecuteAt.rawValue)
    }

    /// Executes full Factory Reset if `>= 1 hour` has elapsed:
    /// Purges local SQLite DB + Category (A) + Category (B), strictly retaining Category (C).
    @discardableResult
    public func executeIfDue(
        databaseDirectoryURL: URL,
        fileManager: FileManager = .default
    ) throws -> Bool {
        guard let rem = remainingSeconds(), rem <= 0 else {
            return false
        }
        try DatabaseManager.deleteDatabaseFiles(at: databaseDirectoryURL, fileManager: fileManager)
        try keychain.performFactoryResetKeychainWipe()
        OfflineBackupArchiveService.cleanupStagedBackupFiles(fileManager: fileManager)
        return true
    }

    private func loadAnchor() -> FactoryResetAnchor? {
        guard let json = try? keychain.get(.factoryResetExecuteAt),
              let data = json.data(using: .utf8) else {
            return nil
        }
        return try? JSONDecoder().decode(FactoryResetAnchor.self, from: data)
    }
}

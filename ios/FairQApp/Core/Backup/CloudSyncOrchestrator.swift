import CloudKit
import Foundation

/// Platform-agnostic cloud backup storage boundary:
/// - iOS: `CloudKitProvider` (CloudKit Private Database)
/// - Phase 2 Android: `GoogleDriveAppDataProvider` (Drive `appDataFolder`)
public protocol CloudBackupProvider: Sendable {
    func isCloudAccountAvailable() async -> Bool
    func uploadEncryptedBackup(_ archiveData: Data) async throws
    func downloadLatestEncryptedBackup() async throws -> Data?
}

public final class CloudKitProvider: CloudBackupProvider, @unchecked Sendable {
    private let recordType = "FairQSalonBackup"
    private let recordName = "latest_salon_backup"
    private let containerIdentifier: String?

    public init(containerIdentifier: String? = nil) {
        self.containerIdentifier = containerIdentifier
    }

    private func container() -> CKContainer {
        if let id = containerIdentifier {
            return CKContainer(identifier: id)
        }
        return CKContainer.default()
    }

    public func isCloudAccountAvailable() async -> Bool {
        let status = try? await container().accountStatus()
        return status == .available
    }

    public func uploadEncryptedBackup(_ archiveData: Data) async throws {
        let db = container().privateCloudDatabase
        let recordID = CKRecord.ID(recordName: recordName)
        let record = (try? await db.record(for: recordID)) ?? CKRecord(recordType: recordType, recordID: recordID)
        record["payload"] = archiveData as NSData
        record["updatedAt"] = Date() as NSDate
        _ = try await db.save(record)
    }

    public func downloadLatestEncryptedBackup() async throws -> Data? {
        let db = container().privateCloudDatabase
        let recordID = CKRecord.ID(recordName: recordName)
        do {
            let record = try await db.record(for: recordID)
            return record["payload"] as? Data
        } catch let ckError as CKError where ckError.code == .unknownItem {
            return nil
        }
    }
}

/// Device-local Category (B) cloud sync runtime state (never exported/transferred).
public struct CloudSyncRuntimeState: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var keyMode: BackupKeyMode
    public var isPostRestoreUnlinked: Bool
    public var hasPendingSync: Bool
    public var awaitingManualPassphrase: Bool

    public init(
        isEnabled: Bool = false,
        keyMode: BackupKeyMode = .password,
        isPostRestoreUnlinked: Bool = false,
        hasPendingSync: Bool = false,
        awaitingManualPassphrase: Bool = false
    ) {
        self.isEnabled = isEnabled
        self.keyMode = keyMode
        self.isPostRestoreUnlinked = isPostRestoreUnlinked
        self.hasPendingSync = hasPendingSync
        self.awaitingManualPassphrase = awaitingManualPassphrase
    }
}

public enum CloudSyncDecision: Equatable, Sendable {
    case skippedDisabledOrUnlinked
    case awaitingManualPassphrase
    case queuedPending
    case uploaded
}

/// Platform-neutral Cloud Sync Orchestrator enforcing Section 5D Tab 6's strict top-down
/// State Matrix (`1 -> 2 -> 3 -> 4`) and Post-Restore Unlinked State.
public final class CloudSyncOrchestrator: @unchecked Sendable {
    private let provider: CloudBackupProvider
    private let keychain: KeychainStoring
    private let pbkdf2Iterations: UInt32

    public init(
        provider: CloudBackupProvider = CloudKitProvider(),
        keychain: KeychainStoring = KeychainStore(),
        pbkdf2Iterations: UInt32 = CryptoEngine.pbkdf2Iterations
    ) {
        self.provider = provider
        self.keychain = keychain
        self.pbkdf2Iterations = pbkdf2Iterations
    }

    public func loadState() -> CloudSyncRuntimeState {
        guard let json = try? keychain.get(.cloudSyncStateJSON),
              let data = json.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(CloudSyncRuntimeState.self, from: data) else {
            return CloudSyncRuntimeState()
        }
        return decoded
    }

    public func saveState(_ state: CloudSyncRuntimeState) throws {
        let data = try JSONEncoder().encode(state)
        try keychain.set(String(decoding: data, as: UTF8.self), for: .cloudSyncStateJSON)
    }

    public func disableCloudBackup() throws {
        var state = loadState()
        state.isEnabled = false
        state.isPostRestoreUnlinked = false
        state.hasPendingSync = false
        state.awaitingManualPassphrase = false
        try saveState(state)
        try keychain.removeValue(category: .deviceLocalB, key: KeychainCategoryBKey.cachedCloudPassphrase.rawValue)
    }

    public func setKeyMode(_ newMode: BackupKeyMode) throws {
        var state = loadState()
        state.keyMode = newMode
        if newMode == .recoveryKey {
            state.awaitingManualPassphrase = false
            try keychain.removeValue(category: .deviceLocalB, key: KeychainCategoryBKey.cachedCloudPassphrase.rawValue)
        }
        try saveState(state)
    }

    /// Evaluates the State Matrix (`1 -> 2 -> 3 -> 4`) and uploads when Ready.
    public func evaluateAndSync(
        payload: PortableSalonBackupPayload,
        currentTier: SubscriptionTier,
        pendingDowngradeTier: SubscriptionTier?,
        isOnline: Bool,
        manualPassphrase: String? = nil
    ) async throws -> CloudSyncDecision {
        var state = loadState()

        // 1) Disabled or Post-Restore Unlinked State -> no upload, no pending sync queued
        if !state.isEnabled || state.isPostRestoreUnlinked {
            state.hasPendingSync = false
            state.awaitingManualPassphrase = false
            try saveState(state)
            return .skippedDisabledOrUnlinked
        }

        // 2) `passphrase` mode without cached/manual passphrase -> skip & mark awaiting manual "Back Up Now"
        let secret: String
        switch state.keyMode {
        case .password:
            if let manual = manualPassphrase, let valid = TextNormalizer.normalizeBackupPassword(manual) {
                secret = valid
            } else if let cached = try keychain.get(.cachedCloudPassphrase),
                      let valid = TextNormalizer.normalizeBackupPassword(cached) {
                secret = valid
            } else {
                state.awaitingManualPassphrase = true
                try saveState(state)
                return .awaitingManualPassphrase
            }
        case .recoveryKey:
            guard let rk = try keychain.get(.localRecoveryKey),
                  let canonical = TextNormalizer.canonicalizeRecoveryKey(rk) else {
                state.hasPendingSync = true
                try saveState(state)
                return .queuedPending
            }
            secret = canonical
        }

        // 3) Free tier, pending_downgrade to Free, offline, or cloud account unavailable -> mark/keep pending
        let cloudAvailable = isOnline ? await provider.isCloudAccountAvailable() : false
        if currentTier == .free || pendingDowngradeTier == .free || !isOnline || !cloudAvailable {
            state.hasPendingSync = true
            try saveState(state)
            return .queuedPending
        }

        // 4) Ready -> encrypt & upload immediately, clearing pending/awaiting-manual flags
        let jsonData = try JSONEncoder().encode(payload)
        let archive = try CryptoEngine.encryptBackup(
            plaintext: jsonData,
            secret: secret,
            keyMode: state.keyMode,
            schemaVersion: UInt16(payload.schemaVersion),
            iterations: pbkdf2Iterations
        )
        try await provider.uploadEncryptedBackup(archive)

        state.hasPendingSync = false
        state.awaitingManualPassphrase = false
        try saveState(state)
        return .uploaded
    }
}

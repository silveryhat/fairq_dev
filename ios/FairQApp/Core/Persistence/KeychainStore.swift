import Foundation
import Security

/// Strict state partitioning categories per FairQ specification (Section 1):
/// - Category A: Portable salon credentials & config metadata (re-sealed on restore; purged on clean-install orphan purge).
/// - Category B: Device-local salon state (lockouts, last_unlocked_date, biometrics, cloud link queues, factory reset).
/// - Category C: Device-local store entitlement cache & anchors (NEVER overwritten by restore; retained across orphan purge & factory reset).
public enum KeychainCategory: String, CaseIterable, Sendable {
    case portableA = "catA"
    case deviceLocalB = "catB"
    case entitlementC = "catC"
}

/// Keys belonging to Category (A): Portable Salon Backup Payload runtime credentials.
public enum KeychainCategoryAKey: String, CaseIterable, Sendable {
    case ownerCredentialHash = "owner_credential_hash"
    case localRecoveryKey = "local_recovery_key"
}

/// Keys belonging to Category (B): Device-Local Salon State.
public enum KeychainCategoryBKey: String, CaseIterable, Sendable {
    case failedAttemptsJSON = "failed_attempts_json"
    case lockoutStateJSON = "lockout_state_json"
    case lastUnlockedDate = "last_unlocked_date"
    case biometricsEnabled = "biometrics_enabled"
    case cachedCloudPassphrase = "cached_cloud_passphrase"
    case cloudSyncStateJSON = "cloud_sync_state_json"
    case factoryResetExecuteAt = "factory_reset_execute_at"
    case factoryResetMonotonicAnchor = "factory_reset_monotonic_anchor"
}

/// Keys belonging to Category (C): Device-Local Store Entitlement Cache & Anchors.
public enum KeychainCategoryCKey: String, CaseIterable, Sendable {
    case storeVerifiedTier = "store_verified_tier"
    case expectedPeriodExpirationDate = "expected_period_expiration_date"
    case billingRetryOrGraceState = "billing_retry_or_grace_state"
    case grandfatheredProductId = "grandfathered_product_id"
    case lastSeenMonotonicTimestamp = "last_seen_monotonic_timestamp"
    case billingRetryStartedAt = "billing_retry_started_at"
    case restoreDate = "restore_date"
    case lastStoreExpiredAt = "last_store_expired_at"
    case entitlementGraceExhaustedAt = "entitlement_grace_exhausted_at"
}

public protocol KeychainStoring: Sendable {
    func setString(_ value: String, category: KeychainCategory, key: String) throws
    func getString(category: KeychainCategory, key: String) throws -> String?
    func removeValue(category: KeychainCategory, key: String) throws
    func purge(category: KeychainCategory) throws
}

public extension KeychainStoring {
    func set(_ value: String, for key: KeychainCategoryAKey) throws {
        try setString(value, category: .portableA, key: key.rawValue)
    }

    func get(_ key: KeychainCategoryAKey) throws -> String? {
        try getString(category: .portableA, key: key.rawValue)
    }

    func set(_ value: String, for key: KeychainCategoryBKey) throws {
        try setString(value, category: .deviceLocalB, key: key.rawValue)
    }

    func get(_ key: KeychainCategoryBKey) throws -> String? {
        try getString(category: .deviceLocalB, key: key.rawValue)
    }

    func set(_ value: String, for key: KeychainCategoryCKey) throws {
        try setString(value, category: .entitlementC, key: key.rawValue)
    }

    func get(_ key: KeychainCategoryCKey) throws -> String? {
        try getString(category: .entitlementC, key: key.rawValue)
    }

    /// Clean Install Orphan Purge: wipes Category (B) and orphaned Category (A) entries
    /// while strictly retaining Category (C) store entitlement cache & anchors.
    func performCleanInstallOrphanPurge() throws {
        try purge(category: .deviceLocalB)
        try purge(category: .portableA)
    }

    /// Factory Reset wipe: wipes Category (A) and Category (B), retaining Category (C).
    func performFactoryResetKeychainWipe() throws {
        try purge(category: .portableA)
        try purge(category: .deviceLocalB)
    }
}

public enum KeychainStoreError: Error, Equatable {
    case encodingFailed
    case unexpectedStatus(OSStatus)
}

/// Hardware-backed Keychain wrapper using `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`
/// so items never migrate in iCloud/iTunes device backups or cross-device transfers.
public final class KeychainStore: KeychainStoring, @unchecked Sendable {
    private let servicePrefix: String

    public init(servicePrefix: String = "com.fairq.nailsalon") {
        self.servicePrefix = servicePrefix
    }

    private func serviceName(for category: KeychainCategory) -> String {
        "\(servicePrefix).\(category.rawValue)"
    }

    public func setString(_ value: String, category: KeychainCategory, key: String) throws {
        guard let data = value.data(using: .utf8) else {
            throw KeychainStoreError.encodingFailed
        }

        let service = serviceName(for: category)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]

        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess {
            return
        }
        if updateStatus != errSecItemNotFound {
            throw KeychainStoreError.unexpectedStatus(updateStatus)
        }

        var addQuery = query
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw KeychainStoreError.unexpectedStatus(addStatus)
        }
    }

    public func getString(category: KeychainCategory, key: String) throws -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName(for: category),
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound {
            return nil
        }
        guard status == errSecSuccess, let data = result as? Data else {
            throw KeychainStoreError.unexpectedStatus(status)
        }
        return String(data: data, encoding: .utf8)
    }

    public func removeValue(category: KeychainCategory, key: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName(for: category),
            kSecAttrAccount as String: key
        ]
        let status = SecItemDelete(query as CFDictionary)
        if status != errSecSuccess && status != errSecItemNotFound {
            throw KeychainStoreError.unexpectedStatus(status)
        }
    }

    public func purge(category: KeychainCategory) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName(for: category)
        ]
        let status = SecItemDelete(query as CFDictionary)
        if status != errSecSuccess && status != errSecItemNotFound {
            throw KeychainStoreError.unexpectedStatus(status)
        }
    }
}

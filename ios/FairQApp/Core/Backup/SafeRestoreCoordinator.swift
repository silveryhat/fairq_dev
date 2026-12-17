import Foundation

public struct SafeRestoreOutcome: Equatable, Sendable {
    public let restoredPayload: PortableSalonBackupPayload
    public let isCrossPlatformRestore: Bool
    public let enteredPostRestoreUnlinkedState: Bool
    public let phase1ResetOutcome: MidnightResetOutcome
    public let resolvedTier: SubscriptionTier
    public let finalSalonState: SalonEntitlementState
    public let autoUnlockedTechIds: [String]
    public let downgradeOutcome: DowngradeExecutionOutcome?
    public let requiresPostRestoreOwnerAuthGate: Bool
}

/// Implements Section 5D Tab 6's Safe Restore Sequence:
/// Pre-Restore Verification -> Data & Credential Sealing -> Phase 1 Business Date Check
/// -> Phase 2 Target Entitlement Resolution -> Phase 3 Quota/Tier/Ad/Auto-Unlock Reconciliation
/// -> Post-Restore Landing & Auth Gate.
public final class SafeRestoreCoordinator: @unchecked Sendable {
    public let targetPlatform: String
    private let keychain: KeychainStoring
    private let storeAdapter: StoreAdapter
    private let clock: ClockProviding
    private let pbkdf2Iterations: UInt32

    public init(
        targetPlatform: String = "ios",
        keychain: KeychainStoring = KeychainStore(),
        storeAdapter: StoreAdapter = StoreKit2Adapter(),
        clock: ClockProviding = SystemClock(),
        pbkdf2Iterations: UInt32 = CryptoEngine.pbkdf2Iterations
    ) {
        self.targetPlatform = targetPlatform
        self.keychain = keychain
        self.storeAdapter = storeAdapter
        self.clock = clock
        self.pbkdf2Iterations = pbkdf2Iterations
    }

    /// Executes the full Safe Restore Sequence. Modifies ZERO existing credentials or Category (C) state
    /// until header/schema validation AND full AES-256-GCM decryption succeed.
    public func executeSafeRestore(
        archiveData: Data,
        secret: String,
        todayLocalDate: String,
        initiatedFromOwnerHub: Bool,
        categoryCCache: inout CategoryCEntitlementCache
    ) async throws -> SafeRestoreOutcome {
        // 0. Pre-Restore Verification: header/schema compatibility + full AES-256-GCM decryption (including AAD)
        let (_, rawPayload) = try OfflineBackupArchiveService.inspectAndDecryptArchive(
            archiveData: archiveData,
            secret: secret,
            iterations: pbkdf2Iterations
        )

        // Capture pre-restore metadata for Phases 2 & 3
        let preRestoreSourcePlatform = rawPayload.sourcePlatform.lowercased()
        let isCrossPlatform = (preRestoreSourcePlatform != targetPlatform.lowercased())
        let backupCurrentTier = rawPayload.cachedTier
        let backupActiveCap = backupCurrentTier.technicianCap
        let backupPendingDowngrade = rawPayload.pendingDowngradeTier

        // 1. Data & Credential Sealing
        var sealedPayload = rawPayload
        sealedPayload.sourcePlatform = targetPlatform
        try keychain.set(sealedPayload.ownerCredentialHash, for: .ownerCredentialHash)
        try keychain.set(sealedPayload.localRecoveryKey, for: .localRecoveryKey)

        // Purge Category (B): cancels any pending Factory Reset, clears lastUnlockedDate (Daily Lock), disables biometrics
        try keychain.purge(category: .deviceLocalB)

        // Configure Post-Restore Cloud Backup State
        var enteredUnlinked = false
        let orchestrator = CloudSyncOrchestrator(keychain: keychain)
        if isCrossPlatform {
            sealedPayload.cloudBackupEnabled = false
            try orchestrator.saveState(CloudSyncRuntimeState(isEnabled: false, keyMode: sealedPayload.cloudKeyMode, isPostRestoreUnlinked: false))
        } else if sealedPayload.cloudBackupEnabled {
            enteredUnlinked = true
            try orchestrator.saveState(CloudSyncRuntimeState(isEnabled: true, keyMode: sealedPayload.cloudKeyMode, isPostRestoreUnlinked: true))
        } else {
            try orchestrator.saveState(CloudSyncRuntimeState(isEnabled: false, keyMode: sealedPayload.cloudKeyMode, isPostRestoreUnlinked: false))
        }

        // 2. Post-Restore Phase 1: Business Date Check
        let nowWall = clock.nowWallClock.timeIntervalSince1970
        let nowMs = Int64(nowWall * 1000)
        sealedPayload.shiftState.lastUnlockedDate = nil
        let phase1Outcome = MidnightResetEngine.evaluateDateCheck(
            todayLocalDate: todayLocalDate,
            nowMs: nowMs,
            state: &sealedPayload.shiftState
        )
        sealedPayload.lastResetDate = sealedPayload.shiftState.lastResetDate

        // Build SalonEntitlementState from restored technicians
        var salonState = SalonEntitlementState(
            isInitializedSalon: true,
            currentTier: backupCurrentTier,
            pendingDowngradeTier: backupPendingDowngrade,
            technicians: sealedPayload.shiftState.technicians.values.map {
                EntitlementTechnician(
                    id: $0.id,
                    activeStatus: $0.activeStatus,
                    createdAtMs: $0.clockInTimeMs ?? 0,
                    isClockedIn: $0.isClockedIn
                )
            }
        )

        // 3. Post-Restore Phase 2: Target Entitlement Resolution (without mutating salon tier/techs yet)
        let storeResult = await storeAdapter.queryCurrentEntitlement()
        let resolvedTier: SubscriptionTier

        switch storeResult {
        case .online(let snapshot):
            // Cross-platform online ignores imported foreign-platform tier in Record Store Expiration
            resolvedTier = EntitlementStateMachine.resolveOnlineStore(
                snapshot: snapshot,
                cache: &categoryCCache,
                salonState: salonState,
                allowSalonTierFallback: !isCrossPlatform
            )
        case .unreachable:
            let offlineTier = EntitlementStateMachine.resolveOfflineStoreCache(
                cache: &categoryCCache,
                now: nowWall
            )
            if isCrossPlatform {
                // Cross-platform offline NEVER trusts restore_date or imported tier
                resolvedTier = offlineTier
            } else if offlineTier == .free &&
                      categoryCCache.entitlementGraceExhaustedAt == nil &&
                      categoryCCache.lastStoreExpiredAt == nil &&
                      backupCurrentTier.isPaid &&
                      backupPendingDowngrade != .free {
                // Same-platform offline: retain un-elapsed restore_date or set restore_date for 7-day offline grace
                if categoryCCache.restoreDate == nil {
                    categoryCCache.restoreDate = nowWall
                }
                if let pendingPaid = backupPendingDowngrade, pendingPaid.isPaid && pendingPaid < backupCurrentTier {
                    resolvedTier = pendingPaid
                } else {
                    resolvedTier = backupCurrentTier
                }
            } else {
                resolvedTier = offlineTier
            }
        }

        // 4. Post-Restore Phase 3: Quota, Tier, Ad & Auto-Unlock Reconciliation against resolvedTier
        var autoUnlocked: [String] = []
        var downgradeOutcome: DowngradeExecutionOutcome?

        if salonState.activeTechnicianCount <= resolvedTier.technicianCap {
            salonState.currentTier = resolvedTier
            salonState.pendingDowngradeTier = nil

            if resolvedTier == .free {
                if categoryCCache.entitlementGraceExhaustedAt != nil || categoryCCache.lastStoreExpiredAt != nil {
                    categoryCCache.billingRetryStartedAt = nil
                    categoryCCache.restoreDate = nil
                }
            }

            // Auto-unlock oldest paused_downgrade techs strictly when resolved_tier_cap > backup_active_cap
            if resolvedTier.technicianCap > backupActiveCap {
                let slots = max(0, resolvedTier.technicianCap - salonState.activeTechnicianCount)
                if slots > 0 {
                    let pausedSorted = salonState.technicians
                        .filter { $0.activeStatus == .pausedDowngrade }
                        .sorted {
                            if $0.createdAtMs != $1.createdAtMs { return $0.createdAtMs < $1.createdAtMs }
                            return $0.id < $1.id
                        }
                    let unlockSet = Set(pausedSorted.prefix(slots).map(\.id))
                    for idx in salonState.technicians.indices where unlockSet.contains(salonState.technicians[idx].id) {
                        salonState.technicians[idx].activeStatus = .active
                        autoUnlocked.append(salonState.technicians[idx].id)
                    }
                }
            }
        } else {
            downgradeOutcome = EntitlementStateMachine.executeSharedDowngradeRule(
                targetTier: resolvedTier,
                cache: &categoryCCache,
                salonState: &salonState
            )
        }

        sealedPayload.cachedTier = salonState.currentTier
        sealedPayload.pendingDowngradeTier = salonState.pendingDowngradeTier

        return SafeRestoreOutcome(
            restoredPayload: sealedPayload,
            isCrossPlatformRestore: isCrossPlatform,
            enteredPostRestoreUnlinkedState: enteredUnlinked,
            phase1ResetOutcome: phase1Outcome,
            resolvedTier: resolvedTier,
            finalSalonState: salonState,
            autoUnlockedTechIds: autoUnlocked,
            downgradeOutcome: downgradeOutcome,
            requiresPostRestoreOwnerAuthGate: initiatedFromOwnerHub
        )
    }
}

import Foundation
import Security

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
        // Run 600,000-iteration PBKDF2 + AES-GCM decryption off the main thread so progress UI remains responsive.
        let iterations = pbkdf2Iterations
        let (_, rawPayload) = try await Task.detached(priority: .userInitiated) {
            try OfflineBackupArchiveService.inspectAndDecryptArchive(
                archiveData: archiveData,
                secret: secret,
                iterations: iterations
            )
        }.value

        // Capture pre-restore metadata for Phases 2 & 3
        let preRestoreSourcePlatform = rawPayload.sourcePlatform.lowercased()
        let isCrossPlatform = (preRestoreSourcePlatform != targetPlatform.lowercased())
        let backupCurrentTier = rawPayload.cachedTier
        let backupActiveCap = backupCurrentTier.technicianCap
        let backupPendingDowngrade = rawPayload.pendingDowngradeTier

        // Validate mandatory Category (A) credentials BEFORE mutating device Keychain state.
        let trimmedOwnerHash = rawPayload.ownerCredentialHash.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedOwnerHash.isEmpty,
              let canonicalRecoveryKey = TextNormalizer.canonicalizeRecoveryKey(rawPayload.localRecoveryKey),
              AuthService.validateLocalRecoveryKey(canonicalRecoveryKey) else {
            throw CryptoEngineError.invalidSecret
        }

        // Prepare restored payload metadata (defer Keychain writes until async store resolution succeeds)
        var sealedPayload = rawPayload
        sealedPayload.ownerCredentialHash = trimmedOwnerHash
        sealedPayload.localRecoveryKey = canonicalRecoveryKey
        sealedPayload.sourcePlatform = targetPlatform

        var enteredUnlinked = false
        if isCrossPlatform {
            sealedPayload.cloudBackupEnabled = false
            sealedPayload.cloudKeyMode = .password
        } else if sealedPayload.cloudBackupEnabled {
            enteredUnlinked = true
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

        // Build SalonEntitlementState using real hire/creation timestamp (falling back to clockInTimeMs for v1 backups)
        var salonState = SalonEntitlementState(
            isInitializedSalon: true,
            currentTier: backupCurrentTier,
            pendingDowngradeTier: backupPendingDowngrade,
            technicians: sealedPayload.shiftState.technicians.values.map {
                let effectiveCreatedAtMs = $0.createdAtMs > 0 ? $0.createdAtMs : ($0.clockInTimeMs ?? 0)
                return EntitlementTechnician(
                    id: $0.id,
                    activeStatus: $0.activeStatus,
                    createdAtMs: effectiveCreatedAtMs,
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
        case .unreachable, .userCancelled:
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
                // Record storeVerifiedTier so subsequent offline checks honor the 7-day restore grace window
                categoryCCache.storeVerifiedTier = resolvedTier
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

        // Sync Phase 3 technician activeStatus & clock-in mutations back into sealedPayload before persistence
        for entTech in salonState.technicians {
            if var tech = sealedPayload.shiftState.technicians[entTech.id] {
                tech.activeStatus = entTech.activeStatus
                if entTech.activeStatus != .active {
                    tech.isClockedIn = false
                    tech.queueState = .idle
                    tech.clockInTimeMs = nil
                    tech.breakStartedAtMs = nil
                    tech.breakRemark = nil
                }
                sealedPayload.shiftState.technicians[entTech.id] = tech
            }
        }
        sealedPayload.cachedTier = salonState.currentTier
        sealedPayload.pendingDowngradeTier = salonState.pendingDowngradeTier

        // 5. Commit Keychain Category (A) sealing, Category (B) purge (engaging Daily Lock), and Category (C) cache persistence
        try keychain.set(sealedPayload.ownerCredentialHash, for: .ownerCredentialHash)
        try keychain.set(sealedPayload.localRecoveryKey, for: .localRecoveryKey)
        try keychain.purge(category: .deviceLocalB)

        let orchestrator = CloudSyncOrchestrator(keychain: keychain)
        try orchestrator.saveState(
            CloudSyncRuntimeState(
                isEnabled: sealedPayload.cloudBackupEnabled,
                keyMode: sealedPayload.cloudKeyMode,
                isPostRestoreUnlinked: enteredUnlinked
            )
        )

        do {
            try keychain.saveCategoryCEntitlementCache(categoryCCache)
        } catch KeychainStoreError.unexpectedStatus(errSecMissingEntitlement) {
            // Unsigned simulator test host without Keychain entitlements.
        }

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

import Foundation

/// Device-local Category (C) store entitlement cache & anchors (never exported/transferred,
/// never overwritten by restored backup tier metadata, retained across Clean Install Orphan Purge
/// and Factory Reset).
public struct CategoryCEntitlementCache: Codable, Equatable, Sendable {
    public var storeVerifiedTier: SubscriptionTier
    public var expectedPeriodExpirationTimestamp: TimeInterval?
    public var billingRetryOrGraceState: StoreEntitlementStatus
    public var grandfatheredProductId: String?
    public var willAutoRenew: Bool
    public var lastSeenTimestamp: TimeInterval

    // Canonical Subscription Anchors
    public var billingRetryStartedAt: TimeInterval?
    public var restoreDate: TimeInterval?
    public var lastStoreExpiredAt: TimeInterval?
    public var entitlementGraceExhaustedAt: TimeInterval?

    public init(
        storeVerifiedTier: SubscriptionTier = .free,
        expectedPeriodExpirationTimestamp: TimeInterval? = nil,
        billingRetryOrGraceState: StoreEntitlementStatus = .none,
        grandfatheredProductId: String? = nil,
        willAutoRenew: Bool = true,
        lastSeenTimestamp: TimeInterval = 0,
        billingRetryStartedAt: TimeInterval? = nil,
        restoreDate: TimeInterval? = nil,
        lastStoreExpiredAt: TimeInterval? = nil,
        entitlementGraceExhaustedAt: TimeInterval? = nil
    ) {
        self.storeVerifiedTier = storeVerifiedTier
        self.expectedPeriodExpirationTimestamp = expectedPeriodExpirationTimestamp
        self.billingRetryOrGraceState = billingRetryOrGraceState
        self.grandfatheredProductId = grandfatheredProductId
        self.willAutoRenew = willAutoRenew
        self.lastSeenTimestamp = lastSeenTimestamp
        self.billingRetryStartedAt = billingRetryStartedAt
        self.restoreDate = restoreDate
        self.lastStoreExpiredAt = lastStoreExpiredAt
        self.entitlementGraceExhaustedAt = entitlementGraceExhaustedAt
    }

    public var isGrandfathered: Bool {
        grandfatheredProductId != nil
    }
}

/// Lightweight technician projection needed for quota & `paused_downgrade` reconciliation.
public struct EntitlementTechnician: Equatable, Sendable {
    public var id: String
    public var activeStatus: TechnicianActiveStatus
    public var createdAtMs: Int64
    public var isClockedIn: Bool

    public init(id: String, activeStatus: TechnicianActiveStatus, createdAtMs: Int64, isClockedIn: Bool = false) {
        self.id = id
        self.activeStatus = activeStatus
        self.createdAtMs = createdAtMs
        self.isClockedIn = isClockedIn
    }
}

public struct SalonEntitlementState: Equatable, Sendable {
    public var isInitializedSalon: Bool
    public var currentTier: SubscriptionTier
    public var pendingDowngradeTier: SubscriptionTier?
    public var technicians: [EntitlementTechnician]

    public init(
        isInitializedSalon: Bool = true,
        currentTier: SubscriptionTier = .free,
        pendingDowngradeTier: SubscriptionTier? = nil,
        technicians: [EntitlementTechnician] = []
    ) {
        self.isInitializedSalon = isInitializedSalon
        self.currentTier = currentTier
        self.pendingDowngradeTier = pendingDowngradeTier
        self.technicians = technicians
    }

    /// Effective technician cap: `pendingDowngradeTier` cap if active, else `currentTier` cap.
    public var effectiveTechnicianCap: Int {
        (pendingDowngradeTier ?? currentTier).technicianCap
    }

    public var activeTechnicianCount: Int {
        technicians.filter { $0.activeStatus == .active }.count
    }

    public var clockedInTechnicianCount: Int {
        technicians.filter { $0.activeStatus == .active && $0.isClockedIn }.count
    }

    public var cloudBackupUploadsPaused: Bool {
        currentTier == .free || pendingDowngradeTier == .free
    }
}

public enum EntitlementBanner: Equatable, Sendable {
    case gracePeriodWarning(isGrandfathered: Bool)
    case billingRetryPaymentRecovery(isGrandfathered: Bool)
    case offlineVerificationRequired
    case autoRenewOffNotice(expirationTimestamp: TimeInterval?, isGrandfathered: Bool)
    case pendingDowngradeNotice(targetTier: SubscriptionTier)
}

public enum DowngradeExecutionOutcome: Equatable, Sendable {
    case completedImmediately(targetTier: SubscriptionTier, pausedTechIds: [String])
    case deferredPendingDowngrade(targetTier: SubscriptionTier)
}

public struct EntitlementTransitionResult: Equatable, Sendable {
    public let resolvedStoreTier: SubscriptionTier
    public let effectiveSalonTier: SubscriptionTier
    public let downgradeOutcome: DowngradeExecutionOutcome?
    public let autoUnlockedTechIds: [String]
    public let banners: [EntitlementBanner]
    public let shouldTriggerCloudSyncFlush: Bool
    public let freeTierAdsEnabled: Bool
}

// MARK: - Ad Banner Visibility Policy (Section 2)

public enum AppScreenSurface: Equatable, Sendable {
    case preSetupQuickStart
    case interactiveSandbox
    case quickSetupWizard
    case liveQueueScreen
    case dailyInteractiveLock
    case postRestoreGate
    case authenticatedOwnerHub
    case authenticatedTechnicianPortal
}

public enum AdVisibilityPolicy {
    /// Non-blocking online-only banner ads shown exclusively inside authenticated Owner Hub
    /// and authenticated Technician Portal when on Free tier, and hidden whenever any paywall,
    /// OS biometric sheet, or credential/PIN/Recovery/backup/Factory Reset modal/form is open.
    public static func shouldShowBannerAd(
        currentTier: SubscriptionTier,
        screen: AppScreenSurface,
        isOnline: Bool,
        isSensitiveModalOrSheetOpen: Bool
    ) -> Bool {
        guard currentTier == .free, isOnline, !isSensitiveModalOrSheetOpen else {
            return false
        }
        switch screen {
        case .authenticatedOwnerHub, .authenticatedTechnicianPortal:
            return true
        case .preSetupQuickStart, .interactiveSandbox, .quickSetupWizard,
             .liveQueueScreen, .dailyInteractiveLock, .postRestoreGate:
            return false
        }
    }
}

// MARK: - Platform-Neutral Entitlement State Machine

public enum EntitlementStateMachine {
    public static let billingRetryWindowSeconds: TimeInterval = 72 * 3600       // 72 hours
    public static let offlineGraceWindowSeconds: TimeInterval = 7 * 24 * 3600   // 7 days

    // MARK: - Canonical Anchor Operations

    public static func clearAllAnchors(_ cache: inout CategoryCEntitlementCache) {
        cache.billingRetryStartedAt = nil
        cache.restoreDate = nil
        cache.lastStoreExpiredAt = nil
        cache.entitlementGraceExhaustedAt = nil
    }

    public static func exhaustGrace(_ cache: inout CategoryCEntitlementCache, at timestamp: TimeInterval) {
        cache.entitlementGraceExhaustedAt = timestamp
        cache.restoreDate = nil
        cache.billingRetryStartedAt = nil
    }

    public static func recordStoreExpiration(
        _ cache: inout CategoryCEntitlementCache,
        salonState: SalonEntitlementState,
        allowSalonTierFallback: Bool = true,
        at timestamp: TimeInterval
    ) {
        let hadPriorPaidOrGraceAnchor =
            cache.storeVerifiedTier.isPaid ||
            (allowSalonTierFallback && salonState.isInitializedSalon && salonState.currentTier.isPaid) ||
            cache.restoreDate != nil ||
            cache.billingRetryStartedAt != nil

        cache.restoreDate = nil
        cache.billingRetryStartedAt = nil
        if hadPriorPaidOrGraceAnchor {
            cache.lastStoreExpiredAt = timestamp
        }

        cache.storeVerifiedTier = .free
        cache.expectedPeriodExpirationTimestamp = nil
        cache.billingRetryOrGraceState = .expiredOrRevoked
        cache.grandfatheredProductId = nil
        cache.willAutoRenew = false
    }

    /// Re-anchors `last_seen_timestamp` to the verified online timestamp and clamps any retained anchor
    /// above that timestamp down to it so prior clock-forward errors neither poison future grace nor extend windows.
    public static func applyClockRollbackGuard(
        _ cache: inout CategoryCEntitlementCache,
        onlineTimestamp: TimeInterval
    ) {
        cache.lastSeenTimestamp = onlineTimestamp
        if let v = cache.billingRetryStartedAt, v > onlineTimestamp {
            cache.billingRetryStartedAt = onlineTimestamp
        }
        if let v = cache.restoreDate, v > onlineTimestamp {
            cache.restoreDate = onlineTimestamp
        }
        if let v = cache.lastStoreExpiredAt, v > onlineTimestamp {
            cache.lastStoreExpiredAt = onlineTimestamp
        }
        if let v = cache.entitlementGraceExhaustedAt, v > onlineTimestamp {
            cache.entitlementGraceExhaustedAt = onlineTimestamp
        }
    }

    /// Advances `last_seen_timestamp` monotonically while offline (`max(now, last_seen_timestamp)`).
    @discardableResult
    public static func advanceMonotonicLastSeen(
        _ cache: inout CategoryCEntitlementCache,
        now: TimeInterval
    ) -> TimeInterval {
        let effectiveNow = max(now, cache.lastSeenTimestamp)
        cache.lastSeenTimestamp = effectiveNow
        return effectiveNow
    }

    // MARK: - Canonical Store-Only Tier Resolution

    public static func resolveOnlineStore(
        snapshot: StoreEntitlementSnapshot,
        cache: inout CategoryCEntitlementCache,
        salonState: SalonEntitlementState,
        allowSalonTierFallback: Bool = true
    ) -> SubscriptionTier {
        let onlineNow = snapshot.verifiedAt.timeIntervalSince1970
        applyClockRollbackGuard(&cache, onlineTimestamp: onlineNow)

        // 1) Active Non-Retry Paid Entitlement (.subscribed or .inGracePeriod)
        if snapshot.status.isActiveNonRetry && snapshot.tier.isPaid {
            cache.storeVerifiedTier = snapshot.tier
            cache.expectedPeriodExpirationTimestamp = snapshot.expirationDate?.timeIntervalSince1970
            cache.billingRetryOrGraceState = snapshot.status
            cache.grandfatheredProductId = snapshot.isGrandfathered ? snapshot.productId : nil
            cache.willAutoRenew = snapshot.willAutoRenew
            clearAllAnchors(&cache)
            return snapshot.tier
        }

        // 2) Billing Retry Period (< 72h grace if neither exhaustion nor expiration anchor is set)
        if snapshot.status == .inBillingRetryPeriod && snapshot.tier.isPaid {
            cache.storeVerifiedTier = snapshot.tier
            cache.expectedPeriodExpirationTimestamp = snapshot.expirationDate?.timeIntervalSince1970
            cache.billingRetryOrGraceState = .inBillingRetryPeriod
            cache.grandfatheredProductId = snapshot.isGrandfathered ? snapshot.productId : nil
            cache.willAutoRenew = snapshot.willAutoRenew
            cache.restoreDate = nil

            if cache.entitlementGraceExhaustedAt == nil && cache.lastStoreExpiredAt == nil {
                if cache.billingRetryStartedAt == nil {
                    cache.billingRetryStartedAt = onlineNow
                }
                let elapsed = onlineNow - (cache.billingRetryStartedAt ?? onlineNow)
                if elapsed < billingRetryWindowSeconds {
                    return snapshot.tier
                } else {
                    exhaustGrace(&cache, at: onlineNow)
                    cache.storeVerifiedTier = .free
                    return .free
                }
            } else {
                cache.storeVerifiedTier = .free
                return .free
            }
        }

        // 3) Absent / Expired / Revoked
        recordStoreExpiration(&cache, salonState: salonState, allowSalonTierFallback: allowSalonTierFallback, at: onlineNow)
        return .free
    }

    public static func resolveOfflineStoreCache(
        cache: inout CategoryCEntitlementCache,
        now: TimeInterval
    ) -> SubscriptionTier {
        let effectiveNow = advanceMonotonicLastSeen(&cache, now: now)

        // If already exhausted or store-expired, always Free
        if cache.entitlementGraceExhaustedAt != nil || cache.lastStoreExpiredAt != nil {
            return .free
        }

        // Check billing retry window first
        if let retryStart = cache.billingRetryStartedAt {
            if effectiveNow - retryStart >= billingRetryWindowSeconds {
                exhaustGrace(&cache, at: effectiveNow)
                return .free
            }
            return cache.storeVerifiedTier.isPaid ? cache.storeVerifiedTier : .free
        }

        // Check restore_date 7-day offline grace
        if let restoreStart = cache.restoreDate {
            if effectiveNow - restoreStart >= offlineGraceWindowSeconds {
                exhaustGrace(&cache, at: effectiveNow)
                return .free
            }
            return cache.storeVerifiedTier.isPaid ? cache.storeVerifiedTier : .free
        }

        // Check cached paid store entitlement & 7-day post-expiry offline grace
        if cache.storeVerifiedTier.isPaid {
            if let exp = cache.expectedPeriodExpirationTimestamp, effectiveNow > exp {
                if effectiveNow - exp >= offlineGraceWindowSeconds {
                    exhaustGrace(&cache, at: effectiveNow)
                    return .free
                }
            }
            return cache.storeVerifiedTier
        }

        return .free
    }

    // MARK: - Runtime Online Refresh & Offline Continuity Checks

    public static func applyOnlineRefresh(
        snapshot: StoreEntitlementSnapshot,
        cache: inout CategoryCEntitlementCache,
        salonState: inout SalonEntitlementState
    ) -> EntitlementTransitionResult {
        let resolvedTier = resolveOnlineStore(snapshot: snapshot, cache: &cache, salonState: salonState)
        var downgradeOutcome: DowngradeExecutionOutcome?
        var unlockedIds: [String] = []
        var shouldFlushSync = false

        if salonState.isInitializedSalon {
            if resolvedTier.isPaid {
                let reconcile = reconcileSalonToPaidTier(targetTier: resolvedTier, cache: &cache, salonState: &salonState)
                downgradeOutcome = reconcile.downgradeOutcome
                unlockedIds = reconcile.autoUnlockedTechIds
                shouldFlushSync = true
            } else if salonState.currentTier.isPaid {
                downgradeOutcome = executeSharedDowngradeRule(targetTier: .free, cache: &cache, salonState: &salonState)
            }
        }

        let banners = buildBanners(cache: cache, salonState: salonState, isOffline: false, effectiveNow: snapshot.verifiedAt.timeIntervalSince1970)
        return EntitlementTransitionResult(
            resolvedStoreTier: resolvedTier,
            effectiveSalonTier: salonState.currentTier,
            downgradeOutcome: downgradeOutcome,
            autoUnlockedTechIds: unlockedIds,
            banners: banners,
            shouldTriggerCloudSyncFlush: shouldFlushSync,
            freeTierAdsEnabled: salonState.currentTier == .free
        )
    }

    public static func applyOfflineCheck(
        cache: inout CategoryCEntitlementCache,
        salonState: inout SalonEntitlementState,
        now: TimeInterval
    ) -> EntitlementTransitionResult {
        let effectiveNow = advanceMonotonicLastSeen(&cache, now: now)
        var downgradeOutcome: DowngradeExecutionOutcome?

        // 1) Check 72h billing retry exhaustion
        if let retryStart = cache.billingRetryStartedAt {
            if effectiveNow - retryStart >= billingRetryWindowSeconds {
                exhaustGrace(&cache, at: effectiveNow)
                if salonState.isInitializedSalon && salonState.currentTier.isPaid {
                    downgradeOutcome = executeSharedDowngradeRule(targetTier: .free, cache: &cache, salonState: &salonState)
                }
            }
        } else if salonState.isInitializedSalon &&
                  salonState.currentTier.isPaid &&
                  cache.entitlementGraceExhaustedAt == nil &&
                  cache.lastStoreExpiredAt == nil &&
                  salonState.pendingDowngradeTier != .free {
            // 2) Check 7-day offline grace from restore_date OR past cached expiration
            if let restoreStart = cache.restoreDate {
                if effectiveNow - restoreStart >= offlineGraceWindowSeconds {
                    exhaustGrace(&cache, at: effectiveNow)
                    downgradeOutcome = executeSharedDowngradeRule(targetTier: .free, cache: &cache, salonState: &salonState)
                }
            } else if let exp = cache.expectedPeriodExpirationTimestamp, effectiveNow > exp {
                if effectiveNow - exp >= offlineGraceWindowSeconds {
                    exhaustGrace(&cache, at: effectiveNow)
                    downgradeOutcome = executeSharedDowngradeRule(targetTier: .free, cache: &cache, salonState: &salonState)
                }
            }
        }

        // Also re-check if a deferred pending_downgrade can now complete (e.g. 0 clocked-in techs at Midnight Auto-Reset or launch)
        if let pending = salonState.pendingDowngradeTier,
           salonState.isInitializedSalon,
           (salonState.clockedInTechnicianCount == 0 || salonState.activeTechnicianCount <= pending.technicianCap) {
            downgradeOutcome = executeSharedDowngradeRule(targetTier: pending, cache: &cache, salonState: &salonState)
        }

        let resolvedStoreTier = resolveOfflineStoreCache(cache: &cache, now: effectiveNow)

        // Ensure paid salons cannot stay paid indefinitely offline when the store cache already resolved to Free
        // (e.g. grace exhausted or store expiration anchor already set from a prior check).
        if resolvedStoreTier == .free &&
           salonState.isInitializedSalon &&
           salonState.currentTier.isPaid &&
           salonState.pendingDowngradeTier == nil &&
           downgradeOutcome == nil {
            downgradeOutcome = executeSharedDowngradeRule(targetTier: .free, cache: &cache, salonState: &salonState)
        }

        let banners = buildBanners(cache: cache, salonState: salonState, isOffline: true, effectiveNow: effectiveNow)
        return EntitlementTransitionResult(
            resolvedStoreTier: resolvedStoreTier,
            effectiveSalonTier: salonState.currentTier,
            downgradeOutcome: downgradeOutcome,
            autoUnlockedTechIds: [],
            banners: banners,
            shouldTriggerCloudSyncFlush: false,
            freeTierAdsEnabled: salonState.currentTier == .free
        )
    }

    // MARK: - Reconcile Paid Tier & Shared Downgrade Execution Rule

    public static func reconcileSalonToPaidTier(
        targetTier: SubscriptionTier,
        cache: inout CategoryCEntitlementCache,
        salonState: inout SalonEntitlementState
    ) -> (downgradeOutcome: DowngradeExecutionOutcome?, autoUnlockedTechIds: [String]) {
        guard targetTier.isPaid else {
            let outcome = executeSharedDowngradeRule(targetTier: .free, cache: &cache, salonState: &salonState)
            return (outcome, [])
        }

        if targetTier >= salonState.currentTier {
            let previousCap = salonState.currentTier.technicianCap
            salonState.currentTier = targetTier
            salonState.pendingDowngradeTier = nil

            var unlockedIds: [String] = []
            // Auto-unlock strictly when new_tier_cap > previous_active_tier_cap
            if targetTier.technicianCap > previousCap {
                let slotsAvailable = max(0, targetTier.technicianCap - salonState.activeTechnicianCount)
                if slotsAvailable > 0 {
                    let pausedSorted = salonState.technicians
                        .filter { $0.activeStatus == .pausedDowngrade }
                        .sorted {
                            if $0.createdAtMs != $1.createdAtMs { return $0.createdAtMs < $1.createdAtMs }
                            return $0.id < $1.id
                        }
                    let toUnlock = Set(pausedSorted.prefix(slotsAvailable).map(\.id))
                    for idx in salonState.technicians.indices where toUnlock.contains(salonState.technicians[idx].id) {
                        salonState.technicians[idx].activeStatus = .active
                        unlockedIds.append(salonState.technicians[idx].id)
                    }
                }
            }
            return (nil, unlockedIds)
        } else {
            let outcome = executeSharedDowngradeRule(targetTier: targetTier, cache: &cache, salonState: &salonState)
            return (outcome, [])
        }
    }

    /// Executes Section 2's Shared Downgrade Execution Rule (`pending_downgrade` immediate vs. deferred).
    public static func executeSharedDowngradeRule(
        targetTier: SubscriptionTier,
        cache: inout CategoryCEntitlementCache,
        salonState: inout SalonEntitlementState
    ) -> DowngradeExecutionOutcome {
        let canCompleteImmediately =
            salonState.clockedInTechnicianCount == 0 ||
            salonState.activeTechnicianCount <= targetTier.technicianCap

        guard canCompleteImmediately else {
            // Deferred Completion: replaces any differing pending_downgrade target
            salonState.pendingDowngradeTier = targetTier
            return .deferredPendingDowngrade(targetTier: targetTier)
        }

        // Immediate Completion: keep N oldest active technicians (ORDER BY created_at ASC, id ASC)
        let activeSorted = salonState.technicians
            .filter { $0.activeStatus == .active }
            .sorted {
                if $0.createdAtMs != $1.createdAtMs { return $0.createdAtMs < $1.createdAtMs }
                return $0.id < $1.id
            }

        var pausedIds: [String] = []
        if activeSorted.count > targetTier.technicianCap {
            let excessIds = Set(activeSorted.dropFirst(targetTier.technicianCap).map(\.id))
            for idx in salonState.technicians.indices where excessIds.contains(salonState.technicians[idx].id) {
                salonState.technicians[idx].activeStatus = .pausedDowngrade
                salonState.technicians[idx].isClockedIn = false
                pausedIds.append(salonState.technicians[idx].id)
            }
        }

        salonState.currentTier = targetTier
        salonState.pendingDowngradeTier = nil

        if targetTier == .free {
            // Retain entitlement_grace_exhausted_at / last_store_expired_at; clear billing_retry_started_at / restore_date
            // ONLY if entitlement_grace_exhausted_at or last_store_expired_at is set.
            if cache.entitlementGraceExhaustedAt != nil || cache.lastStoreExpiredAt != nil {
                cache.billingRetryStartedAt = nil
                cache.restoreDate = nil
            }
        }

        return .completedImmediately(targetTier: targetTier, pausedTechIds: pausedIds)
    }

    // MARK: - Banners

    private static func buildBanners(
        cache: CategoryCEntitlementCache,
        salonState: SalonEntitlementState,
        isOffline: Bool,
        effectiveNow: TimeInterval
    ) -> [EntitlementBanner] {
        var banners: [EntitlementBanner] = []

        if let pending = salonState.pendingDowngradeTier {
            banners.append(.pendingDowngradeNotice(targetTier: pending))
        }

        guard salonState.isInitializedSalon && salonState.currentTier.isPaid else {
            return banners
        }

        if cache.billingRetryOrGraceState == .inGracePeriod {
            banners.append(.gracePeriodWarning(isGrandfathered: cache.isGrandfathered))
        }

        if let retryStart = cache.billingRetryStartedAt,
           effectiveNow - retryStart < billingRetryWindowSeconds,
           cache.entitlementGraceExhaustedAt == nil,
           cache.lastStoreExpiredAt == nil {
            banners.append(.billingRetryPaymentRecovery(isGrandfathered: cache.isGrandfathered))
        } else if isOffline &&
                  cache.entitlementGraceExhaustedAt == nil &&
                  cache.lastStoreExpiredAt == nil &&
                  salonState.pendingDowngradeTier != .free {
            let inRestoreGrace = cache.restoreDate != nil
            let inPostExpiryGrace = (cache.expectedPeriodExpirationTimestamp != nil && effectiveNow > cache.expectedPeriodExpirationTimestamp!)
            if inRestoreGrace || inPostExpiryGrace {
                banners.append(.offlineVerificationRequired)
            }
        }

        let isShowingOfflineVerification = banners.contains(.offlineVerificationRequired)
        if cache.billingRetryOrGraceState == .subscribed && !cache.willAutoRenew && !isShowingOfflineVerification {
            banners.append(
                .autoRenewOffNotice(
                    expirationTimestamp: cache.expectedPeriodExpirationTimestamp,
                    isGrandfathered: cache.isGrandfathered
                )
            )
        }

        return banners
    }
}

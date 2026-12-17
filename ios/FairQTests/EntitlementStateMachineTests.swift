import XCTest
@testable import FairQApp

private final class MockStoreAdapter: StoreAdapter, @unchecked Sendable {
    var products: [StoreProductInfo] = [
        StoreProductInfo(productId: FairQProductIDs.standardMonthly, tier: .standard, displayName: "Standard", displayPrice: "$12.00", hasIntroOffer: true),
        StoreProductInfo(productId: FairQProductIDs.proMonthly, tier: .pro, displayName: "Pro", displayPrice: "$18.00", hasIntroOffer: true)
    ]
    var fetchResult: StoreFetchResult = .unreachable
    var restoreResult: StoreFetchResult = .unreachable
    var purchaseResult: StorePurchaseResult = .userCancelled

    func fetchProducts() async throws -> [StoreProductInfo] { products }
    func queryCurrentEntitlement() async -> StoreFetchResult { fetchResult }
    func restorePurchases() async -> StoreFetchResult { restoreResult }
    func purchase(productId: String) async -> StorePurchaseResult { purchaseResult }
}

final class EntitlementStateMachineTests: XCTestCase {
    private let t0: TimeInterval = 1_800_000_000
    private let hour: TimeInterval = 3600
    private let day: TimeInterval = 86_400

    private func makeTechs(count: Int, clockedInCount: Int = 0) -> [EntitlementTechnician] {
        (1...count).map { idx in
            EntitlementTechnician(
                id: String(format: "tech-%02d", idx),
                activeStatus: .active,
                createdAtMs: Int64(idx * 1000),
                isClockedIn: idx <= clockedInCount
            )
        }
    }

    func testStoreKitStatusPrecedenceAndHighestTierSelection() {
        let candidates: [StoreEntitlementSnapshot] = [
            StoreEntitlementSnapshot(tier: .pro, status: .inBillingRetryPeriod, productId: FairQProductIDs.proMonthly),
            StoreEntitlementSnapshot(tier: .standard, status: .inGracePeriod, productId: FairQProductIDs.standardMonthly),
            StoreEntitlementSnapshot(tier: .standard, status: .subscribed, productId: FairQProductIDs.standardMonthly),
            StoreEntitlementSnapshot(tier: .pro, status: .subscribed, productId: FairQProductIDs.proMonthly)
        ]
        let best = StoreKit2Adapter.selectHighestPrecedenceSnapshot(from: candidates)
        XCTAssertEqual(best.status, .subscribed)
        XCTAssertEqual(best.tier, .pro)

        // Without subscribed, inGracePeriod beats inBillingRetryPeriod even if retry is higher tier
        let graceVsRetry = StoreKit2Adapter.selectHighestPrecedenceSnapshot(from: Array(candidates.prefix(2)))
        XCTAssertEqual(graceVsRetry.status, .inGracePeriod)
        XCTAssertEqual(graceVsRetry.tier, .standard)
    }

    func testOnlineActiveClearsAllAnchorsAndBillingRetry72hExhaustion() {
        var cache = CategoryCEntitlementCache(
            storeVerifiedTier: .standard,
            billingRetryStartedAt: t0 - 10 * hour,
            restoreDate: t0 - 2 * day,
            lastStoreExpiredAt: t0 - 5 * day,
            entitlementGraceExhaustedAt: t0 - 1 * day
        )
        var salon = SalonEntitlementState(currentTier: .free, technicians: makeTechs(count: 4))

        // 1. Online active subscribed -> clears ALL anchors & upgrades salon to Standard
        let activeSnapshot = StoreEntitlementSnapshot(
            tier: .standard,
            status: .subscribed,
            productId: FairQProductIDs.standardMonthly,
            expirationDate: Date(timeIntervalSince1970: t0 + 30 * day),
            willAutoRenew: true,
            verifiedAt: Date(timeIntervalSince1970: t0)
        )
        let activeRes = EntitlementStateMachine.applyOnlineRefresh(snapshot: activeSnapshot, cache: &cache, salonState: &salon)
        XCTAssertEqual(activeRes.resolvedStoreTier, .standard)
        XCTAssertEqual(activeRes.effectiveSalonTier, .standard)
        XCTAssertNil(cache.billingRetryStartedAt)
        XCTAssertNil(cache.restoreDate)
        XCTAssertNil(cache.lastStoreExpiredAt)
        XCTAssertNil(cache.entitlementGraceExhaustedAt)
        XCTAssertTrue(activeRes.shouldTriggerCloudSyncFlush)
        XCTAssertFalse(activeRes.freeTierAdsEnabled)

        // 2. Enter billing retry -> persists billingRetryStartedAt, retains Standard while < 72h with payment banner
        let retryStartSnapshot = StoreEntitlementSnapshot(
            tier: .standard,
            status: .inBillingRetryPeriod,
            productId: FairQProductIDs.standardMonthly,
            verifiedAt: Date(timeIntervalSince1970: t0 + 31 * day)
        )
        let retryRes1 = EntitlementStateMachine.applyOnlineRefresh(snapshot: retryStartSnapshot, cache: &cache, salonState: &salon)
        XCTAssertEqual(retryRes1.resolvedStoreTier, .standard)
        XCTAssertEqual(cache.billingRetryStartedAt, t0 + 31 * day)
        XCTAssertTrue(retryRes1.banners.contains(.billingRetryPaymentRecovery(isGrandfathered: false)))

        // 3. At 72h elapsed -> Exhaust Grace & downgrade to Free
        let retryExpiredSnapshot = StoreEntitlementSnapshot(
            tier: .standard,
            status: .inBillingRetryPeriod,
            productId: FairQProductIDs.standardMonthly,
            verifiedAt: Date(timeIntervalSince1970: t0 + 31 * day + 72 * hour)
        )
        let retryRes2 = EntitlementStateMachine.applyOnlineRefresh(snapshot: retryExpiredSnapshot, cache: &cache, salonState: &salon)
        XCTAssertEqual(retryRes2.resolvedStoreTier, .free)
        XCTAssertEqual(retryRes2.effectiveSalonTier, .free)
        XCTAssertNotNil(cache.entitlementGraceExhaustedAt)
        XCTAssertNil(cache.billingRetryStartedAt)
        XCTAssertTrue(retryRes2.freeTierAdsEnabled)
    }

    func testClockRollbackGuardAndOfflineGraceExhaustion() {
        var cache = CategoryCEntitlementCache(
            storeVerifiedTier: .pro,
            expectedPeriodExpirationTimestamp: t0 + 10 * day,
            billingRetryOrGraceState: .subscribed,
            lastSeenTimestamp: t0
        )
        var salon = SalonEntitlementState(currentTier: .pro, technicians: makeTechs(count: 6, clockedInCount: 0))

        // Offline check 3 days past expiration -> within 7-day offline grace -> retains Pro + shows offline verification banner
        let day13 = t0 + 13 * day
        let graceRes = EntitlementStateMachine.applyOfflineCheck(cache: &cache, salonState: &salon, now: day13)
        XCTAssertEqual(graceRes.effectiveSalonTier, .pro)
        XCTAssertTrue(graceRes.banners.contains(.offlineVerificationRequired))
        XCTAssertEqual(cache.lastSeenTimestamp, day13)

        // Backward clock tampering offline (clock rolled back 10 days to t0 + 3d):
        // lastSeenTimestamp stays monotonic at day13 -> still in offline grace banner, cannot reset clock!
        let rolledBackRes = EntitlementStateMachine.applyOfflineCheck(cache: &cache, salonState: &salon, now: t0 + 3 * day)
        XCTAssertEqual(cache.lastSeenTimestamp, day13)
        XCTAssertTrue(rolledBackRes.banners.contains(.offlineVerificationRequired))

        // Advance to 7 days past expiration (t0 + 17d) -> Exhaust Grace & immediate downgrade to Free (0 clocked in)
        let day17 = t0 + 17 * day
        let exhaustedRes = EntitlementStateMachine.applyOfflineCheck(cache: &cache, salonState: &salon, now: day17)
        XCTAssertEqual(exhaustedRes.effectiveSalonTier, .free)
        XCTAssertNotNil(cache.entitlementGraceExhaustedAt)

        // Online clock rollback guard clamps future-skewed anchors down to verified online timestamp
        cache.entitlementGraceExhaustedAt = t0 + 50 * day
        EntitlementStateMachine.applyClockRollbackGuard(&cache, onlineTimestamp: t0 + 20 * day)
        XCTAssertEqual(cache.lastSeenTimestamp, t0 + 20 * day)
        XCTAssertEqual(cache.entitlementGraceExhaustedAt, t0 + 20 * day)
    }

    func testDeferredDowngradeCompletesAtMidnightAndAutoUnlockOnStrictCapIncrease() {
        var cache = CategoryCEntitlementCache(storeVerifiedTier: .standard, lastSeenTimestamp: t0)
        // 6 active technicians, 2 currently clocked in -> downgrade to Free (cap 4) MUST defer!
        var salon = SalonEntitlementState(currentTier: .standard, technicians: makeTechs(count: 6, clockedInCount: 2))

        let expiredSnapshot = StoreEntitlementSnapshot(
            tier: .free,
            status: .expiredOrRevoked,
            verifiedAt: Date(timeIntervalSince1970: t0 + day)
        )
        let deferredRes = EntitlementStateMachine.applyOnlineRefresh(snapshot: expiredSnapshot, cache: &cache, salonState: &salon)
        XCTAssertEqual(deferredRes.downgradeOutcome, .deferredPendingDowngrade(targetTier: .free))
        XCTAssertEqual(salon.currentTier, .standard)
        XCTAssertEqual(salon.pendingDowngradeTier, .free)
        XCTAssertEqual(salon.effectiveTechnicianCap, 4)
        XCTAssertTrue(salon.cloudBackupUploadsPaused)
        XCTAssertNotNil(cache.lastStoreExpiredAt)

        // Simulate Midnight Auto-Reset (all technicians clocked out -> 0 clocked in)
        for idx in salon.technicians.indices {
            salon.technicians[idx].isClockedIn = false
        }
        let midnightRes = EntitlementStateMachine.applyOfflineCheck(cache: &cache, salonState: &salon, now: t0 + 2 * day)
        XCTAssertEqual(
            midnightRes.downgradeOutcome,
            .completedImmediately(targetTier: .free, pausedTechIds: ["tech-05", "tech-06"])
        )
        XCTAssertEqual(salon.currentTier, .free)
        XCTAssertNil(salon.pendingDowngradeTier)
        XCTAssertEqual(salon.activeTechnicianCount, 4)
        XCTAssertTrue(midnightRes.freeTierAdsEnabled)
        // Oldest 4 remain active; tech-05 & tech-06 moved to paused_downgrade
        XCTAssertEqual(salon.technicians.filter { $0.activeStatus == .pausedDowngrade }.map(\.id), ["tech-05", "tech-06"])

        // Resubscribe to Standard (cap 12 > previous cap 4) -> auto-unlocks tech-05 & tech-06!
        let resubSnapshot = StoreEntitlementSnapshot(
            tier: .standard,
            status: .subscribed,
            productId: FairQProductIDs.standardMonthly,
            expirationDate: Date(timeIntervalSince1970: t0 + 32 * day),
            verifiedAt: Date(timeIntervalSince1970: t0 + 3 * day)
        )
        let resubRes = EntitlementStateMachine.applyOnlineRefresh(snapshot: resubSnapshot, cache: &cache, salonState: &salon)
        XCTAssertEqual(resubRes.effectiveSalonTier, .standard)
        XCTAssertEqual(resubRes.autoUnlockedTechIds, ["tech-05", "tech-06"])
        XCTAssertEqual(salon.activeTechnicianCount, 6)

        // Same-cap renewal (Standard -> Standard) does NOT auto-unlock a paused tech
        salon.technicians[5].activeStatus = .pausedDowngrade
        let sameCapRes = EntitlementStateMachine.applyOnlineRefresh(snapshot: resubSnapshot, cache: &cache, salonState: &salon)
        XCTAssertTrue(sameCapRes.autoUnlockedTechIds.isEmpty)
        XCTAssertEqual(salon.technicians[5].activeStatus, .pausedDowngrade)
    }

    func testAdVisibilityPolicyRules() {
        // Allowed ONLY on Free + Online + Authenticated Owner Hub / Tech Portal + no sensitive modal
        XCTAssertTrue(AdVisibilityPolicy.shouldShowBannerAd(currentTier: .free, screen: .authenticatedOwnerHub, isOnline: true, isSensitiveModalOrSheetOpen: false))
        XCTAssertTrue(AdVisibilityPolicy.shouldShowBannerAd(currentTier: .free, screen: .authenticatedTechnicianPortal, isOnline: true, isSensitiveModalOrSheetOpen: false))

        // Hidden on paid tiers, offline, sensitive modals, or non-portal screens
        XCTAssertFalse(AdVisibilityPolicy.shouldShowBannerAd(currentTier: .standard, screen: .authenticatedOwnerHub, isOnline: true, isSensitiveModalOrSheetOpen: false))
        XCTAssertFalse(AdVisibilityPolicy.shouldShowBannerAd(currentTier: .free, screen: .authenticatedOwnerHub, isOnline: false, isSensitiveModalOrSheetOpen: false))
        XCTAssertFalse(AdVisibilityPolicy.shouldShowBannerAd(currentTier: .free, screen: .authenticatedOwnerHub, isOnline: true, isSensitiveModalOrSheetOpen: true))
        XCTAssertFalse(AdVisibilityPolicy.shouldShowBannerAd(currentTier: .free, screen: .liveQueueScreen, isOnline: true, isSensitiveModalOrSheetOpen: false))
        XCTAssertFalse(AdVisibilityPolicy.shouldShowBannerAd(currentTier: .free, screen: .dailyInteractiveLock, isOnline: true, isSensitiveModalOrSheetOpen: false))
        XCTAssertFalse(AdVisibilityPolicy.shouldShowBannerAd(currentTier: .free, screen: .preSetupQuickStart, isOnline: true, isSensitiveModalOrSheetOpen: false))
        XCTAssertFalse(AdVisibilityPolicy.shouldShowBannerAd(currentTier: .free, screen: .postRestoreGate, isOnline: true, isSensitiveModalOrSheetOpen: false))
    }

    func testMockStoreAdapterBoundaryIntegration() async throws {
        let adapter = MockStoreAdapter()
        let products = try await adapter.fetchProducts()
        XCTAssertEqual(products.map(\.tier), [.standard, .pro])

        adapter.fetchResult = .online(
            StoreEntitlementSnapshot(
                tier: .pro,
                status: .subscribed,
                productId: FairQProductIDs.proMonthly,
                verifiedAt: Date(timeIntervalSince1970: t0)
            )
        )
        let fetched = await adapter.queryCurrentEntitlement()
        if case .online(let snap) = fetched {
            var cache = CategoryCEntitlementCache()
            var salon = SalonEntitlementState(currentTier: .free, technicians: makeTechs(count: 4))
            let res = EntitlementStateMachine.applyOnlineRefresh(snapshot: snap, cache: &cache, salonState: &salon)
            XCTAssertEqual(res.effectiveSalonTier, .pro)
        } else {
            XCTFail("Expected online store snapshot")
        }
    }
}

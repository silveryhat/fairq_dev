import Foundation
import StoreKit

/// Platform-neutral subscription tiers matching iOS StoreKit 2 & Phase 2 Android Play Billing.
public enum SubscriptionTier: String, Codable, Equatable, Comparable, CaseIterable, Sendable {
    case free
    case standard
    case pro

    private var rank: Int {
        switch self {
        case .free: return 0
        case .standard: return 1
        case .pro: return 2
        }
    }

    public static func < (lhs: SubscriptionTier, rhs: SubscriptionTier) -> Bool {
        lhs.rank < rhs.rank
    }

    public var technicianCap: Int {
        switch self {
        case .free: return 4
        case .standard: return 12
        case .pro: return 25
        }
    }

    /// Maximum simultaneous local Wi-Fi Live Queue Display viewers allowed for this plan.
    public var liveDisplayViewerCap: Int {
        switch self {
        case .free: return 0
        case .standard: return 2
        case .pro: return 5
        }
    }

    public var supportsLiveDisplay: Bool {
        liveDisplayViewerCap > 0
    }

    public var isPaid: Bool {
        self != .free
    }
}

public enum StoreEntitlementStatus: String, Codable, Equatable, Sendable {
    case subscribed
    case inGracePeriod = "in_grace_period"
    case inBillingRetryPeriod = "in_billing_retry_period"
    case expiredOrRevoked = "expired_or_revoked"
    case none

    /// Active Non-Retry Paid Entitlement per Section 2.
    public var isActiveNonRetry: Bool {
        self == .subscribed || self == .inGracePeriod
    }
}

public struct StoreProductInfo: Equatable, Sendable {
    public let productId: String
    public let tier: SubscriptionTier
    public let displayName: String
    public let displayPrice: String
    public let hasIntroOffer: Bool

    public init(
        productId: String,
        tier: SubscriptionTier,
        displayName: String,
        displayPrice: String,
        hasIntroOffer: Bool
    ) {
        self.productId = productId
        self.tier = tier
        self.displayName = displayName
        self.displayPrice = displayPrice
        self.hasIntroOffer = hasIntroOffer
    }
}

public struct StoreEntitlementSnapshot: Equatable, Sendable {
    public let tier: SubscriptionTier
    public let status: StoreEntitlementStatus
    public let productId: String?
    public let expirationDate: Date?
    public let willAutoRenew: Bool
    public let isGrandfathered: Bool
    public let verifiedAt: Date

    public init(
        tier: SubscriptionTier,
        status: StoreEntitlementStatus,
        productId: String? = nil,
        expirationDate: Date? = nil,
        willAutoRenew: Bool = true,
        isGrandfathered: Bool = false,
        verifiedAt: Date = Date()
    ) {
        self.tier = tier
        self.status = status
        self.productId = productId
        self.expirationDate = expirationDate
        self.willAutoRenew = willAutoRenew
        self.isGrandfathered = isGrandfathered
        self.verifiedAt = verifiedAt
    }

    public static func none(verifiedAt: Date = Date()) -> StoreEntitlementSnapshot {
        StoreEntitlementSnapshot(
            tier: .free,
            status: .none,
            productId: nil,
            expirationDate: nil,
            willAutoRenew: false,
            isGrandfathered: false,
            verifiedAt: verifiedAt
        )
    }
}

public enum StoreFetchResult: Equatable, Sendable {
    case online(StoreEntitlementSnapshot)
    case unreachable
}

public enum StorePurchaseResult: Equatable, Sendable {
    case purchased(StoreEntitlementSnapshot)
    case pending
    case userCancelled
    case failed(String)
}

/// Platform-agnostic billing adapter boundary:
/// - iOS: `StoreKit2Adapter`
/// - Phase 2 Android: `PlayBillingAdapter`
public protocol StoreAdapter: Sendable {
    func fetchProducts() async throws -> [StoreProductInfo]
    /// Silent online/store entitlement check (never invokes `AppStore.sync()`).
    func queryCurrentEntitlement() async -> StoreFetchResult
    /// Explicit user-initiated "Restore Purchases" (invokes `AppStore.sync()` on iOS).
    func restorePurchases() async -> StoreFetchResult
    func purchase(productId: String) async -> StorePurchaseResult
}

public enum FairQProductIDs {
    public static let standardMonthly = "com.fairq.nailsalon.standard.monthly"
    public static let proMonthly = "com.fairq.nailsalon.pro.monthly"
    public static let subscriptionGroupID = "fairq_membership_group"

    public static let allCurrentIDs: Set<String> = [standardMonthly, proMonthly]

    public static func tier(for productId: String) -> SubscriptionTier? {
        if productId == proMonthly || productId.contains(".pro.") {
            return .pro
        }
        if productId == standardMonthly || productId.contains(".standard.") {
            return .standard
        }
        return nil
    }

    public static func isGrandfathered(_ productId: String) -> Bool {
        !allCurrentIDs.contains(productId) && tier(for: productId) != nil
    }
}

/// iOS StoreKit 2 implementation of `StoreAdapter`.
public final class StoreKit2Adapter: StoreAdapter, @unchecked Sendable {
    private let productIDs: Set<String>
    private let groupID: String

    public init(
        productIDs: Set<String> = FairQProductIDs.allCurrentIDs,
        groupID: String = FairQProductIDs.subscriptionGroupID
    ) {
        self.productIDs = productIDs
        self.groupID = groupID
    }

    public func fetchProducts() async throws -> [StoreProductInfo] {
        let products = try await Product.products(for: productIDs)
        return products.compactMap { product in
            guard let tier = FairQProductIDs.tier(for: product.id) else { return nil }
            return StoreProductInfo(
                productId: product.id,
                tier: tier,
                displayName: product.displayName,
                displayPrice: product.displayPrice,
                hasIntroOffer: product.subscription?.introductoryOffer != nil
            )
        }.sorted { $0.tier < $1.tier }
    }

    public func queryCurrentEntitlement() async -> StoreFetchResult {
        // Confirmed online when Product.products(for:) succeeds per Section 2.
        do {
            _ = try await Product.products(for: productIDs)
        } catch {
            return .unreachable
        }
        let snapshot = await resolveCurrentStoreKitSnapshot()
        return .online(snapshot)
    }

    public func restorePurchases() async -> StoreFetchResult {
        do {
            try await AppStore.sync()
            _ = try await Product.products(for: productIDs)
        } catch {
            return .unreachable
        }
        let snapshot = await resolveCurrentStoreKitSnapshot()
        return .online(snapshot)
    }

    public func purchase(productId: String) async -> StorePurchaseResult {
        do {
            let products = try await Product.products(for: [productId])
            guard let product = products.first else {
                return .failed("Product not found: \(productId)")
            }
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    return .failed("Unverified StoreKit transaction")
                }
                // Call Transaction.finish() only after verified delivery
                await transaction.finish()
                let snapshot = await resolveCurrentStoreKitSnapshot()
                return .purchased(snapshot)
            case .pending:
                // Await pending without granting entitlement prematurely
                return .pending
            case .userCancelled:
                return .userCancelled
            @unknown default:
                return .failed("Unknown StoreKit purchase result")
            }
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    /// Evaluates `Product.SubscriptionInfo.status(for:)` and `Transaction.currentEntitlements`
    /// using exact Section 2 precedence:
    /// `.subscribed` > `.inGracePeriod` (highest tier if multiple) > `.inBillingRetryPeriod` (highest tier) > `.expired`/`.revoked`.
    private func resolveCurrentStoreKitSnapshot() async -> StoreEntitlementSnapshot {
        let now = Date()
        var candidates: [StoreEntitlementSnapshot] = []

        if let statuses = try? await Product.SubscriptionInfo.status(for: groupID) {
            for status in statuses {
                guard case .verified(let transaction) = status.transaction,
                      let tier = FairQProductIDs.tier(for: transaction.productID) else {
                    continue
                }

                let willAutoRenew: Bool
                if case .verified(let renewalInfo) = status.renewalInfo {
                    willAutoRenew = renewalInfo.willAutoRenew
                } else {
                    willAutoRenew = false
                }

                let mappedStatus: StoreEntitlementStatus
                switch status.state {
                case .subscribed:
                    mappedStatus = .subscribed
                case .inGracePeriod:
                    mappedStatus = .inGracePeriod
                case .inBillingRetryPeriod:
                    mappedStatus = .inBillingRetryPeriod
                case .expired, .revoked:
                    mappedStatus = .expiredOrRevoked
                default:
                    mappedStatus = .none
                }

                let expiration = transaction.expirationDate
                candidates.append(
                    StoreEntitlementSnapshot(
                        tier: tier,
                        status: mappedStatus,
                        productId: transaction.productID,
                        expirationDate: expiration,
                        willAutoRenew: willAutoRenew,
                        isGrandfathered: FairQProductIDs.isGrandfathered(transaction.productID),
                        verifiedAt: now
                    )
                )
            }
        }

        // Fallback/supplement with Transaction.currentEntitlements if status array was empty
        if candidates.isEmpty {
            for await verification in Transaction.currentEntitlements {
                guard case .verified(let transaction) = verification,
                      transaction.revocationDate == nil,
                      let tier = FairQProductIDs.tier(for: transaction.productID) else {
                    continue
                }
                candidates.append(
                    StoreEntitlementSnapshot(
                        tier: tier,
                        status: .subscribed,
                        productId: transaction.productID,
                        expirationDate: transaction.expirationDate,
                        willAutoRenew: true,
                        isGrandfathered: FairQProductIDs.isGrandfathered(transaction.productID),
                        verifiedAt: now
                    )
                )
            }
        }

        return Self.selectHighestPrecedenceSnapshot(from: candidates, now: now)
    }

    public static func selectHighestPrecedenceSnapshot(
        from candidates: [StoreEntitlementSnapshot],
        now: Date = Date()
    ) -> StoreEntitlementSnapshot {
        let subscribed = candidates.filter { $0.status == .subscribed }.max { $0.tier < $1.tier }
        if let best = subscribed { return best }

        let grace = candidates.filter { $0.status == .inGracePeriod }.max { $0.tier < $1.tier }
        if let best = grace { return best }

        let retry = candidates.filter { $0.status == .inBillingRetryPeriod }.max { $0.tier < $1.tier }
        if let best = retry { return best }

        if let expired = candidates.first(where: { $0.status == .expiredOrRevoked }) {
            return expired
        }
        return .none(verifiedAt: now)
    }
}

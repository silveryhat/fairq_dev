import Foundation
@testable import FairQApp

/// Shared thread-safe in-memory Keychain test double across unit test suites.
final class MockKeychainStore: KeychainStoring, @unchecked Sendable {
    private var storage: [KeychainCategory: [String: String]] = [:]
    private let lock = NSLock()

    func setString(_ value: String, category: KeychainCategory, key: String) throws {
        lock.lock()
        defer { lock.unlock() }
        storage[category, default: [:]][key] = value
    }

    func getString(category: KeychainCategory, key: String) throws -> String? {
        lock.lock()
        defer { lock.unlock() }
        return storage[category]?[key]
    }

    func removeValue(category: KeychainCategory, key: String) throws {
        lock.lock()
        defer { lock.unlock() }
        storage[category]?[key] = nil
    }

    func purge(category: KeychainCategory) throws {
        lock.lock()
        defer { lock.unlock() }
        storage[category] = nil
    }
}

/// Shared controllable wall-clock and monotonic uptime test double.
final class MockTestClock: ClockProviding, @unchecked Sendable {
    private let lock = NSLock()
    private var _nowWallClock: Date
    private var _monotonicUptimeSeconds: TimeInterval
    private var _bootSessionId: String

    var nowWallClock: Date {
        get {
            lock.lock()
            defer { lock.unlock() }
            return _nowWallClock
        }
        set {
            lock.lock()
            defer { lock.unlock() }
            _nowWallClock = newValue
        }
    }

    var monotonicUptimeSeconds: TimeInterval {
        get {
            lock.lock()
            defer { lock.unlock() }
            return _monotonicUptimeSeconds
        }
        set {
            lock.lock()
            defer { lock.unlock() }
            _monotonicUptimeSeconds = newValue
        }
    }

    var bootSessionId: String {
        get {
            lock.lock()
            defer { lock.unlock() }
            return _bootSessionId
        }
        set {
            lock.lock()
            defer { lock.unlock() }
            _bootSessionId = newValue
        }
    }

    init(
        wallClock: Date = Date(timeIntervalSince1970: 1_797_400_000), // 2026-12-16
        monotonic: TimeInterval = 1_000,
        bootSessionId: String = "boot-session-1"
    ) {
        self._nowWallClock = wallClock
        self._monotonicUptimeSeconds = monotonic
        self._bootSessionId = bootSessionId
    }

    func advance(seconds: TimeInterval) {
        lock.lock()
        defer { lock.unlock() }
        _nowWallClock = _nowWallClock.addingTimeInterval(seconds)
        _monotonicUptimeSeconds += seconds
    }
}

/// Shared configurable StoreKit boundary double using current FairQ subscription pricing ($8 / $15).
final class MockTestStoreAdapter: StoreAdapter, @unchecked Sendable {
    private let lock = NSLock()
    private var _products: [StoreProductInfo] = [
        StoreProductInfo(
            productId: FairQProductIDs.standardMonthly,
            tier: .standard,
            displayName: "Standard",
            displayPrice: "$8.00",
            hasIntroOffer: true
        ),
        StoreProductInfo(
            productId: FairQProductIDs.proMonthly,
            tier: .pro,
            displayName: "Pro",
            displayPrice: "$15.00",
            hasIntroOffer: true
        )
    ]
    private var _fetchResult: StoreFetchResult = .unreachable
    private var _restoreResult: StoreFetchResult?
    private var _purchaseResult: StorePurchaseResult = .userCancelled

    var products: [StoreProductInfo] {
        get { lock.lock(); defer { lock.unlock() }; return _products }
        set { lock.lock(); defer { lock.unlock() }; _products = newValue }
    }

    var fetchResult: StoreFetchResult {
        get { lock.lock(); defer { lock.unlock() }; return _fetchResult }
        set { lock.lock(); defer { lock.unlock() }; _fetchResult = newValue }
    }

    /// When nil, `restorePurchases()` mirrors `fetchResult`.
    var restoreResult: StoreFetchResult? {
        get { lock.lock(); defer { lock.unlock() }; return _restoreResult }
        set { lock.lock(); defer { lock.unlock() }; _restoreResult = newValue }
    }

    var purchaseResult: StorePurchaseResult {
        get { lock.lock(); defer { lock.unlock() }; return _purchaseResult }
        set { lock.lock(); defer { lock.unlock() }; _purchaseResult = newValue }
    }

    func fetchProducts() async throws -> [StoreProductInfo] {
        products
    }

    func queryCurrentEntitlement() async -> StoreFetchResult {
        fetchResult
    }

    func restorePurchases() async -> StoreFetchResult {
        restoreResult ?? fetchResult
    }

    func purchase(productId: String) async -> StorePurchaseResult {
        purchaseResult
    }
}

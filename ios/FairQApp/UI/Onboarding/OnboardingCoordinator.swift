import Foundation
import GRDB
import Security
import SwiftUI

public enum AppRootRoute: Equatable {
    case quickStartOverSandbox
    case interactiveSandbox
    case quickSetupWizard
    case liveQueue
}

public struct QuickSetupInput: Equatable, Sendable {
    public var salonName: String
    public var appLanguage: AppLanguage
    public var timezoneIdentifier: String
    public var ownerPin6: String
    public var recoveryKey: String

    public init(
        salonName: String,
        appLanguage: AppLanguage = .en,
        timezoneIdentifier: String = TimeZone.current.identifier,
        ownerPin6: String,
        recoveryKey: String
    ) {
        self.salonName = salonName
        self.appLanguage = appLanguage
        self.timezoneIdentifier = timezoneIdentifier
        self.ownerPin6 = ownerPin6
        self.recoveryKey = recoveryKey
    }
}

public enum QuickSetupError: Error, Equatable {
    case invalidSalonName
    case invalidOwnerPin
    case invalidRecoveryKey
}

/// Manages Pre-Setup Flows (Quick Start, 100% ephemeral Interactive Sandbox, and standalone
/// First-Launch Quick Setup) per Section 5A & Section 5D.
@MainActor
public final class OnboardingCoordinator: ObservableObject {
    @Published public var route: AppRootRoute
    @Published public var showDemoSettingsSheet: Bool = false
    @Published public var showCreateSalonGateAlert: Bool = false
    @Published public var showRestoreBackupSheet: Bool = false

    private var _sandboxViewModel: LiveQueueViewModel?
    /// Lazily instantiated so cold launches directly into `.liveQueue` skip duplicate manifest & asset loading.
    public var sandboxViewModel: LiveQueueViewModel {
        get {
            if let existing = _sandboxViewModel {
                return existing
            }
            let created = Self.makeEphemeralSandboxViewModel()
            _sandboxViewModel = created
            return created
        }
        set {
            objectWillChange.send()
            _sandboxViewModel = newValue
        }
    }

    public let databaseManager: DatabaseManager?
    public let keychainStore: KeychainStoring
    public let storeAdapter: StoreAdapter
    public let clock: ClockProviding

    public init(
        databaseManager: DatabaseManager? = nil,
        keychainStore: KeychainStoring = KeychainStore(),
        storeAdapter: StoreAdapter = StoreKit2Adapter(),
        clock: ClockProviding = SystemClock()
    ) {
        self.databaseManager = databaseManager
        self.keychainStore = keychainStore
        self.storeAdapter = storeAdapter
        self.clock = clock

        // If a saved salon exists in SQLite, enter Live Queue; otherwise show Quick Start over Sandbox.
        if let db = databaseManager, Self.hasSavedSalon(in: db) {
            self.route = .liveQueue
        } else {
            self.route = .quickStartOverSandbox
        }
    }

    public static func hasSavedSalon(in dbManager: DatabaseManager) -> Bool {
        guard !dbManager.isDatabaseClosed else { return false }
        return (try? dbManager.dbQueue.read { db in
            try SalonConfigRecord.fetchOne(db, key: 1) != nil
        }) ?? false
    }

    /// Creates a 100% ephemeral in-memory Demo Salon (never touches SQLite or Keychain):
    /// - `tech_f_03` (Idle), `tech_m_01` (Idle)
    /// - `tech_f_04` (Busy at Nail Desk 0 with client)
    /// - `tech_m_06` (Busy at Pedicure Chair 0 with `client_f_02`)
    /// - `demo-5` (Unclocked for Clock-In demo)
    public static func makeEphemeralSandboxViewModel() -> LiveQueueViewModel {
        var shift = ShiftState(
            shiftSessionId: "sandbox-shift",
            shiftDate: "2026-12-16",
            lastResetDate: "2026-12-16",
            lastUnlockedDate: "2026-12-16"
        )
        let demoTechs: [(String, String, String, Bool, TechnicianQueueState, Int, BreakRemark?)] = [
            ("demo-1", "Bebe", "tech_f_03", true, .idle, 20, nil),
            ("demo-2", "Tina", "tech_f_04", true, .busy, 40, nil),
            ("demo-3", "Johnny", "tech_m_01", true, .idle, 35, nil),
            ("demo-4", "Kevin", "tech_m_06", true, .busy, 55, nil),
            ("demo-5", "Lynn", "tech_f_01", false, .idle, 0, nil),
            ("demo-6", "Eric", "tech_m_02", false, .idle, 0, nil),
            ("demo-7", "Chloe", "tech_f_06", true, .onBreak, 15, .onBreak)
        ]
        for (idx, item) in demoTechs.enumerated() {
            shift.technicians[item.0] = QueuedTechnician(
                id: item.0,
                displayName: item.1,
                presetId: item.2,
                activeStatus: .active,
                isClockedIn: item.3,
                queueState: item.4,
                turnPointsTenths: item.5,
                clockInTimeMs: item.3 ? Int64(1_000 + idx * 100) : nil,
                sequenceId: idx + 1,
                breakRemark: item.6
            )
        }

        // Active Nail Desk service for tech_f_04 (demo-2)
        let nailSvc = QueueServiceItem(
            id: "demo-svc-nail",
            shiftSessionId: shift.shiftSessionId,
            assignedTechId: "demo-2",
            clientGroupId: "demo-nail-client-2",
            rootClientGroupId: "demo-nail-client-2",
            serviceName: "Gel Manicure",
            priceCents: 4000,
            stationType: .nailDesk,
            baseTenths: 40,
            reductionPct: 0,
            finalTenths: 40,
            isAppointment: false,
            status: .active,
            queueOrder: 0,
            createdAtMs: 2_000,
            serviceSequenceId: 1,
            finishedAtMs: nil,
            splitLedger: [SplitLedgerEntry(techId: "demo-2", creditedTenths: 40)]
        )

        // Active Pedicure Chair service for tech_m_06 (demo-4) with client_f_02
        // ("demo-pedi-client-3" hashes deterministically to "client_f_02" in CharacterSpriteSheetCache)
        let pediSvc = QueueServiceItem(
            id: "demo-svc-pedi",
            shiftSessionId: shift.shiftSessionId,
            assignedTechId: "demo-4",
            clientGroupId: "demo-pedi-client-3",
            rootClientGroupId: "demo-pedi-client-3",
            serviceName: "Deluxe Spa Pedicure",
            priceCents: 5500,
            stationType: .pedicure,
            baseTenths: 55,
            reductionPct: 0,
            finalTenths: 55,
            isAppointment: false,
            status: .active,
            queueOrder: 0,
            createdAtMs: 2_100,
            serviceSequenceId: 2,
            finishedAtMs: nil,
            splitLedger: [SplitLedgerEntry(techId: "demo-4", creditedTenths: 55)]
        )

        shift.services[nailSvc.id] = nailSvc
        shift.services[pediSvc.id] = pediSvc

        let stationMap = StationAssignmentMap(seatsByTechId: [
            "demo-2": .nailDesk(index: 0),
            "demo-4": .pedicureChair(index: 0)
        ])

        let vm = LiveQueueViewModel(
            salonName: "Lotus Nail & Spa",
            shiftState: shift,
            stationMap: stationMap,
            isEphemeral: true
        )
        vm.bellChimeEnabled = false
        return vm
    }

    public func resetSandbox() {
        objectWillChange.send()
        _sandboxViewModel = Self.makeEphemeralSandboxViewModel()
    }

    /// Completes standalone First-Launch Quick Setup:
    /// - Initializes defaults (Late Rule Off / 30m grace, Mon-Sun 09:00-19:00, Live floor, Cloud Backup disabled)
    /// - Resolves initial tier via Store-Only Tier Resolution
    /// - Persists `last_reset_date` and `last_unlocked_date` to `today_local_date`
    public func completeQuickSetup(_ input: QuickSetupInput) async throws -> SalonConfigRecord {
        guard let normalizedName = TextNormalizer.normalizeSingleLine(input.salonName) else {
            throw QuickSetupError.invalidSalonName
        }
        guard AuthService.validateOwnerCredential(input.ownerPin6, mode: .pin6) else {
            throw QuickSetupError.invalidOwnerPin
        }
        guard let canonicalRecoveryKey = TextNormalizer.canonicalizeRecoveryKey(input.recoveryKey),
              AuthService.validateLocalRecoveryKey(canonicalRecoveryKey) else {
            throw QuickSetupError.invalidRecoveryKey
        }

        let tz = TimeZone(identifier: input.timezoneIdentifier) ?? .current
        let todayLocal = clock.todayLocalDateString(timeZone: tz)
        let nowMs = Int64(clock.nowWallClock.timeIntervalSince1970 * 1000)

        // Store-Only Tier Resolution loading existing Category (C) cache & anchors
        var categoryCCache: CategoryCEntitlementCache
        do {
            categoryCCache = try keychainStore.loadCategoryCEntitlementCache()
        } catch KeychainStoreError.unexpectedStatus(errSecMissingEntitlement) {
            categoryCCache = CategoryCEntitlementCache()
        } catch {
            NSLog("[FairQ Setup] Failed loading Category C cache: %@", error.localizedDescription)
            categoryCCache = CategoryCEntitlementCache()
        }

        let storeResult = await storeAdapter.queryCurrentEntitlement()
        let resolvedTier: SubscriptionTier
        switch storeResult {
        case .online(let snapshot):
            resolvedTier = EntitlementStateMachine.resolveOnlineStore(
                snapshot: snapshot,
                cache: &categoryCCache,
                salonState: SalonEntitlementState(isInitializedSalon: false),
                allowSalonTierFallback: false
            )
        case .unreachable, .userCancelled:
            resolvedTier = EntitlementStateMachine.resolveOfflineStoreCache(
                cache: &categoryCCache,
                now: clock.nowWallClock.timeIntervalSince1970
            )
        }

        let config = SalonConfigRecord(
            id: 1,
            salonName: normalizedName,
            salonAddress: nil,
            timezoneIdentifier: tz.identifier,
            appLanguage: input.appLanguage.rawValue,
            floorPresetMode: FloorRenderMode.live.rawValue,
            uiTheme: "warm_spa",
            seasonalTheme: SeasonalFloorTheme.none.rawValue,
            uniformMode: "preset_colors",
            uniformColorHex: nil,
            lateRuleEnabled: false,
            lateRuleGraceMinutes: 30,
            ownerAuthMode: OwnerAuthMode.pin6.rawValue,
            ownerPinHash: nil, // Owner credential hash is sealed exclusively in Keychain Category (A)
            cloudBackupEnabled: false,
            cloudKeyMode: "passphrase",
            sourcePlatform: "ios",
            lastResetDate: todayLocal,
            cachedTier: resolvedTier.rawValue,
            pendingDowngradeTier: nil,
            createdAtMs: nowMs,
            updatedAtMs: nowMs
        )

        // Persist SQLite BEFORE sealing Keychain so a DB failure never leaves orphan credentials behind.
        if let dbManager = databaseManager {
            let queue = try dbManager.ensureOpen()
            try await queue.write { db in
                try config.save(db)
                // Pre-populate Mon-Sun Open 09:00-19:00 (540..1140 minutes)
                for day in 1...7 {
                    let hours = SalonHoursRecord(dayOfWeek: day, isOpen: true, openMinutes: 540, closeMinutes: 1140)
                    try hours.save(db)
                }
                let shift = ShiftSessionRecord(
                    id: UUID().uuidString,
                    shiftDate: todayLocal,
                    status: ShiftSessionStatus.open.rawValue,
                    openedAtMs: nowMs,
                    closedAtMs: nil
                )
                try shift.insert(db)
                try SalonDatabaseStore.seedStarterCatalog(in: db, nowMs: nowMs)
            }
        }

        // Hash Owner PIN & seal Category (A)/(B) credentials + Category (C) cache
        let authService = AuthService(keychain: keychainStore, clock: clock)
        try authService.setOwnerCredential(input.ownerPin6, mode: .pin6)
        try authService.setLocalRecoveryKey(canonicalRecoveryKey)
        try authService.setBiometricsEnabled(false)
        try keychainStore.set(todayLocal, for: .lastUnlockedDate)
        do {
            try keychainStore.saveCategoryCEntitlementCache(categoryCCache)
        } catch KeychainStoreError.unexpectedStatus(errSecMissingEntitlement) {
            // Unsigned simulator test host without Keychain entitlements.
        }

        route = .liveQueue
        return config
    }
}

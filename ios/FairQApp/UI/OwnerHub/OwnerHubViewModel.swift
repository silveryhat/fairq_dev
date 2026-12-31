import Combine
import Foundation
import Security
import SwiftUI

public enum OwnerHubTab: String, CaseIterable, Identifiable {
    case salonInfo
    case technicians
    case services
    case history
    case liveDisplay
    case membership
    case backupAndReset

    public var id: String { rawValue }
}

public enum UniformMode: String, CaseIterable, Codable, Sendable {
    case presetColors = "preset_colors"
    case salonUniform = "on"
}

@MainActor
public final class OwnerHubViewModel: ObservableObject {
    @Published public var selectedTab: OwnerHubTab = .salonInfo {
        didSet {
            if oldValue != selectedTab {
                clearError()
            }
        }
    }
    @Published public var salonAddress: String = "" {
        didSet { if !isHydrating { persistSalonConfig() } }
    }
    @Published public var timezoneIdentifier: String = TimeZone.current.identifier
    @Published public var uniformMode: UniformMode = .presetColors {
        didSet {
            if liveQueue.uniformMode != uniformMode {
                liveQueue.uniformMode = uniformMode
            }
            if uniformMode == .presetColors {
                UniformTintProcessor.clearCache()
            }
            if !isHydrating { persistSalonConfig() }
        }
    }
    @Published public var uniformColorHex: String = "#6F998E" {
        didSet {
            if liveQueue.uniformColorHex != uniformColorHex {
                liveQueue.uniformColorHex = uniformColorHex
            }
            if !isHydrating { schedulePersistSalonConfig() }
        }
    }
    @Published public var omitDollarValuesInPDF: Bool = false
    @Published public var selectedHistoryDate: Date = Date() {
        didSet { invalidateHistoryCache() }
    }
    @Published public var entitlementState: SalonEntitlementState
    @Published public var entitlementCache: CategoryCEntitlementCache
    @Published public var entitlementBanners: [EntitlementBanner] = []
    @Published public var exportedPDFURL: URL?
    @Published public var exportedBackupURL: URL?
    @Published public var isProcessingPurchase: Bool = false
    @Published public var membershipStatusMessage: String?
    @Published public var lastErrorMessage: String?
    @Published public var lastErrorTab: OwnerHubTab?
    @Published public var nextTechCreationSeq: Int = 0

    public var liveQueue: LiveQueueViewModel
    public let storeAdapter: StoreAdapter
    public let adProvider: any BannerAdProvider
    public let clock: ClockProviding
    public let keychainStore: KeychainStoring
    public let persistenceStore: SalonDatabaseStore?
    private weak var localization: LocalizationManager?
    private var isHydrating: Bool = false
    private var cancellables: Set<AnyCancellable> = []
    private var pendingConfigPersistTask: Task<Void, Never>?
    private var cachedHistoryKey: String?
    private var cachedHistoryData: SalonDatabaseStore.HistoricalShiftData?
    private static var dateFormatterCache: [String: DateFormatter] = [:]

    public init(
        liveQueue: LiveQueueViewModel,
        entitlementState: SalonEntitlementState = SalonEntitlementState(),
        entitlementCache: CategoryCEntitlementCache? = nil,
        storeAdapter: StoreAdapter = StoreKit2Adapter(),
        adProvider: (any BannerAdProvider)? = nil,
        clock: ClockProviding = SystemClock(),
        keychainStore: KeychainStoring = KeychainStore(),
        persistenceStore: SalonDatabaseStore? = nil,
        localization: LocalizationManager? = nil
    ) {
        self.liveQueue = liveQueue
        self.entitlementState = entitlementState
        self.keychainStore = keychainStore
        if let explicitCache = entitlementCache {
            self.entitlementCache = explicitCache
        } else {
            do {
                self.entitlementCache = try keychainStore.loadCategoryCEntitlementCache()
            } catch KeychainStoreError.unexpectedStatus(errSecMissingEntitlement) {
                self.entitlementCache = CategoryCEntitlementCache()
            } catch {
                NSLog("[FairQ Entitlement] Failed loading Category C cache: %@", error.localizedDescription)
                self.entitlementCache = CategoryCEntitlementCache()
            }
        }
        self.storeAdapter = storeAdapter
        self.adProvider = adProvider ?? NoOpBannerAdProvider()
        self.clock = clock
        self.persistenceStore = persistenceStore ?? liveQueue.persistenceStore
        self.localization = localization
        self.nextTechCreationSeq = liveQueue.shiftState.technicians.count
        self.liveQueue.uniformMode = self.uniformMode
        self.liveQueue.uniformColorHex = self.uniformColorHex
        self.liveQueue.timezoneIdentifier = self.timezoneIdentifier
        self.liveQueue.onConfigChanged = { [weak self] in
            self?.persistSalonConfig()
        }
        self.liveQueue.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
    }

    public func persistEntitlementCache() {
        do {
            try keychainStore.saveCategoryCEntitlementCache(entitlementCache)
        } catch KeychainStoreError.unexpectedStatus(errSecMissingEntitlement) {
            // Unsigned simulator test host without Keychain entitlements.
        } catch {
            NSLog("[FairQ Entitlement] Failed persisting Category C cache: %@", error.localizedDescription)
        }
    }

    public func hydrate(from snapshot: SalonHydrationSnapshot) {
        isHydrating = true
        defer { isHydrating = false }

        liveQueue.hydrate(from: snapshot)
        salonAddress = snapshot.salonAddress
        timezoneIdentifier = snapshot.timezoneIdentifier
        uniformMode = snapshot.uniformMode
        uniformColorHex = snapshot.uniformColorHex
        nextTechCreationSeq = snapshot.nextTechCreationSeq
        entitlementState = SalonEntitlementState(
            isInitializedSalon: true,
            currentTier: snapshot.cachedTier,
            pendingDowngradeTier: snapshot.pendingDowngradeTier
        )
        syncEntitlementTechnicians()
        invalidateHistoryCache()
        selectedHistoryDate = Self.dateFromLocalString(snapshot.shiftState.shiftDate, timezoneIdentifier: snapshot.timezoneIdentifier) ?? clock.nowWallClock
        localization?.setLanguage(snapshot.appLanguage)
        if FairQThemeManager.shared.currentTheme != snapshot.uiTheme {
            FairQThemeManager.shared.currentTheme = snapshot.uiTheme
        }
    }

    public func resetInMemoryForFactoryReset() {
        isHydrating = true
        defer { isHydrating = false }
        pendingConfigPersistTask?.cancel()
        pendingConfigPersistTask = nil
        invalidateHistoryCache()

        selectedTab = .salonInfo
        salonAddress = ""
        timezoneIdentifier = TimeZone.current.identifier
        uniformMode = .presetColors
        uniformColorHex = "#6F998E"
        omitDollarValuesInPDF = false
        selectedHistoryDate = clock.nowWallClock
        entitlementState = SalonEntitlementState()
        // Category (C) Store Entitlement Cache & anchors are strictly retained across Factory Reset.
        entitlementBanners = []
        exportedPDFURL = nil
        exportedBackupURL = nil
        isProcessingPurchase = false
        membershipStatusMessage = nil
        lastErrorMessage = nil
        lastErrorTab = nil
        nextTechCreationSeq = 0
    }

    public func schedulePersistSalonConfig(delayNanoseconds: UInt64 = 300_000_000) {
        guard !isHydrating, persistenceStore != nil else { return }
        pendingConfigPersistTask?.cancel()
        pendingConfigPersistTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(nanoseconds: delayNanoseconds)
            } catch {
                // Expected cancellation when another change arrives before debounce completes.
                return
            }
            guard let self, !Task.isCancelled else { return }
            self.persistSalonConfig()
        }
    }

    public func persistSalonConfig() {
        pendingConfigPersistTask?.cancel()
        pendingConfigPersistTask = nil
        guard !isHydrating, let persistenceStore else { return }
        let snapshot = SalonConfigUpdateSnapshot(
            salonName: liveQueue.salonName,
            salonAddress: salonAddress,
            timezoneIdentifier: timezoneIdentifier,
            appLanguage: localization?.language ?? .en,
            ownerAuthMode: liveQueue.ownerAuthMode,
            renderMode: liveQueue.renderMode,
            uiTheme: FairQThemeManager.shared.currentTheme,
            seasonalTheme: liveQueue.seasonalTheme,
            uniformMode: uniformMode,
            uniformColorHex: uniformColorHex,
            floorTileStyle: liveQueue.floorTileStyle,
            wallSlatStyle: liveQueue.wallSlatStyle,
            ongDiaAltarStyle: liveQueue.ongDiaAltarStyle,
            waterFountainStyle: liveQueue.waterFountainStyle,
            extraSettings: liveQueue.extraSettings,
            lateRuleEnabled: liveQueue.shiftState.lateRule.enabled,
            lateRuleGraceMinutes: liveQueue.shiftState.lateRule.graceMinutes,
            appointmentReductionPct: liveQueue.appointmentReductionPct,
            bellChimeEnabled: liveQueue.bellChimeEnabled,
            rosterDensity: liveQueue.rosterDensity,
            lastResetDate: liveQueue.shiftState.lastResetDate,
            cachedTier: entitlementState.currentTier,
            pendingDowngradeTier: entitlementState.pendingDowngradeTier
        )
        persistenceStore.updateSalonConfig(snapshot)
    }

    public var activeShiftMetrics: ShiftMetricsSummary {
        let names = liveQueue.shiftState.technicians.mapValues(\.displayName)
        return ShiftMetricsCalculator.calculate(
            shiftSessionId: liveQueue.shiftState.shiftSessionId,
            shiftDate: liveQueue.shiftState.shiftDate,
            isInProgress: true,
            services: Array(liveQueue.shiftState.services.values),
            techNamesById: names
        )
    }

    private static func dateFormatter(timezoneIdentifier: String) -> DateFormatter {
        if let cached = dateFormatterCache[timezoneIdentifier] {
            return cached
        }
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: timezoneIdentifier) ?? .current
        formatter.dateFormat = "yyyy-MM-dd"
        dateFormatterCache[timezoneIdentifier] = formatter
        return formatter
    }

    private func invalidateHistoryCache() {
        cachedHistoryKey = nil
        cachedHistoryData = nil
    }

    private static func dateFromLocalString(_ dateString: String, timezoneIdentifier: String) -> Date? {
        dateFormatter(timezoneIdentifier: timezoneIdentifier).date(from: dateString)
    }

    public var selectedHistoryDateString: String {
        Self.dateFormatter(timezoneIdentifier: timezoneIdentifier).string(from: selectedHistoryDate)
    }

    public var isViewingLiveShift: Bool {
        selectedHistoryDateString == liveQueue.shiftState.shiftDate
    }

    public func resetHistoryDateToToday() {
        selectedHistoryDate = Self.dateFromLocalString(
            liveQueue.shiftState.shiftDate,
            timezoneIdentifier: timezoneIdentifier
        ) ?? clock.nowWallClock
    }

    public var selectedHistoryReport: SalonDatabaseStore.HistoricalShiftData {
        if isViewingLiveShift {
            return SalonDatabaseStore.HistoricalShiftData(
                summary: activeShiftMetrics,
                events: liveQueue.eventLog
            )
        }
        let targetDate = selectedHistoryDateString
        let cacheKey = "\(targetDate)|\(timezoneIdentifier)|\(liveQueue.historicalServices.count)|\(liveQueue.shiftState.technicians.count)"
        if cachedHistoryKey == cacheKey, let cached = cachedHistoryData {
            return cached
        }

        let names = liveQueue.shiftState.technicians.mapValues(\.displayName)
        let resolved: SalonDatabaseStore.HistoricalShiftData
        if let persisted = persistenceStore?.loadHistoricalShift(forShiftDate: targetDate, techNamesById: names) {
            resolved = persisted
        } else {
            // Fallback to in-memory historicalServices if persistenceStore is nil (e.g. unit tests)
            let dayFormatter = Self.dateFormatter(timezoneIdentifier: timezoneIdentifier)
            let matchingServices = liveQueue.historicalServices.filter { svc in
                let ms = svc.finishedAtMs ?? svc.createdAtMs
                let svcDate = dayFormatter.string(from: Date(timeIntervalSince1970: Double(ms) / 1000.0))
                return svcDate == targetDate
            }
            let sessionId = matchingServices.first?.shiftSessionId ?? "history-\(targetDate)"
            let summary = ShiftMetricsCalculator.calculate(
                shiftSessionId: sessionId,
                shiftDate: targetDate,
                isInProgress: false,
                services: matchingServices,
                techNamesById: names
            )
            resolved = SalonDatabaseStore.HistoricalShiftData(summary: summary, events: [])
        }
        cachedHistoryKey = cacheKey
        cachedHistoryData = resolved
        return resolved
    }

    // MARK: - Tab 1: Salon Information & Timezone Change Guard

    public func updateTimezone(to newTimezoneId: String) {
        guard let oldTZ = TimeZone(identifier: timezoneIdentifier),
              let newTZ = TimeZone(identifier: newTimezoneId) else { return }
        let preDate = clock.todayLocalDateString(timeZone: oldTZ)
        let postDate = clock.todayLocalDateString(timeZone: newTZ)
        let now = clock.nowWallClock
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)

        let prevSessionId = liveQueue.shiftState.shiftSessionId
        let outcome = MidnightResetEngine.applyTimezoneChangeGuard(
            preChangeTodayLocalDate: preDate,
            postChangeTodayLocalDate: postDate,
            nowMs: nowMs,
            state: &liveQueue.shiftState
        )
        timezoneIdentifier = newTimezoneId
        liveQueue.timezoneIdentifier = newTimezoneId

        do {
            if let unlocked = outcome.updatedLastUnlockedDate {
                try keychainStore.set(unlocked, for: .lastUnlockedDate)
            } else {
                try keychainStore.removeValue(category: .deviceLocalB, key: KeychainCategoryBKey.lastUnlockedDate.rawValue)
            }
        } catch KeychainStoreError.unexpectedStatus(errSecMissingEntitlement) {
            // Unsigned simulator test host without Keychain entitlements.
        } catch {
            NSLog("[FairQ Timezone] Failed syncing lastUnlockedDate in Keychain: %@", error.localizedDescription)
        }

        if outcome.ranPreChangeMidnightReset {
            let newSessionId = liveQueue.shiftState.shiftSessionId
            let closedServices = liveQueue.shiftState.services.values.filter { $0.shiftSessionId == prevSessionId }
            if !closedServices.isEmpty {
                let existingIds = Set(liveQueue.historicalServices.map(\.id))
                liveQueue.historicalServices.append(contentsOf: closedServices.filter { !existingIds.contains($0.id) })
            }
            liveQueue.shiftState.services = liveQueue.shiftState.services.filter { $0.value.shiftSessionId == newSessionId }
            liveQueue.stationMap.seatsByTechId.removeAll()
            liveQueue.eventLog.removeAll()
            liveQueue.characterCache?.evictAllFloorTechSheets()
            UniformTintProcessor.clearCache()

            let resetEntry = liveQueue.appendEvent(
                StructuredEventPayload(
                    type: .midnightReset,
                    parameters: ["date": liveQueue.shiftState.shiftDate]
                ),
                at: now
            )
            persistenceStore?.recordMidnightReset(
                closedShiftSessionId: prevSessionId,
                newShiftSessionId: newSessionId,
                newShiftDate: liveQueue.shiftState.shiftDate,
                state: liveQueue.shiftState,
                pinHashesByTechId: liveQueue.pinHashesByTechId,
                appendedEvent: resetEntry,
                nowMs: nowMs
            )
        }
        invalidateHistoryCache()
        resetHistoryDateToToday()
        persistSalonConfig()
    }

    public func setLateRuleEnabled(_ enabled: Bool) {
        FairTurnQueueEngine.setLateRuleEnabled(enabled, state: &liveQueue.shiftState)
        persistenceStore?.persistQueueState(liveQueue.shiftState, pinHashesByTechId: liveQueue.pinHashesByTechId)
        persistSalonConfig()
    }

    public func setLateRuleGraceMinutes(_ minutes: Int) {
        liveQueue.shiftState.lateRule.graceMinutes = min(max(minutes, 0), 120)
        persistSalonConfig()
    }

    private func setError(_ message: String, for tab: OwnerHubTab) {
        lastErrorMessage = message
        lastErrorTab = tab
    }

    public func clearError() {
        lastErrorMessage = nil
        lastErrorTab = nil
    }

    // MARK: - Tab 2: My Technicians (Deterministic Starter Preset, Soft-Delete, Compaction & Reactivation)

    @discardableResult
    public func addTechnician(
        displayName: String,
        pin4: String,
        gender: CharacterPresetGender? = nil,
        presetId explicitPresetId: String? = nil
    ) -> QueuedTechnician? {
        guard let normalized = TextNormalizer.normalizeSingleLine(displayName) else {
            setError("Technician name cannot be blank.", for: .technicians)
            return nil
        }
        guard AuthService.validateTechPin(pin4) else {
            setError("Technician PIN must be 4 digits.", for: .technicians)
            return nil
        }
        let activeCount = liveQueue.shiftState.technicians.values.filter { $0.activeStatus == .active }.count
        guard activeCount < entitlementState.effectiveTechnicianCap else {
            setError("Technician quota reached (\(entitlementState.effectiveTechnicianCap)). Upgrade in Membership.", for: .technicians)
            return nil
        }

        let presetId: String
        if let explicitPresetId {
            guard SalonConstants.starterPresetIds.contains(explicitPresetId) else {
                setError("Invalid avatar preset.", for: .technicians)
                return nil
            }
            if let gender {
                let expectedPrefix = (gender == .male ? "tech_m_" : "tech_f_")
                guard explicitPresetId.hasPrefix(expectedPrefix) else {
                    setError("Selected avatar does not match the chosen gender.", for: .technicians)
                    return nil
                }
            }
            presetId = explicitPresetId
        } else if let gender {
            let pool = CuratedCharacterPreset.allPresets
                .filter { $0.gender == gender }
                .map(\.presetId)
            let usedInPool = Set(
                liveQueue.shiftState.technicians.values
                    .filter { $0.activeStatus != .deleted }
                    .map(\.presetId)
            )
            if let firstUnused = pool.first(where: { !usedInPool.contains($0) }) {
                presetId = firstUnused
            } else {
                let genderCount = liveQueue.shiftState.technicians.values
                    .filter { $0.presetId.hasPrefix(gender == .male ? "tech_m_" : "tech_f_") }
                    .count
                presetId = pool[genderCount % max(1, pool.count)]
            }
        } else {
            presetId = SalonConstants.starterPresetId(forCreationSeq: nextTechCreationSeq)
        }
        let pinHash: String
        do {
            pinHash = try CryptoEngine.hashCredential(pin4)
        } catch {
            NSLog("[FairQ Auth] Failed hashing new technician PIN: %@", error.localizedDescription)
            setError("Could not secure technician PIN. Please try again.", for: .technicians)
            return nil
        }

        let assignedSeq = nextTechCreationSeq
        nextTechCreationSeq += 1
        let nowMs = Int64(clock.nowWallClock.timeIntervalSince1970 * 1000)

        let tech = QueuedTechnician(
            id: UUID().uuidString,
            displayName: normalized,
            presetId: presetId,
            activeStatus: .active,
            createdAtMs: nowMs,
            creationSeq: assignedSeq
        )
        liveQueue.shiftState.technicians[tech.id] = tech
        liveQueue.pinHashesByTechId[tech.id] = pinHash
        syncEntitlementTechnicians()
        persistenceStore?.persistQueueState(liveQueue.shiftState, pinHashesByTechId: liveQueue.pinHashesByTechId)
        clearError()
        return tech
    }

    @discardableResult
    public func updateTechnician(
        techId: String,
        displayName: String,
        presetId: String,
        newPin4: String? = nil
    ) -> Bool {
        guard var tech = liveQueue.shiftState.technicians[techId], tech.activeStatus != .deleted else {
            setError("Technician not found.", for: .technicians)
            return false
        }
        guard let normalized = TextNormalizer.normalizeSingleLine(displayName) else {
            setError("Technician name cannot be blank.", for: .technicians)
            return false
        }
        guard SalonConstants.starterPresetIds.contains(presetId) else {
            setError("Invalid avatar preset.", for: .technicians)
            return false
        }
        if let pin4 = newPin4, !pin4.isEmpty {
            guard AuthService.validateTechPin(pin4) else {
                setError("Technician PIN must be 4 digits.", for: .technicians)
                return false
            }
            do {
                let pinHash = try CryptoEngine.hashCredential(pin4)
                liveQueue.pinHashesByTechId[techId] = pinHash
                liveQueue.authService.resetTechLockout(techId: techId)
            } catch {
                NSLog("[FairQ Auth] Failed hashing updated technician PIN: %@", error.localizedDescription)
                setError("Could not secure technician PIN. Please try again.", for: .technicians)
                return false
            }
        }

        let previousPresetId = tech.presetId
        tech.displayName = normalized
        tech.presetId = presetId
        liveQueue.shiftState.technicians[techId] = tech

        if previousPresetId != presetId, let cache = liveQueue.characterCache {
            let stillInUse = liveQueue.shiftState.technicians.values.contains {
                $0.id != techId && $0.activeStatus == .active && $0.presetId == previousPresetId
            }
            if !stillInUse {
                cache.evictTech(presetId: previousPresetId)
            }
            _ = cache.bustAvatar2D(presetId: presetId)
            _ = cache.techSheet(presetId: presetId, anim: "idle", angle: .se)
        }

        persistenceStore?.persistQueueState(liveQueue.shiftState, pinHashesByTechId: liveQueue.pinHashesByTechId)
        clearError()
        return true
    }

    public func softDeleteTechnician(techId: String) -> Bool {
        do {
            try FairTurnQueueEngine.softDeleteTechnician(techId: techId, state: &liveQueue.shiftState)
            liveQueue.stationMap.seatsByTechId.removeValue(forKey: techId)

            // Trigger Section 5C Station Compaction
            let newLayout = SalonFloorLayout.build(activeTechnicianCount: liveQueue.activeTechnicianCount)
            liveQueue.stationMap.compact(
                newNailCount: newLayout.nailStations.count,
                newPediCount: newLayout.pedicureStations.count
            )

            // Immediately re-evaluate Shared Downgrade Execution Rule if pending_downgrade is active
            syncEntitlementTechnicians()
            if let pending = entitlementState.pendingDowngradeTier {
                _ = EntitlementStateMachine.executeSharedDowngradeRule(
                    targetTier: pending,
                    cache: &entitlementCache,
                    salonState: &entitlementState
                )
                syncTechnicianStatusesFromEntitlement()
                persistEntitlementCache()
            }
            persistenceStore?.persistQueueState(liveQueue.shiftState, pinHashesByTechId: liveQueue.pinHashesByTechId)
            persistSalonConfig()
            clearError()
            return true
        } catch {
            setError("Finish, Modify, or Transfer active/queued services before deleting this technician.", for: .technicians)
            return false
        }
    }

    public func reactivatePausedTechnician(techId: String) -> Bool {
        guard var tech = liveQueue.shiftState.technicians[techId], tech.activeStatus == .pausedDowngrade else {
            return false
        }
        let activeCount = liveQueue.shiftState.technicians.values.filter { $0.activeStatus == .active }.count
        guard activeCount < entitlementState.effectiveTechnicianCap else {
            setError("Quota reached (\(entitlementState.effectiveTechnicianCap)).", for: .technicians)
            return false
        }
        tech.activeStatus = .active
        liveQueue.shiftState.technicians[techId] = tech
        syncEntitlementTechnicians()
        persistenceStore?.persistQueueState(liveQueue.shiftState, pinHashesByTechId: liveQueue.pinHashesByTechId)
        clearError()
        return true
    }

    public func regenerateTechPin(techId: String) -> String {
        let pin = String(format: "%04d", Int.random(in: 0...9999))
        do {
            let pinHash = try CryptoEngine.hashCredential(pin)
            liveQueue.pinHashesByTechId[techId] = pinHash
            liveQueue.authService.resetTechLockout(techId: techId)
            persistenceStore?.persistQueueState(liveQueue.shiftState, pinHashesByTechId: liveQueue.pinHashesByTechId)
            clearError()
        } catch {
            NSLog("[FairQ Auth] Failed regenerating technician PIN: %@", error.localizedDescription)
            setError("Could not save regenerated PIN. Please try again.", for: .technicians)
        }
        return pin
    }

    // MARK: - Tab 3: Salon Services

    public func addService(name: String, priceCents: Int, stationType: StationType, categoryName: String) -> Bool {
        guard let normalized = TextNormalizer.normalizeSingleLine(name), priceCents >= 0 else {
            setError("Invalid service name or price.", for: .services)
            return false
        }
        let duplicate = liveQueue.catalogServices.contains {
            $0.name.trimmingCharacters(in: .whitespacesAndNewlines)
                .caseInsensitiveCompare(normalized) == .orderedSame
        }
        guard !duplicate else {
            setError("A service with that name already exists.", for: .services)
            return false
        }
        let newOption = CatalogServiceOption(
            id: UUID().uuidString,
            categoryName: categoryName,
            name: normalized,
            priceCents: priceCents,
            customBaseTenths: nil,
            stationType: stationType
        )
        liveQueue.catalogServices.append(newOption)
        persistenceStore?.saveCatalogService(newOption)
        clearError()
        return true
    }

    @discardableResult
    public func updateService(
        id: String,
        name: String,
        priceCents: Int,
        stationType: StationType,
        categoryName: String
    ) -> Bool {
        guard let idx = liveQueue.catalogServices.firstIndex(where: { $0.id == id }) else {
            setError("Service not found.", for: .services)
            return false
        }
        guard let normalized = TextNormalizer.normalizeSingleLine(name), priceCents >= 0 else {
            setError("Invalid service name or price.", for: .services)
            return false
        }
        let duplicate = liveQueue.catalogServices.contains {
            $0.id != id &&
            $0.name.trimmingCharacters(in: .whitespacesAndNewlines)
                .caseInsensitiveCompare(normalized) == .orderedSame
        }
        guard !duplicate else {
            setError("A service with that name already exists.", for: .services)
            return false
        }
        let resolvedCategory = TextNormalizer.normalizeSingleLine(categoryName)
        guard let resolvedCategory else {
            setError("Category cannot be blank.", for: .services)
            return false
        }
        let updated = CatalogServiceOption(
            id: id,
            categoryName: resolvedCategory,
            name: normalized,
            priceCents: priceCents,
            customBaseTenths: liveQueue.catalogServices[idx].customBaseTenths,
            stationType: stationType
        )
        liveQueue.catalogServices[idx] = updated
        persistenceStore?.saveCatalogService(updated)
        clearError()
        return true
    }

    public func deleteService(id: String) {
        liveQueue.catalogServices.removeAll { $0.id == id }
        persistenceStore?.deleteCatalogService(id: id)
        clearError()
    }

    // MARK: - Tab 4: Bundled-Font PDF Export

    private func buildShiftPDFExportInputs(localization: LocalizationManager) -> (summary: ShiftMetricsSummary, renderedEvents: [String], options: ShiftPDFExportOptions, fileName: String) {
        let report = selectedHistoryReport
        let summary = report.summary
        let renderedEvents = report.events.reversed().map { entry -> String in
            if omitDollarValuesInPDF && entry.event.type == .serviceCompleted {
                let noPricePayload = StructuredEventPayload(
                    type: .serviceCompletedNoPrice,
                    parameters: entry.event.parameters
                )
                return localization.renderEvent(noPricePayload)
            }
            return localization.renderEvent(entry.event)
        }
        let trimmedAddress = salonAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        let options = ShiftPDFExportOptions(
            salonName: liveQueue.salonName,
            salonAddress: trimmedAddress.isEmpty ? nil : trimmedAddress,
            language: localization.language,
            omitDollarValues: omitDollarValuesInPDF
        )
        let safeSalon = liveQueue.salonName.replacingOccurrences(of: " ", with: "_")
        let fileName = BundledFontPDFExporter.sanitizedFileName("\(safeSalon)_\(summary.shiftDate).pdf")
        return (summary, renderedEvents, options, fileName)
    }

    public func exportActiveShiftPDF(localization: LocalizationManager, bundle: Bundle = .main) throws -> URL {
        let inputs = buildShiftPDFExportInputs(localization: localization)
        let pdfData = try BundledFontPDFExporter.renderShiftReportPDF(
            summary: inputs.summary,
            renderedEvents: inputs.renderedEvents,
            options: inputs.options,
            bundle: bundle
        )
        let url = try BundledFontPDFExporter.writeTemporaryPDF(
            data: pdfData,
            fileName: inputs.fileName
        )
        exportedPDFURL = url
        clearError()
        return url
    }

    /// Offloads CoreText PDF rendering & file writing off the main thread for responsive UI export.
    public func exportActiveShiftPDFAsync(localization: LocalizationManager, bundle: Bundle = .main) async throws -> URL {
        let inputs = buildShiftPDFExportInputs(localization: localization)
        let url = try await Task.detached(priority: .userInitiated) {
            let pdfData = try BundledFontPDFExporter.renderShiftReportPDF(
                summary: inputs.summary,
                renderedEvents: inputs.renderedEvents,
                options: inputs.options,
                bundle: bundle
            )
            return try BundledFontPDFExporter.writeTemporaryPDF(
                data: pdfData,
                fileName: inputs.fileName
            )
        }.value
        exportedPDFURL = url
        clearError()
        return url
    }

    public func reportHistoryError(_ message: String) {
        setError(message, for: .history)
    }

    // MARK: - Tab 5: Membership Refresh / Purchase / Restore

    /// Applies an authoritative StoreKit 2 entitlement snapshot (e.g. from `Transaction.updates` or silent check).
    public func applyStoreEntitlementSnapshot(_ snapshot: StoreEntitlementSnapshot) {
        syncEntitlementTechnicians()
        let transition = EntitlementStateMachine.applyOnlineRefresh(
            snapshot: snapshot,
            cache: &entitlementCache,
            salonState: &entitlementState
        )
        entitlementBanners = transition.banners
        syncTechnicianStatusesFromEntitlement()
        persistEntitlementCache()
        persistenceStore?.persistQueueState(liveQueue.shiftState, pinHashesByTechId: liveQueue.pinHashesByTechId)
        persistSalonConfig()
    }

    /// Silent launch/foreground entitlement reconciliation (online check with offline continuity fallback).
    public func reconcileEntitlementStatus() async {
        syncEntitlementTechnicians()
        let result = await storeAdapter.queryCurrentEntitlement()
        switch result {
        case .online(let snapshot):
            applyStoreEntitlementSnapshot(snapshot)
        case .unreachable, .userCancelled:
            let transition = EntitlementStateMachine.applyOfflineCheck(
                cache: &entitlementCache,
                salonState: &entitlementState,
                now: clock.nowWallClock.timeIntervalSince1970
            )
            entitlementBanners = transition.banners
            syncTechnicianStatusesFromEntitlement()
            persistEntitlementCache()
            persistenceStore?.persistQueueState(liveQueue.shiftState, pinHashesByTechId: liveQueue.pinHashesByTechId)
            persistSalonConfig()
        }
    }

    public func purchaseSubscription(productId: String) async {
        guard !isProcessingPurchase else { return }
        isProcessingPurchase = true
        membershipStatusMessage = nil
        defer { isProcessingPurchase = false }

        let result = await storeAdapter.purchase(productId: productId)
        switch result {
        case .purchased(let snapshot):
            applyStoreEntitlementSnapshot(snapshot)
            membershipStatusMessage = "Subscription updated to \(entitlementState.currentTier.rawValue.capitalized)."
        case .pending:
            membershipStatusMessage = "Purchase is pending approval."
        case .userCancelled:
            membershipStatusMessage = nil
        case .failed(let message):
            membershipStatusMessage = "Purchase failed: \(message)"
        }
    }

    public func restorePurchases() async {
        guard !isProcessingPurchase else { return }
        isProcessingPurchase = true
        membershipStatusMessage = nil
        defer { isProcessingPurchase = false }

        let result = await storeAdapter.restorePurchases()
        switch result {
        case .online(let snapshot):
            applyStoreEntitlementSnapshot(snapshot)
            membershipStatusMessage = "Purchases restored (\(entitlementState.currentTier.rawValue.capitalized))."
        case .userCancelled:
            membershipStatusMessage = nil
        case .unreachable:
            membershipStatusMessage = "Unable to reach the App Store. Check your internet connection and try again."
        }
    }

    // MARK: - Tab 6: Encrypted Backup Export & Safe Restore

    private func buildBackupExportContext(
        password: String,
        language: AppLanguage,
        keychain: KeychainStoring?
    ) throws -> (payload: PortableSalonBackupPayload, normalizedPassword: String, salonName: String, shiftDate: String) {
        guard let normalizedPassword = TextNormalizer.normalizeBackupPassword(password) else {
            throw CryptoEngineError.invalidSecret
        }
        let activeKeychain = keychain ?? keychainStore
        let storedOwnerHash = try activeKeychain.get(.ownerCredentialHash)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let storedRecoveryKey = try activeKeychain.get(.localRecoveryKey)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !storedOwnerHash.isEmpty,
              AuthService.validateLocalRecoveryKey(storedRecoveryKey) else {
            throw CryptoEngineError.invalidSecret
        }

        // Flush latest in-memory config before snapshotting full SQLite backup extras
        persistSalonConfig()
        let extras = try persistenceStore?.loadBackupExtras(activeShiftSessionId: liveQueue.shiftState.shiftSessionId)
        let fallbackSettings = BackupSalonSettings(
            salonAddress: salonAddress.isEmpty ? nil : salonAddress,
            timezoneIdentifier: timezoneIdentifier,
            floorPresetMode: liveQueue.renderMode.rawValue,
            uiTheme: FairQThemeManager.shared.currentTheme.rawValue,
            seasonalTheme: liveQueue.seasonalTheme.rawValue,
            uniformMode: uniformMode.rawValue,
            uniformColorHex: uniformColorHex,
            floorTileStyle: liveQueue.floorTileStyle.rawValue,
            wallSlatStyle: liveQueue.wallSlatStyle.rawValue,
            ongDiaAltarStyle: liveQueue.ongDiaAltarStyle.rawValue,
            waterFountainStyle: liveQueue.waterFountainStyle.rawValue,
            appointmentReductionPct: liveQueue.appointmentReductionPct,
            bellChimeEnabled: liveQueue.bellChimeEnabled,
            rosterDensity: liveQueue.rosterDensity.rawValue,
            extraSettings: liveQueue.extraSettings.isEmpty ? nil : liveQueue.extraSettings
        )

        let payload = PortableSalonBackupPayload(
            schemaVersion: 1,
            sourcePlatform: "ios",
            salonName: liveQueue.salonName,
            appLanguage: language.rawValue,
            lastResetDate: liveQueue.shiftState.lastResetDate,
            cachedTier: entitlementState.currentTier,
            pendingDowngradeTier: entitlementState.pendingDowngradeTier,
            cloudBackupEnabled: false,
            cloudKeyMode: .password,
            ownerAuthMode: liveQueue.ownerAuthMode,
            ownerCredentialHash: storedOwnerHash,
            localRecoveryKey: storedRecoveryKey,
            shiftState: liveQueue.shiftState,
            pinHashesByTechId: liveQueue.pinHashesByTechId,
            salonSettings: extras?.salonSettings ?? fallbackSettings,
            catalogServices: extras?.catalogServices ?? liveQueue.catalogServices,
            historicalShifts: extras?.historicalShifts,
            historicalServices: extras?.historicalServices ?? (liveQueue.historicalServices.isEmpty ? nil : liveQueue.historicalServices),
            structuredEvents: extras?.structuredEvents
        )
        return (payload, normalizedPassword, liveQueue.salonName, liveQueue.shiftState.shiftDate)
    }

    public func exportEncryptedBackup(
        password: String,
        language: AppLanguage,
        keychain: KeychainStoring? = nil
    ) throws -> URL {
        let ctx = try buildBackupExportContext(password: password, language: language, keychain: keychain)
        let archiveData = try OfflineBackupArchiveService.exportArchive(payload: ctx.payload, password: ctx.normalizedPassword)
        let url = try OfflineBackupArchiveService.stageTemporaryBackupFile(
            archiveData: archiveData,
            salonName: ctx.salonName,
            dateString: ctx.shiftDate
        )
        exportedBackupURL = url
        return url
    }

    /// Offloads 600,000-iteration PBKDF2 key derivation & AES-256-GCM encryption off the main thread.
    public func exportEncryptedBackupAsync(
        password: String,
        language: AppLanguage,
        keychain: KeychainStoring? = nil
    ) async throws -> URL {
        let ctx = try buildBackupExportContext(password: password, language: language, keychain: keychain)
        let url = try await Task.detached(priority: .userInitiated) {
            let archiveData = try OfflineBackupArchiveService.exportArchive(payload: ctx.payload, password: ctx.normalizedPassword)
            return try OfflineBackupArchiveService.stageTemporaryBackupFile(
                archiveData: archiveData,
                salonName: ctx.salonName,
                dateString: ctx.shiftDate
            )
        }.value
        exportedBackupURL = url
        return url
    }

    public func restoreEncryptedBackup(
        from url: URL,
        password: String,
        keychain: KeychainStoring? = nil
    ) async throws -> SafeRestoreOutcome {
        guard let normalizedPassword = TextNormalizer.normalizeBackupPassword(password) else {
            throw CryptoEngineError.invalidSecret
        }
        let activeKeychain = keychain ?? keychainStore
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        let archiveData = try Data(contentsOf: url)
        let coordinator = SafeRestoreCoordinator(
            keychain: activeKeychain,
            storeAdapter: storeAdapter,
            clock: clock
        )
        let tz = TimeZone(identifier: timezoneIdentifier) ?? .current
        let todayLocal = clock.todayLocalDateString(timeZone: tz)
        var cache = entitlementCache
        let outcome = try await coordinator.executeSafeRestore(
            archiveData: archiveData,
            secret: normalizedPassword,
            todayLocalDate: todayLocal,
            initiatedFromOwnerHub: true,
            categoryCCache: &cache
        )
        entitlementCache = cache
        persistEntitlementCache()
        if let persistenceStore {
            persistenceStore.persistRestoredSalon(outcome: outcome)
            if let snapshot = try persistenceStore.loadHydrationSnapshot(keychainStore: activeKeychain, clock: clock) {
                hydrate(from: snapshot)
                return outcome
            }
        }
        liveQueue.salonName = outcome.restoredPayload.salonName
        liveQueue.ownerAuthMode = outcome.restoredPayload.ownerAuthMode
        liveQueue.shiftState = outcome.restoredPayload.shiftState
        entitlementState = outcome.finalSalonState
        if let lang = AppLanguage(rawValue: outcome.restoredPayload.appLanguage) {
            localization?.setLanguage(lang)
        }
        return outcome
    }

    private func syncTechnicianStatusesFromEntitlement() {
        for entTech in entitlementState.technicians {
            if var tech = liveQueue.shiftState.technicians[entTech.id] {
                tech.activeStatus = entTech.activeStatus
                if entTech.activeStatus != .active {
                    tech.isClockedIn = false
                    tech.queueState = .idle
                    tech.clockInTimeMs = nil
                    tech.breakStartedAtMs = nil
                    tech.breakRemark = nil
                }
                liveQueue.shiftState.technicians[entTech.id] = tech
            }
        }
    }

    private func syncEntitlementTechnicians() {
        entitlementState.technicians = liveQueue.shiftState.technicians.values.map {
            let effectiveCreatedAtMs = $0.createdAtMs > 0 ? $0.createdAtMs : ($0.clockInTimeMs ?? 0)
            return EntitlementTechnician(
                id: $0.id,
                activeStatus: $0.activeStatus,
                createdAtMs: effectiveCreatedAtMs,
                isClockedIn: $0.isClockedIn
            )
        }
    }
}

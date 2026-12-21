import Foundation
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
            if !isHydrating { persistSalonConfig() }
        }
    }
    @Published public var uniformColorHex: String = "#6F998E" {
        didSet {
            if liveQueue.uniformColorHex != uniformColorHex {
                liveQueue.uniformColorHex = uniformColorHex
            }
            if !isHydrating { persistSalonConfig() }
        }
    }
    @Published public var omitDollarValuesInPDF: Bool = false
    @Published public var selectedHistoryDate: Date = Date()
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
    public let persistenceStore: SalonDatabaseStore?
    private weak var localization: LocalizationManager?
    private var isHydrating: Bool = false

    public init(
        liveQueue: LiveQueueViewModel,
        entitlementState: SalonEntitlementState = SalonEntitlementState(),
        entitlementCache: CategoryCEntitlementCache = CategoryCEntitlementCache(),
        storeAdapter: StoreAdapter = StoreKit2Adapter(),
        adProvider: (any BannerAdProvider)? = nil,
        clock: ClockProviding = SystemClock(),
        persistenceStore: SalonDatabaseStore? = nil,
        localization: LocalizationManager? = nil
    ) {
        self.liveQueue = liveQueue
        self.entitlementState = entitlementState
        self.entitlementCache = entitlementCache
        self.storeAdapter = storeAdapter
        self.adProvider = adProvider ?? NoOpBannerAdProvider()
        self.clock = clock
        self.persistenceStore = persistenceStore ?? liveQueue.persistenceStore
        self.localization = localization
        self.nextTechCreationSeq = liveQueue.shiftState.technicians.count
        self.liveQueue.uniformMode = self.uniformMode
        self.liveQueue.uniformColorHex = self.uniformColorHex
        self.liveQueue.onConfigChanged = { [weak self] in
            self?.persistSalonConfig()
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
        selectedHistoryDate = Self.dateFromLocalString(snapshot.shiftState.shiftDate, timezoneIdentifier: snapshot.timezoneIdentifier) ?? clock.nowWallClock
        localization?.setLanguage(snapshot.appLanguage)
        if FairQThemeManager.shared.currentTheme != snapshot.uiTheme {
            FairQThemeManager.shared.currentTheme = snapshot.uiTheme
        }
    }

    public func resetInMemoryForFactoryReset() {
        isHydrating = true
        defer { isHydrating = false }

        selectedTab = .salonInfo
        salonAddress = ""
        timezoneIdentifier = TimeZone.current.identifier
        uniformMode = .presetColors
        uniformColorHex = "#6F998E"
        omitDollarValuesInPDF = false
        selectedHistoryDate = clock.nowWallClock
        entitlementState = SalonEntitlementState()
        entitlementCache = CategoryCEntitlementCache()
        entitlementBanners = []
        exportedPDFURL = nil
        exportedBackupURL = nil
        isProcessingPurchase = false
        membershipStatusMessage = nil
        lastErrorMessage = nil
        lastErrorTab = nil
        nextTechCreationSeq = 0
    }

    public func persistSalonConfig() {
        guard !isHydrating, let persistenceStore else { return }
        let snapshot = SalonConfigUpdateSnapshot(
            salonName: liveQueue.salonName,
            salonAddress: salonAddress,
            timezoneIdentifier: timezoneIdentifier,
            appLanguage: localization?.language ?? .en,
            renderMode: liveQueue.renderMode,
            uiTheme: FairQThemeManager.shared.currentTheme,
            seasonalTheme: liveQueue.seasonalTheme,
            uniformMode: uniformMode,
            uniformColorHex: uniformColorHex,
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
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: timezoneIdentifier) ?? .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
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
        let names = liveQueue.shiftState.technicians.mapValues(\.displayName)
        if let persisted = persistenceStore?.loadHistoricalShift(forShiftDate: targetDate, techNamesById: names) {
            return persisted
        }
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
        return SalonDatabaseStore.HistoricalShiftData(summary: summary, events: [])
    }

    // MARK: - Tab 1: Salon Information & Timezone Change Guard

    public func updateTimezone(to newTimezoneId: String) {
        guard let oldTZ = TimeZone(identifier: timezoneIdentifier),
              let newTZ = TimeZone(identifier: newTimezoneId) else { return }
        let preDate = clock.todayLocalDateString(timeZone: oldTZ)
        let postDate = clock.todayLocalDateString(timeZone: newTZ)
        let nowMs = Int64(clock.nowWallClock.timeIntervalSince1970 * 1000)

        let prevSessionId = liveQueue.shiftState.shiftSessionId
        let outcome = MidnightResetEngine.applyTimezoneChangeGuard(
            preChangeTodayLocalDate: preDate,
            postChangeTodayLocalDate: postDate,
            nowMs: nowMs,
            state: &liveQueue.shiftState
        )
        timezoneIdentifier = newTimezoneId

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
            persistenceStore?.recordMidnightReset(
                closedShiftSessionId: prevSessionId,
                newShiftSessionId: newSessionId,
                newShiftDate: liveQueue.shiftState.shiftDate,
                state: liveQueue.shiftState,
                pinHashesByTechId: liveQueue.pinHashesByTechId,
                nowMs: nowMs
            )
        }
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
        nextTechCreationSeq += 1

        let tech = QueuedTechnician(
            id: UUID().uuidString,
            displayName: normalized,
            presetId: presetId,
            activeStatus: .active
        )
        liveQueue.shiftState.technicians[tech.id] = tech
        if let pinHash = try? CryptoEngine.hashCredential(pin4) {
            liveQueue.pinHashesByTechId[tech.id] = pinHash
        }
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
            if let pinHash = try? CryptoEngine.hashCredential(pin4) {
                liveQueue.pinHashesByTechId[techId] = pinHash
                liveQueue.authService.resetTechLockout(techId: techId)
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
        if let pinHash = try? CryptoEngine.hashCredential(pin) {
            liveQueue.pinHashesByTechId[techId] = pinHash
        }
        liveQueue.authService.resetTechLockout(techId: techId)
        persistenceStore?.persistQueueState(liveQueue.shiftState, pinHashesByTechId: liveQueue.pinHashesByTechId)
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

    public func exportActiveShiftPDF(localization: LocalizationManager, bundle: Bundle = .main) throws -> URL {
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
        let options = ShiftPDFExportOptions(
            salonName: liveQueue.salonName,
            language: localization.language,
            omitDollarValues: omitDollarValuesInPDF
        )
        let pdfData = try BundledFontPDFExporter.renderShiftReportPDF(
            summary: summary,
            renderedEvents: renderedEvents,
            options: options,
            bundle: bundle
        )
        let safeSalon = liveQueue.salonName.replacingOccurrences(of: " ", with: "_")
        let url = try BundledFontPDFExporter.writeTemporaryPDF(
            data: pdfData,
            fileName: "\(safeSalon)_\(summary.shiftDate).pdf"
        )
        exportedPDFURL = url
        return url
    }

    // MARK: - Tab 5: Membership Refresh / Purchase / Restore

    public func purchaseSubscription(productId: String) async {
        guard !isProcessingPurchase else { return }
        isProcessingPurchase = true
        membershipStatusMessage = nil
        defer { isProcessingPurchase = false }

        let result = await storeAdapter.purchase(productId: productId)
        switch result {
        case .purchased(let snapshot):
            let transition = EntitlementStateMachine.applyOnlineRefresh(
                snapshot: snapshot,
                cache: &entitlementCache,
                salonState: &entitlementState
            )
            entitlementBanners = transition.banners
            syncTechnicianStatusesFromEntitlement()
            persistenceStore?.persistQueueState(liveQueue.shiftState, pinHashesByTechId: liveQueue.pinHashesByTechId)
            persistSalonConfig()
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
            let transition = EntitlementStateMachine.applyOnlineRefresh(
                snapshot: snapshot,
                cache: &entitlementCache,
                salonState: &entitlementState
            )
            entitlementBanners = transition.banners
            syncTechnicianStatusesFromEntitlement()
            persistenceStore?.persistQueueState(liveQueue.shiftState, pinHashesByTechId: liveQueue.pinHashesByTechId)
            persistSalonConfig()
            membershipStatusMessage = "Purchases restored (\(entitlementState.currentTier.rawValue.capitalized))."
        case .unreachable:
            membershipStatusMessage = "Unable to reach the App Store. Check your internet connection and try again."
        }
    }

    // MARK: - Tab 6: Encrypted Backup Export & Safe Restore

    public func exportEncryptedBackup(
        password: String,
        language: AppLanguage,
        keychain: KeychainStoring = KeychainStore()
    ) throws -> URL {
        guard let normalizedPassword = TextNormalizer.normalizeBackupPassword(password) else {
            throw CryptoEngineError.invalidSecret
        }
        let storedOwnerHash: String? = (try? keychain.get(.ownerCredentialHash)) ?? nil
        let storedRecoveryKey: String? = (try? keychain.get(.localRecoveryKey)) ?? nil
        let ownerHash = storedOwnerHash ?? ""
        let recoveryKey = storedRecoveryKey ?? ""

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
            ownerCredentialHash: ownerHash,
            localRecoveryKey: recoveryKey,
            shiftState: liveQueue.shiftState,
            pinHashesByTechId: liveQueue.pinHashesByTechId
        )
        let archiveData = try OfflineBackupArchiveService.exportArchive(payload: payload, password: normalizedPassword)
        let url = try OfflineBackupArchiveService.stageTemporaryBackupFile(
            archiveData: archiveData,
            salonName: liveQueue.salonName,
            dateString: liveQueue.shiftState.shiftDate
        )
        exportedBackupURL = url
        return url
    }

    public func restoreEncryptedBackup(
        from url: URL,
        password: String,
        keychain: KeychainStoring = KeychainStore()
    ) async throws -> SafeRestoreOutcome {
        guard let normalizedPassword = TextNormalizer.normalizeBackupPassword(password) else {
            throw CryptoEngineError.invalidSecret
        }
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        let archiveData = try Data(contentsOf: url)
        let coordinator = SafeRestoreCoordinator(
            keychain: keychain,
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
        if let persistenceStore {
            persistenceStore.persistRestoredSalon(outcome: outcome)
            if let snapshot = try persistenceStore.loadHydrationSnapshot(keychainStore: keychain, clock: clock) {
                hydrate(from: snapshot)
                return outcome
            }
        }
        liveQueue.salonName = outcome.restoredPayload.salonName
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
                liveQueue.shiftState.technicians[entTech.id] = tech
            }
        }
    }

    private func syncEntitlementTechnicians() {
        entitlementState.technicians = liveQueue.shiftState.technicians.values.map {
            EntitlementTechnician(
                id: $0.id,
                activeStatus: $0.activeStatus,
                createdAtMs: $0.clockInTimeMs ?? 0,
                isClockedIn: $0.isClockedIn
            )
        }
    }
}

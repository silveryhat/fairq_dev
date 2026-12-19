import Foundation
import SwiftUI

public enum OwnerHubTab: String, CaseIterable, Identifiable {
    case dashboard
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
    @Published public var selectedTab: OwnerHubTab = .dashboard
    @Published public var salonAddress: String = ""
    @Published public var timezoneIdentifier: String = TimeZone.current.identifier
    @Published public var uniformMode: UniformMode = .presetColors
    @Published public var uniformColorHex: String = "#6F998E"
    @Published public var omitDollarValuesInPDF: Bool = false
    @Published public var entitlementState: SalonEntitlementState
    @Published public var entitlementCache: CategoryCEntitlementCache
    @Published public var entitlementBanners: [EntitlementBanner] = []
    @Published public var exportedPDFURL: URL?
    @Published public var lastErrorMessage: String?
    @Published public var nextTechCreationSeq: Int = 0

    public var liveQueue: LiveQueueViewModel
    public let storeAdapter: StoreAdapter
    public let adProvider: any BannerAdProvider
    public let clock: ClockProviding

    public init(
        liveQueue: LiveQueueViewModel,
        entitlementState: SalonEntitlementState = SalonEntitlementState(),
        entitlementCache: CategoryCEntitlementCache = CategoryCEntitlementCache(),
        storeAdapter: StoreAdapter = StoreKit2Adapter(),
        adProvider: (any BannerAdProvider)? = nil,
        clock: ClockProviding = SystemClock()
    ) {
        self.liveQueue = liveQueue
        self.entitlementState = entitlementState
        self.entitlementCache = entitlementCache
        self.storeAdapter = storeAdapter
        self.adProvider = adProvider ?? NoOpBannerAdProvider()
        self.clock = clock
        self.nextTechCreationSeq = liveQueue.shiftState.technicians.count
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

    // MARK: - Tab 1: Salon Information & Timezone Change Guard

    public func updateTimezone(to newTimezoneId: String) {
        guard let oldTZ = TimeZone(identifier: timezoneIdentifier),
              let newTZ = TimeZone(identifier: newTimezoneId) else { return }
        let preDate = clock.todayLocalDateString(timeZone: oldTZ)
        let postDate = clock.todayLocalDateString(timeZone: newTZ)
        let nowMs = Int64(clock.nowWallClock.timeIntervalSince1970 * 1000)

        _ = MidnightResetEngine.applyTimezoneChangeGuard(
            preChangeTodayLocalDate: preDate,
            postChangeTodayLocalDate: postDate,
            nowMs: nowMs,
            state: &liveQueue.shiftState
        )
        timezoneIdentifier = newTimezoneId
    }

    public func setLateRuleEnabled(_ enabled: Bool) {
        FairTurnQueueEngine.setLateRuleEnabled(enabled, state: &liveQueue.shiftState)
    }

    public func setLateRuleGraceMinutes(_ minutes: Int) {
        liveQueue.shiftState.lateRule.graceMinutes = min(max(minutes, 0), 120)
    }

    // MARK: - Tab 2: My Technicians (Deterministic Starter Preset, Soft-Delete, Compaction & Reactivation)

    @discardableResult
    public func addTechnician(displayName: String, pin4: String) -> QueuedTechnician? {
        guard let normalized = TextNormalizer.normalizeSingleLine(displayName) else {
            lastErrorMessage = "Technician name cannot be blank."
            return nil
        }
        guard AuthService.validateTechPin(pin4) else {
            lastErrorMessage = "Technician PIN must be 4 digits."
            return nil
        }
        let activeCount = liveQueue.shiftState.technicians.values.filter { $0.activeStatus == .active }.count
        guard activeCount < entitlementState.effectiveTechnicianCap else {
            lastErrorMessage = "Technician quota reached (\(entitlementState.effectiveTechnicianCap)). Upgrade in Membership."
            return nil
        }

        let presetId = SalonConstants.starterPresetId(forCreationSeq: nextTechCreationSeq)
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
        lastErrorMessage = nil
        return tech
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
            lastErrorMessage = nil
            return true
        } catch {
            lastErrorMessage = "Finish, Modify, or Transfer active/queued services before deleting this technician."
            return false
        }
    }

    public func reactivatePausedTechnician(techId: String) -> Bool {
        guard var tech = liveQueue.shiftState.technicians[techId], tech.activeStatus == .pausedDowngrade else {
            return false
        }
        let activeCount = liveQueue.shiftState.technicians.values.filter { $0.activeStatus == .active }.count
        guard activeCount < entitlementState.effectiveTechnicianCap else {
            lastErrorMessage = "Quota reached (\(entitlementState.effectiveTechnicianCap))."
            return false
        }
        tech.activeStatus = .active
        liveQueue.shiftState.technicians[techId] = tech
        syncEntitlementTechnicians()
        lastErrorMessage = nil
        return true
    }

    public func regenerateTechPin(techId: String) -> String {
        let pin = String(format: "%04d", Int.random(in: 0...9999))
        if let pinHash = try? CryptoEngine.hashCredential(pin) {
            liveQueue.pinHashesByTechId[techId] = pinHash
        }
        liveQueue.authService.resetTechLockout(techId: techId)
        return pin
    }

    // MARK: - Tab 3: Salon Services

    public func addService(name: String, priceCents: Int, stationType: StationType, categoryName: String) -> Bool {
        guard let normalized = TextNormalizer.normalizeSingleLine(name), priceCents >= 0 else {
            lastErrorMessage = "Invalid service name or price."
            return false
        }
        let duplicate = liveQueue.catalogServices.contains {
            $0.name.trimmingCharacters(in: .whitespacesAndNewlines)
                .caseInsensitiveCompare(normalized) == .orderedSame
        }
        guard !duplicate else {
            lastErrorMessage = "A service with that name already exists."
            return false
        }
        liveQueue.catalogServices.append(
            CatalogServiceOption(
                id: UUID().uuidString,
                categoryName: categoryName,
                name: normalized,
                priceCents: priceCents,
                customBaseTenths: nil,
                stationType: stationType
            )
        )
        lastErrorMessage = nil
        return true
    }

    // MARK: - Tab 4: Bundled-Font PDF Export

    public func exportActiveShiftPDF(localization: LocalizationManager, bundle: Bundle = .main) throws -> URL {
        let summary = activeShiftMetrics
        let renderedEvents = liveQueue.eventLog.reversed().map { entry -> String in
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

    // MARK: - Tab 5: Membership Refresh / Restore

    public func restorePurchases() async {
        let result = await storeAdapter.restorePurchases()
        if case .online(let snapshot) = result {
            let transition = EntitlementStateMachine.applyOnlineRefresh(
                snapshot: snapshot,
                cache: &entitlementCache,
                salonState: &entitlementState
            )
            entitlementBanners = transition.banners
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

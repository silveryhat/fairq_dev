import Combine
import Foundation
import GRDB
import SwiftUI

public enum TechnicianPortalTab: String, CaseIterable, Identifiable, Sendable {
    case profileEditor
    case records

    public var id: String { rawValue }
}

public enum TechnicianRecordsWindow: Int, CaseIterable, Identifiable, Sendable {
    case days30 = 30
    case days60 = 60
    case days90 = 90

    public var id: Int { rawValue }

    public var localizationKey: String {
        switch self {
        case .days30: return "portal.records.days_30"
        case .days60: return "portal.records.days_60"
        case .days90: return "portal.records.days_90"
        }
    }
}

public enum CharacterPresetGender: String, CaseIterable, Identifiable, Sendable {
    case female
    case male

    public var id: String { rawValue }
}

public struct CuratedCharacterPreset: Identifiable, Equatable, Sendable {
    public var id: String { presetId }
    public let presetId: String
    public let gender: CharacterPresetGender
    public let displayLabel: String

    /// All 12 curated 2.5D character presets (6 Female, 6 Male) matching `SalonConstants.starterPresetIds`.
    public static let allPresets: [CuratedCharacterPreset] = [
        CuratedCharacterPreset(presetId: "tech_f_01", gender: .female, displayLabel: "Preset F1"),
        CuratedCharacterPreset(presetId: "tech_f_02", gender: .female, displayLabel: "Preset F2"),
        CuratedCharacterPreset(presetId: "tech_f_03", gender: .female, displayLabel: "Preset F3"),
        CuratedCharacterPreset(presetId: "tech_f_04", gender: .female, displayLabel: "Preset F4"),
        CuratedCharacterPreset(presetId: "tech_f_05", gender: .female, displayLabel: "Preset F5"),
        CuratedCharacterPreset(presetId: "tech_f_06", gender: .female, displayLabel: "Preset F6"),
        CuratedCharacterPreset(presetId: "tech_m_01", gender: .male, displayLabel: "Preset M1"),
        CuratedCharacterPreset(presetId: "tech_m_02", gender: .male, displayLabel: "Preset M2"),
        CuratedCharacterPreset(presetId: "tech_m_03", gender: .male, displayLabel: "Preset M3"),
        CuratedCharacterPreset(presetId: "tech_m_04", gender: .male, displayLabel: "Preset M4"),
        CuratedCharacterPreset(presetId: "tech_m_05", gender: .male, displayLabel: "Preset M5"),
        CuratedCharacterPreset(presetId: "tech_m_06", gender: .male, displayLabel: "Preset M6")
    ]
}

public struct TechnicianRecordEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let shiftSessionId: String
    public let serviceName: String
    public let creditedTenths: Int
    public let status: AssignmentStatus
    public let timestampMs: Int64
    public let serviceSequenceId: Int

    @MainActor
    public func localizedEventText(techName: String, localization: LocalizationManager) -> String {
        let payload = StructuredEventPayload(
            type: .serviceCompletedNoPrice,
            parameters: [
                "tech": techName,
                "service": serviceName,
                "pts": QueueMath.formatTenths(creditedTenths)
            ]
        )
        return localization.renderEvent(payload)
    }
}

public struct TechnicianRecordsSummary: Equatable, Sendable {
    public let window: TechnicianRecordsWindow
    public let totalTurns: Int
    public let totalTenths: Int
    public let entries: [TechnicianRecordEntry]
}

/// ViewModel for Role 3 — Technician Self-Service Portal (Section 3 & Section 5E):
/// - 2D Avatar Picker (`active` + `paused_downgrade`, strictly excluding `deleted`)
/// - Per-technician 4-digit PIN authentication (15s inactivity timeout + 30s lockout via `AuthService`)
/// - My Profile (single-line normalized display name + 4-digit PIN change without cross-tech uniqueness check)
/// - 2.5D Curated Character Preset Picker (12 Female/Male presets, live cache refresh, Uniform Mode notice)
/// - My Records (30 / 60 / 90 days personal TURN pts & history using Tab 4's Split Ledger rules)
@MainActor
public final class TechnicianPortalViewModel: ObservableObject {
    @Published public var authenticatedTechId: String?
    @Published public var selectedTab: TechnicianPortalTab = .profileEditor
    @Published public var recordsWindow: TechnicianRecordsWindow = .days30
    @Published public var selectedGenderFilter: CharacterPresetGender = .female
    @Published public var isChangePinFormOpen: Bool = false
    @Published public var pendingAuthRequest: AdaptiveAuthRequest?
    @Published public var statusMessage: String?
    @Published public var errorMessage: String?

    public let liveQueue: LiveQueueViewModel
    public let databaseManager: DatabaseManager?
    public let adProvider: any BannerAdProvider
    public let clock: ClockProviding
    public let currentTierProvider: @MainActor () -> SubscriptionTier
    public let uniformModeProvider: @MainActor () -> UniformMode
    public let uniformColorHexProvider: @MainActor () -> String
    public let onCategoryAMutation: (@MainActor () -> Void)?
    public let pbkdf2Iterations: UInt32
    private var cancellables: Set<AnyCancellable> = []

    public init(
        liveQueue: LiveQueueViewModel,
        databaseManager: DatabaseManager? = nil,
        adProvider: (any BannerAdProvider)? = nil,
        clock: ClockProviding = SystemClock(),
        currentTierProvider: @escaping @MainActor () -> SubscriptionTier = { .free },
        uniformModeProvider: @escaping @MainActor () -> UniformMode = { .presetColors },
        uniformColorHexProvider: @escaping @MainActor () -> String = { "#6F998E" },
        onCategoryAMutation: (@MainActor () -> Void)? = nil,
        pbkdf2Iterations: UInt32 = CryptoEngine.pbkdf2Iterations
    ) {
        self.liveQueue = liveQueue
        self.databaseManager = databaseManager
        self.adProvider = adProvider ?? NoOpBannerAdProvider()
        self.clock = clock
        self.currentTierProvider = currentTierProvider
        self.uniformModeProvider = uniformModeProvider
        self.uniformColorHexProvider = uniformColorHexProvider
        self.onCategoryAMutation = onCategoryAMutation
        self.pbkdf2Iterations = pbkdf2Iterations
        self.liveQueue.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
    }

    // MARK: - 2D Avatar Picker Eligibility

    /// Eligible technicians for the 2D Avatar Picker: `active` and `paused_downgrade` only (`deleted` excluded).
    public var eligibleTechnicians: [QueuedTechnician] {
        liveQueue.shiftState.technicians.values
            .filter { $0.activeStatus == .active || $0.activeStatus == .pausedDowngrade }
            .sorted { lhs, rhs in
                let cmp = lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName)
                if cmp != .orderedSame { return cmp == .orderedAscending }
                return lhs.id < rhs.id
            }
    }

    public var authenticatedTechnician: QueuedTechnician? {
        guard let techId = authenticatedTechId,
              let tech = liveQueue.shiftState.technicians[techId],
              tech.activeStatus != .deleted else {
            return nil
        }
        return tech
    }

    public var isUniformModeActive: Bool {
        uniformModeProvider() == .salonUniform
    }

    public var uniformColorHex: String {
        uniformColorHexProvider()
    }

    public var currentTier: SubscriptionTier {
        currentTierProvider()
    }

    public func shouldShowBannerAd(isOnline: Bool) -> Bool {
        guard authenticatedTechnician != nil else { return false }
        return AdVisibilityPolicy.shouldShowBannerAd(
            currentTier: currentTier,
            screen: .authenticatedTechnicianPortal,
            isOnline: isOnline,
            isSensitiveModalOrSheetOpen: isChangePinFormOpen || pendingAuthRequest != nil
        )
    }

    // MARK: - Avatar Selection & PIN Auth

    @discardableResult
    public func requestAccess(for techId: String) -> Bool {
        guard let tech = liveQueue.shiftState.technicians[techId],
              tech.activeStatus == .active || tech.activeStatus == .pausedDowngrade else {
            errorMessage = "This technician profile is unavailable."
            return false
        }
        guard let storedHash = liveQueue.pinHashesByTechId[techId], !storedHash.isEmpty else {
            errorMessage = "No 4-digit PIN is configured for \(tech.displayName)."
            return false
        }
        errorMessage = nil
        statusMessage = nil
        pendingAuthRequest = AdaptiveAuthRequest(
            title: "\(tech.displayName) — PIN",
            mode: .techPinOnly(techId: tech.id, techName: tech.displayName, storedHash: storedHash),
            onAuthorized: { [weak self] in
                guard let self else { return }
                self.authenticatedTechId = tech.id
                self.selectedTab = .profileEditor
                self.isChangePinFormOpen = false
                self.selectedGenderFilter = tech.presetId.hasPrefix("tech_m_") ? .male : .female
                self.pendingAuthRequest = nil
                self.errorMessage = nil
                self.statusMessage = nil
            }
        )
        return true
    }

    public func signOut() {
        authenticatedTechId = nil
        isChangePinFormOpen = false
        pendingAuthRequest = nil
        errorMessage = nil
        statusMessage = nil
    }

    // MARK: - My Profile

    @discardableResult
    public func updateDisplayName(_ rawName: String) -> Bool {
        guard let techId = authenticatedTechId,
              var tech = liveQueue.shiftState.technicians[techId],
              tech.activeStatus != .deleted else {
            errorMessage = "Technician session is not active."
            return false
        }
        guard let normalized = TextNormalizer.normalizeSingleLine(rawName) else {
            errorMessage = "Display name cannot be blank."
            return false
        }
        tech.displayName = normalized
        liveQueue.shiftState.technicians[techId] = tech
        persistTechnicianProfileUpdate(techId: techId, displayName: normalized, presetId: nil, pinHash: nil)
        onCategoryAMutation?()
        errorMessage = nil
        statusMessage = "Display name updated."
        return true
    }

    /// Changes the authenticated technician's 4-digit PIN.
    /// Explicitly does NOT check cross-technician PIN uniqueness per Section 5E.
    @discardableResult
    public func changePin(newPin: String, confirmPin: String) -> Bool {
        guard let techId = authenticatedTechId,
              let tech = liveQueue.shiftState.technicians[techId],
              tech.activeStatus != .deleted else {
            errorMessage = "Technician session is not active."
            return false
        }
        guard AuthService.validateTechPin(newPin) else {
            errorMessage = "PIN must be exactly 4 digits."
            return false
        }
        guard newPin == confirmPin else {
            errorMessage = "PIN confirmation does not match."
            return false
        }
        do {
            let newHash = try CryptoEngine.hashCredential(newPin, iterations: pbkdf2Iterations)
            liveQueue.pinHashesByTechId[techId] = newHash
            liveQueue.authService.resetTechLockout(techId: techId)
            persistTechnicianProfileUpdate(techId: techId, displayName: nil, presetId: nil, pinHash: newHash)
            onCategoryAMutation?()
            isChangePinFormOpen = false
            errorMessage = nil
            statusMessage = "4-digit PIN updated."
            return true
        } catch {
            errorMessage = "Failed to update PIN."
            return false
        }
    }

    // MARK: - 2.5D Curated Character Preset Picker

    @discardableResult
    public func selectCharacterPreset(_ presetId: String) -> Bool {
        guard let techId = authenticatedTechId,
              var tech = liveQueue.shiftState.technicians[techId],
              tech.activeStatus != .deleted else {
            errorMessage = "Technician session is not active."
            return false
        }
        guard SalonConstants.starterPresetIds.contains(presetId) else {
            errorMessage = "Unknown character preset."
            return false
        }

        let previousPresetId = tech.presetId
        tech.presetId = presetId
        liveQueue.shiftState.technicians[techId] = tech

        // Live cache refresh: evict old preset textures if no other active tech uses them,
        // and warm the new preset's 2D bust portrait + idle sheet for immediate floor/roster updates.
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

        persistTechnicianProfileUpdate(techId: techId, displayName: nil, presetId: presetId, pinHash: nil)
        onCategoryAMutation?()
        errorMessage = nil
        statusMessage = "Character appearance updated."
        return true
    }

    // MARK: - My Records (30 / 60 / 90 Days)

    /// Computes personal TURN pts history and totals for `window` (30, 60, or 90 days)
    /// using Tab 4's non-voided Split Ledger rules where the technician holds `> 0` credited pts.
    public func recordsSummary(for window: TechnicianRecordsWindow? = nil) -> TechnicianRecordsSummary {
        let effectiveWindow = window ?? recordsWindow
        guard let techId = authenticatedTechId else {
            return TechnicianRecordsSummary(window: effectiveWindow, totalTurns: 0, totalTenths: 0, entries: [])
        }

        let nowMs = Int64(clock.nowWallClock.timeIntervalSince1970 * 1000)
        let windowMs = Int64(effectiveWindow.rawValue) * 86_400_000
        let cutoffMs = nowMs - windowMs
        let activeSessionId = liveQueue.shiftState.shiftSessionId

        // Merge live shift services and historical services, deduplicating by service ID.
        var mergedById: [String: QueueServiceItem] = [:]
        for svc in liveQueue.historicalServices {
            mergedById[svc.id] = svc
        }
        for svc in liveQueue.shiftState.services.values {
            mergedById[svc.id] = svc
        }

        var entries: [TechnicianRecordEntry] = []
        var totalTenths = 0

        for svc in mergedById.values {
            let isInProgressSession = (svc.shiftSessionId == activeSessionId)
            let countableStatuses: Set<AssignmentStatus> = isInProgressSession
                ? [.finished, .autoClosed, .active, .queued]
                : [.finished, .autoClosed]
            guard countableStatuses.contains(svc.status) else { continue }

            let timestampMs = svc.finishedAtMs ?? svc.createdAtMs
            guard timestampMs >= cutoffMs && timestampMs <= nowMs else { continue }

            let credited = svc.splitLedger
                .filter { $0.techId == techId && $0.creditedTenths > 0 }
                .reduce(0) { $0 + $1.creditedTenths }
            guard credited > 0 else { continue }

            totalTenths += credited
            entries.append(
                TechnicianRecordEntry(
                    id: svc.id,
                    shiftSessionId: svc.shiftSessionId,
                    serviceName: svc.serviceName,
                    creditedTenths: credited,
                    status: svc.status,
                    timestampMs: timestampMs,
                    serviceSequenceId: svc.serviceSequenceId
                )
            )
        }

        entries.sort { lhs, rhs in
            if lhs.timestampMs != rhs.timestampMs { return lhs.timestampMs > rhs.timestampMs }
            return lhs.serviceSequenceId > rhs.serviceSequenceId
        }

        return TechnicianRecordsSummary(
            window: effectiveWindow,
            totalTurns: entries.count,
            totalTenths: totalTenths,
            entries: entries
        )
    }

    // MARK: - Persistence Helper

    private func persistTechnicianProfileUpdate(
        techId: String,
        displayName: String?,
        presetId: String?,
        pinHash: String?
    ) {
        guard let db = databaseManager, !db.isDatabaseClosed else { return }
        let updatedAtMs = Int64(clock.nowWallClock.timeIntervalSince1970 * 1000)
        do {
            try db.dbQueue.write { conn in
                if var record = try TechnicianRecord.fetchOne(conn, key: techId) {
                    if let displayName { record.displayName = displayName }
                    if let presetId { record.presetId = presetId }
                    if let pinHash { record.pinHash = pinHash }
                    record.updatedAtMs = updatedAtMs
                    try record.update(conn)
                }
            }
        } catch {
            NSLog("[FairQ Portal] Failed persisting technician profile update: %@", error.localizedDescription)
            errorMessage = "Could not save profile changes. Please try again."
        }
    }
}

import AudioToolbox
import Foundation
import Security
import SwiftUI

public enum RosterDensity: String, CaseIterable, Codable, Equatable, Sendable {
    case compact
    case normal
    case full
}

public struct CatalogServiceOption: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let categoryName: String
    public let name: String
    public let priceCents: Int
    public let customBaseTenths: Int?
    public let stationType: StationType

    public var baseTenths: Int {
        customBaseTenths ?? QueueMath.baseTenths(priceCents: priceCents)
    }
}

public struct LiveQueueEventEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let event: StructuredEventPayload
    public let timestamp: Date
}

public enum QueueActiveModal: Identifiable, Equatable {
    case clockIn
    case assign
    case finish(techId: String)
    case modify(techId: String)
    case transfer(techId: String)
    case breakPrompt(techId: String)
    case eventLog
    case liveDisplay

    public var id: String {
        switch self {
        case .clockIn: return "clockIn"
        case .assign: return "assign"
        case .finish(let id): return "finish_\(id)"
        case .modify(let id): return "modify_\(id)"
        case .transfer(let id): return "transfer_\(id)"
        case .breakPrompt(let id): return "break_\(id)"
        case .eventLog: return "eventLog"
        case .liveDisplay: return "liveDisplay"
        }
    }
}

public enum AdaptiveAuthMode: Equatable {
    case techPinOnly(techId: String, techName: String, storedHash: String)
    case ownerOnly(ownerMode: OwnerAuthMode, context: AuthPromptContext)
}

public struct AdaptiveAuthRequest: Identifiable {
    public let id = UUID()
    public let title: String
    public let mode: AdaptiveAuthMode
    public let onAuthorized: () -> Void
}

@MainActor
public final class LiveQueueViewModel: ObservableObject {
    @Published public var salonName: String {
        didSet { if !isHydrating { onConfigChanged?() } }
    }
    @Published public var shiftState: ShiftState {
        didSet { cachedRosterSnapshot = nil }
    }
    @Published public var stationMap: StationAssignmentMap
    @Published public var renderMode: FloorRenderMode = .live {
        didSet { if !isHydrating { onConfigChanged?() } }
    }
    @Published public var rosterDensity: RosterDensity = .normal {
        didSet { if !isHydrating { onConfigChanged?() } }
    }
    @Published public var seasonalTheme: SeasonalFloorTheme = .none {
        didSet { if !isHydrating { onConfigChanged?() } }
    }
    @Published public var uniformMode: UniformMode = .presetColors
    @Published public var uniformColorHex: String = "#6F998E"
    @Published public var floorTileStyle: FloorTileStyle = .oakPlank {
        didSet {
            if !isEphemeral {
                UserDefaults.standard.set(floorTileStyle.rawValue, forKey: "fairq.floor_tile_style")
                if !isHydrating { onConfigChanged?() }
            }
        }
    }
    @Published public var wallSlatStyle: WallSlatStyle = .warmOak {
        didSet {
            if !isEphemeral {
                UserDefaults.standard.set(wallSlatStyle.rawValue, forKey: "fairq.wall_slat_style")
                if !isHydrating { onConfigChanged?() }
            }
        }
    }
    @Published public var ongDiaAltarStyle: OngDiaAltarStyle = .none {
        didSet {
            if !isEphemeral {
                UserDefaults.standard.set(ongDiaAltarStyle.rawValue, forKey: "fairq.ong_dia_altar_style")
                if !isHydrating { onConfigChanged?() }
            }
        }
    }
    @Published public var waterFountainStyle: WaterFountainStyle = .none {
        didSet {
            if !isEphemeral {
                UserDefaults.standard.set(waterFountainStyle.rawValue, forKey: "fairq.water_fountain_style")
                if !isHydrating { onConfigChanged?() }
            }
        }
    }
    /// Open key-value bag for future feature settings (persisted in SQLite `extra_settings_json` and `.fairqbackup`).
    @Published public var extraSettings: [String: String] = [:] {
        didSet { if !isHydrating && !isEphemeral { onConfigChanged?() } }
    }
    @Published public var ownerAuthMode: OwnerAuthMode = .pin6 {
        didSet { if !isHydrating && !isEphemeral { onConfigChanged?() } }
    }
    @Published public var bellChimeEnabled: Bool = true {
        didSet { if !isHydrating { onConfigChanged?() } }
    }
    @Published public var keepScreenAwakeWhenClockedIn: Bool = true {
        didSet {
            if !isEphemeral {
                UserDefaults.standard.set(keepScreenAwakeWhenClockedIn, forKey: "fairq.keep_screen_awake")
            }
        }
    }
    @Published public var appointmentReductionPct: Int = 0 {
        didSet { if !isHydrating { onConfigChanged?() } }
    }
    @Published public var eventLog: [LiveQueueEventEntry] = []
    @Published public var highlightedTechIds: Set<String> = []
    @Published public var scrollToTechId: String?
    @Published public var scrollToTechEventToken: UUID = UUID()
    @Published public var activeModal: QueueActiveModal?
    @Published public var activeAuthRequest: AdaptiveAuthRequest?
    @Published public var catalogServices: [CatalogServiceOption]
    @Published public var tapReactionByTechId: [String: String] = [:]
    @Published public var isExternallyObscured: Bool = false
    @Published public var lastErrorMessage: String?
    /// Active salon timezone identifier used for clock-in late-rule evaluation.
    public var timezoneIdentifier: String = TimeZone.current.identifier
    /// Category (A) PBKDF2-HMAC-SHA256 hashes keyed by `techId` (never stores plaintext PINs).
    @Published public var pinHashesByTechId: [String: String] = [:]
    /// Archived historical services across prior shift sessions (for Tab 4 & Technician Portal My Records).
    @Published public var historicalServices: [QueueServiceItem] = []

    private var cachedRosterSnapshot: RosterSnapshot?
    private var tapReactionIndexByTechId: [String: Int] = [:]
    private var tapReactionTokenByTechId: [String: UUID] = [:]
    private var highlightTokenByTechId: [String: UUID] = [:]

    public let furnitureStore: FurnitureSpriteStore?
    public let characterCache: CharacterSpriteSheetCache?
    public let aquarium: AquariumSimulation
    public let authService: AuthService
    public let persistenceStore: SalonDatabaseStore?
    public let isEphemeral: Bool
    public var onConfigChanged: (() -> Void)?
    private var isHydrating: Bool = false

    public init(
        salonName: String = "Royal Nail & Spa",
        shiftState: ShiftState = ShiftState(),
        stationMap: StationAssignmentMap = StationAssignmentMap(),
        catalogServices: [CatalogServiceOption] = LiveQueueViewModel.defaultStarterCatalog(),
        furnitureStore: FurnitureSpriteStore? = try? FurnitureSpriteStore.fromMainBundle(),
        characterCache: CharacterSpriteSheetCache? = try? CharacterSpriteSheetCache.fromMainBundle(),
        aquarium: AquariumSimulation = AquariumSimulation(),
        authService: AuthService = AuthService(),
        ownerAuthMode: OwnerAuthMode = .pin6,
        persistenceStore: SalonDatabaseStore? = nil,
        isEphemeral: Bool = false
    ) {
        self.salonName = salonName
        self.shiftState = shiftState
        self.stationMap = stationMap
        self.catalogServices = catalogServices
        self.furnitureStore = furnitureStore
        self.characterCache = characterCache
        self.aquarium = aquarium
        self.authService = authService
        self.ownerAuthMode = ownerAuthMode
        self.persistenceStore = persistenceStore
        self.isEphemeral = isEphemeral

        if !isEphemeral {
            self.isHydrating = true
            if let raw = UserDefaults.standard.string(forKey: "fairq.floor_tile_style"),
               let saved = FloorTileStyle(rawValue: raw) {
                self.floorTileStyle = saved
            }
            if let raw = UserDefaults.standard.string(forKey: "fairq.wall_slat_style"),
               let saved = WallSlatStyle(rawValue: raw) {
                self.wallSlatStyle = saved
            }
            if let raw = UserDefaults.standard.string(forKey: "fairq.ong_dia_altar_style"),
               let saved = OngDiaAltarStyle(rawValue: raw) {
                self.ongDiaAltarStyle = saved
            }
            if let raw = UserDefaults.standard.string(forKey: "fairq.water_fountain_style"),
               let saved = WaterFountainStyle(rawValue: raw) {
                self.waterFountainStyle = saved
            }
            if UserDefaults.standard.object(forKey: "fairq.keep_screen_awake") != nil {
                self.keepScreenAwakeWhenClockedIn = UserDefaults.standard.bool(forKey: "fairq.keep_screen_awake")
            }
            self.isHydrating = false
        }

        self.persistenceStore?.onError = { [weak self] message in
            Task { @MainActor [weak self] in
                self?.lastErrorMessage = message
            }
        }
    }

    public func hydrate(from snapshot: SalonHydrationSnapshot) {
        isHydrating = true
        defer { isHydrating = false }

        lastErrorMessage = nil
        salonName = snapshot.salonName
        timezoneIdentifier = snapshot.timezoneIdentifier
        ownerAuthMode = snapshot.ownerAuthMode
        shiftState = snapshot.shiftState
        stationMap = snapshot.stationMap
        renderMode = snapshot.renderMode
        rosterDensity = snapshot.rosterDensity
        seasonalTheme = snapshot.seasonalTheme
        uniformMode = snapshot.uniformMode
        uniformColorHex = snapshot.uniformColorHex
        floorTileStyle = snapshot.floorTileStyle
        wallSlatStyle = snapshot.wallSlatStyle
        ongDiaAltarStyle = snapshot.ongDiaAltarStyle
        waterFountainStyle = snapshot.waterFountainStyle
        extraSettings = snapshot.extraSettings
        bellChimeEnabled = snapshot.bellChimeEnabled
        appointmentReductionPct = snapshot.appointmentReductionPct
        pinHashesByTechId = snapshot.pinHashesByTechId
        catalogServices = snapshot.catalogServices
        historicalServices = snapshot.historicalServices
        eventLog = snapshot.eventLog
    }

    @discardableResult
    public func runMidnightResetIfNeeded(
        clock: ClockProviding = SystemClock(),
        timezoneIdentifier: String
    ) -> Bool {
        let tz = TimeZone(identifier: timezoneIdentifier) ?? .current
        let todayLocal = clock.todayLocalDateString(timeZone: tz)
        let now = clock.nowWallClock
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)

        var workingState = shiftState
        let outcome = MidnightResetEngine.evaluateDateCheck(
            todayLocalDate: todayLocal,
            nowMs: nowMs,
            state: &workingState
        )

        switch outcome {
        case .noResetNeeded:
            if shiftState.clockTamperingDetected != workingState.clockTamperingDetected {
                shiftState = workingState
            }
            return false
        case .backwardClockTamperingDetected:
            shiftState = workingState
            return false
        case .resetExecuted(let closedShiftSessionId, let newShiftSessionId, _):
            let closedServices = workingState.services.values.filter { $0.shiftSessionId == closedShiftSessionId }
            if !closedServices.isEmpty {
                let existingIds = Set(historicalServices.map(\.id))
                let toAdd = closedServices.filter { !existingIds.contains($0.id) }
                historicalServices.append(contentsOf: toAdd)
            }
            workingState.services = workingState.services.filter { $0.value.shiftSessionId == newShiftSessionId }
            shiftState = workingState
            stationMap.seatsByTechId.removeAll()
            eventLog.removeAll()
            characterCache?.evictAllFloorTechSheets()
            UniformTintProcessor.clearCache()

            let resetEntry = appendEvent(
                StructuredEventPayload(
                    type: .midnightReset,
                    parameters: ["date": workingState.shiftDate]
                ),
                at: now
            )
            persistenceStore?.recordMidnightReset(
                closedShiftSessionId: closedShiftSessionId,
                newShiftSessionId: newShiftSessionId,
                newShiftDate: workingState.shiftDate,
                state: workingState,
                pinHashesByTechId: pinHashesByTechId,
                appendedEvent: resetEntry,
                nowMs: nowMs
            )
            return true
        }
    }

    public var rosterSnapshot: RosterSnapshot {
        if let cachedRosterSnapshot {
            return cachedRosterSnapshot
        }
        let computed = FairTurnQueueEngine.rosterSnapshot(from: shiftState)
        cachedRosterSnapshot = computed
        return computed
    }

    public var activeTechnicianCount: Int {
        shiftState.technicians.values.filter { $0.activeStatus == .active }.count
    }

    public var hasClockedInTechnician: Bool {
        shiftState.technicians.values.contains { $0.activeStatus == .active && $0.isClockedIn }
    }

    public var isFloorObscured: Bool {
        isExternallyObscured || rosterDensity == .full
    }

    /// Fails CLOSED on unexpected Keychain errors so Owner PIN gates are never silently skipped.
    public var hasOwnerCredentialConfigured: Bool {
        if isEphemeral { return false }
        do {
            let storedHash = try KeychainStore().get(.ownerCredentialHash)
            return !(storedHash?.isEmpty ?? true)
        } catch KeychainStoreError.unexpectedStatus(errSecMissingEntitlement) {
            return false
        } catch {
            NSLog("[FairQ Auth] Failing closed on Keychain ownerCredentialHash read: %@", error.localizedDescription)
            return true
        }
    }

    public var isDailyLocked: Bool {
        guard !isEphemeral, hasOwnerCredentialConfigured else { return false }
        return shiftState.lastUnlockedDate != shiftState.shiftDate
    }

    public func resetInMemoryForFactoryReset() {
        isHydrating = true
        defer { isHydrating = false }

        isExternallyObscured = false
        lastErrorMessage = nil
        salonName = "Royal Nail & Spa"
        timezoneIdentifier = TimeZone.current.identifier
        ownerAuthMode = .pin6
        shiftState = ShiftState()
        stationMap = StationAssignmentMap()
        renderMode = .live
        rosterDensity = .normal
        seasonalTheme = .none
        uniformMode = .presetColors
        uniformColorHex = "#6F998E"
        floorTileStyle = .oakPlank
        wallSlatStyle = .warmOak
        ongDiaAltarStyle = .none
        waterFountainStyle = .none
        extraSettings = [:]
        bellChimeEnabled = true
        keepScreenAwakeWhenClockedIn = true
        appointmentReductionPct = 0
        catalogServices = Self.defaultStarterCatalog()
        eventLog = []
        historicalServices = []
        pinHashesByTechId = [:]
        highlightedTechIds = []
        highlightTokenByTechId = [:]
        tapReactionByTechId = [:]
        tapReactionIndexByTechId = [:]
        tapReactionTokenByTechId = [:]
        scrollToTechId = nil
        activeModal = nil
        activeAuthRequest = nil
        characterCache?.evictAllFloorTechSheets()
        UniformTintProcessor.clearCache()

        for key in [
            "fairq.floor_tile_style",
            "fairq.wall_slat_style",
            "fairq.ong_dia_altar_style",
            "fairq.water_fountain_style",
            "fairq.keep_screen_awake"
        ] {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    /// Exact Stats Bar UP NEXT / Empty-State message per Section 5B.
    public var upNextStatusMessage: String {
        let snap = rosterSnapshot
        if let firstIdle = snap.idle.first {
            return "UP NEXT: \(firstIdle.displayName)"
        }
        if snap.idle.isEmpty && snap.busy.isEmpty && snap.onBreak.isEmpty {
            return "Ready to start — Clock in to begin"
        }
        if snap.idle.isEmpty && snap.busy.isEmpty {
            let allDone = snap.onBreak.allSatisfy { $0.breakRemark == .doneForTheDay }
            return allDone ? "All technicians are done for the day" : "All technicians are on break"
        }
        return "Great day, everyone is busy!"
    }

    public var floorTechRenderStates: [FloorTechRenderState] {
        let snap = rosterSnapshot
        let visible = snap.idle + snap.busy
        return visible.map { tech in
            let activeSvc = FairTurnQueueEngine.activeService(for: tech.id, in: shiftState)
            let clientPreset = activeSvc.map {
                CharacterSpriteSheetCache.pooledClientPresetId(forRootClientGroupId: $0.rootClientGroupId)
            }
            return FloorTechRenderState(
                id: tech.id,
                presetId: tech.presetId,
                queueState: tech.queueState,
                occupiedSeat: stationMap.seatsByTechId[tech.id],
                activeClientPresetId: clientPreset,
                isHappyMoment: false,
                activeTapReactionAnim: tapReactionByTechId[tech.id]
            )
        }
    }

    public var waitingClientPresetIds: [String] {
        rosterSnapshot.waitingChairRootClientGroupIds.map {
            CharacterSpriteSheetCache.pooledClientPresetId(forRootClientGroupId: $0)
        }
    }

    public func queuedCount(for techId: String) -> Int {
        FairTurnQueueEngine.unfinishedServices(for: techId, in: shiftState)
            .filter { $0.status == .queued }
            .count
    }

    /// Triggers an idle tap-reaction animation (`wave`, `air_kiss`, `balloon`, `tickled`, `dodge`)
    /// and clears it automatically after one loop (~1.0s).
    public func triggerTapReaction(for techId: String) {
        let reactions = ["wave", "air_kiss", "balloon", "tickled", "dodge"]
        let nextIdx = ((tapReactionIndexByTechId[techId] ?? -1) + 1) % reactions.count
        tapReactionIndexByTechId[techId] = nextIdx
        let token = UUID()
        tapReactionTokenByTechId[techId] = token
        tapReactionByTechId[techId] = reactions[nextIdx]

        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard let self, self.tapReactionTokenByTechId[techId] == token else { return }
            self.tapReactionByTechId.removeValue(forKey: techId)
        }
    }

    public func activeService(for techId: String) -> QueueServiceItem? {
        FairTurnQueueEngine.activeService(for: techId, in: shiftState)
    }

    public func unclockedActiveTechs() -> [QueuedTechnician] {
        shiftState.technicians.values
            .filter { $0.activeStatus == .active && !$0.isClockedIn }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    // MARK: - Queue Actions

    public func clockIn(techId: String, now: Date = Date()) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: timezoneIdentifier) ?? .current
        let weekday = calendar.component(.weekday, from: now)
        let dayOfWeek = weekday == 1 ? 7 : weekday - 1
        let mins = calendar.component(.hour, from: now) * 60 + calendar.component(.minute, from: now)
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)

        do {
            try FairTurnQueueEngine.clockIn(
                techId: techId,
                dayOfWeek: dayOfWeek,
                localMinutesSinceMidnight: mins,
                nowMs: nowMs,
                state: &shiftState
            )
            lastErrorMessage = nil
            var entry: LiveQueueEventEntry?
            if let tech = shiftState.technicians[techId] {
                entry = appendEvent(StructuredEventPayload(type: .techClockIn, parameters: ["tech": tech.displayName]), at: now)
                triggerFeedback(affectedTechIds: [techId], scrollTo: techId)
            }
            persistQueueState(appendedEvent: entry, nowMs: nowMs)
        } catch {
            lastErrorMessage = Self.describeQueueError(error)
        }
    }

    public func assign(
        to techId: String,
        items: [AssignServiceInput],
        sameClient: Bool,
        saveCustomToCatalog: Bool = false,
        now: Date = Date()
    ) {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        do {
            let created = try FairTurnQueueEngine.assignServices(
                to: techId,
                items: items,
                sameClient: sameClient,
                nowMs: nowMs,
                state: &shiftState
            )
            lastErrorMessage = nil
            if saveCustomToCatalog {
                for item in items {
                    let normName = TextNormalizer.normalizeSingleLine(item.serviceName) ?? item.serviceName
                    let exists = catalogServices.contains {
                        $0.name.trimmingCharacters(in: .whitespacesAndNewlines)
                            .caseInsensitiveCompare(normName) == .orderedSame
                    }
                    if !exists {
                        let option = CatalogServiceOption(
                            id: UUID().uuidString,
                            categoryName: SalonConstants.protectedCategoryCanonicalName,
                            name: normName,
                            priceCents: item.priceCents,
                            customBaseTenths: nil,
                            stationType: item.stationType
                        )
                        catalogServices.append(option)
                        persistenceStore?.saveCatalogService(option, nowMs: nowMs)
                    }
                }
            }
            if let firstActive = created.first(where: { $0.status == .active }) {
                let layout = SalonFloorLayout.build(activeTechnicianCount: activeTechnicianCount)
                stationMap.seat(
                    techId: techId,
                    stationType: firstActive.stationType,
                    nailStationCount: layout.nailStations.count,
                    pedicureChairCount: layout.pedicureStations.count
                )
            }
            var entry: LiveQueueEventEntry?
            if let tech = shiftState.technicians[techId], let first = created.first {
                entry = appendEvent(
                    StructuredEventPayload(type: .serviceStarted, parameters: ["tech": tech.displayName, "service": first.serviceName]),
                    at: now
                )
            }
            persistQueueState(appendedEvent: entry, nowMs: nowMs)
            triggerFeedback(affectedTechIds: [techId], scrollTo: techId)
        } catch {
            lastErrorMessage = Self.describeQueueError(error)
        }
    }

    public func finishActiveService(for techId: String, now: Date = Date()) {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        do {
            let finished = try FairTurnQueueEngine.finishActiveService(for: techId, nowMs: nowMs, state: &shiftState)
            lastErrorMessage = nil
            reconcileSeatAfterTransition(for: techId)
            var entry: LiveQueueEventEntry?
            if let tech = shiftState.technicians[techId] {
                let priceStr = String(format: "$%.2f", Double(finished.priceCents) / 100.0)
                entry = appendEvent(
                    StructuredEventPayload(
                        type: .serviceCompleted,
                        parameters: [
                            "tech": tech.displayName,
                            "service": finished.serviceName,
                            "price": priceStr,
                            "pts": QueueMath.formatTenths(finished.finalTenths)
                        ]
                    ),
                    at: now
                )
            }
            persistQueueState(appendedEvent: entry, nowMs: nowMs)
            triggerFeedback(affectedTechIds: [techId], scrollTo: techId)
        } catch {
            lastErrorMessage = Self.describeQueueError(error)
        }
    }

    public func modifyVoid(serviceId: String) {
        guard let svc = shiftState.services[serviceId] else { return }
        let holderId = svc.assignedTechId
        do {
            try FairTurnQueueEngine.modifyVoid(serviceId: serviceId, state: &shiftState)
            lastErrorMessage = nil
            reconcileSeatAfterTransition(for: holderId)
            persistQueueState()
            triggerFeedback(affectedTechIds: [holderId], scrollTo: holderId)
        } catch {
            lastErrorMessage = Self.describeQueueError(error)
        }
    }

    public func modifyReplace(serviceId: String, replacement: AssignServiceInput) {
        guard let svc = shiftState.services[serviceId] else { return }
        let holderId = svc.assignedTechId
        do {
            _ = try FairTurnQueueEngine.modifyReplace(serviceId: serviceId, replacement: replacement, state: &shiftState)
            lastErrorMessage = nil
            reconcileSeatAfterTransition(for: holderId)
            persistQueueState()
            triggerFeedback(affectedTechIds: [holderId], scrollTo: holderId)
        } catch {
            lastErrorMessage = Self.describeQueueError(error)
        }
    }

    public func transfer(
        serviceIds: [String],
        from sourceTechId: String,
        to recipientTechId: String,
        keptTenthsByServiceId: [String: Int]
    ) {
        do {
            try FairTurnQueueEngine.transferServices(
                serviceIds: serviceIds,
                from: sourceTechId,
                to: recipientTechId,
                keptTenthsByServiceId: keptTenthsByServiceId,
                state: &shiftState
            )
            lastErrorMessage = nil
            reconcileSeatAfterTransition(for: sourceTechId)
            reconcileSeatAfterTransition(for: recipientTechId)
            persistQueueState()
            triggerFeedback(affectedTechIds: [sourceTechId, recipientTechId], scrollTo: recipientTechId)
        } catch {
            lastErrorMessage = Self.describeQueueError(error)
        }
    }

    public func goOnBreak(techId: String, remark: BreakRemark, now: Date = Date()) {
        let nowMs = Int64(now.timeIntervalSince1970 * 1000)
        do {
            try FairTurnQueueEngine.goOnBreak(techId: techId, remark: remark, nowMs: nowMs, state: &shiftState)
            lastErrorMessage = nil
            stationMap.seatsByTechId.removeValue(forKey: techId)
            var entry: LiveQueueEventEntry?
            if let tech = shiftState.technicians[techId] {
                let presetStillVisibleOnFloor = shiftState.technicians.values.contains {
                    $0.id != techId && $0.activeStatus == .active && $0.isClockedIn && $0.queueState != .onBreak && $0.presetId == tech.presetId
                }
                if !presetStillVisibleOnFloor {
                    characterCache?.evictTech(presetId: tech.presetId)
                }
                entry = appendEvent(StructuredEventPayload(type: .techBreakStart, parameters: ["tech": tech.displayName]), at: now)
            }
            persistQueueState(appendedEvent: entry, nowMs: nowMs)
            triggerFeedback(affectedTechIds: [techId], scrollTo: techId)
        } catch {
            lastErrorMessage = Self.describeQueueError(error)
        }
    }

    public func returnFromBreak(techId: String, now: Date = Date()) {
        do {
            try FairTurnQueueEngine.returnFromBreak(techId: techId, state: &shiftState)
            lastErrorMessage = nil
            var entry: LiveQueueEventEntry?
            if let tech = shiftState.technicians[techId] {
                entry = appendEvent(StructuredEventPayload(type: .techBreakEnd, parameters: ["tech": tech.displayName]), at: now)
            }
            persistQueueState(appendedEvent: entry)
            triggerFeedback(affectedTechIds: [techId], scrollTo: techId)
        } catch {
            lastErrorMessage = Self.describeQueueError(error)
        }
    }

    private static func describeQueueError(_ error: Error) -> String {
        guard let queueError = error as? QueueEngineError else {
            return error.localizedDescription
        }
        switch queueError {
        case .technicianNotFound: return "Technician could not be found."
        case .technicianNotEligibleToClockIn: return "Technician is not eligible to clock in."
        case .technicianAlreadyClockedIn: return "Technician is already clocked in."
        case .technicianNotClockedIn: return "Technician must be clocked in first."
        case .technicianNotIdle: return "Technician must finish active or queued services first."
        case .technicianNotOnBreak: return "Technician is not currently on break."
        case .technicianHasActiveOrQueuedServices: return "Technician still has active or queued services."
        case .serviceNotFound: return "Selected service could not be found."
        case .serviceNotModifiable: return "This service can no longer be modified."
        case .invalidTransferTarget: return "Select a valid clocked-in recipient technician."
        case .invalidSplitAmount: return "Split points must be between 0 and the service's points."
        case .emptyServiceBatch: return "Select at least one service to assign."
        }
    }

    private func persistQueueState(
        appendedEvent: LiveQueueEventEntry? = nil,
        nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        persistenceStore?.persistQueueState(
            shiftState,
            pinHashesByTechId: pinHashesByTechId,
            appendedEvent: appendedEvent,
            nowMs: nowMs
        )
    }

    private func reconcileSeatAfterTransition(for techId: String) {
        guard let active = FairTurnQueueEngine.activeService(for: techId, in: shiftState) else {
            stationMap.seatsByTechId.removeValue(forKey: techId)
            return
        }
        let existingMatchesStation: Bool
        if let existingSeat = stationMap.seatsByTechId[techId] {
            switch (existingSeat, active.stationType) {
            case (.nailDesk, .nailDesk), (.pedicureChair, .pedicure):
                existingMatchesStation = true
            default:
                existingMatchesStation = false
            }
        } else {
            existingMatchesStation = false
        }
        if !existingMatchesStation {
            stationMap.seatsByTechId.removeValue(forKey: techId)
            let layout = SalonFloorLayout.build(activeTechnicianCount: activeTechnicianCount)
            stationMap.seat(
                techId: techId,
                stationType: active.stationType,
                nailStationCount: layout.nailStations.count,
                pedicureChairCount: layout.pedicureStations.count
            )
        }
    }

    @discardableResult
    internal func appendEvent(_ event: StructuredEventPayload, at date: Date) -> LiveQueueEventEntry {
        let entry = LiveQueueEventEntry(id: UUID().uuidString, event: event, timestamp: date)
        eventLog.insert(entry, at: 0)
        return entry
    }

    private func triggerFeedback(affectedTechIds: [String], scrollTo primaryId: String) {
        if bellChimeEnabled {
            AudioServicesPlaySystemSound(1057)
        }
        scrollToTechId = primaryId
        scrollToTechEventToken = UUID()
        var tokensByTechId: [String: UUID] = [:]
        for techId in affectedTechIds {
            let token = UUID()
            highlightTokenByTechId[techId] = token
            tokensByTechId[techId] = token
            highlightedTechIds.insert(techId)
        }
        Task { [weak self] in
            do {
                try await Task.sleep(nanoseconds: 3_000_000_000)
            } catch {
                // Expected cancellation if task is interrupted.
                return
            }
            guard let self else { return }
            for (techId, token) in tokensByTechId where self.highlightTokenByTechId[techId] == token {
                self.highlightTokenByTechId.removeValue(forKey: techId)
                self.highlightedTechIds.remove(techId)
            }
        }
    }

    nonisolated public static func defaultStarterCatalog() -> [CatalogServiceOption] {
        [
            CatalogServiceOption(id: "cat-mani", categoryName: "Manicures", name: "Classic Manicure", priceCents: 2500, customBaseTenths: nil, stationType: .nailDesk),
            CatalogServiceOption(id: "cat-gel", categoryName: "Gel/Dip", name: "Gel Manicure", priceCents: 4000, customBaseTenths: nil, stationType: .nailDesk),
            CatalogServiceOption(id: "cat-acrylic", categoryName: "Acrylics", name: "Acrylic Full Set", priceCents: 5500, customBaseTenths: nil, stationType: .nailDesk),
            CatalogServiceOption(id: "cat-pedi", categoryName: "Pedicures", name: "Classic Pedicure", priceCents: 3500, customBaseTenths: nil, stationType: .pedicure),
            CatalogServiceOption(id: "cat-spapedi", categoryName: "Spa", name: "Deluxe Spa Pedicure", priceCents: 5500, customBaseTenths: nil, stationType: .pedicure),
            CatalogServiceOption(id: "cat-art", categoryName: "Nail Art", name: "Nail Art Design", priceCents: 1500, customBaseTenths: nil, stationType: .nailDesk)
        ]
    }
}

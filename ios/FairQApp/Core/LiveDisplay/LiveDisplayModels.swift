import CoreGraphics
import Foundation

/// Owner-selected layout mode for external Wi-Fi view-only Live Queue Display screens.
public enum LiveDisplayMode: String, Codable, CaseIterable, Sendable {
    /// Full 2.5D animated salon floor paired with the live queue roster (default).
    case floorAndRoster = "floor_and_roster"
    /// High-contrast tech rotation & waiting list only (ideal for quick phone glances or older TVs).
    case rosterOnly = "roster_only"

    public var localizationKey: String {
        switch self {
        case .floorAndRoster: return "live_display.mode.floor_and_roster"
        case .rosterOnly: return "live_display.mode.roster_only"
        }
    }
}

/// Live lifecycle status of the embedded front-desk Wi-Fi display server.
public enum LiveDisplayStatus: Equatable, Sendable {
    case disabled
    case waitingForWifi
    case running(url: String, port: UInt16)
    case failed(String)

    public var isRunning: Bool {
        if case .running = self { return true }
        return false
    }
}

public struct LiveDisplayPoint: Codable, Equatable, Sendable {
    public let x: Double
    public let y: Double

    public init(_ pt: CGPoint) {
        self.x = Double(pt.x)
        self.y = Double(pt.y)
    }

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

public struct LiveDisplayRect: Codable, Equatable, Sendable {
    public let x: Double
    public let y: Double
    public let w: Double
    public let h: Double

    public init(_ rect: CGRect) {
        self.x = Double(rect.origin.x)
        self.y = Double(rect.origin.y)
        self.w = Double(rect.size.width)
        self.h = Double(rect.size.height)
    }
}

public struct LiveDisplayThemeColors: Codable, Equatable, Sendable {
    public let ivoryBackground: String
    public let cardSurface: String
    public let busyCardSurface: String
    public let onBreakCardSurface: String
    public let chromeSurface: String
    public let accent: String
    public let espresso: String
    public let espressoSecondary: String
    public let borderWarm: String
    public let upNextBg: String
    public let upNextText: String
    public let statIdleBg: String
    public let statIdleText: String
    public let lateAmberBg: String
    public let lateAmberText: String

    public static func from(theme: InterfaceTheme) -> LiveDisplayThemeColors {
        switch theme {
        case .warmSpa:
            return LiveDisplayThemeColors(
                ivoryBackground: "#FAF3E8",
                cardSurface: "#FFFDF9",
                busyCardSurface: "#F7EFE4",
                onBreakCardSurface: "#EFEAE4",
                chromeSurface: "#F5ECE0",
                accent: "#6F998E",
                espresso: "#4A3528",
                espressoSecondary: "#7A6355",
                borderWarm: "#E4D6C3",
                upNextBg: "#F7D6CC",
                upNextText: "#8A3324",
                statIdleBg: "#DDECE7",
                statIdleText: "#3A665B",
                lateAmberBg: "#F5E5B8",
                lateAmberText: "#7A5810"
            )
        case .roseQuartz:
            return LiveDisplayThemeColors(
                ivoryBackground: "#FBF6F4",
                cardSurface: "#FFFDFC",
                busyCardSurface: "#F4EAE8",
                onBreakCardSurface: "#ECE4E2",
                chromeSurface: "#F6ECEA",
                accent: "#A8646E",
                espresso: "#463235",
                espressoSecondary: "#7B6165",
                borderWarm: "#E5D3D0",
                upNextBg: "#F9DFD8",
                upNextText: "#8A3C46",
                statIdleBg: "#E4ECE8",
                statIdleText: "#416357",
                lateAmberBg: "#F7E4C6",
                lateAmberText: "#7B561B"
            )
        case .terracottaOlive:
            return LiveDisplayThemeColors(
                ivoryBackground: "#F8F2EC",
                cardSurface: "#FFFDF9",
                busyCardSurface: "#F3E6DD",
                onBreakCardSurface: "#EAE0D9",
                chromeSurface: "#F4E9DF",
                accent: "#B8654B",
                espresso: "#483226",
                espressoSecondary: "#7A6052",
                borderWarm: "#E3CFC1",
                upNextBg: "#F7DFC2",
                upNextText: "#8A4722",
                statIdleBg: "#E3E9DE",
                statIdleText: "#4A5E3E",
                lateAmberBg: "#F5E2B8",
                lateAmberText: "#7A5512"
            )
        case .lavenderCashmere:
            return LiveDisplayThemeColors(
                ivoryBackground: "#F6F4F7",
                cardSurface: "#FEFCFF",
                busyCardSurface: "#ECE7EF",
                onBreakCardSurface: "#E3DFE6",
                chromeSurface: "#EFEAF2",
                accent: "#786284",
                espresso: "#3C2F3D",
                espressoSecondary: "#6D5E70",
                borderWarm: "#D9D0DF",
                upNextBg: "#F3E1C4",
                upNextText: "#734F1C",
                statIdleBg: "#E1ECE7",
                statIdleText: "#3E6356",
                lateAmberBg: "#F4E2BE",
                lateAmberText: "#755218"
            )
        case .midnightChampagne:
            return LiveDisplayThemeColors(
                ivoryBackground: "#141316",
                cardSurface: "#1E1C21",
                busyCardSurface: "#27242A",
                onBreakCardSurface: "#1A181D",
                chromeSurface: "#242128",
                accent: "#9E7B3B",
                espresso: "#F3EFE8",
                espressoSecondary: "#B3ABA0",
                borderWarm: "#332E36",
                upNextBg: "#3B301B",
                upNextText: "#F2CE82",
                statIdleBg: "#1E332B",
                statIdleText: "#8AD1B7",
                lateAmberBg: "#3A2D16",
                lateAmberText: "#ECC476"
            )
        case .noirRose:
            return LiveDisplayThemeColors(
                ivoryBackground: "#161315",
                cardSurface: "#211C1F",
                busyCardSurface: "#2B2428",
                onBreakCardSurface: "#1B1719",
                chromeSurface: "#272125",
                accent: "#9E5262",
                espresso: "#F6EFF1",
                espressoSecondary: "#B8A5AA",
                borderWarm: "#372D32",
                upNextBg: "#3A2E1E",
                upNextText: "#F0CB8A",
                statIdleBg: "#1E322C",
                statIdleText: "#8CCDB7",
                lateAmberBg: "#382B18",
                lateAmberText: "#E8BE78"
            )
        case .midnightSapphire:
            return LiveDisplayThemeColors(
                ivoryBackground: "#11151F",
                cardSurface: "#1A202E",
                busyCardSurface: "#22293A",
                onBreakCardSurface: "#151A26",
                chromeSurface: "#202738",
                accent: "#47689E",
                espresso: "#EEF2F8",
                espressoSecondary: "#9CA8BC",
                borderWarm: "#2D364A",
                upNextBg: "#362F1E",
                upNextText: "#EED08E",
                statIdleBg: "#1B3130",
                statIdleText: "#86CFC4",
                lateAmberBg: "#362B19",
                lateAmberText: "#E8C27A"
            )
        }
    }
}

public struct LiveDisplayStats: Codable, Equatable, Sendable {
    public let served: Int
    public let busy: Int
    public let idle: Int
    public let onBreak: Int
    public let late: Int
    public let waiting: Int
}

/// Privacy-safe technician row for the view-only screen:
/// exposes rotation order & status only (never internal turn points, dollar totals, or PIN data).
public struct LiveDisplayTechRow: Codable, Equatable, Sendable {
    public let id: String
    public let rank: Int
    public let displayName: String
    public let presetId: String
    public let isUpNext: Bool
    public let isLate: Bool
    public let serviceName: String?
    public let stationType: String?
    public let isAppointment: Bool
    public let queuedCount: Int
    public let isDoneForDay: Bool
}

/// Privacy-safe waiting client entry (first name + last initial if named; no phone numbers, notes, or prices).
public struct LiveDisplayWaitingClient: Codable, Equatable, Sendable {
    public let position: Int
    public let clientLabel: String
    public let serviceName: String
    public let assignedTechName: String
    public let isAppointment: Bool
    public let presetId: String
}

public struct LiveDisplayDecorPlacement: Codable, Equatable, Sendable {
    public let id: String
    public let angle: String
    public let pos: LiveDisplayPoint
    public let scale: Double
}

public struct LiveDisplayFloorTech: Codable, Equatable, Sendable {
    public let id: String
    public let presetId: String
    public let displayName: String
    public let queueState: String
    /// `"nail_desk"`, `"pedicure_chair"`, `"pedicure_overflow"`, or `nil` when idle/roaming.
    public let seatType: String?
    public let seatIndex: Int?
    public let clientPresetId: String?
    public let tapReactionAnim: String?
}

/// Single source of truth for 2.5D floor coordinates serialized directly from Swift's `SalonFloorLayout`.
public struct LiveDisplayFloorSnapshot: Codable, Equatable, Sendable {
    public let renderMode: String
    public let tileStyle: String
    public let wallSlatStyle: String
    public let altarStyle: String
    public let fountainStyle: String
    public let seasonalTheme: String
    public let roomTilesW: Int
    public let roomTilesH: Int
    public let woodSlatEndTx: Double
    public let wallHeightPt: Double
    public let roomBounds: LiveDisplayRect
    public let pedicureStations: [LiveDisplayPoint]
    public let pedicureCaddies: [LiveDisplayPoint]
    public let nailStations: [LiveDisplayPoint]
    public let waitingChairs: [LiveDisplayPoint]
    public let aquariumAnchor: LiveDisplayPoint
    public let receptionDeskAnchor: LiveDisplayPoint
    public let ongDiaAltarAnchor: LiveDisplayPoint
    public let waterFountainAnchor: LiveDisplayPoint
    public let waitingRugAnchor: LiveDisplayPoint
    public let cornerPlants: [LiveDisplayDecorPlacement]
    public let roamNodes: [LiveDisplayPoint]
    public let roamEdges: [[Int]]
    public let techs: [LiveDisplayFloorTech]
    public let waitingClientPresetIds: [String]
}

/// Complete read-only JSON payload pushed over SSE to connected Wi-Fi viewer devices.
public struct LiveDisplayStateSnapshot: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let updatedAtMs: Int64
    public let salonName: String
    public let language: String
    public let displayMode: LiveDisplayMode
    public let isLocked: Bool
    public let theme: LiveDisplayThemeColors
    public let upNextMessage: String
    public let stats: LiveDisplayStats
    public let idleTechs: [LiveDisplayTechRow]
    public let busyTechs: [LiveDisplayTechRow]
    public let onBreakTechs: [LiveDisplayTechRow]
    public let waitingClients: [LiveDisplayWaitingClient]
    public let floor: LiveDisplayFloorSnapshot?
    public let strings: [String: String]
}

/// Privacy & serialization helpers for Live Queue Display.
public enum LiveDisplayPrivacy {
    /// Converts a client name to `"First L."` format (e.g., `"Sarah Miller"` -> `"Sarah M."`).
    /// Single-word names remain unchanged; blank inputs return an empty string.
    public static func abbreviateClientName(_ raw: String) -> String {
        let parts = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
        guard let first = parts.first, !first.isEmpty else { return "" }
        guard parts.count >= 2, let lastInitial = parts.last?.first else {
            return first
        }
        return "\(first) \(String(lastInitial).uppercased())."
    }

    /// Builds a privacy-filtered `LiveDisplayStateSnapshot` from current front-desk state.
    /// When `isLocked` is `true` (Daily Interactive Lock), omits active roster/client/floor details.
    @MainActor
    public static func buildSnapshot(
        salonName: String,
        shiftState: ShiftState,
        stationMap: StationAssignmentMap,
        renderMode: FloorRenderMode,
        seasonalTheme: SeasonalFloorTheme,
        floorTileStyle: FloorTileStyle,
        wallSlatStyle: WallSlatStyle,
        ongDiaAltarStyle: OngDiaAltarStyle,
        waterFountainStyle: WaterFountainStyle,
        tapReactionByTechId: [String: String],
        displayMode: LiveDisplayMode,
        interfaceTheme: InterfaceTheme,
        localization: LocalizationManager,
        isDailyLockedOverride: Bool? = nil,
        nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) -> LiveDisplayStateSnapshot {
        let isDailyLocked = isDailyLockedOverride ?? (shiftState.lastUnlockedDate != shiftState.shiftDate)
        let themeColors = LiveDisplayThemeColors.from(theme: interfaceTheme)

        let strings: [String: String] = [
            "viewOnly": localization.string(for: "live_display.web.view_only"),
            "liveBadge": localization.string(for: "live_display.web.live_badge"),
            "upNext": localization.string(for: "queue.badge.up_next"),
            "available": localization.string(for: "queue.status.available"),
            "busy": localization.string(for: "queue.status.busy"),
            "onBreak": localization.string(for: "queue.status.on_break"),
            "doneForDay": localization.string(for: "queue.status.done_for_day"),
            "waitingList": localization.string(for: "live_display.web.waiting_list"),
            "waitingEmpty": localization.string(for: "live_display.web.waiting_empty"),
            "served": localization.string(for: "live_display.web.stat_served"),
            "busyLabel": localization.string(for: "queue.status.busy"),
            "idleLabel": localization.string(for: "queue.status.available"),
            "lateLabel": localization.string(for: "queue.badge.late"),
            "lateBadge": localization.string(for: "queue.badge.late"),
            "appointment": localization.string(for: "queue.modal.assign.appointment"),
            "walkIn": localization.string(for: "queue.modal.assign.walk_in"),
            "nailDesk": localization.string(for: "live_display.web.station_nail"),
            "pedicure": localization.string(for: "live_display.web.station_pedi"),
            "queuedSuffix": localization.string(for: "live_display.web.queued_suffix"),
            "lockedTitle": localization.string(for: "live_display.web.locked_title"),
            "lockedSubtitle": localization.string(for: "live_display.web.locked_subtitle"),
            "reconnecting": localization.string(for: "live_display.web.reconnecting"),
            "limitTitle": localization.string(for: "live_display.web.limit_title"),
            "limitSubtitle": localization.string(for: "live_display.web.limit_subtitle"),
            "emptyRoster": localization.string(for: "live_display.web.empty_roster"),
            "waitingClientPrefix": localization.string(for: "live_display.web.waiting_client_prefix")
        ]

        if isDailyLocked {
            return LiveDisplayStateSnapshot(
                schemaVersion: 1,
                updatedAtMs: nowMs,
                salonName: salonName,
                language: localization.language.rawValue,
                displayMode: displayMode,
                isLocked: true,
                theme: themeColors,
                upNextMessage: localization.string(for: "live_display.web.locked_title"),
                stats: LiveDisplayStats(served: 0, busy: 0, idle: 0, onBreak: 0, late: 0, waiting: 0),
                idleTechs: [],
                busyTechs: [],
                onBreakTechs: [],
                waitingClients: [],
                floor: nil,
                strings: strings
            )
        }

        let snap = FairTurnQueueEngine.rosterSnapshot(from: shiftState)
        let activeShiftServices = shiftState.services.values.filter { $0.shiftSessionId == shiftState.shiftSessionId }

        func queuedCount(for techId: String) -> Int {
            activeShiftServices.filter { $0.assignedTechId == techId && $0.status == .queued }.count
        }

        let upNextMessage: String
        if let firstIdle = snap.idle.first {
            upNextMessage = localization.string(for: "queue.status.up_next_name", params: ["name": firstIdle.displayName])
        } else if snap.idle.isEmpty && snap.busy.isEmpty && snap.onBreak.isEmpty {
            upNextMessage = localization.string(for: "queue.status.ready_to_start")
        } else if snap.idle.isEmpty && snap.busy.isEmpty {
            let allDone = snap.onBreak.allSatisfy { $0.breakRemark == .doneForTheDay }
            upNextMessage = allDone
                ? localization.string(for: "queue.status.all_done")
                : localization.string(for: "queue.status.all_on_break")
        } else {
            upNextMessage = localization.string(for: "queue.status.everyone_busy")
        }

        let idleRows: [LiveDisplayTechRow] = snap.idle.enumerated().map { idx, tech in
            LiveDisplayTechRow(
                id: tech.id,
                rank: idx + 1,
                displayName: tech.displayName,
                presetId: tech.presetId,
                isUpNext: idx == 0,
                isLate: tech.isLateActive,
                serviceName: nil,
                stationType: nil,
                isAppointment: false,
                queuedCount: queuedCount(for: tech.id),
                isDoneForDay: false
            )
        }

        let busyRows: [LiveDisplayTechRow] = snap.busy.enumerated().map { idx, tech in
            let activeSvc = FairTurnQueueEngine.activeService(for: tech.id, in: shiftState)
            return LiveDisplayTechRow(
                id: tech.id,
                rank: idx + 1,
                displayName: tech.displayName,
                presetId: tech.presetId,
                isUpNext: false,
                isLate: tech.isLateActive,
                serviceName: activeSvc?.serviceName,
                stationType: activeSvc?.stationType.rawValue,
                isAppointment: activeSvc?.isAppointment ?? false,
                queuedCount: queuedCount(for: tech.id),
                isDoneForDay: false
            )
        }

        let onBreakRows: [LiveDisplayTechRow] = snap.onBreak.enumerated().map { idx, tech in
            LiveDisplayTechRow(
                id: tech.id,
                rank: idx + 1,
                displayName: tech.displayName,
                presetId: tech.presetId,
                isUpNext: false,
                isLate: tech.isLateActive,
                serviceName: nil,
                stationType: nil,
                isAppointment: false,
                queuedCount: queuedCount(for: tech.id),
                isDoneForDay: tech.breakRemark == .doneForTheDay
            )
        }

        // Build ordered waiting clients list from queued services without an active service for the same root client group
        let activeRootGroups = Set(
            activeShiftServices
                .filter { $0.status == .active }
                .map { $0.rootClientGroupId }
        )
        var earliestServiceByRoot: [String: QueueServiceItem] = [:]
        for svc in activeShiftServices where svc.status == .queued && !activeRootGroups.contains(svc.rootClientGroupId) {
            if let existing = earliestServiceByRoot[svc.rootClientGroupId] {
                if svc.createdAtMs < existing.createdAtMs ||
                    (svc.createdAtMs == existing.createdAtMs && svc.serviceSequenceId < existing.serviceSequenceId) {
                    earliestServiceByRoot[svc.rootClientGroupId] = svc
                }
            } else {
                earliestServiceByRoot[svc.rootClientGroupId] = svc
            }
        }
        let sortedWaiting = earliestServiceByRoot.values.sorted { lhs, rhs in
            if lhs.createdAtMs != rhs.createdAtMs { return lhs.createdAtMs < rhs.createdAtMs }
            return lhs.serviceSequenceId < rhs.serviceSequenceId
        }
        let waitingPrefix = localization.string(for: "live_display.web.waiting_client_prefix")
        let waitingClients: [LiveDisplayWaitingClient] = sortedWaiting.enumerated().map { idx, svc in
            let techName = shiftState.technicians[svc.assignedTechId]?.displayName ?? ""
            return LiveDisplayWaitingClient(
                position: idx + 1,
                clientLabel: "\(waitingPrefix) #\(idx + 1)",
                serviceName: svc.serviceName,
                assignedTechName: techName,
                isAppointment: svc.isAppointment,
                presetId: CharacterSpriteSheetCache.pooledClientPresetId(forRootClientGroupId: svc.rootClientGroupId)
            )
        }

        let lateCount = (snap.idle + snap.busy + snap.onBreak).filter(\.isLateActive).count
        let stats = LiveDisplayStats(
            served: snap.totalServedClients,
            busy: snap.busy.count,
            idle: snap.idle.count,
            onBreak: snap.onBreak.count,
            late: lateCount,
            waiting: waitingClients.count
        )

        var floorSnapshot: LiveDisplayFloorSnapshot? = nil
        if displayMode == .floorAndRoster {
            let activeTechCount = max(1, shiftState.technicians.values.filter { $0.activeStatus == .active }.count)
            let layout = SalonFloorLayout.build(activeTechnicianCount: activeTechCount)
            let visibleTechs = snap.idle + snap.busy
            let floorTechs: [LiveDisplayFloorTech] = visibleTechs.map { tech in
                let activeSvc = FairTurnQueueEngine.activeService(for: tech.id, in: shiftState)
                let clientPreset = activeSvc.map {
                    CharacterSpriteSheetCache.pooledClientPresetId(forRootClientGroupId: $0.rootClientGroupId)
                }
                let seatType: String?
                let seatIndex: Int?
                switch stationMap.seatsByTechId[tech.id] {
                case .nailDesk(let i):
                    seatType = "nail_desk"
                    seatIndex = i
                case .pedicureChair(let i):
                    seatType = "pedicure_chair"
                    seatIndex = i
                case .pedicureOverflowOnNailDesk(let i):
                    seatType = "pedicure_overflow"
                    seatIndex = i
                case nil:
                    seatType = nil
                    seatIndex = nil
                }
                return LiveDisplayFloorTech(
                    id: tech.id,
                    presetId: tech.presetId,
                    displayName: tech.displayName,
                    queueState: tech.queueState.rawValue,
                    seatType: seatType,
                    seatIndex: seatIndex,
                    clientPresetId: clientPreset,
                    tapReactionAnim: tapReactionByTechId[tech.id]
                )
            }
            let waitingPresets = snap.waitingChairRootClientGroupIds.map {
                CharacterSpriteSheetCache.pooledClientPresetId(forRootClientGroupId: $0)
            }

            floorSnapshot = LiveDisplayFloorSnapshot(
                renderMode: renderMode.rawValue,
                tileStyle: floorTileStyle.rawValue,
                wallSlatStyle: wallSlatStyle.rawValue,
                altarStyle: ongDiaAltarStyle.rawValue,
                fountainStyle: waterFountainStyle.rawValue,
                seasonalTheme: seasonalTheme.rawValue,
                roomTilesW: layout.roomTilesW,
                roomTilesH: layout.roomTilesH,
                woodSlatEndTx: Double(layout.woodSlatEndTx),
                wallHeightPt: Double(layout.wallHeightPt),
                roomBounds: LiveDisplayRect(layout.roomBounds),
                pedicureStations: layout.pedicureStations.map { LiveDisplayPoint($0.anchorPos) },
                pedicureCaddies: layout.pedicureCaddies.map { LiveDisplayPoint($0) },
                nailStations: layout.nailStations.map { LiveDisplayPoint($0.anchorPos) },
                waitingChairs: layout.waitingChairs.map { LiveDisplayPoint($0.anchorPos) },
                aquariumAnchor: LiveDisplayPoint(layout.aquariumAnchor),
                receptionDeskAnchor: LiveDisplayPoint(layout.receptionDeskAnchor),
                ongDiaAltarAnchor: LiveDisplayPoint(layout.ongDiaAltarAnchor),
                waterFountainAnchor: LiveDisplayPoint(layout.waterFountainAnchor),
                waitingRugAnchor: LiveDisplayPoint(layout.waitingRugAnchor),
                cornerPlants: layout.cornerPlants.map {
                    LiveDisplayDecorPlacement(
                        id: $0.id,
                        angle: $0.angle.rawValue,
                        pos: LiveDisplayPoint($0.anchorPos),
                        scale: Double($0.scale)
                    )
                },
                roamNodes: layout.roamNodes.map { LiveDisplayPoint($0) },
                roamEdges: layout.roamEdges,
                techs: floorTechs,
                waitingClientPresetIds: waitingPresets
            )
        }

        return LiveDisplayStateSnapshot(
            schemaVersion: 1,
            updatedAtMs: nowMs,
            salonName: salonName,
            language: localization.language.rawValue,
            displayMode: displayMode,
            isLocked: false,
            theme: themeColors,
            upNextMessage: upNextMessage,
            stats: stats,
            idleTechs: idleRows,
            busyTechs: busyRows,
            onBreakTechs: onBreakRows,
            waitingClients: waitingClients,
            floor: floorSnapshot,
            strings: strings
        )
    }
}

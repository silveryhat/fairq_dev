import CoreGraphics
import Foundation

public enum SeasonalFloorTheme: String, Codable, CaseIterable, Sendable {
    case none
    case newYear = "new_year"
    case lunarNewYear = "lunar_new_year"
    case summer
}

/// Exact locked `@1x` logical point offsets (half of verified `@2x` Blender 3D Holdout offsets).
public enum StationCompositeOffsets {
    // Nail Desk Station (5-Layer, relative to deskPos)
    public static let nailTechFromDesk = CGPoint(x: 37.5, y: -24.5)
    public static let nailTechStoolFromTech = CGPoint(x: 13.0, y: -1.0)
    public static let nailClientFromDesk = CGPoint(x: -43.5, y: 11.5)
    public static let nailClientChairFromClient = CGPoint(x: -7.5, y: 14.0)

    // Pedicure Station (5-Layer, relative to pediPos)
    public static let pediPlatformFromPedi = CGPoint(x: 0.0, y: 12.5)
    public static let pediClientFromPedi = CGPoint(x: -3.0, y: -2.0)
    public static let pediTechFromPedi = CGPoint(x: -94.5, y: 47.0)
    public static let pediTechStoolFromTech = CGPoint(x: -11.5, y: 5.5)

    // Waiting Massage Chair (2-Layer, relative to wchairPos)
    public static let waitingClientFromChair = CGPoint(x: -5.5, y: 0.5)
}

public struct FloorStationSlot: Equatable, Sendable {
    public let index: Int
    public let stationType: StationType
    public let anchorPos: CGPoint
}

public struct FloorDecorPlacement: Equatable, Sendable {
    public let id: String
    public let angle: IsometricAngle
    public let anchorPos: CGPoint
}

public struct FloorCameraFit: Equatable, Sendable {
    public let scale: CGFloat
    public let offset: CGPoint
}

/// Procedural 2.5D dimetric (`2:1`) salon floor layout matching `shared/concept_salon.png`:
/// - True isometric diamond room with Left Cream Wall (windows, oval mirror, sconces, botanical frame),
///   Right Wood-Slat + Cream Wall (3 sconces, Zen/seasonal art, polish rack), oak plank floor, and 3D wooden slab rim
/// - Left Work Area: 1–25 Nail Desks + `ceil(2/3 * N)` capped at 10 Pedicure Chairs on raised platform
/// - Center Divider: Freshwater Aquarium shifting proportionally with Work Area
/// - Right Waiting Area: Circular white rug + curved Reception Desk (flower vase + POS tablet) + 4 Zero-Gravity Massage Chairs
/// - Open collision-free walkway waypoints for smooth idle technician roaming
public struct SalonFloorLayout: Equatable, Sendable {
    public let activeTechnicianCount: Int
    public let roomTilesW: Int
    public let roomTilesH: Int
    public let woodSlatEndTx: CGFloat
    public let wallHeightPt: CGFloat
    public let nailStations: [FloorStationSlot]
    public let pedicureStations: [FloorStationSlot]
    public let pedicureCaddies: [CGPoint]
    public let waitingChairs: [FloorStationSlot]
    public let aquariumAnchor: CGPoint
    public let receptionDeskAnchor: CGPoint
    public let waitingRugAnchor: CGPoint
    public let cornerPlants: [FloorDecorPlacement]
    public let walkwayWaypoints: [CGPoint]
    public let roomBounds: CGRect
    public let idleRoamingBounds: CGRect

    public static func nailStationCount(for activeTechnicianCount: Int) -> Int {
        min(25, max(1, activeTechnicianCount))
    }

    public static func pedicureChairCount(for nailStationCount: Int) -> Int {
        min(10, Int(ceil(Double(max(1, nailStationCount)) * 2.0 / 3.0)))
    }

    /// Projects isometric tile coordinates `(tx, ty)` into `@1x` 2:1 dimetric screen points.
    /// - `+tx` runs down-right (SE) along the Right Back Wall
    /// - `+ty` runs down-left (SW) along the Left Back Wall
    public static func isoToScreen(tx: CGFloat, ty: CGFloat, tileW: CGFloat = 128, tileH: CGFloat = 64) -> CGPoint {
        CGPoint(
            x: (tx - ty) * (tileW / 2.0),
            y: (tx + ty) * (tileH / 2.0)
        )
    }

    public static func build(activeTechnicianCount: Int) -> SalonFloorLayout {
        let nailCount = nailStationCount(for: activeTechnicianCount)
        let pediCount = pedicureChairCount(for: nailCount)

        // 1. Nail Desk grid in Left Work Area (along +ty rows and +tx columns)
        let desksPerCol = nailCount <= 4 ? 2 : (nailCount <= 9 ? 3 : (nailCount <= 16 ? 4 : 5))
        let deskCols = Int(ceil(Double(nailCount) / Double(desksPerCol)))

        var nailSlots: [FloorStationSlot] = []
        nailSlots.reserveCapacity(nailCount)
        for i in 0..<nailCount {
            let col = i / desksPerCol
            let row = i % desksPerCol
            let tx = 1.85 + CGFloat(col) * 2.35
            let ty = 3.1 + CGFloat(row) * 2.25
            nailSlots.append(
                FloorStationSlot(index: i, stationType: .nailDesk, anchorPos: isoToScreen(tx: tx, ty: ty))
            )
        }

        // 2. Pedicure Chairs on raised platform along Right Back Wall wood-slat section
        let pediPerRow = min(5, pediCount)
        let pediRows = Int(ceil(Double(pediCount) / Double(max(1, pediPerRow))))
        let pediStartTx: CGFloat = 1.55
        var pediSlots: [FloorStationSlot] = []
        var caddies: [CGPoint] = []
        pediSlots.reserveCapacity(pediCount)
        for i in 0..<pediCount {
            let row = i / max(1, pediPerRow)
            let col = i % max(1, pediPerRow)
            let tx = pediStartTx + CGFloat(col) * 1.55
            let ty = 1.15 + CGFloat(row) * 1.95
            pediSlots.append(
                FloorStationSlot(index: i, stationType: .pedicure, anchorPos: isoToScreen(tx: tx, ty: ty))
            )
            // Place a side caddy between adjacent chairs in the same row
            if col > 0 {
                caddies.append(isoToScreen(tx: tx - 0.78, ty: ty - 0.15))
            }
        }

        let workDeskMaxTx = 1.85 + CGFloat(max(1, deskCols) - 1) * 2.35 + 1.8
        let pediEndTx = pediStartTx + CGFloat(max(1, pediPerRow)) * 1.55 + 0.55
        let woodSlatEndTx = max(pediEndTx, 4.6)

        // Room depth (ty) accommodates all nail desk rows + front walkway + aquarium clearance
        let deskMaxTy = 3.1 + CGFloat(max(1, desksPerCol) - 1) * 2.25 + 1.95
        let pediClearTy = 1.15 + CGFloat(pediRows) * 1.95 + 2.0
        let roomTilesH = max(8, Int(ceil(max(deskMaxTy, pediClearTy))))

        // 3. Center Divider Aquarium + Right Waiting Area
        let dividerTx = max(workDeskMaxTx, woodSlatEndTx) + 0.5
        let waitingStartTx = dividerTx + 1.05
        let roomTilesW = max(11, Int(ceil(waitingStartTx + 4.9)))

        // Aquarium sits near the front-center dividing Work Area & Waiting Area (matching concept_salon.png)
        let aquariumTx = dividerTx - 0.25
        let aquariumTy = CGFloat(roomTilesH) - 1.35
        let aquariumAnchor = isoToScreen(tx: aquariumTx, ty: aquariumTy)

        // Waiting Area: Circular Rug + Curved Reception Desk + 4 Zero-Gravity Massage Chairs
        let waitingRugTx = waitingStartTx + 1.85
        let waitingRugTy = min(CGFloat(roomTilesH) - 2.3, 4.65)
        let waitingRugAnchor = isoToScreen(tx: waitingRugTx, ty: waitingRugTy)
        let receptionDeskAnchor = isoToScreen(tx: waitingRugTx - 0.05, ty: waitingRugTy - 0.05)

        var waitingSlots: [FloorStationSlot] = []
        for i in 0..<4 {
            let tx = waitingStartTx + 0.65 + CGFloat(i) * 1.08
            let ty: CGFloat = 1.65
            waitingSlots.append(
                FloorStationSlot(index: i, stationType: .nailDesk, anchorPos: isoToScreen(tx: tx, ty: ty))
            )
        }

        // 4. Three Corner Plants matching concept_salon.png
        let cornerPlants: [FloorDecorPlacement] = [
            FloorDecorPlacement(
                id: "plant_potted_monstera",
                angle: .se,
                anchorPos: isoToScreen(tx: 0.65, ty: 0.65)
            ),
            FloorDecorPlacement(
                id: "plant_potted_tall_leafy",
                angle: .se,
                anchorPos: isoToScreen(tx: 0.65, ty: CGFloat(roomTilesH) - 1.05)
            ),
            FloorDecorPlacement(
                id: "plant_potted_broadleaf",
                angle: .se,
                anchorPos: isoToScreen(tx: woodSlatEndTx + 0.35, ty: 0.72)
            )
        ]

        // 5. Open collision-free Walkway Waypoints (central promenade between desks, pedi, aquarium, and rug)
        let aisleTx = max(workDeskMaxTx - 0.55, 2.6)
        let midTy = CGFloat(roomTilesH) * 0.52
        let walkwayWaypoints: [CGPoint] = [
            isoToScreen(tx: aisleTx, ty: max(2.8, midTy - 1.4)),
            isoToScreen(tx: aisleTx + 0.9, ty: midTy - 0.4),
            isoToScreen(tx: aisleTx + 0.3, ty: midTy + 0.8),
            isoToScreen(tx: max(1.4, aisleTx - 1.1), ty: CGFloat(roomTilesH) - 1.1),
            isoToScreen(tx: dividerTx + 0.2, ty: max(3.2, midTy - 0.8)),
            isoToScreen(tx: waitingRugTx - 1.1, ty: waitingRugTy + 0.9),
            isoToScreen(tx: aisleTx + 1.2, ty: max(3.0, midTy + 0.2))
        ]

        // 6. Compute exact isometric room bounds (including back wall height & front floor slab drop)
        let wallHeightPt: CGFloat = 210
        let topCorner = isoToScreen(tx: 0, ty: 0)
        let rightCorner = isoToScreen(tx: CGFloat(roomTilesW), ty: 0)
        let leftCorner = isoToScreen(tx: 0, ty: CGFloat(roomTilesH))
        let bottomCorner = isoToScreen(tx: CGFloat(roomTilesW), ty: CGFloat(roomTilesH))

        let minX = leftCorner.x - 56
        let maxX = rightCorner.x + 56
        let minY = topCorner.y - wallHeightPt - 44
        let maxY = bottomCorner.y + 64
        let roomBounds = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)

        let wpXs = walkwayWaypoints.map(\.x)
        let wpYs = walkwayWaypoints.map(\.y)
        let idleRoamingBounds = CGRect(
            x: (wpXs.min() ?? -100),
            y: (wpYs.min() ?? 0),
            width: max(120, (wpXs.max() ?? 100) - (wpXs.min() ?? -100)),
            height: max(80, (wpYs.max() ?? 120) - (wpYs.min() ?? 0))
        )

        return SalonFloorLayout(
            activeTechnicianCount: activeTechnicianCount,
            roomTilesW: roomTilesW,
            roomTilesH: roomTilesH,
            woodSlatEndTx: woodSlatEndTx,
            wallHeightPt: wallHeightPt,
            nailStations: nailSlots,
            pedicureStations: pediSlots,
            pedicureCaddies: caddies,
            waitingChairs: waitingSlots,
            aquariumAnchor: aquariumAnchor,
            receptionDeskAnchor: receptionDeskAnchor,
            waitingRugAnchor: waitingRugAnchor,
            cornerPlants: cornerPlants,
            walkwayWaypoints: walkwayWaypoints,
            roomBounds: roomBounds,
            idleRoamingBounds: idleRoamingBounds
        )
    }

    /// Computes Smart Default Camera scale & offset to auto-fit the entire room inside `viewportSize`.
    public func smartDefaultCamera(for viewportSize: CGSize, padding: CGFloat = 24) -> FloorCameraFit {
        guard viewportSize.width > 0, viewportSize.height > 0, roomBounds.width > 0, roomBounds.height > 0 else {
            return FloorCameraFit(scale: 1.0, offset: .zero)
        }
        let availW = max(1, viewportSize.width - padding * 2)
        let availH = max(1, viewportSize.height - padding * 2)
        let scale = min(availW / roomBounds.width, availH / roomBounds.height)
        let clampedScale = min(max(scale, 0.25), 2.5)
        let offset = CGPoint(
            x: viewportSize.width / 2.0 - roomBounds.midX * clampedScale,
            y: viewportSize.height / 2.0 - roomBounds.midY * clampedScale
        )
        return FloorCameraFit(scale: clampedScale, offset: offset)
    }
}

// MARK: - Station Allocation, Pedicure Overflow & Compaction (Section 5C)

public enum OccupiedSeat: Equatable, Hashable, Sendable {
    case nailDesk(index: Int)
    case pedicureChair(index: Int)
    case pedicureOverflowOnNailDesk(index: Int)
}

public struct StationAssignmentMap: Equatable, Sendable {
    /// Maps `techId -> OccupiedSeat`.
    public var seatsByTechId: [String: OccupiedSeat] = [:]

    public init(seatsByTechId: [String: OccupiedSeat] = [:]) {
        self.seatsByTechId = seatsByTechId
    }

    /// Seats a service at an appropriate open station:
    /// - `.nailDesk`: lowest open Nail Desk index
    /// - `.pedicure`: lowest open Pedicure Chair index first; overflows to lowest open Nail Desk when full
    @discardableResult
    public mutating func seat(
        techId: String,
        stationType: StationType,
        nailStationCount: Int,
        pedicureChairCount: Int
    ) -> OccupiedSeat? {
        let occupiedNailIndices = Set(seatsByTechId.values.compactMap { seat -> Int? in
            switch seat {
            case .nailDesk(let i), .pedicureOverflowOnNailDesk(let i): return i
            case .pedicureChair: return nil
            }
        })
        let occupiedPediIndices = Set(seatsByTechId.values.compactMap { seat -> Int? in
            if case .pedicureChair(let i) = seat { return i }
            return nil
        })

        switch stationType {
        case .nailDesk:
            if let open = (0..<nailStationCount).first(where: { !occupiedNailIndices.contains($0) }) {
                let seat = OccupiedSeat.nailDesk(index: open)
                seatsByTechId[techId] = seat
                return seat
            }
            return nil
        case .pedicure:
            if let openPedi = (0..<pedicureChairCount).first(where: { !occupiedPediIndices.contains($0) }) {
                let seat = OccupiedSeat.pedicureChair(index: openPedi)
                seatsByTechId[techId] = seat
                return seat
            }
            if let openOverflow = (0..<nailStationCount).first(where: { !occupiedNailIndices.contains($0) }) {
                let seat = OccupiedSeat.pedicureOverflowOnNailDesk(index: openOverflow)
                seatsByTechId[techId] = seat
                return seat
            }
            return nil
        }
    }

    /// Section 5C Station Compaction when `activeTechnicianCount` decreases:
    /// 1) Compact occupied Nail Desks (including seated Overflow) into `0..<newNailCount` first.
    /// 2) Compact occupied Pedicure Chairs into `0..<newPediCount`, moving excess Pedicure pairs
    ///    into Overflow at unoccupied Nail Desks.
    public mutating func compact(newNailCount: Int, newPediCount: Int) {
        var usedNailIndices = Set<Int>()
        var nailEntriesOutOfBounds: [(techId: String, isOverflow: Bool, oldIndex: Int)] = []

        for (techId, seat) in seatsByTechId {
            switch seat {
            case .nailDesk(let idx):
                if idx < newNailCount {
                    usedNailIndices.insert(idx)
                } else {
                    nailEntriesOutOfBounds.append((techId, false, idx))
                }
            case .pedicureOverflowOnNailDesk(let idx):
                if idx < newNailCount {
                    usedNailIndices.insert(idx)
                } else {
                    nailEntriesOutOfBounds.append((techId, true, idx))
                }
            case .pedicureChair:
                break
            }
        }

        for entry in nailEntriesOutOfBounds.sorted(by: { $0.oldIndex < $1.oldIndex }) {
            if let open = (0..<newNailCount).first(where: { !usedNailIndices.contains($0) }) {
                usedNailIndices.insert(open)
                seatsByTechId[entry.techId] = entry.isOverflow
                    ? .pedicureOverflowOnNailDesk(index: open)
                    : .nailDesk(index: open)
            } else {
                seatsByTechId.removeValue(forKey: entry.techId)
            }
        }

        var usedPediIndices = Set<Int>()
        var pediOutOfBounds: [(techId: String, oldIndex: Int)] = []
        for (techId, seat) in seatsByTechId {
            if case .pedicureChair(let idx) = seat {
                if idx < newPediCount {
                    usedPediIndices.insert(idx)
                } else {
                    pediOutOfBounds.append((techId, idx))
                }
            }
        }

        for entry in pediOutOfBounds.sorted(by: { $0.oldIndex < $1.oldIndex }) {
            if let openPedi = (0..<newPediCount).first(where: { !usedPediIndices.contains($0) }) {
                usedPediIndices.insert(openPedi)
                seatsByTechId[entry.techId] = .pedicureChair(index: openPedi)
            } else if let openNail = (0..<newNailCount).first(where: { !usedNailIndices.contains($0) }) {
                usedNailIndices.insert(openNail)
                seatsByTechId[entry.techId] = .pedicureOverflowOnNailDesk(index: openNail)
            } else {
                seatsByTechId.removeValue(forKey: entry.techId)
            }
        }
    }
}

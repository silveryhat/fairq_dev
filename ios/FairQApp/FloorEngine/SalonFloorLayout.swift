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

public struct FloorCameraFit: Equatable, Sendable {
    public let scale: CGFloat
    public let offset: CGPoint
}

/// Procedural 2.5D dimetric (`2:1`) salon floor layout matching `shared/concept_salon.png`:
/// - Left Work Area: 1–25 Nail Desks + `ceil(2/3 * N)` capped at 10 Pedicure Chairs on raised platform
/// - Center Divider: Freshwater Aquarium shifting proportionally with Work Area
/// - Right Waiting Area: Circular white rug + curved Reception Desk (flower vase + POS tablet) + 4 Zero-Gravity Massage Chairs
public struct SalonFloorLayout: Equatable, Sendable {
    public let activeTechnicianCount: Int
    public let nailStations: [FloorStationSlot]
    public let pedicureStations: [FloorStationSlot]
    public let waitingChairs: [FloorStationSlot]
    public let aquariumAnchor: CGPoint
    public let receptionDeskAnchor: CGPoint
    public let waitingRugAnchor: CGPoint
    public let roomBounds: CGRect
    public let idleRoamingBounds: CGRect

    public static func nailStationCount(for activeTechnicianCount: Int) -> Int {
        min(25, max(1, activeTechnicianCount))
    }

    public static func pedicureChairCount(for nailStationCount: Int) -> Int {
        min(10, Int(ceil(Double(max(1, nailStationCount)) * 2.0 / 3.0)))
    }

    /// Projects isometric tile coordinates `(tx, ty)` into `@1x` 2:1 dimetric screen points.
    public static func isoToScreen(tx: CGFloat, ty: CGFloat, tileW: CGFloat = 128, tileH: CGFloat = 64) -> CGPoint {
        CGPoint(
            x: (tx - ty) * (tileW / 2.0),
            y: (tx + ty) * (tileH / 2.0)
        )
    }

    public static func build(activeTechnicianCount: Int) -> SalonFloorLayout {
        let nailCount = nailStationCount(for: activeTechnicianCount)
        let pediCount = pedicureChairCount(for: nailCount)

        // Nail Desk grid in Left Work Area (collision-free multi-row isometric layout)
        let desksPerRow = nailCount <= 4 ? 2 : (nailCount <= 9 ? 3 : (nailCount <= 16 ? 4 : 5))
        let deskRows = Int(ceil(Double(nailCount) / Double(desksPerRow)))

        var nailSlots: [FloorStationSlot] = []
        nailSlots.reserveCapacity(nailCount)
        for i in 0..<nailCount {
            let row = i / desksPerRow
            let col = i % desksPerRow
            let tx = CGFloat(col) * 2.15 + 1.2
            let ty = CGFloat(row) * 2.25 + 2.4
            nailSlots.append(
                FloorStationSlot(index: i, stationType: .nailDesk, anchorPos: isoToScreen(tx: tx, ty: ty))
            )
        }

        // Pedicure Chairs on raised upper-right Work Area platform (wrapping to row 2 if > 5)
        let pediPerRow = min(5, pediCount)
        let pediStartX = CGFloat(desksPerRow) * 2.15 + 1.4
        var pediSlots: [FloorStationSlot] = []
        pediSlots.reserveCapacity(pediCount)
        for i in 0..<pediCount {
            let row = i / max(1, pediPerRow)
            let col = i % max(1, pediPerRow)
            let tx = pediStartX + CGFloat(col) * 1.85
            let ty = 0.9 + CGFloat(row) * 2.1
            pediSlots.append(
                FloorStationSlot(index: i, stationType: .pedicure, anchorPos: isoToScreen(tx: tx, ty: ty))
            )
        }

        // Center Divider Aquarium & Right Waiting Area shift proportionally as Work Area expands
        let workAreaMaxTx = max(
            CGFloat(desksPerRow) * 2.15 + 2.0,
            pediStartX + CGFloat(pediPerRow) * 1.85 + 1.2
        )
        let workAreaMaxTy = max(CGFloat(deskRows) * 2.25 + 2.6, 6.0)

        let aquariumAnchor = isoToScreen(tx: workAreaMaxTx + 0.5, ty: workAreaMaxTy * 0.58)
        let waitingRugAnchor = isoToScreen(tx: workAreaMaxTx + 2.8, ty: workAreaMaxTy * 0.62)
        let receptionDeskAnchor = isoToScreen(tx: workAreaMaxTx + 2.8, ty: workAreaMaxTy * 0.58)

        // 4 Zero-Gravity Massage Chairs (Waiting Area Invariant) facing the reception desk
        var waitingSlots: [FloorStationSlot] = []
        for i in 0..<4 {
            let tx = workAreaMaxTx + 3.4 + CGFloat(i) * 1.25
            let ty = 1.6 + CGFloat(i) * 0.55
            waitingSlots.append(
                FloorStationSlot(index: i, stationType: .nailDesk, anchorPos: isoToScreen(tx: tx, ty: ty))
            )
        }

        // Compute room bounds encompassing all stations, walls, aquarium, and waiting area
        let allPoints = nailSlots.map(\.anchorPos) + pediSlots.map(\.anchorPos) + waitingSlots.map(\.anchorPos)
            + [aquariumAnchor, receptionDeskAnchor, waitingRugAnchor]
        let minX = (allPoints.map(\.x).min() ?? -300) - 220
        let maxX = (allPoints.map(\.x).max() ?? 300) + 220
        let minY = (allPoints.map(\.y).min() ?? -200) - 240
        let maxY = (allPoints.map(\.y).max() ?? 200) + 180
        let roomBounds = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)

        let idleMinX = (nailSlots.map(\.anchorPos.x).min() ?? -100) - 40
        let idleMaxX = aquariumAnchor.x - 60
        let idleMinY = (nailSlots.map(\.anchorPos.y).min() ?? 0) - 30
        let idleMaxY = (nailSlots.map(\.anchorPos.y).max() ?? 200) + 60
        let idleRoamingBounds = CGRect(
            x: idleMinX,
            y: idleMinY,
            width: max(120, idleMaxX - idleMinX),
            height: max(80, idleMaxY - idleMinY)
        )

        return SalonFloorLayout(
            activeTechnicianCount: activeTechnicianCount,
            nailStations: nailSlots,
            pedicureStations: pediSlots,
            waitingChairs: waitingSlots,
            aquariumAnchor: aquariumAnchor,
            receptionDeskAnchor: receptionDeskAnchor,
            waitingRugAnchor: waitingRugAnchor,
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
        // 1. Compact Nail Desks & seated Overflow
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
            }
        }

        // 2. Compact Pedicure Chairs, overflowing excess into open Nail Desks
        var usedPediIndices = Set<Int>()
        var pediEntriesOutOfBounds: [(techId: String, oldIndex: Int)] = []

        for (techId, seat) in seatsByTechId {
            if case .pedicureChair(let idx) = seat {
                if idx < newPediCount {
                    usedPediIndices.insert(idx)
                } else {
                    pediEntriesOutOfBounds.append((techId, idx))
                }
            }
        }

        for entry in pediEntriesOutOfBounds.sorted(by: { $0.oldIndex < $1.oldIndex }) {
            if let openPedi = (0..<newPediCount).first(where: { !usedPediIndices.contains($0) }) {
                usedPediIndices.insert(openPedi)
                seatsByTechId[entry.techId] = .pedicureChair(index: openPedi)
            } else if let openOverflow = (0..<newNailCount).first(where: { !usedNailIndices.contains($0) }) {
                usedNailIndices.insert(openOverflow)
                seatsByTechId[entry.techId] = .pedicureOverflowOnNailDesk(index: openOverflow)
            }
        }
    }
}

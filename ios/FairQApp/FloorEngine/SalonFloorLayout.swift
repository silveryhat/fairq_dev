import CoreGraphics
import Foundation

public enum SeasonalFloorTheme: String, Codable, CaseIterable, Sendable {
    case none
    case newYear = "new_year"
    case lunarNewYear = "lunar_new_year"
    case summer
    case fall
    case halloween
    case winter
}

public enum FloorTileStyle: String, Codable, CaseIterable, Sendable {
    case oakPlank = "oak_plank"
    case creamMarble = "cream_marble"
    case blushChecker = "blush_checker"
    case slatePorcelain = "slate_porcelain"
    case sageCeramic = "sage_ceramic"
    case travertineSand = "travertine_sand"
}

public enum WallSlatStyle: String, Codable, CaseIterable, Sendable {
    case warmOak = "warm_oak"
    case spaceGray = "space_gray"
    case sageGreen = "sage_green"
    case warmBeige = "warm_beige"
}

public enum OngDiaAltarStyle: String, Codable, CaseIterable, Sendable {
    case none
    case rosewood
    case honeyOak = "honey_oak"
    case creamWalnut = "cream_walnut"

    public var spriteId: String? {
        switch self {
        case .none: return nil
        case .rosewood: return "altar_ong_dia_rosewood"
        case .honeyOak: return "altar_ong_dia_honey_oak"
        case .creamWalnut: return "altar_ong_dia_cream_walnut"
        }
    }
}

public enum WaterFountainStyle: String, Codable, CaseIterable, Sendable {
    case none
    case zenBamboo = "zen_bamboo"
    case lotusCeramic = "lotus_ceramic"
    case terracottaUrn = "terracotta_urn"
    case japaneseZen = "japanese_zen"
    case karesansuiWaterfall = "karesansui_waterfall"
    case chineseBamboo = "chinese_bamboo"
    case spinningBall = "spinning_ball"

    public var spriteId: String? {
        switch self {
        case .none: return nil
        case .zenBamboo: return "fountain_zen_bamboo"
        case .lotusCeramic: return "fountain_lotus_ceramic"
        case .terracottaUrn: return "fountain_terracotta_urn"
        case .japaneseZen: return "fountain_japanese_zen"
        case .karesansuiWaterfall: return "fountain_karesansui_waterfall"
        case .chineseBamboo: return "fountain_chinese_bamboo"
        case .spinningBall: return "fountain_spinning_ball"
        }
    }
}

/// Exact locked `@1x` logical point offsets (half of verified `@2x` Blender 3D Holdout offsets).
public enum StationCompositeOffsets {
    // Nail Desk Station (5-Layer, relative to deskPos)
    public static let nailTechFromDesk = CGPoint(x: 37.5, y: -24.5)
    public static let nailTechStoolFromTech = CGPoint(x: 13.0, y: -1.0)
    public static let nailClientFromDesk = CGPoint(x: -43.5, y: 11.5)
    public static let nailClientChairFromClient = CGPoint(x: -7.5, y: 14.0)

    // Pedicure Station (4-Layer directly on Oak Floor, relative to pediPos)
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
    public let scale: CGFloat

    public init(id: String, angle: IsometricAngle, anchorPos: CGPoint, scale: CGFloat = 1.0) {
        self.id = id
        self.angle = angle
        self.anchorPos = anchorPos
        self.scale = scale
    }
}

public struct FloorCameraFit: Equatable, Sendable {
    public let scale: CGFloat
    public let offset: CGPoint
}

public enum FloorCameraFraming: Equatable, Sendable {
    /// Default live floor camera (clamps minimum scale to 0.25 for readability).
    case standard
    /// Zooms out as needed (down to 0.10) so the entire salon room fits inside the viewport.
    case fitFullRoom
    /// Keeps standard readable scale, panned to the East (right) wall edge when wider than the viewport.
    case alignRightWall
}

/// Procedural 2.5D dimetric (`2:1`) salon floor layout matching `shared/concept_salon.png`:
/// - Airy 330pt walls (windows fit comfortably inside; sconces mounted high above chairs/plants)
/// - Spacious Left Work Area: Pedicure chairs spaced 2.30 tiles (zero wooden slab overlap) +
///   wide central aisle + Nail Desks spaced 2.65×2.55 tiles
/// - Center Divider: Freshwater Aquarium centered between the two long room edges (shifted NE)
/// - Spacious Right Waiting Area: 4 Zero-Gravity Massage Chairs spaced 1.85 tiles apart +
///   Reception Desk & Circular Rug positioned toward the SW front edge
/// - Strictly isometric-axis open walkway loop for natural, collision-free idle technician roaming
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
    public let ongDiaAltarAnchor: CGPoint
    public let waterFountainAnchor: CGPoint
    public let waitingRugAnchor: CGPoint
    public let cornerPlants: [FloorDecorPlacement]
    public let roamNodes: [CGPoint]
    public let roamEdges: [[Int]]
    public let roomBounds: CGRect

    public static func nailStationCount(for activeTechnicianCount: Int) -> Int {
        min(25, max(1, activeTechnicianCount))
    }

    public static func pedicureChairCount(for nailStationCount: Int) -> Int {
        min(10, Int(ceil(Double(max(1, nailStationCount)) * 2.0 / 3.0)))
    }

    /// Canonical walk-cycle playback rate shared by both native `SalonFloorView` and Live Display web viewer.
    /// Walk sprite sheets pack 3 full strides into 12 frames, so 5.5 fps yields a natural unhurried salon pace.
    public static let walkPlaybackFPS: Double = 5.5

    /// Projects isometric tile coordinates `(tx, ty)` into `@1x` 2:1 dimetric screen points.
    /// - `+tx` runs down-right (SE) along the Right Back Wall
    /// - `+ty` runs down-left (SW) along the Left Back Wall
    public static func isoToScreen(tx: CGFloat, ty: CGFloat, tileW: CGFloat = 128, tileH: CGFloat = 64) -> CGPoint {
        CGPoint(
            x: (tx - ty) * (tileW / 2.0),
            y: (tx + ty) * (tileH / 2.0)
        )
    }

    private static let layoutCacheLock = NSLock()
    private static var layoutCacheByNailCount: [Int: SalonFloorLayout] = [:]

    public static func build(activeTechnicianCount: Int) -> SalonFloorLayout {
        let nailCount = nailStationCount(for: activeTechnicianCount)
        layoutCacheLock.lock()
        if let cached = layoutCacheByNailCount[nailCount] {
            layoutCacheLock.unlock()
            return cached
        }
        layoutCacheLock.unlock()

        let built = computeLayout(activeTechnicianCount: nailCount, nailCount: nailCount)
        layoutCacheLock.lock()
        layoutCacheByNailCount[nailCount] = built
        layoutCacheLock.unlock()
        return built
    }

    private static func computeLayout(activeTechnicianCount: Int, nailCount: Int) -> SalonFloorLayout {
        let pediCount = pedicureChairCount(for: nailCount)

        // 1. Pedicure Chairs along Right Back Wall wood-slat section
        // Offset 3.15 tiles from left back wall (tx = 0) so the first chair & corner plant have comfortable clearance
        let pediPerRow = min(5, pediCount)
        let pediRows = Int(ceil(Double(pediCount) / Double(max(1, pediPerRow))))
        let pediStartTx: CGFloat = 3.15
        let pediSpacingTx: CGFloat = 2.30
        let pediStartTy: CGFloat = 1.35
        let pediSpacingTy: CGFloat = 2.35

        var pediSlots: [FloorStationSlot] = []
        var caddies: [CGPoint] = []
        pediSlots.reserveCapacity(pediCount)
        for i in 0..<pediCount {
            let row = i / max(1, pediPerRow)
            let col = i % max(1, pediPerRow)
            let tx = pediStartTx + CGFloat(col) * pediSpacingTx
            let ty = pediStartTy + CGFloat(row) * pediSpacingTy
            pediSlots.append(
                FloorStationSlot(index: i, stationType: .pedicure, anchorPos: isoToScreen(tx: tx, ty: ty))
            )
            if col > 0 {
                caddies.append(isoToScreen(tx: tx - pediSpacingTx * 0.5, ty: ty - 0.15))
            }
        }

        // 2. Nail Desks in Left Work Area with generous spacing & a walkable aisle along the left back wall (tx = 0..2.2)
        let desksPerCol = nailCount <= 4 ? 2 : (nailCount <= 9 ? 3 : (nailCount <= 16 ? 4 : 5))
        let deskCols = Int(ceil(Double(nailCount) / Double(desksPerCol)))
        let deskStartTx: CGFloat = 3.15
        let deskSpacingTx: CGFloat = 3.25
        let deskStartTy: CGFloat = pediStartTy + CGFloat(pediRows) * pediSpacingTy + 2.05
        let deskSpacingTy: CGFloat = 3.10

        var nailSlots: [FloorStationSlot] = []
        nailSlots.reserveCapacity(nailCount)
        for i in 0..<nailCount {
            let col = i / desksPerCol
            let row = i % desksPerCol
            let tx = deskStartTx + CGFloat(col) * deskSpacingTx
            let ty = deskStartTy + CGFloat(row) * deskSpacingTy
            nailSlots.append(
                FloorStationSlot(index: i, stationType: .nailDesk, anchorPos: isoToScreen(tx: tx, ty: ty))
            )
        }

        let workDeskMaxTx = deskStartTx + CGFloat(max(1, deskCols) - 1) * deskSpacingTx + 1.9
        let pediEndTx = pediStartTx + CGFloat(max(1, pediPerRow) - 1) * pediSpacingTx + 1.65
        let woodSlatEndTx = max(pediEndTx, 6.2)

        // Room depth (+ty) accommodates all nail desk rows + spacious front promenade
        let deskMaxTy = deskStartTy + CGFloat(max(1, desksPerCol) - 1) * deskSpacingTy + 2.25
        let roomTilesH = max(10, Int(ceil(deskMaxTy)))

        // 3. Center Divider Aquarium (ensure >= 2.35 tiles west clearance past rightmost nail desk column for Pro 16-25 techs)
        let minCenterAisleTx = workDeskMaxTx + 0.35
        let dividerTx = max(minCenterAisleTx + 2.20, max(workDeskMaxTx, woodSlatEndTx) + 1.15)
        let aquariumTx = dividerTx + 0.15
        let aquariumTy = CGFloat(roomTilesH) * 0.50
        let aquariumAnchor = isoToScreen(tx: aquariumTx, ty: aquariumTy)

        // 4. Right Waiting Area: 4 spacious Zero-Gravity Massage Chairs (1.85-tile spacing)
        // + Circular Rug & Reception Desk shifted toward the SW front edge
        let waitingStartTx = dividerTx + 1.55
        let waitingChairSpacingTx: CGFloat = 1.85
        var waitingSlots: [FloorStationSlot] = []
        for i in 0..<4 {
            let tx = waitingStartTx + 0.85 + CGFloat(i) * waitingChairSpacingTx
            let ty: CGFloat = 1.75
            waitingSlots.append(
                FloorStationSlot(index: i, stationType: .nailDesk, anchorPos: isoToScreen(tx: tx, ty: ty))
            )
        }

        let roomTilesW = max(16, Int(ceil(waitingStartTx + 0.85 + 3.0 * waitingChairSpacingTx + 2.2)))

        // Reception desk (1.5x) & circular rug centered on the midline splitting the 4 waiting chairs,
        // positioned 1 tile closer to the waiting chairs and well inside the SW floor perimeter.
        let waitingChairsMidTx = waitingStartTx + 0.85 + 1.5 * waitingChairSpacingTx
        let waitingRugTx = waitingChairsMidTx + 0.15
        let waitingRugTy = max(4.65, CGFloat(roomTilesH) - 4.65)
        let waitingRugAnchor = isoToScreen(tx: waitingRugTx, ty: waitingRugTy)
        let receptionDeskAnchor = CGPoint(x: waitingRugAnchor.x + 28, y: waitingRugAnchor.y + 16)

        // Ông Địa floor altar placed beside the SW end of the 1.2x Freshwater Aquarium, facing SE
        let ongDiaAltarAnchor = isoToScreen(tx: aquariumTx + 0.15, ty: aquariumTy + 1.85)

        // Corner Spa Water Fountain tucked cleanly in the East corner beneath the wall polish rack
        let waterFountainAnchor = isoToScreen(tx: CGFloat(roomTilesW) - 1.05, ty: 1.35)

        // 5. Three Corner Potted Plants at 1.5x lush spa scale
        let cornerPlants: [FloorDecorPlacement] = [
            FloorDecorPlacement(
                id: "plant_potted_broadleaf",
                angle: .se,
                anchorPos: isoToScreen(tx: 0.78, ty: 0.78),
                scale: 1.5
            ),
            FloorDecorPlacement(
                id: "plant_potted_tall_leafy",
                angle: .se,
                anchorPos: isoToScreen(tx: 0.78, ty: CGFloat(roomTilesH) - 1.05),
                scale: 1.5
            ),
            FloorDecorPlacement(
                id: "plant_potted_monstera",
                angle: .se,
                anchorPos: isoToScreen(tx: woodSlatEndTx + 0.55, ty: 0.88),
                scale: 1.5
            )
        ]

        // 6. Connected Free-Roam Navigation Graph spanning the entire open salon floor:
        // Work-area aisles, West & East sides of the Freshwater Aquarium (with generous clearance around the 1.2x cabinet),
        // front promenade, and Waiting Area in front of all 4 waiting chairs.
        let northAisleTy = pediStartTy + CGFloat(pediRows) * pediSpacingTy + 0.50
        let southAisleTy = CGFloat(roomTilesH) - 0.85
        let westAisleTx: CGFloat = 1.65
        let centerAisleTx = max(westAisleTx + 2.5, max(workDeskMaxTx + 0.35, min(workDeskMaxTx + 0.55, aquariumTx - 2.35)))
        let eastAisleTx = aquariumTx + 1.95
        let waitingAisleTy: CGFloat = 3.55
        let roamNodes: [CGPoint] = [
            isoToScreen(tx: westAisleTx, ty: northAisleTy),                                           // 0: Upper aisle West
            isoToScreen(tx: centerAisleTx, ty: northAisleTy),                                         // 1: Upper center junction
            isoToScreen(tx: centerAisleTx, ty: aquariumTy - 0.35),                                    // 2: Aquarium West viewing spot
            isoToScreen(tx: centerAisleTx, ty: southAisleTy),                                         // 3: South center junction
            isoToScreen(tx: westAisleTx, ty: southAisleTy),                                           // 4: Front promenade West
            isoToScreen(tx: eastAisleTx, ty: waitingAisleTy),                                         // 5: Aquarium NE / Waiting entrance
            isoToScreen(tx: eastAisleTx, ty: aquariumTy + 0.65),                                      // 6: Aquarium East viewing spot (clear of SE cabinet)
            isoToScreen(tx: eastAisleTx, ty: southAisleTy),                                           // 7: Front promenade East (by rug)
            isoToScreen(tx: waitingStartTx + 1.35, ty: waitingAisleTy),                               // 8: Waiting Area West (Chairs 0-1, clear of node 5)
            isoToScreen(tx: waitingStartTx + 0.85 + 1.65 * waitingChairSpacingTx, ty: waitingAisleTy), // 9: Waiting Area Center (Chairs 1-2)
            isoToScreen(tx: waitingStartTx + 0.85 + 3.0 * waitingChairSpacingTx, ty: waitingAisleTy)  // 10: Waiting Area East (Chair 3)
        ]
        let roamEdges: [[Int]] = [
            [1],          // 0 -> 1
            [0, 2, 5],    // 1 -> 0, 2, 5
            [1, 3],       // 2 -> 1, 3 (West of Aquarium)
            [2, 4, 7],    // 3 -> 2, 4, 7
            [3],          // 4 -> 3
            [1, 6, 8],    // 5 -> 1, 6, 8
            [5, 7],       // 6 -> 5, 7 (East of Aquarium)
            [3, 6],       // 7 -> 3, 6
            [5, 9],       // 8 -> 5, 9 (Waiting Chairs 0-1)
            [8, 10],      // 9 -> 8, 10 (Waiting Chairs 1-2)
            [9]           // 10 -> 9 (Waiting Chair 3)
        ]

        // 7. Airy 330pt wall height so 277pt sunlit windows sit comfortably inside the cream wall
        let wallHeightPt: CGFloat = 330
        let topCorner = isoToScreen(tx: 0, ty: 0)
        let rightCorner = isoToScreen(tx: CGFloat(roomTilesW), ty: 0)
        let leftCorner = isoToScreen(tx: 0, ty: CGFloat(roomTilesH))
        let bottomCorner = isoToScreen(tx: CGFloat(roomTilesW), ty: CGFloat(roomTilesH))

        let minX = leftCorner.x - 56
        let maxX = rightCorner.x + 56
        let minY = topCorner.y - wallHeightPt - 44
        let maxY = bottomCorner.y + 64
        let roomBounds = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)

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
            ongDiaAltarAnchor: ongDiaAltarAnchor,
            waterFountainAnchor: waterFountainAnchor,
            waitingRugAnchor: waitingRugAnchor,
            cornerPlants: cornerPlants,
            roamNodes: roamNodes,
            roamEdges: roamEdges,
            roomBounds: roomBounds
        )
    }

    /// Computes Smart Default Camera scale & offset to auto-fit the entire room inside `viewportSize`.
    public func smartDefaultCamera(for viewportSize: CGSize, padding: CGFloat = 24) -> FloorCameraFit {
        cameraFit(for: viewportSize, framing: .standard, padding: padding)
    }

    public func cameraFit(
        for viewportSize: CGSize,
        framing: FloorCameraFraming = .standard,
        padding: CGFloat = 24
    ) -> FloorCameraFit {
        guard viewportSize.width > 0, viewportSize.height > 0, roomBounds.width > 0, roomBounds.height > 0 else {
            return FloorCameraFit(scale: 1.0, offset: .zero)
        }
        let effectivePadding: CGFloat = (framing == .standard) ? padding : min(padding, 12)
        let availW = max(1, viewportSize.width - effectivePadding * 2)
        let availH = max(1, viewportSize.height - effectivePadding * 2)
        let rawScale = min(availW / roomBounds.width, availH / roomBounds.height)
        let minScale: CGFloat = (framing == .fitFullRoom) ? 0.10 : 0.25
        let clampedScale = min(max(rawScale, minScale), 2.5)

        let offsetX: CGFloat
        if framing == .alignRightWall, roomBounds.width * clampedScale > availW {
            offsetX = (viewportSize.width - effectivePadding) - roomBounds.maxX * clampedScale
        } else {
            offsetX = viewportSize.width / 2.0 - roomBounds.midX * clampedScale
        }
        let offsetY = viewportSize.height / 2.0 - roomBounds.midY * clampedScale
        return FloorCameraFit(scale: clampedScale, offset: CGPoint(x: offsetX, y: offsetY))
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
        let safeNailCount = max(0, nailStationCount)
        let safePediCount = max(0, pedicureChairCount)
        // Exclude techId's own previous seat so re-seating never collides with itself.
        let otherSeats = seatsByTechId.filter { $0.key != techId }.values
        let occupiedNailIndices = Set(otherSeats.compactMap { seat -> Int? in
            switch seat {
            case .nailDesk(let i), .pedicureOverflowOnNailDesk(let i): return i
            case .pedicureChair: return nil
            }
        })
        let occupiedPediIndices = Set(otherSeats.compactMap { seat -> Int? in
            if case .pedicureChair(let i) = seat { return i }
            return nil
        })

        switch stationType {
        case .nailDesk:
            if let open = (0..<safeNailCount).first(where: { !occupiedNailIndices.contains($0) }) {
                let seat = OccupiedSeat.nailDesk(index: open)
                seatsByTechId[techId] = seat
                return seat
            }
            return nil
        case .pedicure:
            if let openPedi = (0..<safePediCount).first(where: { !occupiedPediIndices.contains($0) }) {
                let seat = OccupiedSeat.pedicureChair(index: openPedi)
                seatsByTechId[techId] = seat
                return seat
            }
            if let openOverflow = (0..<safeNailCount).first(where: { !occupiedNailIndices.contains($0) }) {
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
        let safeNailCount = max(0, newNailCount)
        let safePediCount = max(0, newPediCount)
        var usedNailIndices = Set<Int>()
        var nailEntriesOutOfBounds: [(techId: String, isOverflow: Bool, oldIndex: Int)] = []

        for (techId, seat) in seatsByTechId {
            switch seat {
            case .nailDesk(let idx):
                if idx < safeNailCount {
                    usedNailIndices.insert(idx)
                } else {
                    nailEntriesOutOfBounds.append((techId, false, idx))
                }
            case .pedicureOverflowOnNailDesk(let idx):
                if idx < safeNailCount {
                    usedNailIndices.insert(idx)
                } else {
                    nailEntriesOutOfBounds.append((techId, true, idx))
                }
            case .pedicureChair:
                break
            }
        }

        for entry in nailEntriesOutOfBounds.sorted(by: { $0.oldIndex < $1.oldIndex }) {
            if let open = (0..<safeNailCount).first(where: { !usedNailIndices.contains($0) }) {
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
                if idx < safePediCount {
                    usedPediIndices.insert(idx)
                } else {
                    pediOutOfBounds.append((techId, idx))
                }
            }
        }

        for entry in pediOutOfBounds.sorted(by: { $0.oldIndex < $1.oldIndex }) {
            if let openPedi = (0..<safePediCount).first(where: { !usedPediIndices.contains($0) }) {
                usedPediIndices.insert(openPedi)
                seatsByTechId[entry.techId] = .pedicureChair(index: openPedi)
            } else if let openNail = (0..<safeNailCount).first(where: { !usedNailIndices.contains($0) }) {
                usedNailIndices.insert(openNail)
                seatsByTechId[entry.techId] = .pedicureOverflowOnNailDesk(index: openNail)
            } else {
                seatsByTechId.removeValue(forKey: entry.techId)
            }
        }
    }
}

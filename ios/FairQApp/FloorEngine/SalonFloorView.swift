import SwiftUI
import UIKit

public enum FloorRenderMode: String, Codable, Equatable, Sendable {
    case live
    case staticMode = "static"
}

public struct FloorTechRenderState: Identifiable, Equatable, Sendable {
    public let id: String
    public let presetId: String
    public let queueState: TechnicianQueueState
    public let occupiedSeat: OccupiedSeat?
    public let activeClientPresetId: String?
    public let isHappyMoment: Bool
    public let activeTapReactionAnim: String?
    public let clientBubbleText: String?

    public init(
        id: String,
        presetId: String,
        queueState: TechnicianQueueState,
        occupiedSeat: OccupiedSeat? = nil,
        activeClientPresetId: String? = nil,
        isHappyMoment: Bool = false,
        activeTapReactionAnim: String? = nil,
        clientBubbleText: String? = nil
    ) {
        self.id = id
        self.presetId = presetId
        self.queueState = queueState
        self.occupiedSeat = occupiedSeat
        self.activeClientPresetId = activeClientPresetId
        self.isHappyMoment = isHappyMoment
        self.activeTapReactionAnim = activeTapReactionAnim
        self.clientBubbleText = clientBubbleText
    }
}

/// Hardware-accelerated 2.5D Isometric Salon Floor Canvas matching `shared/concept_salon.png`:
/// - True 2:1 dimetric diamond room with oak plank floor, 3D wooden slab edge, Left Cream Wall
///   (oval mirror, sconces, sunlit windows, botanical frame), and Right Wood-Slat + Cream Wall
///   (3 sconces, Zen/seasonal art, polish rack)
/// - 60 fps pan & pinch zoom + Smart Default Camera auto-fit
/// - Live `<= 24 fps`, Static `0 fps`, 30-minute Auto-Idle Power Saver, and `0 fps` pause when obscured
/// - Locked 5-layer Nail Desk, 5-layer Pedicure, 2-layer Waiting Chair, single-tank Aquarium interleave,
///   depth-sorted floor entities, and smooth walkway roaming for Idle technicians
public struct SalonFloorView: View {
    public static let maxLiveFPS: Double = 24.0
    public static let autoIdlePowerSaverSeconds: TimeInterval = 30 * 60

    public let activeTechnicianCount: Int
    public let renderMode: FloorRenderMode
    public let isObscured: Bool
    public let seasonalTheme: SeasonalFloorTheme
    public let technicians: [FloorTechRenderState]
    public let waitingClientPresetIds: [String]
    public let furnitureStore: FurnitureSpriteStore?
    public let characterCache: CharacterSpriteSheetCache?
    public let aquarium: AquariumSimulation
    public var onTapAquarium: (() -> Void)?
    public var onTapIdleTechnician: ((String) -> Void)?

    @State private var userScale: CGFloat = 1.0
    @State private var userOffset: CGSize = .zero
    @State private var lastInteractionDate: Date = Date()
    @State private var lastFrameDate: Date = Date()

    public init(
        activeTechnicianCount: Int,
        renderMode: FloorRenderMode = .live,
        isObscured: Bool = false,
        seasonalTheme: SeasonalFloorTheme = .none,
        technicians: [FloorTechRenderState] = [],
        waitingClientPresetIds: [String] = [],
        furnitureStore: FurnitureSpriteStore? = nil,
        characterCache: CharacterSpriteSheetCache? = nil,
        aquarium: AquariumSimulation = AquariumSimulation(),
        onTapAquarium: (() -> Void)? = nil,
        onTapIdleTechnician: ((String) -> Void)? = nil
    ) {
        self.activeTechnicianCount = activeTechnicianCount
        self.renderMode = renderMode
        self.isObscured = isObscured
        self.seasonalTheme = seasonalTheme
        self.technicians = technicians
        self.waitingClientPresetIds = waitingClientPresetIds
        self.furnitureStore = furnitureStore
        self.characterCache = characterCache
        self.aquarium = aquarium
        self.onTapAquarium = onTapAquarium
        self.onTapIdleTechnician = onTapIdleTechnician
    }

    private var isLiveAnimationActive: Bool {
        guard renderMode == .live, !isObscured else { return false }
        return Date().timeIntervalSince(lastInteractionDate) < Self.autoIdlePowerSaverSeconds
    }

    public var body: some View {
        let layout = SalonFloorLayout.build(activeTechnicianCount: activeTechnicianCount)

        GeometryReader { geo in
            let smartFit = layout.smartDefaultCamera(for: geo.size)
            let effectiveScale = smartFit.scale * userScale
            let effectiveOffset = CGPoint(
                x: smartFit.offset.x + userOffset.width,
                y: smartFit.offset.y + userOffset.height
            )

            TimelineView(.periodic(from: .now, by: isLiveAnimationActive ? (1.0 / Self.maxLiveFPS) : 3600)) { timeline in
                Canvas { context, size in
                    // Warm spa ivory canvas background (#FAF3E8)
                    context.fill(
                        Path(CGRect(origin: .zero, size: size)),
                        with: .color(Color(red: 250 / 255, green: 243 / 255, blue: 232 / 255))
                    )

                    let elapsed = isLiveAnimationActive ? timeline.date.timeIntervalSinceReferenceDate : 0
                    if isLiveAnimationActive {
                        let dt = min(0.1, max(0, timeline.date.timeIntervalSince(lastFrameDate)))
                        aquarium.step(dt: dt)
                    }

                    context.translateBy(x: effectiveOffset.x, y: effectiveOffset.y)
                    context.scaleBy(x: effectiveScale, y: effectiveScale)

                    // 1. Isometric Room Architecture (Floor Tiles, 3D Slab Rim, Back Walls & Wall Fixtures)
                    drawIsometricRoomArchitecture(context: &context, layout: layout)

                    // 2. Floor-level Circular Waiting Rug (always beneath Reception Desk & feet)
                    drawFurniture(&context, id: "waiting_rug_circular", angle: .se, at: layout.waitingRugAnchor)

                    // 3. Depth-sorted (Painter's Algorithm) Floor Entities
                    drawDepthSortedFloorEntities(context: &context, layout: layout, elapsed: elapsed)
                }
                .onChange(of: timeline.date) { newDate in
                    lastFrameDate = newDate
                }
            }
            .overlay(
                FloorPinchPanOverlay(
                    onPanDelta: { delta in
                        lastInteractionDate = Date()
                        userOffset.width += delta.width
                        userOffset.height += delta.height
                    },
                    onPinchDelta: { scaleDelta, anchor in
                        lastInteractionDate = Date()
                        let oldScale = userScale
                        let newScale = min(max(oldScale * scaleDelta, 0.4), 3.5)
                        let ratio = newScale / oldScale
                        let oldEffX = smartFit.offset.x + userOffset.width
                        let oldEffY = smartFit.offset.y + userOffset.height
                        let newEffX = anchor.x - (anchor.x - oldEffX) * ratio
                        let newEffY = anchor.y - (anchor.y - oldEffY) * ratio
                        userScale = newScale
                        userOffset = CGSize(
                            width: newEffX - smartFit.offset.x,
                            height: newEffY - smartFit.offset.y
                        )
                    },
                    onSingleTap: {
                        lastInteractionDate = Date()
                        if aquarium.feed(at: Date().timeIntervalSince1970) {
                            onTapAquarium?()
                        }
                    },
                    onDoubleTap: {
                        lastInteractionDate = Date()
                        withAnimation(.easeOut(duration: 0.2)) {
                            userScale = 1.0
                            userOffset = .zero
                        }
                    }
                )
            )
        }
    }

    // MARK: - Isometric Room Architecture (Floor Tiles, 3D Slab Edge, Left & Right Back Walls)

    private func drawIsometricRoomArchitecture(context: inout GraphicsContext, layout: SalonFloorLayout) {
        let outlineColor = Color(red: 74 / 255, green: 53 / 255, blue: 40 / 255) // #4A3528
        let wallCream = Color(red: 249 / 255, green: 242 / 255, blue: 229 / 255)
        let wallCapCream = Color(red: 240 / 255, green: 230 / 255, blue: 214 / 255)
        let floorBaseOak = Color(red: 223 / 255, green: 192 / 255, blue: 151 / 255)
        let slabFrontLeft = Color(red: 196 / 255, green: 154 / 255, blue: 108 / 255)
        let slabFrontRight = Color(red: 168 / 255, green: 125 / 255, blue: 82 / 255)
        let woodSlatBase = Color(red: 204 / 255, green: 156 / 255, blue: 108 / 255)
        let woodSlatGroove = Color(red: 148 / 255, green: 104 / 255, blue: 64 / 255)
        let baseboardColor = Color(red: 230 / 255, green: 216 / 255, blue: 196 / 255)

        let w = CGFloat(layout.roomTilesW)
        let h = CGFloat(layout.roomTilesH)
        let wallH = layout.wallHeightPt
        let slabH: CGFloat = 18

        let top = SalonFloorLayout.isoToScreen(tx: 0, ty: 0)
        let right = SalonFloorLayout.isoToScreen(tx: w, ty: 0)
        let left = SalonFloorLayout.isoToScreen(tx: 0, ty: h)
        let bottom = SalonFloorLayout.isoToScreen(tx: w, ty: h)

        let topTop = CGPoint(x: top.x, y: top.y - wallH)
        let leftTop = CGPoint(x: left.x, y: left.y - wallH)
        let rightTop = CGPoint(x: right.x, y: right.y - wallH)

        // 1. Floor Diamond clipped & tiled with oak planks
        var floorDiamond = Path()
        floorDiamond.move(to: top)
        floorDiamond.addLine(to: right)
        floorDiamond.addLine(to: bottom)
        floorDiamond.addLine(to: left)
        floorDiamond.closeSubpath()

        context.fill(floorDiamond, with: .color(floorBaseOak))

        context.drawLayer { floorLayer in
            floorLayer.clip(to: floorDiamond)
            // Tile floor_tile_oak_plank at 128x73 per 1x1 isometric tile (matching 128x64 iso grid)
            if let tileSprite = furnitureStore?.sprite(id: "floor_tile_oak_plank", angle: .se) {
                let tileW: CGFloat = 128
                let tileH: CGFloat = 73
                for tx in 0..<layout.roomTilesW {
                    for ty in 0..<layout.roomTilesH {
                        let center = SalonFloorLayout.isoToScreen(tx: CGFloat(tx) + 0.5, ty: CGFloat(ty) + 0.5)
                        let rect = CGRect(x: center.x - tileW / 2, y: center.y - tileH / 2, width: tileW, height: tileH)
                        drawCGImage(&floorLayer, image: tileSprite.image, in: rect, flipX: false)
                    }
                }
            }
            // Subtle warm plank seam lines along the SE axis for crispness
            for tyStep in stride(from: CGFloat(0.5), to: h, by: 0.5) {
                var seam = Path()
                seam.move(to: SalonFloorLayout.isoToScreen(tx: 0, ty: tyStep))
                seam.addLine(to: SalonFloorLayout.isoToScreen(tx: w, ty: tyStep))
                floorLayer.stroke(seam, with: .color(outlineColor.opacity(0.10)), lineWidth: 1)
            }
        }

        // 2. 3D Wooden Floor Slab Front Edges (Left-Front & Right-Front)
        var leftSlab = Path()
        leftSlab.move(to: left)
        leftSlab.addLine(to: bottom)
        leftSlab.addLine(to: CGPoint(x: bottom.x, y: bottom.y + slabH))
        leftSlab.addLine(to: CGPoint(x: left.x, y: left.y + slabH))
        leftSlab.closeSubpath()
        context.fill(leftSlab, with: .color(slabFrontLeft))
        context.stroke(leftSlab, with: .color(outlineColor), lineWidth: 1.8)

        var rightSlab = Path()
        rightSlab.move(to: bottom)
        rightSlab.addLine(to: right)
        rightSlab.addLine(to: CGPoint(x: right.x, y: right.y + slabH))
        rightSlab.addLine(to: CGPoint(x: bottom.x, y: bottom.y + slabH))
        rightSlab.closeSubpath()
        context.fill(rightSlab, with: .color(slabFrontRight))
        context.stroke(rightSlab, with: .color(outlineColor), lineWidth: 1.8)

        // 3. Left Back Wall (SW->NE, Cream Plaster)
        var leftWall = Path()
        leftWall.move(to: left)
        leftWall.addLine(to: top)
        leftWall.addLine(to: topTop)
        leftWall.addLine(to: leftTop)
        leftWall.closeSubpath()
        context.fill(leftWall, with: .color(wallCream))

        // Baseboard along Left Back Wall
        var leftBaseboard = Path()
        leftBaseboard.move(to: left)
        leftBaseboard.addLine(to: top)
        leftBaseboard.addLine(to: CGPoint(x: top.x, y: top.y - 12))
        leftBaseboard.addLine(to: CGPoint(x: left.x, y: left.y - 12))
        leftBaseboard.closeSubpath()
        context.fill(leftBaseboard, with: .color(baseboardColor))
        context.stroke(leftWall, with: .color(outlineColor), lineWidth: 2)

        // 4. Right Back Wall (NW->SE, Wood Slat Section + Cream Plaster Section)
        let slatSplit = SalonFloorLayout.isoToScreen(tx: min(w, layout.woodSlatEndTx), ty: 0)
        let slatSplitTop = CGPoint(x: slatSplit.x, y: slatSplit.y - wallH)

        // 4a. Wood-Slat Wall behind Pedicure Platform
        var slatWall = Path()
        slatWall.move(to: top)
        slatWall.addLine(to: slatSplit)
        slatWall.addLine(to: slatSplitTop)
        slatWall.addLine(to: topTop)
        slatWall.closeSubpath()
        context.fill(slatWall, with: .color(woodSlatBase))

        // Draw crisp vertical wooden slats along the wood-slat section
        let slatCount = max(12, Int(layout.woodSlatEndTx * 6.5))
        for i in 1..<slatCount {
            let frac = CGFloat(i) / CGFloat(slatCount)
            let bx = top.x + (slatSplit.x - top.x) * frac
            let by = top.y + (slatSplit.y - top.y) * frac
            var groove = Path()
            groove.move(to: CGPoint(x: bx, y: by))
            groove.addLine(to: CGPoint(x: bx, y: by - wallH))
            context.stroke(groove, with: .color(woodSlatGroove.opacity(0.65)), lineWidth: 1.2)
        }
        context.stroke(slatWall, with: .color(outlineColor), lineWidth: 1.8)

        // 4b. Cream Plaster Section behind Waiting Area
        var rightCreamWall = Path()
        rightCreamWall.move(to: slatSplit)
        rightCreamWall.addLine(to: right)
        rightCreamWall.addLine(to: rightTop)
        rightCreamWall.addLine(to: slatSplitTop)
        rightCreamWall.closeSubpath()
        context.fill(rightCreamWall, with: .color(wallCream))

        var rightBaseboard = Path()
        rightBaseboard.move(to: slatSplit)
        rightBaseboard.addLine(to: right)
        rightBaseboard.addLine(to: CGPoint(x: right.x, y: right.y - 12))
        rightBaseboard.addLine(to: CGPoint(x: slatSplit.x, y: slatSplit.y - 12))
        rightBaseboard.closeSubpath()
        context.fill(rightBaseboard, with: .color(baseboardColor))
        context.stroke(rightCreamWall, with: .color(outlineColor), lineWidth: 2)

        // 5. Architectural Top Wall Trim Cap (8pt thickness matching concept_salon.png)
        let capLift: CGFloat = 10
        var leftCap = Path()
        leftCap.move(to: leftTop)
        leftCap.addLine(to: topTop)
        leftCap.addLine(to: CGPoint(x: topTop.x, y: topTop.y - capLift))
        leftCap.addLine(to: CGPoint(x: leftTop.x - 10, y: leftTop.y - capLift + 5))
        leftCap.closeSubpath()
        context.fill(leftCap, with: .color(wallCapCream))
        context.stroke(leftCap, with: .color(outlineColor), lineWidth: 1.6)

        var rightCap = Path()
        rightCap.move(to: topTop)
        rightCap.addLine(to: rightTop)
        rightCap.addLine(to: CGPoint(x: rightTop.x + 10, y: rightTop.y - capLift + 5))
        rightCap.addLine(to: CGPoint(x: topTop.x, y: topTop.y - capLift))
        rightCap.closeSubpath()
        context.fill(rightCap, with: .color(wallCapCream))
        context.stroke(rightCap, with: .color(outlineColor), lineWidth: 1.6)

        // 6. Wall Fixtures (exact manifest IDs matching concept_salon.png + Seasonal Swaps)
        let sconceId: String
        let wallArtId: String
        switch seasonalTheme {
        case .newYear:
            sconceId = "wall_sconce_firework"
            wallArtId = "wall_art_seasonal_winter"
        case .lunarNewYear:
            sconceId = "wall_lantern_lunar"
            wallArtId = "wall_art_seasonal_spring"
        case .summer:
            sconceId = "wall_sconce_classic"
            wallArtId = "wall_art_seasonal_summer"
        case .none:
            sconceId = "wall_sconce_classic"
            wallArtId = "wall_art_zen"
        }

        // Left Back Wall fixtures (tx = 0; sconces mounted high above plants; botanical frame mirrored to .sw flush with left wall)
        drawFurniture(&context, id: sconceId, angle: .se, at: wallPoint(tx: 0, ty: h * 0.80, liftY: 165))
        drawFurniture(&context, id: "wall_mirror_oval", angle: .se, at: wallPoint(tx: 0, ty: h * 0.68, liftY: 62))
        drawFurniture(&context, id: sconceId, angle: .se, at: wallPoint(tx: 0, ty: h * 0.56, liftY: 165))
        drawFurniture(&context, id: "wall_window_sunlit", angle: .se, at: wallPoint(tx: 0, ty: h * 0.42, liftY: 32))
        drawFurniture(&context, id: "wall_frame_botanical_small", angle: .sw, at: wallPoint(tx: 0, ty: h * 0.28, liftY: 112))
        drawFurniture(&context, id: "wall_window_sunlit", angle: .se, at: wallPoint(tx: 0, ty: h * 0.14, liftY: 32))

        // Right Back Wall — 3 Sconces mounted high above Pedicure chairs on Wood Slats (ty = 0, SW angle)
        for frac in [CGFloat(0.20), CGFloat(0.50), CGFloat(0.80)] {
            drawFurniture(&context, id: sconceId, angle: .sw, at: wallPoint(tx: layout.woodSlatEndTx * frac, ty: 0, liftY: 190))
        }

        // Right Back Wall — Zen/Seasonal Art + 20-Color Polish Rack on Cream Section (ty = 0, SW angle)
        let creamSpan = max(2.0, w - layout.woodSlatEndTx)
        drawFurniture(&context, id: wallArtId, angle: .sw, at: wallPoint(tx: layout.woodSlatEndTx + creamSpan * 0.34, ty: 0, liftY: 74))
        drawFurniture(&context, id: "wall_polish_rack", angle: .sw, at: wallPoint(tx: layout.woodSlatEndTx + creamSpan * 0.74, ty: 0, liftY: 68))
    }

    private func wallPoint(tx: CGFloat, ty: CGFloat, liftY: CGFloat) -> CGPoint {
        let base = SalonFloorLayout.isoToScreen(tx: tx, ty: ty)
        return CGPoint(x: base.x, y: base.y - liftY)
    }

    // MARK: - Depth-Sorted Floor Entities (Painter's Algorithm)

    private enum DrawableFloorItem {
        case cornerPlant(FloorDecorPlacement)
        case pedicureStation(FloorStationSlot)
        case pedicureCaddy(CGPoint)
        case nailStation(FloorStationSlot)
        case waitingChair(index: Int, slot: FloorStationSlot)
        case receptionDesk(CGPoint)
        case aquarium(CGPoint)
        case idleTech(tech: FloorTechRenderState, pos: CGPoint, facing: IsometricAngle, anim: String)
        case summerFlowerPot(CGPoint)

        var depthY: CGFloat {
            switch self {
            case .cornerPlant(let p): return p.anchorPos.y
            case .pedicureStation(let s): return s.anchorPos.y
            case .pedicureCaddy(let p): return p.y
            case .nailStation(let s): return s.anchorPos.y
            case .waitingChair(_, let s): return s.anchorPos.y
            case .receptionDesk(let p): return p.y
            case .aquarium(let p): return p.y
            case .idleTech(_, let pos, _, _): return pos.y
            case .summerFlowerPot(let p): return p.y
            }
        }
    }

    private func drawDepthSortedFloorEntities(
        context: inout GraphicsContext,
        layout: SalonFloorLayout,
        elapsed: Double
    ) {
        var items: [DrawableFloorItem] = []

        for plant in layout.cornerPlants {
            items.append(.cornerPlant(plant))
        }
        for slot in layout.pedicureStations {
            items.append(.pedicureStation(slot))
        }
        for caddy in layout.pedicureCaddies {
            items.append(.pedicureCaddy(caddy))
        }
        for slot in layout.nailStations {
            items.append(.nailStation(slot))
        }
        for (idx, slot) in layout.waitingChairs.enumerated() {
            items.append(.waitingChair(index: idx, slot: slot))
        }
        items.append(.receptionDesk(layout.receptionDeskAnchor))
        items.append(.aquarium(layout.aquariumAnchor))

        if seasonalTheme == .summer {
            let potPos = CGPoint(x: layout.aquariumAnchor.x - 108, y: layout.aquariumAnchor.y + 12)
            items.append(.summerFlowerPot(potPos))
        }

        // Compute smooth waypoint roaming state for every Idle technician
        let idleTechs = technicians.filter { $0.queueState == .idle }
        for (idx, tech) in idleTechs.enumerated() {
            let roam = computeIdleRoamState(
                techIndex: idx,
                waypoints: layout.walkwayWaypoints,
                elapsed: elapsed,
                tapReactionAnim: tech.activeTapReactionAnim
            )
            items.append(.idleTech(tech: tech, pos: roam.pos, facing: roam.facing, anim: roam.anim))
        }

        // Painter's Algorithm sort by screen Y (back-to-front)
        items.sort { $0.depthY < $1.depthY }

        for item in items {
            switch item {
            case .cornerPlant(let p):
                drawFurniture(&context, id: p.id, angle: p.angle, at: p.anchorPos, scale: p.scale)
            case .pedicureStation(let slot):
                drawPedicureStation(context: &context, slot: slot, elapsed: elapsed)
            case .pedicureCaddy(let pos):
                drawFurniture(&context, id: "pedicure_side_caddy", angle: .sw, at: pos)
            case .nailStation(let slot):
                drawNailDeskStation(context: &context, slot: slot, elapsed: elapsed)
            case .waitingChair(let idx, let slot):
                drawWaitingChair(context: &context, index: idx, slot: slot, elapsed: elapsed)
            case .receptionDesk(let pos):
                drawReceptionDesk(context: &context, at: pos)
            case .aquarium(let pos):
                drawAquariumSingleTank(context: &context, at: pos, elapsed: elapsed)
            case .idleTech(let tech, let pos, let facing, let anim):
                drawIdleTechnician(context: &context, tech: tech, at: pos, facing: facing, anim: anim, elapsed: elapsed)
            case .summerFlowerPot(let pos):
                drawFurniture(&context, id: "decor_flower_pot_summer", angle: .se, at: pos)
            }
        }
    }

    // MARK: - 5-Layer Nail Desk Station (Blender 3D Holdout)

    private func drawNailDeskStation(context: inout GraphicsContext, slot: FloorStationSlot, elapsed: Double) {
        let deskPos = slot.anchorPos
        let techPos = CGPoint(
            x: deskPos.x + StationCompositeOffsets.nailTechFromDesk.x,
            y: deskPos.y + StationCompositeOffsets.nailTechFromDesk.y
        )
        let stoolPos = CGPoint(
            x: techPos.x + StationCompositeOffsets.nailTechStoolFromTech.x,
            y: techPos.y + StationCompositeOffsets.nailTechStoolFromTech.y
        )
        let clientPos = CGPoint(
            x: deskPos.x + StationCompositeOffsets.nailClientFromDesk.x,
            y: deskPos.y + StationCompositeOffsets.nailClientFromDesk.y
        )
        let chairPos = CGPoint(
            x: clientPos.x + StationCompositeOffsets.nailClientChairFromClient.x,
            y: clientPos.y + StationCompositeOffsets.nailClientChairFromClient.y
        )

        let occupant = technicians.first {
            $0.occupiedSeat == .nailDesk(index: slot.index) ||
            $0.occupiedSeat == .pedicureOverflowOnNailDesk(index: slot.index)
        }

        // Layer 1: nail_tech_stool (SW)
        drawFurniture(&context, id: "nail_tech_stool", angle: .sw, at: stoolPos)
        // Layer 2: nail_desk_unit (SW)
        drawFurniture(&context, id: "nail_desk_unit", angle: .sw, at: deskPos)
        // Layer 3: tech (SW, Holdout-cut)
        if let tech = occupant {
            let anim = tech.isHappyMoment ? "seated_happy" : "seated_work"
            drawTechSprite(&context, presetId: tech.presetId, anim: anim, angle: .sw, at: techPos, elapsed: elapsed)
        }
        // Layer 4: nail_client_chair (NE)
        drawFurniture(&context, id: "nail_client_chair", angle: .ne, at: chairPos)
        // Layer 5: client (NE, seated_nail, Holdout-cut)
        if let tech = occupant, let clientPreset = tech.activeClientPresetId {
            drawClientSprite(&context, presetId: clientPreset, anim: "seated_nail", angle: .ne, at: clientPos, elapsed: elapsed)
        }
    }

    // MARK: - 5-Layer Pedicure Station (Blender 3D Holdout + Submerged Feet)

    private func drawPedicureStation(context: inout GraphicsContext, slot: FloorStationSlot, elapsed: Double) {
        let pediPos = slot.anchorPos
        let platformPos = CGPoint(
            x: pediPos.x + StationCompositeOffsets.pediPlatformFromPedi.x,
            y: pediPos.y + StationCompositeOffsets.pediPlatformFromPedi.y
        )
        let clientPos = CGPoint(
            x: pediPos.x + StationCompositeOffsets.pediClientFromPedi.x,
            y: pediPos.y + StationCompositeOffsets.pediClientFromPedi.y
        )
        let techPos = CGPoint(
            x: pediPos.x + StationCompositeOffsets.pediTechFromPedi.x,
            y: pediPos.y + StationCompositeOffsets.pediTechFromPedi.y
        )
        let stoolPos = CGPoint(
            x: techPos.x + StationCompositeOffsets.pediTechStoolFromTech.x,
            y: techPos.y + StationCompositeOffsets.pediTechStoolFromTech.y
        )

        let occupant = technicians.first { $0.occupiedSeat == .pedicureChair(index: slot.index) }

        // Layer 1: pedicure_platform_module (SW)
        drawFurniture(&context, id: "pedicure_platform_module", angle: .sw, at: platformPos)
        // Layer 2: pedicure_chair_basin (SW, with 3D spa water)
        drawFurniture(&context, id: "pedicure_chair_basin", angle: .sw, at: pediPos)
        // Layer 3: client (SW, seated_pedi, Holdout-cut)
        if let tech = occupant, let clientPreset = tech.activeClientPresetId {
            drawClientSprite(&context, presetId: clientPreset, anim: "seated_pedi", angle: .sw, at: clientPos, elapsed: elapsed)
        }
        // Layer 4: pedicure_tech_stool (SW)
        drawFurniture(&context, id: "pedicure_tech_stool", angle: .sw, at: stoolPos)
        // Layer 5: tech (NE, Holdout-cut)
        if let tech = occupant {
            let anim = tech.isHappyMoment ? "seated_happy" : "seated_work"
            drawTechSprite(&context, presetId: tech.presetId, anim: anim, angle: .ne, at: techPos, elapsed: elapsed)
        }
    }

    // MARK: - Single-Tank Isometric Aquarium Interleave (Matched to aquarium_preview.html)

    private func drawAquariumSingleTank(context: inout GraphicsContext, at anchor: CGPoint, elapsed: Double) {
        // Layer 1: fish_tank_cabinet_base (SE) scaled to 1.35x — drawn ONCE (no duplicated offset glass sprite!)
        guard let baseSprite = furnitureStore?.sprite(id: "fish_tank_cabinet_base", angle: .se) else { return }
        let tankScale: CGFloat = 1.35
        let scaledSize = CGSize(width: baseSprite.sizePt.width * tankScale, height: baseSprite.sizePt.height * tankScale)
        let scaledPivot = CGPoint(x: baseSprite.pivotPt.x * tankScale, y: baseSprite.pivotPt.y * tankScale)
        let tankOrigin = CGPoint(x: anchor.x - scaledPivot.x, y: anchor.y - scaledPivot.y)
        drawCGImage(&context, image: baseSprite.image, in: CGRect(origin: tankOrigin, size: scaledSize), flipX: baseSprite.flipX)

        // Exact @1x sand-floor corners inside fish_tank_cabinet_base, scaled by tankScale (1.35x)
        let p00 = CGPoint(x: 12.0 * tankScale, y: 187.5 * tankScale)   // Left-Back
        let p01 = CGPoint(x: 66.0 * tankScale, y: 217.0 * tankScale)   // Left-Front
        let p10 = CGPoint(x: 198.0 * tankScale, y: 94.0 * tankScale)   // Right-Back
        let p11 = CGPoint(x: 252.5 * tankScale, y: 124.0 * tankScale)  // Right-Front
        let waterH: CGFloat = 74.0 * tankScale

        func tankPoint(u: CGFloat, v: CGFloat, z: CGFloat) -> CGPoint {
            let bx = (1 - u) * (1 - v) * p00.x + (1 - u) * v * p01.x + u * (1 - v) * p10.x + u * v * p11.x
            let by = (1 - u) * (1 - v) * p00.y + (1 - u) * v * p01.y + u * (1 - v) * p10.y + u * v * p11.y
            return CGPoint(x: tankOrigin.x + bx, y: tankOrigin.y + by - z * waterH)
        }

        // Exact isometric water volume clip polygon
        var waterClip = Path()
        waterClip.move(to: tankPoint(u: 0, v: 0, z: 1.0))
        waterClip.addLine(to: tankPoint(u: 1, v: 0, z: 1.0))
        waterClip.addLine(to: tankPoint(u: 1, v: 1, z: 1.0))
        waterClip.addLine(to: tankPoint(u: 1, v: 1, z: 0.0))
        waterClip.addLine(to: tankPoint(u: 0, v: 1, z: 0.0))
        waterClip.addLine(to: tankPoint(u: 0, v: 0, z: 0.0))
        waterClip.closeSubpath()

        context.drawLayer { inner in
            inner.clip(to: waterClip)

            // Layer 2: Back-lane koi & bubbles
            drawAquariumLane(&inner, lane: .back, elapsed: elapsed, tankScale: tankScale, tankPoint: tankPoint)

            // Layer 3: 3 swaying aquarium_plant_cluster sprites on the sandy floor
            for uPos in [CGFloat(0.24), CGFloat(0.54), CGFloat(0.76)] {
                let pt = tankPoint(u: uPos, v: 0.46, z: 0.0)
                drawFurniture(&inner, id: "aquarium_plant_cluster", angle: .se, at: pt, scale: tankScale)
            }

            // Layer 4: Front-lane koi, food pellets & bubbles
            drawAquariumLane(&inner, lane: .front, elapsed: elapsed, tankScale: tankScale, tankPoint: tankPoint)
            for pellet in aquarium.pellets {
                let pt = tankPoint(u: pellet.x, v: pellet.depthV, z: max(0.04, 1.0 - pellet.y))
                let pr = 1.8 * tankScale
                inner.fill(Path(ellipseIn: CGRect(x: pt.x - pr, y: pt.y - pr, width: pr * 2, height: pr * 2)), with: .color(.brown))
            }

            // Layer 5: 15% turquoise front-glass tint & subtle sheen
            var frontGlass = Path()
            frontGlass.move(to: tankPoint(u: 0, v: 1, z: 1.0))
            frontGlass.addLine(to: tankPoint(u: 1, v: 1, z: 1.0))
            frontGlass.addLine(to: tankPoint(u: 1, v: 1, z: 0.0))
            frontGlass.addLine(to: tankPoint(u: 0, v: 1, z: 0.0))
            frontGlass.closeSubpath()
            inner.fill(frontGlass, with: .color(Color(red: 118 / 255, green: 205 / 255, blue: 224 / 255).opacity(0.15)))
        }
    }

    private func drawAquariumLane(
        _ context: inout GraphicsContext,
        lane: AquariumDepthLane,
        elapsed: Double,
        tankScale: CGFloat,
        tankPoint: (CGFloat, CGFloat, CGFloat) -> CGPoint
    ) {
        for bubble in aquarium.bubbles where bubble.lane == lane {
            let wobbleU = sin(bubble.wobblePhase) * 0.012
            let pt = tankPoint(bubble.x + wobbleU, bubble.depthV, max(0.05, min(0.95, 1.0 - bubble.y)))
            let r = max(1.0, bubble.radius * 0.65 * tankScale)
            context.stroke(
                Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)),
                with: .color(Color.white.opacity(0.65)),
                lineWidth: 0.9
            )
        }

        // Depth-sort fish within lane by depthV so front-most fish draw cleanly on top
        let laneFish = aquarium.fishes
            .filter { $0.lane == lane }
            .sorted { $0.depthV < $1.depthV }

        for fish in laneFish {
            let pt = tankPoint(fish.x, fish.depthV, max(0.15, min(0.85, 1.0 - fish.y)))
            if let sheet = characterCache?.fishSheet(fishId: fish.species.rawValue, angle: fish.facingAngle) {
                let frameIdx = Int(elapsed * Double(sheet.fps)) % max(1, sheet.frameCount)
                if let frame = sheet.croppedFrame(at: frameIdx) {
                    let w = sheet.frameSizePt.width * fish.scale * 0.85 * tankScale
                    let h = sheet.frameSizePt.height * fish.scale * 0.85 * tankScale
                    let drawRect = CGRect(x: pt.x - w / 2, y: pt.y - h / 2, width: w, height: h)
                    drawCGImage(&context, image: frame, in: drawRect, flipX: sheet.flipX)
                }
            }
        }
    }

    // MARK: - Waiting Area: Reception Desk (with Flower Vase & POS Tablet) & 4 Massage Chairs

    private func drawReceptionDesk(context: inout GraphicsContext, at anchor: CGPoint) {
        drawFurniture(&context, id: "reception_desk", angle: .sw, at: anchor)
        // Flower vase & POS tablet seated squarely on the brown top wooden counter surface
        drawFurniture(&context, id: "reception_flower_vase", angle: .se, at: CGPoint(x: anchor.x - 42, y: anchor.y - 72), scale: 0.88)
        drawFurniture(&context, id: "reception_pos_tablet", angle: .sw, at: CGPoint(x: anchor.x + 12, y: anchor.y - 50), scale: 0.90)
    }

    private func drawWaitingChair(
        context: inout GraphicsContext,
        index: Int,
        slot: FloorStationSlot,
        elapsed: Double
    ) {
        let wchairPos = slot.anchorPos
        // Layer 1: waiting_massage_chair (SW)
        drawFurniture(&context, id: "waiting_massage_chair", angle: .sw, at: wchairPos)
        // Layer 2: client (SW, seated_waiting, Holdout-cut)
        if index < waitingClientPresetIds.count {
            let clientPos = CGPoint(
                x: wchairPos.x + StationCompositeOffsets.waitingClientFromChair.x,
                y: wchairPos.y + StationCompositeOffsets.waitingClientFromChair.y
            )
            drawClientSprite(&context, presetId: waitingClientPresetIds[index], anim: "seated_waiting", angle: .sw, at: clientPos, elapsed: elapsed)
        }
    }

    // MARK: - Natural Constant-Speed Isometric-Axis Roaming for Idle Technicians

    private func computeIdleRoamState(
        techIndex: Int,
        waypoints: [CGPoint],
        elapsed: Double,
        tapReactionAnim: String?
    ) -> (pos: CGPoint, facing: IsometricAngle, anim: String) {
        guard !waypoints.isEmpty else {
            return (.zero, .se, tapReactionAnim ?? "idle")
        }
        if waypoints.count == 1 || elapsed <= 0 {
            let pt = waypoints[techIndex % waypoints.count]
            return (pt, (techIndex % 2 == 0) ? .se : .sw, tapReactionAnim ?? "idle")
        }

        // Constant natural walking speed (~46 pt/sec) along strictly axis-aligned isometric segments
        // so legs never skate/moonwalk, with calm 3.0s idle pauses keeping the arrival facing direction.
        let walkSpeedPtPerSec: Double = 46.0
        let pauseDur: Double = 3.0
        let count = waypoints.count

        // Small deterministic lane offset so idle technicians don't overlap when sharing the loop
        let laneOffset = CGPoint(
            x: CGFloat((techIndex % 3) - 1) * 16.0,
            y: CGFloat(((techIndex / 3) % 2) * 12 - 6)
        )
        let route: [CGPoint] = (0..<count).map { idx in
            let wIdx = (idx + techIndex) % count
            let wp = waypoints[wIdx]
            return CGPoint(x: wp.x + laneOffset.x, y: wp.y + laneOffset.y)
        }

        // Precompute exact duration of each segment = (distance / walkSpeed) + pauseDur
        var segmentDurations: [Double] = []
        var totalCycle: Double = 0
        for i in 0..<count {
            let a = route[i]
            let b = route[(i + 1) % count]
            let dist = hypot(Double(b.x - a.x), Double(b.y - a.y))
            let dur = max(0.5, dist / walkSpeedPtPerSec) + pauseDur
            segmentDurations.append(dur)
            totalCycle += dur
        }

        let staggered = (elapsed + Double(techIndex) * 4.3).truncatingRemainder(dividingBy: max(1.0, totalCycle))
        var cursor: Double = 0
        var activeSeg = 0
        var localT: Double = 0
        for i in 0..<count {
            if staggered < cursor + segmentDurations[i] {
                activeSeg = i
                localT = staggered - cursor
                break
            }
            cursor += segmentDurations[i]
        }

        let start = route[activeSeg]
        let end = route[(activeSeg + 1) % count]
        let dx = end.x - start.x
        let dy = end.y - start.y
        let facing = isometricFacing(dx: dx, dy: dy)
        let walkDur = max(0.5, segmentDurations[activeSeg] - pauseDur)

        if let tapAnim = tapReactionAnim {
            return (start, facing, tapAnim)
        }

        if localT < walkDur {
            // Linear constant-speed stride matching walk cycle cadence (no skating/moonwalking)
            let t = CGFloat(localT / walkDur)
            let pos = CGPoint(x: start.x + dx * t, y: start.y + dy * t)
            return (pos, facing, "walk")
        } else {
            // Keep arrival facing cleanly during idle pause (no sudden direction snap)
            return (end, facing, "idle")
        }
    }

    private func isometricFacing(dx: CGFloat, dy: CGFloat) -> IsometricAngle {
        if dy >= 0 {
            return dx >= 0 ? .se : .sw
        } else {
            return dx >= 0 ? .ne : .nw
        }
    }

    private func drawIdleTechnician(
        context: inout GraphicsContext,
        tech: FloorTechRenderState,
        at pos: CGPoint,
        facing: IsometricAngle,
        anim: String,
        elapsed: Double
    ) {
        // Ground shadow ellipse (#3D2B1F at 15% opacity)
        let shadowRect = CGRect(x: pos.x - 18, y: pos.y - 6, width: 36, height: 12)
        context.fill(
            Path(ellipseIn: shadowRect),
            with: .color(Color(red: 61 / 255, green: 43 / 255, blue: 31 / 255).opacity(0.15))
        )
        drawTechSprite(&context, presetId: tech.presetId, anim: anim, angle: facing, at: pos, elapsed: elapsed)
    }

    // MARK: - Sprite Drawing Primitives

    private func drawFurniture(
        _ context: inout GraphicsContext,
        id: String,
        angle: IsometricAngle,
        at anchor: CGPoint,
        scale: CGFloat = 1.0
    ) {
        guard let sprite = furnitureStore?.sprite(id: id, angle: angle) else { return }
        let scaledSize = CGSize(width: sprite.sizePt.width * scale, height: sprite.sizePt.height * scale)
        let scaledPivot = CGPoint(x: sprite.pivotPt.x * scale, y: sprite.pivotPt.y * scale)
        let origin = CGPoint(x: anchor.x - scaledPivot.x, y: anchor.y - scaledPivot.y)
        let rect = CGRect(origin: origin, size: scaledSize)
        drawCGImage(&context, image: sprite.image, in: rect, flipX: sprite.flipX)
    }

    private func drawTechSprite(
        _ context: inout GraphicsContext,
        presetId: String,
        anim: String,
        angle: IsometricAngle,
        at anchor: CGPoint,
        elapsed: Double
    ) {
        guard let sheet = characterCache?.techSheet(presetId: presetId, anim: anim, angle: angle) else { return }
        let frameIdx = Int(elapsed * Double(sheet.fps)) % max(1, sheet.frameCount)
        guard let frame = sheet.croppedFrame(at: frameIdx) else { return }
        let origin = CGPoint(x: anchor.x - sheet.pivotPt.x, y: anchor.y - sheet.pivotPt.y)
        let rect = CGRect(origin: origin, size: sheet.frameSizePt)
        drawCGImage(&context, image: frame, in: rect, flipX: sheet.flipX)
    }

    private func drawClientSprite(
        _ context: inout GraphicsContext,
        presetId: String,
        anim: String,
        angle: IsometricAngle,
        at anchor: CGPoint,
        elapsed: Double
    ) {
        guard let sheet = characterCache?.clientSheet(clientPresetId: presetId, anim: anim, angle: angle) else { return }
        let frameIdx = Int(elapsed * Double(sheet.fps)) % max(1, sheet.frameCount)
        guard let frame = sheet.croppedFrame(at: frameIdx) else { return }
        let origin = CGPoint(x: anchor.x - sheet.pivotPt.x, y: anchor.y - sheet.pivotPt.y)
        let rect = CGRect(origin: origin, size: sheet.frameSizePt)
        drawCGImage(&context, image: frame, in: rect, flipX: sheet.flipX)
    }

    private func drawCGImage(_ context: inout GraphicsContext, image: CGImage, in rect: CGRect, flipX: Bool) {
        let swiftUIImage = Image(decorative: image, scale: 1.0)
        if flipX {
            context.drawLayer { layer in
                layer.translateBy(x: rect.midX, y: rect.midY)
                layer.scaleBy(x: -1, y: 1)
                layer.draw(swiftUIImage, in: CGRect(x: -rect.width / 2, y: -rect.height / 2, width: rect.width, height: rect.height))
            }
        } else {
            context.draw(swiftUIImage, in: rect)
        }
    }
}

/// Native UIKit gesture overlay providing true finger-anchored pinch-to-zoom (`UIPinchGestureRecognizer.location`)
/// + simultaneous pan + double-tap reset + single-tap aquarium feed on iOS 15+.
private struct FloorPinchPanOverlay: UIViewRepresentable {
    var onPanDelta: (CGSize) -> Void
    var onPinchDelta: (CGFloat, CGPoint) -> Void
    var onSingleTap: () -> Void
    var onDoubleTap: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isMultipleTouchEnabled = true

        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
        pan.delegate = context.coordinator

        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePinch(_:)))
        pinch.delegate = context.coordinator

        let doubleTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2

        let singleTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleSingleTap(_:)))
        singleTap.numberOfTapsRequired = 1
        singleTap.require(toFail: doubleTap)

        view.addGestureRecognizer(pan)
        view.addGestureRecognizer(pinch)
        view.addGestureRecognizer(doubleTap)
        view.addGestureRecognizer(singleTap)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.parent = self
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: FloorPinchPanOverlay

        init(parent: FloorPinchPanOverlay) {
            self.parent = parent
        }

        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            guard let view = gesture.view else { return }
            let delta = gesture.translation(in: view)
            if gesture.state == .changed {
                parent.onPanDelta(CGSize(width: delta.x, height: delta.y))
                gesture.setTranslation(.zero, in: view)
            }
        }

        @objc func handlePinch(_ gesture: UIPinchGestureRecognizer) {
            guard let view = gesture.view else { return }
            if gesture.state == .changed {
                let anchor = gesture.location(in: view)
                parent.onPinchDelta(gesture.scale, anchor)
                gesture.scale = 1.0
            }
        }

        @objc func handleSingleTap(_ gesture: UITapGestureRecognizer) {
            if gesture.state == .ended {
                parent.onSingleTap()
            }
        }

        @objc func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
            if gesture.state == .ended {
                parent.onDoubleTap()
            }
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            (gestureRecognizer is UIPinchGestureRecognizer && otherGestureRecognizer is UIPanGestureRecognizer) ||
            (gestureRecognizer is UIPanGestureRecognizer && otherGestureRecognizer is UIPinchGestureRecognizer)
        }
    }
}

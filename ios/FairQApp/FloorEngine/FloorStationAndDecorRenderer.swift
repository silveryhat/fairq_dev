import SwiftUI

extension SalonFloorView {
    // MARK: - Depth-Sorted Floor Entities (Painter's Algorithm)

    enum DrawableFloorItem {
        case cornerPlant(FloorDecorPlacement)
        case pedicureStation(FloorStationSlot)
        case pedicureCaddy(CGPoint)
        case nailStation(FloorStationSlot)
        case waitingChair(index: Int, slot: FloorStationSlot)
        case receptionDesk(CGPoint)
        case ongDiaAltar(id: String, pos: CGPoint)
        case waterFountain(style: WaterFountainStyle, pos: CGPoint)
        case aquarium(CGPoint)
        case idleTech(tech: FloorTechRenderState, pos: CGPoint, facing: IsometricAngle, anim: String)
        case summerFlowerPot(CGPoint)
        case halloweenPumpkin(CGPoint)

        var depthY: CGFloat {
            switch self {
            case .cornerPlant(let p): return p.anchorPos.y
            case .pedicureStation(let s): return s.anchorPos.y
            case .pedicureCaddy(let p): return p.y
            case .nailStation(let s): return s.anchorPos.y
            case .waitingChair(_, let s): return s.anchorPos.y
            case .receptionDesk(let p): return p.y
            case .ongDiaAltar(_, let p): return p.y
            case .waterFountain(_, let p): return p.y
            case .aquarium(let p): return p.y
            case .idleTech(_, let pos, _, _): return pos.y
            case .summerFlowerPot(let p): return p.y
            case .halloweenPumpkin(let p): return p.y
            }
        }
    }

    func drawDepthSortedFloorEntities(
        context: inout GraphicsContext,
        layout: SalonFloorLayout,
        elapsed: Double
    ) {
        var occupantBySeat: [OccupiedSeat: FloorTechRenderState] = [:]
        occupantBySeat.reserveCapacity(technicians.count)
        for tech in technicians {
            if let seat = tech.occupiedSeat {
                occupantBySeat[seat] = tech
            }
        }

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
        if let altarId = ongDiaAltarStyle.spriteId {
            items.append(.ongDiaAltar(id: altarId, pos: layout.ongDiaAltarAnchor))
        }
        if waterFountainStyle != .none {
            items.append(.waterFountain(style: waterFountainStyle, pos: layout.waterFountainAnchor))
        }
        items.append(.aquarium(layout.aquariumAnchor))

        if seasonalTheme == .summer {
            let potPos = CGPoint(x: layout.aquariumAnchor.x - 108, y: layout.aquariumAnchor.y + 12)
            items.append(.summerFlowerPot(potPos))
        } else if seasonalTheme == .halloween {
            items.append(.halloweenPumpkin(CGPoint(x: layout.aquariumAnchor.x - 102, y: layout.aquariumAnchor.y + 14)))
            items.append(.halloweenPumpkin(CGPoint(x: layout.receptionDeskAnchor.x - 148, y: layout.receptionDeskAnchor.y + 38)))
        }

        // Compute smooth collision-free waypoint roaming state for every Idle technician
        let idleTechs = technicians.filter { $0.queueState == .idle }
        let idleStates = computeAllIdleRoamStates(
            idleTechs: idleTechs,
            layout: layout,
            elapsed: elapsed,
            mutateClock: isLiveAnimationActive
        )
        for (idx, tech) in idleTechs.enumerated() {
            let roam = idleStates[idx]
            items.append(.idleTech(tech: tech, pos: roam.pos, facing: roam.facing, anim: roam.anim))
        }

        // Painter's Algorithm sort by screen Y (back-to-front)
        items.sort { $0.depthY < $1.depthY }

        for item in items {
            switch item {
            case .cornerPlant(let p):
                drawFurniture(&context, id: p.id, angle: p.angle, at: p.anchorPos, scale: p.scale)
            case .pedicureStation(let slot):
                let occupant = occupantBySeat[.pedicureChair(index: slot.index)]
                drawPedicureStation(context: &context, slot: slot, occupant: occupant, elapsed: elapsed)
            case .pedicureCaddy(let pos):
                drawFurniture(&context, id: "pedicure_side_caddy", angle: .sw, at: pos)
            case .nailStation(let slot):
                let occupant = occupantBySeat[.nailDesk(index: slot.index)]
                    ?? occupantBySeat[.pedicureOverflowOnNailDesk(index: slot.index)]
                drawNailDeskStation(context: &context, slot: slot, occupant: occupant, elapsed: elapsed)
            case .waitingChair(let idx, let slot):
                drawWaitingChair(context: &context, index: idx, slot: slot, elapsed: elapsed)
            case .receptionDesk(let pos):
                drawReceptionDesk(context: &context, at: pos)
            case .ongDiaAltar(let altarId, let pos):
                let altarScale: CGFloat = 1.2
                let rx: CGFloat = 34 * altarScale
                let ry: CGFloat = 17 * altarScale
                let sy: CGFloat = pos.y + 2
                var contactShadow = Path()
                contactShadow.move(to: CGPoint(x: pos.x, y: sy - ry))
                contactShadow.addLine(to: CGPoint(x: pos.x + rx, y: sy))
                contactShadow.addLine(to: CGPoint(x: pos.x, y: sy + ry))
                contactShadow.addLine(to: CGPoint(x: pos.x - rx, y: sy))
                contactShadow.closeSubpath()
                context.fill(
                    contactShadow,
                    with: .color(Color(red: 61 / 255, green: 43 / 255, blue: 31 / 255).opacity(0.11))
                )
                drawFurniture(&context, id: altarId, angle: .se, at: pos, scale: altarScale)
            case .waterFountain(let style, let pos):
                drawWaterFountain(context: &context, style: style, at: pos, elapsed: elapsed)
            case .aquarium(let pos):
                drawAquariumSingleTank(context: &context, at: pos, elapsed: elapsed)
            case .idleTech(let tech, let pos, let facing, let anim):
                let techElapsed: Double
                let shouldLoop: Bool
                if tech.activeTapReactionAnim != nil,
                   let start = clockBox.reactionStartByTechId[tech.id] {
                    techElapsed = max(0, elapsed - start)
                    shouldLoop = false
                } else if let ambient = clockBox.activeAmbientByTechId[tech.id] {
                    techElapsed = max(0, elapsed - ambient.startElapsed)
                    shouldLoop = true
                } else {
                    techElapsed = elapsed
                    shouldLoop = true
                }
                drawIdleTechnician(
                    context: &context,
                    tech: tech,
                    at: pos,
                    facing: facing,
                    anim: anim,
                    elapsed: techElapsed,
                    loop: shouldLoop
                )
            case .summerFlowerPot(let pos):
                drawFurniture(&context, id: "decor_flower_pot_summer", angle: .se, at: pos)
            case .halloweenPumpkin(let pos):
                drawHalloweenPumpkin(context: &context, at: pos)
            }
        }

        // Draw floating tap-reaction props (balloons rising out of the ceiling, air-kiss hearts fading in air)
        drawFloatingReactionProps(context: &context, elapsed: elapsed)
    }

    // MARK: - 5-Layer Nail Desk Station (Blender 3D Holdout)

    func drawNailDeskStation(
        context: inout GraphicsContext,
        slot: FloorStationSlot,
        occupant: FloorTechRenderState?,
        elapsed: Double
    ) {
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

        // Layer 1: nail_tech_stool (SW)
        drawFurniture(&context, id: "nail_tech_stool", angle: .sw, at: stoolPos)
        // Layer 2: nail_desk_unit (SW)
        drawFurniture(&context, id: "nail_desk_unit", angle: .sw, at: deskPos)
        // Layer 2b: Gentle downward warm LED lamp glow onto the wooden desktop (only when occupied)
        if occupant != nil {
            drawNailDeskLampGlow(context: &context, deskPos: deskPos)
        }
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

    // MARK: - Pedicure Station (Blender 3D Holdout + Submerged Feet, Directly on Oak Floor)

    func drawPedicureStation(
        context: inout GraphicsContext,
        slot: FloorStationSlot,
        occupant: FloorTechRenderState?,
        elapsed: Double
    ) {
        let pediPos = slot.anchorPos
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

        // Subtle contact shadow grounding the pedicure chair directly on the oak floor
        let shadowRect = CGRect(x: pediPos.x - 74, y: pediPos.y - 22, width: 148, height: 52)
        context.fill(
            Path(ellipseIn: shadowRect),
            with: .color(Color(red: 61 / 255, green: 43 / 255, blue: 31 / 255).opacity(0.11))
        )
        // Layer 1: pedicure_chair_basin (SW, with 3D spa water)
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

    func drawAquariumSingleTank(context: inout GraphicsContext, at anchor: CGPoint, elapsed: Double) {
        // Layer 1: fish_tank_cabinet_base (SE) at 1.2x — drawn ONCE
        guard let baseSprite = furnitureStore?.sprite(id: "fish_tank_cabinet_base", angle: .se) else { return }
        let tankScale: CGFloat = 1.2
        let scaledSize = CGSize(width: baseSprite.sizePt.width * tankScale, height: baseSprite.sizePt.height * tankScale)
        let scaledPivot = CGPoint(x: baseSprite.pivotPt.x * tankScale, y: baseSprite.pivotPt.y * tankScale)
        let tankOrigin = CGPoint(x: anchor.x - scaledPivot.x, y: anchor.y - scaledPivot.y)
        drawCGImage(&context, image: baseSprite.image, in: CGRect(origin: tankOrigin, size: scaledSize), flipX: baseSprite.flipX)

        // Exact @1x sand-floor corners inside fish_tank_cabinet_base (matched to aquarium_preview.html)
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

        // Exact @1x inner glass clip polygon (half of aquarium_preview.html @2x coordinates)
        var waterClip = Path()
        waterClip.move(to: CGPoint(x: tankOrigin.x + 14.5 * tankScale, y: tankOrigin.y + 87.0 * tankScale))
        waterClip.addLine(to: CGPoint(x: tankOrigin.x + 198.0 * tankScale, y: tankOrigin.y + 6.0 * tankScale))
        waterClip.addLine(to: CGPoint(x: tankOrigin.x + 249.5 * tankScale, y: tankOrigin.y + 30.5 * tankScale))
        waterClip.addLine(to: CGPoint(x: tankOrigin.x + 249.5 * tankScale, y: tankOrigin.y + 122.5 * tankScale))
        waterClip.addLine(to: CGPoint(x: tankOrigin.x + 66.5 * tankScale, y: tankOrigin.y + 215.0 * tankScale))
        waterClip.addLine(to: CGPoint(x: tankOrigin.x + 14.5 * tankScale, y: tankOrigin.y + 186.0 * tankScale))
        waterClip.closeSubpath()

        var inner = context
        inner.clip(to: waterClip)

        // Layer 2: Back-lane koi & bubbles
        drawAquariumLane(&inner, lane: .back, tankScale: tankScale, tankPoint: tankPoint)

        // Layer 3: 3 swaying aquarium_plant_cluster sprites on the sandy floor
        for uPos in [CGFloat(0.24), CGFloat(0.54), CGFloat(0.76)] {
            let pt = tankPoint(u: uPos, v: 0.46, z: 0.0)
            drawFurniture(&inner, id: "aquarium_plant_cluster", angle: .se, at: pt, scale: tankScale)
        }

        // Layer 4: Front-lane koi, food pellets & bubbles
        drawAquariumLane(&inner, lane: .front, tankScale: tankScale, tankPoint: tankPoint)
        for pellet in aquarium.pellets {
            let pt = tankPoint(u: pellet.x, v: pellet.depthV, z: max(0.04, 1.0 - pellet.y))
            let pr = 3.2 * tankScale
            let pelletRect = CGRect(x: pt.x - pr, y: pt.y - pr, width: pr * 2, height: pr * 2)
            inner.fill(Path(ellipseIn: pelletRect), with: .color(Color(red: 196 / 255, green: 122 / 255, blue: 56 / 255)))
            inner.stroke(Path(ellipseIn: pelletRect), with: .color(Color(red: 74 / 255, green: 53 / 255, blue: 40 / 255)), lineWidth: 0.8)
        }

        // Layer 5: Front glass water tint & diagonal sheen clipped to front panes
        var frontPanesClip = Path()
        frontPanesClip.move(to: tankPoint(u: 0, v: 0, z: 0))
        frontPanesClip.addLine(to: tankPoint(u: 0, v: 1, z: 0))
        frontPanesClip.addLine(to: tankPoint(u: 1, v: 1, z: 0))
        frontPanesClip.addLine(to: tankPoint(u: 1, v: 1, z: 1.05))
        frontPanesClip.addLine(to: tankPoint(u: 0, v: 1, z: 1.05))
        frontPanesClip.addLine(to: tankPoint(u: 0, v: 0, z: 1.05))
        frontPanesClip.closeSubpath()

        var glassLayer = context
        glassLayer.clip(to: frontPanesClip)
        glassLayer.fill(
            Path(CGRect(origin: tankOrigin, size: CGSize(width: 265 * tankScale, height: 250 * tankScale))),
            with: .color(Color(red: 175 / 255, green: 226 / 255, blue: 238 / 255).opacity(0.10))
        )
        // Soft diagonal glass reflections
        var sheen1 = Path()
        sheen1.move(to: CGPoint(x: tankOrigin.x + 140 * tankScale, y: tankOrigin.y + 60 * tankScale))
        sheen1.addLine(to: CGPoint(x: tankOrigin.x + 167.5 * tankScale, y: tankOrigin.y + 60 * tankScale))
        sheen1.addLine(to: CGPoint(x: tankOrigin.x + 102.5 * tankScale, y: tankOrigin.y + 230 * tankScale))
        sheen1.addLine(to: CGPoint(x: tankOrigin.x + 75 * tankScale, y: tankOrigin.y + 230 * tankScale))
        sheen1.closeSubpath()
        glassLayer.fill(sheen1, with: .color(Color.white.opacity(0.07)))

        // Layer 6: Redraw front tank bezels (top rims, vertical corner posts, bottom rim) from baseSprite
        // so fish & plants are strictly contained behind the front glass frame (matches aquarium_preview.html)
        var bezelClip = Path()
        bezelClip.addRect(CGRect(x: tankOrigin.x + 10 * tankScale, y: tankOrigin.y + 81 * tankScale, width: 6 * tankScale, height: 110 * tankScale))
        bezelClip.addRect(CGRect(x: tankOrigin.x + 63 * tankScale, y: tankOrigin.y + 105 * tankScale, width: 7 * tankScale, height: 116 * tankScale))
        bezelClip.addRect(CGRect(x: tankOrigin.x + 248 * tankScale, y: tankOrigin.y + 25 * tankScale, width: 6.5 * tankScale, height: 102 * tankScale))

        // Front-top left bezel
        bezelClip.move(to: CGPoint(x: tankOrigin.x + 10 * tankScale, y: tankOrigin.y + 81 * tankScale))
        bezelClip.addLine(to: CGPoint(x: tankOrigin.x + 67.5 * tankScale, y: tankOrigin.y + 105 * tankScale))
        bezelClip.addLine(to: CGPoint(x: tankOrigin.x + 67.5 * tankScale, y: tankOrigin.y + 114 * tankScale))
        bezelClip.addLine(to: CGPoint(x: tankOrigin.x + 10 * tankScale, y: tankOrigin.y + 90 * tankScale))
        bezelClip.closeSubpath()

        // Front-top right bezel
        bezelClip.move(to: CGPoint(x: tankOrigin.x + 65 * tankScale, y: tankOrigin.y + 105 * tankScale))
        bezelClip.addLine(to: CGPoint(x: tankOrigin.x + 254 * tankScale, y: tankOrigin.y + 25 * tankScale))
        bezelClip.addLine(to: CGPoint(x: tankOrigin.x + 254 * tankScale, y: tankOrigin.y + 34.5 * tankScale))
        bezelClip.addLine(to: CGPoint(x: tankOrigin.x + 65 * tankScale, y: tankOrigin.y + 114 * tankScale))
        bezelClip.closeSubpath()

        // Bottom-front bezel
        bezelClip.move(to: CGPoint(x: tankOrigin.x + 10 * tankScale, y: tankOrigin.y + 185 * tankScale))
        bezelClip.addLine(to: CGPoint(x: tankOrigin.x + 66.5 * tankScale, y: tankOrigin.y + 214.5 * tankScale))
        bezelClip.addLine(to: CGPoint(x: tankOrigin.x + 254 * tankScale, y: tankOrigin.y + 121.5 * tankScale))
        bezelClip.addLine(to: CGPoint(x: tankOrigin.x + 254 * tankScale, y: tankOrigin.y + 129 * tankScale))
        bezelClip.addLine(to: CGPoint(x: tankOrigin.x + 66.5 * tankScale, y: tankOrigin.y + 222 * tankScale))
        bezelClip.addLine(to: CGPoint(x: tankOrigin.x + 10 * tankScale, y: tankOrigin.y + 192.5 * tankScale))
        bezelClip.closeSubpath()

        var bezelLayer = context
        bezelLayer.clip(to: bezelClip)
        drawCGImage(&bezelLayer, image: baseSprite.image, in: CGRect(origin: tankOrigin, size: scaledSize), flipX: baseSprite.flipX)
    }

    func drawAquariumLane(
        _ context: inout GraphicsContext,
        lane: AquariumDepthLane,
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
            let pt = tankPoint(fish.x, fish.depthV, max(0.16, min(0.84, 1.0 - fish.y)))
            if let sheet = characterCache?.fishSheet(fishId: fish.species.rawValue, angle: fish.facingAngle) {
                let frameIdx = Int(fish.animTime) % max(1, sheet.frameCount)
                if let frame = sheet.croppedFrame(at: frameIdx) {
                    let depthScale = (0.88 + fish.depthV * 0.14) * fish.scale * tankScale
                    let w = sheet.frameSizePt.width * depthScale
                    let h = sheet.frameSizePt.height * depthScale
                    let tilt = max(-0.14, min(0.14, fish.vy * 0.25)) * (sheet.flipX ? -1 : 1)
                    let drawRect = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
                    var local = context
                    local.translateBy(x: pt.x, y: pt.y)
                    local.rotate(by: .radians(tilt))
                    if sheet.flipX {
                        local.scaleBy(x: -1, y: 1)
                    }
                    local.draw(Image(decorative: frame, scale: 1.0), in: drawRect)
                }
            }
        }
    }

    // MARK: - Corner Spa Water Fountain (Static Sprite + Live Animated Flowing Water & Ripples)

    func drawWaterFountain(
        context: inout GraphicsContext,
        style: WaterFountainStyle,
        at anchor: CGPoint,
        elapsed: Double
    ) {
        guard let spriteId = style.spriteId else { return }
        let s: CGFloat = 1.15

        // Soft ground contact shadow under the fountain base
        let shadowRect = CGRect(x: anchor.x - 58 * s, y: anchor.y - 16 * s, width: 116 * s, height: 34 * s)
        context.fill(
            Path(ellipseIn: shadowRect),
            with: .radialGradient(
                Gradient(colors: [
                    Color(red: 74 / 255, green: 53 / 255, blue: 40 / 255).opacity(0.24),
                    Color(red: 74 / 255, green: 53 / 255, blue: 40 / 255).opacity(0.0)
                ]),
                center: CGPoint(x: anchor.x, y: anchor.y + 1 * s),
                startRadius: 6 * s,
                endRadius: 58 * s
            )
        )

        // Base fountain sprite
        drawFurniture(&context, id: spriteId, angle: .sw, at: anchor, scale: s)

        // Live animated flowing water highlights, concentric ripples & splash droplets
        let pt: (CGFloat, CGFloat) -> CGPoint = { dx, dy in
            CGPoint(x: anchor.x + dx * s, y: anchor.y + dy * s)
        }
        let shimmerWhite = Color.white
        let aquaBright = Color(red: 175 / 255, green: 236 / 255, blue: 248 / 255)

        func drawFlowStream(from a: CGPoint, to b: CGPoint, width: CGFloat, phaseOffset: Double) {
            let phase = (elapsed * 1.9 + phaseOffset).truncatingRemainder(dividingBy: 1.0)
            // Soft translucent moving ribbon shimmer
            for k in 0..<3 {
                let t0 = (phase + Double(k) / 3.0).truncatingRemainder(dividingBy: 1.0)
                let t1 = min(1.0, t0 + 0.26)
                if t1 > t0 + 0.04 {
                    let p0 = CGPoint(x: a.x + (b.x - a.x) * CGFloat(t0), y: a.y + (b.y - a.y) * CGFloat(t0))
                    let p1 = CGPoint(x: a.x + (b.x - a.x) * CGFloat(t1), y: a.y + (b.y - a.y) * CGFloat(t1))
                    let fade = sin(t0 * .pi)
                    var dash = Path()
                    dash.move(to: p0)
                    dash.addLine(to: p1)
                    context.stroke(
                        dash,
                        with: .color(shimmerWhite.opacity(0.72 * fade)),
                        style: StrokeStyle(lineWidth: width * s, lineCap: .round)
                    )
                }
            }
        }

        func drawRipples(center: CGPoint, minRx: CGFloat, maxRx: CGFloat, count: Int = 2, phaseOffset: Double = 0) {
            for k in 0..<count {
                let t = (elapsed * 0.72 + phaseOffset + Double(k) / Double(count)).truncatingRemainder(dividingBy: 1.0)
                let rx = (minRx + (maxRx - minRx) * CGFloat(t)) * s
                let ry = rx * 0.46
                let alpha = (1.0 - t) * sin(min(1.0, t * 3.0) * .pi * 0.5) * 0.72
                let rect = CGRect(x: center.x - rx, y: center.y - ry, width: rx * 2, height: ry * 2)
                context.stroke(
                    Path(ellipseIn: rect),
                    with: .color(shimmerWhite.opacity(alpha)),
                    lineWidth: 1.15 * s
                )
            }
        }

        func drawSplashDroplets(center: CGPoint, radius: CGFloat, phaseOffset: Double = 0) {
            for k in 0..<3 {
                let t = (elapsed * 1.45 + phaseOffset + Double(k) * 0.33).truncatingRemainder(dividingBy: 1.0)
                let angle = Double(k - 1) * 0.75 + sin(elapsed + Double(k)) * 0.15
                let dx = CGFloat(sin(angle)) * radius * CGFloat(t) * s
                let dy = (-CGFloat(sin(t * .pi)) * 7.5 - 1.5) * s
                let r = (1.4 - 0.5 * CGFloat(t)) * s
                let alpha = sin(t * .pi) * 0.80
                let dot = CGRect(x: center.x + dx - r, y: center.y + dy - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: dot), with: .color(shimmerWhite.opacity(alpha)))
            }
        }

        switch style {
        case .none:
            break

        case .zenBamboo:
            // Bamboo spout pouring into the pebble basin
            let spoutTip = pt(-11, -54)
            let splashPt = pt(-20, -24)
            drawFlowStream(from: spoutTip, to: splashPt, width: 2.3, phaseOffset: 0.0)
            drawFlowStream(from: pt(-13, -52), to: pt(-18, -24), width: 1.3, phaseOffset: 0.42)
            drawRipples(center: splashPt, minRx: 7, maxRx: 26, count: 3, phaseOffset: 0.0)
            drawSplashDroplets(center: splashPt, radius: 9, phaseOffset: 0.1)

        case .lotusCeramic:
            // Pulsing top crown bubble
            let crownPt = pt(0, -108)
            let crownPulse = 0.55 + 0.45 * sin(elapsed * 4.2)
            let cr = (2.2 + 0.8 * CGFloat(crownPulse)) * s
            context.fill(
                Path(ellipseIn: CGRect(x: crownPt.x - cr, y: crownPt.y - cr, width: cr * 2, height: cr * 2)),
                with: .color(aquaBright.opacity(0.65 * crownPulse))
            )
            // Upper tier streams
            drawFlowStream(from: pt(-17, -91), to: pt(-18, -71), width: 1.8, phaseOffset: 0.0)
            drawFlowStream(from: pt(17, -91), to: pt(18, -71), width: 1.8, phaseOffset: 0.35)
            // Lower tier streams + basin ripples
            let leftSplash = pt(-26, -34)
            let rightSplash = pt(26, -34)
            drawFlowStream(from: pt(-24, -62), to: leftSplash, width: 2.0, phaseOffset: 0.18)
            drawFlowStream(from: pt(24, -62), to: rightSplash, width: 2.0, phaseOffset: 0.58)
            drawRipples(center: leftSplash, minRx: 5, maxRx: 16, count: 2, phaseOffset: 0.0)
            drawRipples(center: rightSplash, minRx: 5, maxRx: 16, count: 2, phaseOffset: 0.45)
            drawSplashDroplets(center: leftSplash, radius: 6, phaseOffset: 0.0)
            drawSplashDroplets(center: rightSplash, radius: 6, phaseOffset: 0.5)

        case .terracottaUrn:
            // Bubbling top rim water crown
            let topPt = pt(0, -89)
            let pulse = 0.5 + 0.5 * sin(elapsed * 4.5)
            let tr = (2.6 + 1.0 * CGFloat(pulse)) * s
            context.fill(
                Path(ellipseIn: CGRect(x: topPt.x - tr, y: topPt.y - tr * 0.7, width: tr * 2, height: tr * 1.4)),
                with: .color(shimmerWhite.opacity(0.75 * pulse))
            )
            drawRipples(center: topPt, minRx: 4, maxRx: 11, count: 2, phaseOffset: 0.2)
            // Overflowing streams down both fluted terracotta sides
            drawFlowStream(from: pt(-13, -82), to: pt(-15, -28), width: 2.0, phaseOffset: 0.0)
            drawFlowStream(from: pt(13, -82), to: pt(15, -28), width: 2.0, phaseOffset: 0.48)
            // Wide travertine catch-basin ripples
            drawRipples(center: pt(0, -24), minRx: 18, maxRx: 42, count: 3, phaseOffset: 0.1)
            drawSplashDroplets(center: pt(-15, -27), radius: 6, phaseOffset: 0.2)
            drawSplashDroplets(center: pt(15, -27), radius: 6, phaseOffset: 0.65)

        case .japaneseZen:
            // Shishi-odoshi upper trickle + main bamboo spout pouring into mossy granite basin
            drawFlowStream(from: pt(26, -92), to: pt(17, -76), width: 1.4, phaseOffset: 0.2)
            let splashPt = pt(-20, -24)
            drawFlowStream(from: pt(-10, -58), to: splashPt, width: 2.3, phaseOffset: 0.0)
            drawRipples(center: splashPt, minRx: 7, maxRx: 25, count: 3, phaseOffset: 0.0)
            drawSplashDroplets(center: splashPt, radius: 8, phaseOffset: 0.1)

        case .karesansuiWaterfall:
            // Three-tier slate waterfall cascading into hammered-stone & cedar basin
            drawFlowStream(from: pt(12, -72), to: pt(5, -54), width: 2.0, phaseOffset: 0.0)
            drawFlowStream(from: pt(1, -48), to: pt(-7, -34), width: 2.2, phaseOffset: 0.25)
            let splashPt = pt(-18, -15)
            drawFlowStream(from: pt(-9, -30), to: splashPt, width: 2.4, phaseOffset: 0.5)
            drawRipples(center: splashPt, minRx: 7, maxRx: 24, count: 3, phaseOffset: 0.15)
            drawSplashDroplets(center: splashPt, radius: 8, phaseOffset: 0.3)

        case .chineseBamboo:
            // Tiered green bamboo spouts turning waterwheel into celadon basin
            drawFlowStream(from: pt(6, -86), to: pt(-3, -68), width: 1.8, phaseOffset: 0.0)
            drawFlowStream(from: pt(20, -72), to: pt(12, -56), width: 1.6, phaseOffset: 0.3)
            let wheelSplash = pt(-22, -24)
            drawFlowStream(from: pt(-10, -56), to: wheelSplash, width: 2.1, phaseOffset: 0.45)
            drawFlowStream(from: pt(6, -42), to: pt(3, -22), width: 1.6, phaseOffset: 0.65)
            drawRipples(center: wheelSplash, minRx: 6, maxRx: 22, count: 3, phaseOffset: 0.0)
            drawSplashDroplets(center: wheelSplash, radius: 8, phaseOffset: 0.2)

        case .spinningBall:
            // Glistening highlight on rotating jade sphere + overflowing pedestal streams
            let topPt = pt(0, -84)
            let pulse = 0.5 + 0.5 * sin(elapsed * 3.8)
            let sr = (2.4 + 0.9 * CGFloat(pulse)) * s
            context.fill(
                Path(ellipseIn: CGRect(x: topPt.x - sr, y: topPt.y - sr * 0.7, width: sr * 2, height: sr * 1.4)),
                with: .color(aquaBright.opacity(0.60 * pulse))
            )
            drawFlowStream(from: pt(-14, -64), to: pt(-18, -24), width: 2.0, phaseOffset: 0.0)
            drawFlowStream(from: pt(14, -64), to: pt(18, -24), width: 2.0, phaseOffset: 0.45)
            drawRipples(center: pt(0, -22), minRx: 18, maxRx: 40, count: 3, phaseOffset: 0.1)
            drawSplashDroplets(center: pt(-18, -24), radius: 6, phaseOffset: 0.15)
            drawSplashDroplets(center: pt(18, -24), radius: 6, phaseOffset: 0.6)
        }
    }

    // MARK: - Waiting Area: Reception Desk 1.5x (with Flower Vase & POS Tablet) & 4 Massage Chairs

    func drawReceptionDesk(context: inout GraphicsContext, at anchor: CGPoint) {
        let deskScale: CGFloat = 1.5
        drawFurniture(&context, id: "reception_desk", angle: .sw, at: anchor, scale: deskScale)
        drawReceptionDeskSalonName(context: &context, at: anchor, deskScale: deskScale)
        drawFurniture(
            &context,
            id: "reception_flower_vase",
            angle: .se,
            at: CGPoint(x: anchor.x + 22 * deskScale, y: anchor.y - 70 * deskScale),
            scale: 0.88 * deskScale
        )
        drawFurniture(
            &context,
            id: "reception_pos_tablet",
            angle: .sw,
            at: CGPoint(x: anchor.x - 26 * deskScale, y: anchor.y - 66 * deskScale),
            scale: 0.90 * deskScale
        )
    }

    func drawReceptionDeskSalonName(
        context: inout GraphicsContext,
        at anchor: CGPoint,
        deskScale: CGFloat
    ) {
        let trimmedName = salonName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }

        // Flat cream front panel bounds measured from reception_desk_ang_090_SW@2x.png (pivot (143, 157) @1x):
        // Panel center (73.0, 128.5) @1x; top/bottom wood bezels slope at dy/dx = 0.442 (~23.85 deg).
        let panelCenter = CGPoint(
            x: anchor.x + (73.0 - 143.0) * deskScale,
            y: anchor.y + (128.5 - 157.0) * deskScale
        )
        let bezelTheta = atan(0.442)
        let maxTextWidth: CGFloat = 88.0 * deskScale
        let maxTextHeight: CGFloat = 34.0 * deskScale
        let inkColor = Color(red: 74 / 255, green: 53 / 255, blue: 40 / 255)

        let signKey = "\(trimmedName)|\(deskScale)"
        let resolvedFontSize: CGFloat
        let residualScale: CGFloat
        if let cached = clockBox.cachedSignLayout, cached.key == signKey {
            resolvedFontSize = cached.fontSize
            residualScale = cached.residualScale
        } else {
            let baseFontSize: CGFloat = 20.0
            let baseText = Text(trimmedName)
                .font(.system(size: baseFontSize, weight: .semibold, design: .serif))
                .tracking(0.3)
                .foregroundColor(inkColor)
            let baseMeasured = context.resolve(baseText)
                .measure(in: CGSize(width: 10_000, height: 10_000))

            let widthRatio = maxTextWidth / max(1.0, baseMeasured.width)
            let heightRatio = maxTextHeight / max(1.0, baseMeasured.height)
            let fitRatio = min(1.0, min(widthRatio, heightRatio))

            let candidateSize = max(6.0, baseFontSize * fitRatio)
            let fittedSize = context.resolve(
                Text(trimmedName)
                    .font(.system(size: candidateSize, weight: .semibold, design: .serif))
                    .tracking(0.2)
                    .foregroundColor(inkColor)
            ).measure(in: CGSize(width: 10_000, height: 10_000))
            let candidateScale = min(
                1.0,
                min(
                    maxTextWidth / max(1.0, fittedSize.width),
                    maxTextHeight / max(1.0, fittedSize.height)
                )
            )
            resolvedFontSize = candidateSize
            residualScale = candidateScale
            clockBox.cachedSignLayout = ReceptionSignLayoutCache(
                key: signKey,
                fontSize: candidateSize,
                residualScale: candidateScale
            )
        }

        let fittedResolved = context.resolve(
            Text(trimmedName)
                .font(.system(size: resolvedFontSize, weight: .semibold, design: .serif))
                .tracking(0.2)
                .foregroundColor(inkColor)
        )

        var local = context
        local.translateBy(x: panelCenter.x, y: panelCenter.y)
        // Isometric vertical-plane shear: baseline aligns with the 23.85 deg bezels while vertical stems stay upright.
        local.concatenate(
            CGAffineTransform(
                a: cos(bezelTheta),
                b: sin(bezelTheta),
                c: 0,
                d: 1,
                tx: 0,
                ty: 0
            )
        )
        if residualScale < 0.999 {
            local.scaleBy(x: residualScale, y: residualScale)
        }
        local.draw(fittedResolved, at: .zero, anchor: .center)
    }

    func drawWaitingChair(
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
}

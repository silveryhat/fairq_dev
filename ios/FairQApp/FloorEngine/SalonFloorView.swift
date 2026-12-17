import SwiftUI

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

/// Hardware-accelerated 2.5D Isometric Salon Floor Canvas:
/// - 60 fps pan & pinch zoom + Smart Default Camera auto-fit
/// - Live `<= 24 fps`, Static `0 fps`, 30-minute Auto-Idle Power Saver, and `0 fps` pause when obscured
/// - Locked 5-layer Nail Desk, 5-layer Pedicure, 2-layer Waiting Chair, and 6-layer Aquarium draw orders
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
    @State private var gestureScale: CGFloat = 1.0
    @State private var userOffset: CGSize = .zero
    @State private var gestureOffset: CGSize = .zero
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
            let effectiveScale = min(max(smartFit.scale * userScale * gestureScale, 0.25), 3.0)
            let effectiveOffset = CGPoint(
                x: smartFit.offset.x + userOffset.width + gestureOffset.width,
                y: smartFit.offset.y + userOffset.height + gestureOffset.height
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

                    drawRoomFloorAndWalls(context: &context, layout: layout)
                    drawPedicureStations(context: &context, layout: layout, elapsed: elapsed)
                    drawNailDeskStations(context: &context, layout: layout, elapsed: elapsed)
                    drawIdleTechnicians(context: &context, layout: layout, elapsed: elapsed)
                    drawAquariumSixLayers(context: &context, layout: layout, elapsed: elapsed)
                    drawWaitingArea(context: &context, layout: layout, elapsed: elapsed)
                }
                .onChange(of: timeline.date) { newDate in
                    lastFrameDate = newDate
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture()
                    .onChanged { value in
                        lastInteractionDate = Date()
                        gestureOffset = value.translation
                    }
                    .onEnded { value in
                        userOffset.width += value.translation.width
                        userOffset.height += value.translation.height
                        gestureOffset = .zero
                    }
            )
            .simultaneousGesture(
                MagnificationGesture()
                    .onChanged { value in
                        lastInteractionDate = Date()
                        gestureScale = value
                    }
                    .onEnded { value in
                        userScale = min(max(userScale * value, 0.4), 3.0)
                        gestureScale = 1.0
                    }
            )
            .onTapGesture(count: 2) {
                lastInteractionDate = Date()
                withAnimation(.easeOut(duration: 0.2)) {
                    userScale = 1.0
                    userOffset = .zero
                }
            }
            .onTapGesture(count: 1) {
                lastInteractionDate = Date()
                if aquarium.feed(at: Date().timeIntervalSince1970) {
                    onTapAquarium?()
                }
            }
        }
    }

    // MARK: - Room Floor & Back Walls

    private func drawRoomFloorAndWalls(context: inout GraphicsContext, layout: SalonFloorLayout) {
        let bounds = layout.roomBounds.insetBy(dx: 40, dy: 40)
        let floorPath = Path(roundedRect: bounds, cornerRadius: 18)
        context.fill(floorPath, with: .color(Color(red: 236 / 255, green: 215 / 255, blue: 184 / 255)))
        context.stroke(
            floorPath,
            with: .color(Color(red: 74 / 255, green: 53 / 255, blue: 40 / 255)),
            lineWidth: 2.5
        )

        // Draw seasonal/standard wall fixtures if sprites are loaded
        let sconceId: String
        switch seasonalTheme {
        case .newYear: sconceId = "wall_sconce_newyear"
        case .lunarNewYear: sconceId = "wall_lantern_lunar"
        case .none, .summer: sconceId = "wall_light_fixture"
        }
        drawFurniture(&context, id: sconceId, angle: .se, at: CGPoint(x: bounds.minX + 120, y: bounds.minY + 36))
        drawFurniture(&context, id: "wall_oval_mirror", angle: .se, at: CGPoint(x: bounds.minX + 210, y: bounds.minY + 42))
        drawFurniture(&context, id: "wall_polish_rack", angle: .sw, at: CGPoint(x: bounds.maxX - 160, y: bounds.minY + 42))
        drawFurniture(&context, id: "corner_plant_pot", angle: .se, at: CGPoint(x: bounds.minX + 56, y: bounds.maxY - 80))

        if seasonalTheme == .summer {
            drawFurniture(&context, id: "decor_flower_pot_summer", angle: .se, at: CGPoint(x: bounds.midX - 40, y: bounds.maxY - 64))
        }
    }

    // MARK: - 5-Layer Nail Desk Stations (Blender 3D Holdout)

    private func drawNailDeskStations(context: inout GraphicsContext, layout: SalonFloorLayout, elapsed: Double) {
        for slot in layout.nailStations {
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
    }

    // MARK: - 5-Layer Pedicure Stations (Blender 3D Holdout + Submerged Feet)

    private func drawPedicureStations(context: inout GraphicsContext, layout: SalonFloorLayout, elapsed: Double) {
        for slot in layout.pedicureStations {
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
    }

    // MARK: - 6-Layer Freshwater Aquarium Interleave

    private func drawAquariumSixLayers(context: inout GraphicsContext, layout: SalonFloorLayout, elapsed: Double) {
        let pos = layout.aquariumAnchor
        // Layer 1: fish_tank_cabinet_base (SE)
        drawFurniture(&context, id: "fish_tank_cabinet_base", angle: .se, at: pos)

        // Inner glass clip region relative to tank anchor
        let glassRect = CGRect(x: pos.x - 56, y: pos.y - 160, width: 148, height: 82)
        context.drawLayer { inner in
            inner.clip(to: Path(glassRect))

            // Layer 2: back-lane koi & bubbles
            drawAquariumLane(&inner, lane: .back, in: glassRect, elapsed: elapsed)
            // Layer 3: aquarium_plant_cluster
            drawFurniture(&inner, id: "aquarium_plant_cluster", angle: .se, at: CGPoint(x: glassRect.midX, y: glassRect.maxY - 6))
            // Layer 4: front-lane koi, pellets & bubbles
            drawAquariumLane(&inner, lane: .front, in: glassRect, elapsed: elapsed)
            for pellet in aquarium.pellets {
                let px = glassRect.minX + pellet.x * glassRect.width
                let py = glassRect.minY + pellet.y * glassRect.height
                inner.fill(Path(ellipseIn: CGRect(x: px - 2, y: py - 2, width: 4, height: 4)), with: .color(.brown))
            }
            // Layer 5: 15% front-glass tint & sheen
            inner.fill(Path(glassRect), with: .color(Color.cyan.opacity(0.15)))
        }

        // Layer 6: fish_tank_glass_front bezels on top
        drawFurniture(&context, id: "fish_tank_glass_front", angle: .se, at: pos)
    }

    private func drawAquariumLane(_ context: inout GraphicsContext, lane: AquariumDepthLane, in rect: CGRect, elapsed: Double) {
        for bubble in aquarium.bubbles where bubble.lane == lane {
            let bx = rect.minX + bubble.x * rect.width
            let by = rect.minY + bubble.y * rect.height
            let r = bubble.radius
            context.stroke(
                Path(ellipseIn: CGRect(x: bx - r, y: by - r, width: r * 2, height: r * 2)),
                with: .color(Color.white.opacity(0.65)),
                lineWidth: 1
            )
        }

        for fish in aquarium.fishes where fish.lane == lane {
            let fx = rect.minX + fish.x * rect.width
            let fy = rect.minY + fish.y * rect.height
            if let sheet = characterCache?.fishSheet(fishId: fish.species.rawValue, angle: fish.facingAngle) {
                let frameIdx = Int(elapsed * Double(sheet.fps)) % max(1, sheet.frameCount)
                if let frame = sheet.croppedFrame(at: frameIdx) {
                    let w = sheet.frameSizePt.width * fish.scale
                    let h = sheet.frameSizePt.height * fish.scale
                    let drawRect = CGRect(x: fx - w / 2, y: fy - h / 2, width: w, height: h)
                    drawCGImage(&context, image: frame, in: drawRect, flipX: sheet.flipX)
                }
            }
        }
    }

    // MARK: - Waiting Area (Rug, Reception Desk, 4 Zero-Gravity Massage Chairs)

    private func drawWaitingArea(context: inout GraphicsContext, layout: SalonFloorLayout, elapsed: Double) {
        drawFurniture(&context, id: "waiting_circular_rug", angle: .se, at: layout.waitingRugAnchor)
        drawFurniture(&context, id: "reception_desk_curved", angle: .se, at: layout.receptionDeskAnchor)

        for (idx, slot) in layout.waitingChairs.enumerated() {
            let wchairPos = slot.anchorPos
            // Layer 1: waiting_massage_chair (SW)
            drawFurniture(&context, id: "waiting_massage_chair", angle: .sw, at: wchairPos)
            // Layer 2: client (SW, seated_waiting, Holdout-cut)
            if idx < waitingClientPresetIds.count {
                let clientPos = CGPoint(
                    x: wchairPos.x + StationCompositeOffsets.waitingClientFromChair.x,
                    y: wchairPos.y + StationCompositeOffsets.waitingClientFromChair.y
                )
                drawClientSprite(&context, presetId: waitingClientPresetIds[idx], anim: "seated_waiting", angle: .sw, at: clientPos, elapsed: elapsed)
            }
        }
    }

    // MARK: - Idle Roaming Technicians

    private func drawIdleTechnicians(context: inout GraphicsContext, layout: SalonFloorLayout, elapsed: Double) {
        let idleTechs = technicians.filter { $0.queueState == .idle }
        let bounds = layout.idleRoamingBounds
        for (idx, tech) in idleTechs.enumerated() {
            let frac = Double(idx + 1) / Double(idleTechs.count + 1)
            let roamX = bounds.minX + bounds.width * frac + sin(elapsed * 0.4 + Double(idx)) * 12
            let roamY = bounds.midY + cos(elapsed * 0.3 + Double(idx)) * 10
            let pos = CGPoint(x: roamX, y: roamY)

            // Ground shadow ellipse (#3D2B1F at 15% opacity)
            let shadowRect = CGRect(x: pos.x - 18, y: pos.y - 6, width: 36, height: 12)
            context.fill(
                Path(ellipseIn: shadowRect),
                with: .color(Color(red: 61 / 255, green: 43 / 255, blue: 31 / 255).opacity(0.15))
            )

            let anim = tech.activeTapReactionAnim ?? "idle"
            drawTechSprite(&context, presetId: tech.presetId, anim: anim, angle: .se, at: pos, elapsed: elapsed)
        }
    }

    // MARK: - Sprite Drawing Primitives

    private func drawFurniture(_ context: inout GraphicsContext, id: String, angle: IsometricAngle, at anchor: CGPoint) {
        guard let sprite = furnitureStore?.sprite(id: id, angle: angle) else { return }
        let origin = CGPoint(x: anchor.x - sprite.pivotPt.x, y: anchor.y - sprite.pivotPt.y)
        let rect = CGRect(origin: origin, size: sprite.sizePt)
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

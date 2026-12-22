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
    public let isInteractionEnabled: Bool
    public let isShopClosed: Bool
    public let cameraFraming: FloorCameraFraming
    public let seasonalTheme: SeasonalFloorTheme
    public let floorTileStyle: FloorTileStyle
    public let wallSlatStyle: WallSlatStyle
    public let ongDiaAltarStyle: OngDiaAltarStyle
    public let waterFountainStyle: WaterFountainStyle
    public let uniformMode: UniformMode
    public let uniformColorHex: String
    public let salonName: String
    public let technicians: [FloorTechRenderState]
    public let waitingClientPresetIds: [String]
    public let furnitureStore: FurnitureSpriteStore?
    public let characterCache: CharacterSpriteSheetCache?
    public let aquarium: AquariumSimulation
    public var onTapAquarium: (() -> Void)?
    public var onTapIdleTechnician: ((String) -> Void)?

    private enum FloatingReactionPropKind {
        case balloon
        case heart
    }

    private struct FloatingReactionProp {
        let id: UUID
        let kind: FloatingReactionPropKind
        let origin: CGPoint
        let startElapsed: Double
        let duration: Double
    }

    private struct IdleRoamAgent {
        var pos: CGPoint
        var fromNode: Int
        var toNode: Int
        var prevNode: Int
        var facing: IsometricAngle
        var pauseRemaining: Double
        var lastUpdateElapsed: Double
    }

    private struct ActiveAmbientInteraction {
        let endElapsed: Double
        let facing: IsometricAngle
        let anim: String
    }

    private final class FloorClockBox {
        var lastElapsed: Double = Date().timeIntervalSinceReferenceDate
        var roamAgentByTechId: [String: IdleRoamAgent] = [:]
        var reactionStartByTechId: [String: Double] = [:]
        var activeReactionAnimByTechId: [String: String] = [:]
        var activeAmbientByTechId: [String: ActiveAmbientInteraction] = [:]
        var greetingCooldownByKey: [String: Double] = [:]
        var floatingProps: [FloatingReactionProp] = []
        var wasShopClosed: Bool = false
        var lightFlickerStartElapsed: Double?
    }

    private static let lightFlickerDuration: Double = 1.65
    private static let lightFlickerLeadIn: Double = 0.18

    @EnvironmentObject private var localization: LocalizationManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var userScale: CGFloat = 1.0
    @State private var userOffset: CGSize = .zero
    @State private var lastInteractionDate: Date = Date()
    @State private var floorToastMessage: String?
    @State private var clockBox = FloorClockBox()
    @State private var turnedOffSconceIds: Set<String> = []

    public init(
        activeTechnicianCount: Int,
        renderMode: FloorRenderMode = .live,
        isObscured: Bool = false,
        isInteractionEnabled: Bool = true,
        isShopClosed: Bool = false,
        cameraFraming: FloorCameraFraming = .standard,
        seasonalTheme: SeasonalFloorTheme = .none,
        floorTileStyle: FloorTileStyle = .oakPlank,
        wallSlatStyle: WallSlatStyle = .warmOak,
        ongDiaAltarStyle: OngDiaAltarStyle = .none,
        waterFountainStyle: WaterFountainStyle = .none,
        uniformMode: UniformMode = .presetColors,
        uniformColorHex: String = "#6F998E",
        salonName: String = "",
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
        self.isInteractionEnabled = isInteractionEnabled
        self.isShopClosed = isShopClosed
        self.cameraFraming = cameraFraming
        self.seasonalTheme = seasonalTheme
        self.floorTileStyle = floorTileStyle
        self.wallSlatStyle = wallSlatStyle
        self.ongDiaAltarStyle = ongDiaAltarStyle
        self.waterFountainStyle = waterFountainStyle
        self.uniformMode = uniformMode
        self.uniformColorHex = uniformColorHex
        self.salonName = salonName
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
            let smartFit = layout.cameraFit(for: geo.size, framing: cameraFraming)
            let effectiveScale = smartFit.scale * userScale
            let effectiveOffset = CGPoint(
                x: smartFit.offset.x + userOffset.width,
                y: smartFit.offset.y + userOffset.height
            )

            TimelineView(.periodic(from: .now, by: isLiveAnimationActive ? (1.0 / Self.maxLiveFPS) : 3600)) { timeline in
                Canvas { context, size in
                    // Canvas background matching active theme surface
                    context.fill(
                        Path(CGRect(origin: .zero, size: size)),
                        with: .color(FairQTheme.ivoryBackground)
                    )

                    let elapsed: Double
                    if isLiveAnimationActive {
                        let now = timeline.date.timeIntervalSinceReferenceDate
                        clockBox.lastElapsed = now
                        elapsed = now
                        aquarium.step(at: elapsed, isResting: isShopClosed)
                        if let start = clockBox.lightFlickerStartElapsed,
                           elapsed - start >= Self.lightFlickerDuration {
                            clockBox.lightFlickerStartElapsed = nil
                        }
                    } else {
                        if isShopClosed {
                            aquarium.ensureRestingAtPlantBasesIfUnstarted()
                        }
                        // Static mode (0 fps): freeze all characters & fish in their exact current positions
                        elapsed = clockBox.lastElapsed
                    }

                    context.drawLayer { sceneContext in
                        sceneContext.translateBy(x: effectiveOffset.x, y: effectiveOffset.y)
                        sceneContext.scaleBy(x: effectiveScale, y: effectiveScale)

                        // 1. Isometric Room Architecture (Floor Tiles, 3D Slab Rim, Back Walls & Wall Fixtures)
                        drawIsometricRoomArchitecture(context: &sceneContext, layout: layout, elapsed: elapsed)

                        // 2. Floor-level Circular Waiting Rug (cleanly framed inside the floor perimeter around the Reception Desk)
                        drawFurniture(&sceneContext, id: "waiting_rug_circular", angle: .se, at: layout.waitingRugAnchor, scale: 1.42)

                        // 3. Depth-sorted (Painter's Algorithm) Floor Entities
                        drawDepthSortedFloorEntities(context: &sceneContext, layout: layout, elapsed: elapsed)

                        // 4. Gentle downward-angled sunlight rays streaming from the left-wall sunlit windows
                        if !isShopClosed {
                            drawWindowSunlightRays(context: &sceneContext, layout: layout)
                        }

                        // 5. Seasonal floor & window accents for Fall, Halloween & Winter
                        drawSeasonalThemeAccents(context: &sceneContext, layout: layout)
                    }

                    let closedOverlayFactor = closedShopOverlayFactor(elapsed: elapsed, layout: layout)
                    if closedOverlayFactor > 0.005 {
                        drawClosedShopOverlay(context: &context, size: size, factor: closedOverlayFactor)
                    }
                }
            }
            .onAppear {
                clockBox.wasShopClosed = isShopClosed
            }
            .onChange(of: isShopClosed) { newClosed in
                if clockBox.wasShopClosed && !newClosed {
                    turnedOffSconceIds.removeAll()
                    if !reduceMotion && renderMode == .live {
                        let now = Date().timeIntervalSinceReferenceDate
                        clockBox.lightFlickerStartElapsed = now
                        lastInteractionDate = Date()
                    } else {
                        clockBox.lightFlickerStartElapsed = nil
                    }
                } else if newClosed {
                    clockBox.lightFlickerStartElapsed = nil
                }
                clockBox.wasShopClosed = newClosed
            }
            .overlay {
                if isInteractionEnabled {
                    FloorPinchPanOverlay(
                        onPanDelta: { delta in
                            lastInteractionDate = Date()
                            userOffset.width += delta.width
                            userOffset.height += delta.height
                        },
                        onPinchDelta: { scaleDelta, anchor in
                            lastInteractionDate = Date()
                            let oldScale = userScale
                            let newScale = min(max(oldScale * scaleDelta, 0.4), 7.0)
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
                        onSingleTap: { tapPoint in
                            lastInteractionDate = Date()
                            handleCanvasTap(
                                at: tapPoint,
                                layout: layout,
                                effectiveScale: effectiveScale,
                                effectiveOffset: effectiveOffset
                            )
                        },
                        onDoubleTap: {
                            lastInteractionDate = Date()
                            withAnimation(.easeOut(duration: 0.2)) {
                                userScale = 1.0
                                userOffset = .zero
                            }
                        }
                    )
                }
            }
            .overlay(alignment: .top) {
                if let toast = floorToastMessage {
                    Text(toast)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(Color(red: 74 / 255, green: 53 / 255, blue: 40 / 255))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color(red: 255 / 255, green: 253 / 255, blue: 249 / 255).opacity(0.95))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color(red: 228 / 255, green: 214 / 255, blue: 195 / 255), lineWidth: 1))
                        .padding(.top, 8)
                        .allowsHitTesting(false)
                }
            }
        }
    }

    private func handleCanvasTap(
        at screenPoint: CGPoint,
        layout: SalonFloorLayout,
        effectiveScale: CGFloat,
        effectiveOffset: CGPoint
    ) {
        // Static mode disables all interactive floor taps (tech reactions, aquarium feeding, wall lights)
        guard renderMode == .live else { return }

        let worldPt = CGPoint(
            x: (screenPoint.x - effectiveOffset.x) / effectiveScale,
            y: (screenPoint.y - effectiveOffset.y) / effectiveScale
        )
        let elapsed = isLiveAnimationActive ? Date().timeIntervalSinceReferenceDate : clockBox.lastElapsed

        // 0. Hit-test Wall Sconce Lights (tap to toggle light beam on/off when shop is open)
        if !isShopClosed {
            for sconce in wallSconceSpecs(layout: layout) {
                let sconceHitRect = CGRect(x: sconce.anchor.x - 36, y: sconce.anchor.y - 54, width: 72, height: 84)
                if sconceHitRect.contains(worldPt) {
                    if turnedOffSconceIds.contains(sconce.id) {
                        turnedOffSconceIds.remove(sconce.id)
                    } else {
                        turnedOffSconceIds.insert(sconce.id)
                    }
                    return
                }
            }
        }

        // 1. Hit-test Idle Technicians first (front-most depth priority)
        let idleTechs = technicians.filter { $0.queueState == .idle }
        let idleStates = computeAllIdleRoamStates(
            idleTechs: idleTechs,
            layout: layout,
            elapsed: elapsed,
            mutateClock: false
        )
        var hitTechId: String?
        var bestDepthY: CGFloat = -.greatestFiniteMagnitude
        for (idx, tech) in idleTechs.enumerated() {
            let roam = idleStates[idx]
            let hitRect = CGRect(x: roam.pos.x - 44, y: roam.pos.y - 148, width: 88, height: 164)
            if hitRect.contains(worldPt), roam.pos.y >= bestDepthY {
                bestDepthY = roam.pos.y
                hitTechId = tech.id
            }
        }
        if let techId = hitTechId {
            onTapIdleTechnician?(techId)
            return
        }

        // 2. Hit-test Freshwater Aquarium (1.2x scale — only feed when tapping the tank!)
        let aq = layout.aquariumAnchor
        let aquariumHitRect = CGRect(x: aq.x - 126, y: aq.y - 306, width: 336, height: 318)
        if aquariumHitRect.contains(worldPt) {
            let now = Date().timeIntervalSince1970
            if aquarium.feed(at: now, pelletCount: 6) {
                let left = aquarium.remainingFeedingsInCurrentHour(now: now)
                showFloorToast(
                    localization.string(for: "floor.aquarium.fed", params: ["left": "\(left)"])
                )
                onTapAquarium?()
            } else {
                showFloorToast(
                    localization.string(
                        for: "floor.aquarium.full",
                        params: ["max": "\(AquariumSimulation.maxFeedingsPerHour)"]
                    )
                )
            }
        }
    }

    private func showFloorToast(_ message: String) {
        floorToastMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            if floorToastMessage == message {
                floorToastMessage = nil
            }
        }
    }

    // MARK: - Isometric Room Architecture (Floor Tiles, 3D Slab Edge, Left & Right Back Walls)

    private func drawIsometricRoomArchitecture(context: inout GraphicsContext, layout: SalonFloorLayout, elapsed: Double) {
        let outlineColor = Color(red: 74 / 255, green: 53 / 255, blue: 40 / 255) // #4A3528
        let wallCream = Color(red: 249 / 255, green: 242 / 255, blue: 229 / 255)
        let wallCapCream = Color(red: 240 / 255, green: 230 / 255, blue: 214 / 255)
        let (floorBaseColor, slabFrontLeft, slabFrontRight): (Color, Color, Color)
        switch floorTileStyle {
        case .oakPlank:
            floorBaseColor = Color(red: 223 / 255, green: 192 / 255, blue: 151 / 255)
            slabFrontLeft = Color(red: 196 / 255, green: 154 / 255, blue: 108 / 255)
            slabFrontRight = Color(red: 168 / 255, green: 125 / 255, blue: 82 / 255)
        case .creamMarble:
            floorBaseColor = Color(red: 243 / 255, green: 235 / 255, blue: 223 / 255)
            slabFrontLeft = Color(red: 222 / 255, green: 210 / 255, blue: 193 / 255)
            slabFrontRight = Color(red: 199 / 255, green: 185 / 255, blue: 165 / 255)
        case .blushChecker:
            floorBaseColor = Color(red: 245 / 255, green: 232 / 255, blue: 225 / 255)
            slabFrontLeft = Color(red: 222 / 255, green: 201 / 255, blue: 192 / 255)
            slabFrontRight = Color(red: 199 / 255, green: 175 / 255, blue: 165 / 255)
        case .slatePorcelain:
            floorBaseColor = Color(red: 112 / 255, green: 116 / 255, blue: 121 / 255)
            slabFrontLeft = Color(red: 90 / 255, green: 94 / 255, blue: 99 / 255)
            slabFrontRight = Color(red: 72 / 255, green: 76 / 255, blue: 81 / 255)
        case .sageCeramic:
            floorBaseColor = Color(red: 207 / 255, green: 217 / 255, blue: 207 / 255)
            slabFrontLeft = Color(red: 178 / 255, green: 190 / 255, blue: 178 / 255)
            slabFrontRight = Color(red: 152 / 255, green: 166 / 255, blue: 153 / 255)
        case .travertineSand:
            floorBaseColor = Color(red: 232 / 255, green: 220 / 255, blue: 200 / 255)
            slabFrontLeft = Color(red: 207 / 255, green: 192 / 255, blue: 169 / 255)
            slabFrontRight = Color(red: 183 / 255, green: 166 / 255, blue: 141 / 255)
        }
        let woodSlatBase: Color
        let woodSlatGroove: Color
        switch wallSlatStyle {
        case .warmOak:
            woodSlatBase = Color(red: 204 / 255, green: 156 / 255, blue: 108 / 255)
            woodSlatGroove = Color(red: 148 / 255, green: 104 / 255, blue: 64 / 255)
        case .spaceGray:
            woodSlatBase = Color(red: 96 / 255, green: 100 / 255, blue: 108 / 255)
            woodSlatGroove = Color(red: 56 / 255, green: 60 / 255, blue: 66 / 255)
        case .sageGreen:
            woodSlatBase = Color(red: 94 / 255, green: 122 / 255, blue: 116 / 255)
            woodSlatGroove = Color(red: 54 / 255, green: 72 / 255, blue: 66 / 255)
        case .warmBeige:
            woodSlatBase = Color(red: 217 / 255, green: 206 / 255, blue: 193 / 255)
            woodSlatGroove = Color(red: 156 / 255, green: 142 / 255, blue: 126 / 255)
        }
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

        context.fill(floorDiamond, with: .color(floorBaseColor))

        context.drawLayer { floorLayer in
            floorLayer.clip(to: floorDiamond)
            switch floorTileStyle {
            case .oakPlank:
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

            case .creamMarble:
                drawCreamMarbleFloorTiles(&floorLayer, layout: layout)
            case .blushChecker:
                drawBlushCheckerFloorTiles(&floorLayer, layout: layout)
            case .slatePorcelain:
                drawSlatePorcelainFloorTiles(&floorLayer, layout: layout)
            case .sageCeramic:
                drawSageCeramicFloorTiles(&floorLayer, layout: layout)
            case .travertineSand:
                drawTravertineSandFloorTiles(&floorLayer, layout: layout)
            }

            // Warm golden sunlit floor patches cast onto the floor from the two left-wall windows
            if !isShopClosed {
                let warmSun = Color(red: 1.0, green: 0.92, blue: 0.64)
                for winTy in [h * 0.42, h * 0.14] {
                    let nearNE = SalonFloorLayout.isoToScreen(tx: 0.04, ty: winTy - 0.48)
                    let nearSW = SalonFloorLayout.isoToScreen(tx: 0.04, ty: winTy + 0.48)
                    let farSW = SalonFloorLayout.isoToScreen(tx: 4.10, ty: winTy + 0.76)
                    let farNE = SalonFloorLayout.isoToScreen(tx: 4.10, ty: winTy - 0.20)
                    var patch = Path()
                    patch.move(to: nearNE)
                    patch.addLine(to: farNE)
                    patch.addLine(to: farSW)
                    patch.addLine(to: nearSW)
                    patch.closeSubpath()
                    floorLayer.fill(
                        patch,
                        with: .linearGradient(
                            Gradient(colors: [
                                warmSun.opacity(0.42),
                                warmSun.opacity(0.22),
                                warmSun.opacity(0.0)
                            ]),
                            startPoint: SalonFloorLayout.isoToScreen(tx: 0.05, ty: winTy),
                            endPoint: SalonFloorLayout.isoToScreen(tx: 4.10, ty: winTy + 0.28)
                        )
                    )
                }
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

        // 4. Right Back Wall (NW->SE, full-span Wood Slat wall across entire right back wall)
        var slatWall = Path()
        slatWall.move(to: top)
        slatWall.addLine(to: right)
        slatWall.addLine(to: rightTop)
        slatWall.addLine(to: topTop)
        slatWall.closeSubpath()
        context.fill(slatWall, with: .color(woodSlatBase))

        let slatCount = max(24, Int(w * 6.5))
        for i in 1..<slatCount {
            let frac = CGFloat(i) / CGFloat(slatCount)
            let bx = top.x + (right.x - top.x) * frac
            let by = top.y + (right.y - top.y) * frac
            var groove = Path()
            groove.move(to: CGPoint(x: bx, y: by))
            groove.addLine(to: CGPoint(x: bx, y: by - wallH))
            context.stroke(groove, with: .color(woodSlatGroove.opacity(0.65)), lineWidth: 1.2)
        }
        context.stroke(slatWall, with: .color(outlineColor), lineWidth: 2)

        // 5. Architectural Top Wall Trim Cap & 3D Cutaway Wall Thickness Faces (matching concept_salon.png)
        let capLift: CGFloat = 10
        let leftWallOuterTop = CGPoint(x: leftTop.x - 10, y: leftTop.y - capLift + 5)
        let leftWallOuterBottom = CGPoint(x: left.x - 10, y: left.y + slabH - capLift + 5)
        var leftEndFace = Path()
        leftEndFace.move(to: leftTop)
        leftEndFace.addLine(to: leftWallOuterTop)
        leftEndFace.addLine(to: leftWallOuterBottom)
        leftEndFace.addLine(to: CGPoint(x: left.x, y: left.y + slabH))
        leftEndFace.closeSubpath()
        context.fill(leftEndFace, with: .color(Color(red: 228 / 255, green: 215 / 255, blue: 196 / 255)))
        context.stroke(leftEndFace, with: .color(outlineColor), lineWidth: 1.8)

        let rightWallOuterTop = CGPoint(x: rightTop.x + 10, y: rightTop.y - capLift + 5)
        let rightWallOuterBottom = CGPoint(x: right.x + 10, y: right.y + slabH - capLift + 5)
        var rightEndFace = Path()
        rightEndFace.move(to: rightTop)
        rightEndFace.addLine(to: rightWallOuterTop)
        rightEndFace.addLine(to: rightWallOuterBottom)
        rightEndFace.addLine(to: CGPoint(x: right.x, y: right.y + slabH))
        rightEndFace.closeSubpath()
        context.fill(rightEndFace, with: .color(Color(red: 216 / 255, green: 202 / 255, blue: 182 / 255)))
        context.stroke(rightEndFace, with: .color(outlineColor), lineWidth: 1.8)

        var leftCap = Path()
        leftCap.move(to: leftTop)
        leftCap.addLine(to: topTop)
        leftCap.addLine(to: CGPoint(x: topTop.x, y: topTop.y - capLift))
        leftCap.addLine(to: leftWallOuterTop)
        leftCap.closeSubpath()
        context.fill(leftCap, with: .color(wallCapCream))
        context.stroke(leftCap, with: .color(outlineColor), lineWidth: 1.6)

        var rightCap = Path()
        rightCap.move(to: topTop)
        rightCap.addLine(to: rightTop)
        rightCap.addLine(to: rightWallOuterTop)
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
        case .fall, .halloween:
            sconceId = "wall_sconce_classic"
            wallArtId = "wall_art_seasonal_autumn"
        case .winter:
            sconceId = "wall_sconce_classic"
            wallArtId = "wall_art_seasonal_winter"
        case .none:
            sconceId = "wall_sconce_classic"
            wallArtId = "wall_art_zen"
        }

        let sconcesById = Dictionary(uniqueKeysWithValues: wallSconceSpecs(layout: layout).map { ($0.id, $0) })

        // Left Back Wall fixtures (tx = 0; sconces mounted high above plants with toggleable downward wall-wash glow)
        if let s1 = sconcesById["left_0"] {
            let intensity = wallLightIntensity(for: s1.id, elapsed: elapsed)
            if intensity > 0.01 {
                drawWallLampGlow(context: &context, at: s1.anchor, angle: s1.angle, intensity: intensity)
            }
            drawFurniture(&context, id: sconceId, angle: s1.angle, at: s1.anchor)
        }
        drawFurniture(&context, id: "wall_mirror_oval", angle: .se, at: wallPoint(tx: 0, ty: h * 0.68, liftY: 62))
        if let s2 = sconcesById["left_1"] {
            let intensity = wallLightIntensity(for: s2.id, elapsed: elapsed)
            if intensity > 0.01 {
                drawWallLampGlow(context: &context, at: s2.anchor, angle: s2.angle, intensity: intensity)
            }
            drawFurniture(&context, id: sconceId, angle: s2.angle, at: s2.anchor)
        }
        drawFurniture(&context, id: "wall_window_sunlit", angle: .se, at: wallPoint(tx: 0, ty: h * 0.42, liftY: 32))
        drawFurniture(&context, id: "wall_frame_botanical_small", angle: .sw, at: wallPoint(tx: 0, ty: h * 0.28, liftY: 112))
        drawFurniture(&context, id: "wall_window_sunlit", angle: .se, at: wallPoint(tx: 0, ty: h * 0.14, liftY: 32))

        // Right Back Wall — 3 Sconces mounted high above Pedicure chairs on Wood Slats (ty = 0, SW angle)
        for idx in 0..<3 {
            if let rs = sconcesById["right_\(idx)"] {
                let intensity = wallLightIntensity(for: rs.id, elapsed: elapsed)
                if intensity > 0.01 {
                    drawWallLampGlow(context: &context, at: rs.anchor, angle: rs.angle, intensity: intensity)
                }
                drawFurniture(&context, id: sconceId, angle: rs.angle, at: rs.anchor)
            }
        }

        // Right Back Wall — Zen/Seasonal Art (1.3x), Sconce centered between Art & Polish Rack, and 20-Color Polish Rack (1.2x)
        let creamSpan = max(2.0, w - layout.woodSlatEndTx)
        drawFurniture(&context, id: wallArtId, angle: .sw, at: wallPoint(tx: layout.woodSlatEndTx + creamSpan * 0.34, ty: 0, liftY: 66), scale: 1.3)
        if let midSconce = sconcesById["right_art_polish"] {
            let intensity = wallLightIntensity(for: midSconce.id, elapsed: elapsed)
            if intensity > 0.01 {
                drawWallLampGlow(context: &context, at: midSconce.anchor, angle: midSconce.angle, intensity: intensity)
            }
            drawFurniture(&context, id: sconceId, angle: midSconce.angle, at: midSconce.anchor)
        }
        drawFurniture(&context, id: "wall_polish_rack", angle: .sw, at: wallPoint(tx: layout.woodSlatEndTx + creamSpan * 0.74, ty: 0, liftY: 62), scale: 1.2)
    }

    private func wallSconceSpecs(layout: SalonFloorLayout) -> [(id: String, anchor: CGPoint, angle: IsometricAngle)] {
        let h = CGFloat(layout.roomTilesH)
        let w = CGFloat(layout.roomTilesW)
        let creamSpan = max(2.0, w - layout.woodSlatEndTx)
        var specs: [(id: String, anchor: CGPoint, angle: IsometricAngle)] = [
            ("left_0", wallPoint(tx: 0, ty: h * 0.80, liftY: 165), .se),
            ("left_1", wallPoint(tx: 0, ty: h * 0.56, liftY: 165), .se)
        ]
        for (idx, frac) in [CGFloat(0.20), CGFloat(0.50), CGFloat(0.80)].enumerated() {
            specs.append(("right_\(idx)", wallPoint(tx: layout.woodSlatEndTx * frac, ty: 0, liftY: 190), .sw))
        }
        specs.append(("right_art_polish", wallPoint(tx: layout.woodSlatEndTx + creamSpan * 0.54, ty: 0, liftY: 190), .sw))
        return specs
    }

    private func wallLightStagger(for sconceId: String) -> Double {
        switch sconceId {
        case "left_0": return 0.00
        case "right_0": return 0.03
        case "right_2": return 0.05
        case "left_1": return 0.06
        case "right_1": return 0.10
        case "right_art_polish": return 0.13
        default: return 0.0
        }
    }

    /// Returns 0.0 (off) to 1.0 (full glow) for each wall sconce, including the warm-up flicker when the shop opens.
    private func wallLightIntensity(for sconceId: String, elapsed: Double) -> Double {
        if isShopClosed || turnedOffSconceIds.contains(sconceId) {
            return 0.0
        }
        guard let start = clockBox.lightFlickerStartElapsed else {
            return 1.0
        }
        let t = (elapsed - start) - Self.lightFlickerLeadIn - wallLightStagger(for: sconceId)
        if t < 0 { return 0.0 }
        if t < 0.14 { return 0.92 }
        if t < 0.28 { return 0.06 }
        if t < 0.42 { return 0.85 }
        if t < 0.56 { return 0.08 }
        if t < 0.72 { return 1.00 }
        if t < 0.84 { return 0.22 }
        if t < 1.12 {
            let p = (t - 0.84) / (1.12 - 0.84)
            return 0.22 + 0.78 * p
        }
        return 1.0
    }

    private func closedShopOverlayFactor(elapsed: Double, layout: SalonFloorLayout) -> Double {
        if isShopClosed {
            return 1.0
        }
        guard let start = clockBox.lightFlickerStartElapsed else {
            return 0.0
        }
        let dt = elapsed - start
        if dt >= Self.lightFlickerDuration {
            return 0.0
        }
        let specs = wallSconceSpecs(layout: layout)
        let avgIntensity: Double = specs.isEmpty
            ? 1.0
            : specs.reduce(0.0) { $0 + wallLightIntensity(for: $1.id, elapsed: elapsed) } / Double(specs.count)
        let fadeProgress = min(1.0, max(0.0, (dt - Self.lightFlickerLeadIn) / 1.10))
        return max(0.0, (1.0 - fadeProgress) * (1.0 - avgIntensity * 0.55))
    }

    private func drawClosedShopOverlay(context: inout GraphicsContext, size: CGSize, factor: Double) {
        let clamped = min(1.0, max(0.0, factor))
        let darkTone = Color(red: 10 / 255, green: 12 / 255, blue: 20 / 255)
        let rect = CGRect(origin: .zero, size: size)
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
        let outerRadius = hypot(size.width, size.height) * 0.58

        context.fill(
            Path(rect),
            with: .radialGradient(
                Gradient(colors: [
                    darkTone.opacity(0.50 * clamped),
                    darkTone.opacity(0.58 * clamped),
                    darkTone.opacity(0.70 * clamped)
                ]),
                center: center,
                startRadius: min(size.width, size.height) * 0.12,
                endRadius: max(1, outerRadius)
            )
        )
    }

    private func wallPoint(tx: CGFloat, ty: CGFloat, liftY: CGFloat) -> CGPoint {
        let base = SalonFloorLayout.isoToScreen(tx: tx, ty: ty)
        return CGPoint(x: base.x, y: base.y - liftY)
    }

    /// Renders a gentle downward warm wall-wash glow beneath each wall sconce lamp.
    private func drawWallLampGlow(context: inout GraphicsContext, at anchor: CGPoint, angle: IsometricAngle, intensity: Double = 1.0) {
        let warmGlow = Color(red: 1.0, green: 0.91, blue: 0.64)
        let shadeX = anchor.x + (angle == .sw ? -4.0 : 4.0)
        let shadeBottomY = anchor.y - 12.0

        // 1. Soft downward cone washing gently down the wall below the shade
        var cone = Path()
        cone.move(to: CGPoint(x: shadeX - 11, y: shadeBottomY))
        cone.addLine(to: CGPoint(x: shadeX + 11, y: shadeBottomY))
        cone.addLine(to: CGPoint(x: shadeX + 38, y: shadeBottomY + 86))
        cone.addLine(to: CGPoint(x: shadeX - 38, y: shadeBottomY + 86))
        cone.closeSubpath()

        context.fill(
            cone,
            with: .linearGradient(
                Gradient(colors: [
                    warmGlow.opacity(0.32 * intensity),
                    warmGlow.opacity(0.13 * intensity),
                    warmGlow.opacity(0.0)
                ]),
                startPoint: CGPoint(x: shadeX, y: shadeBottomY),
                endPoint: CGPoint(x: shadeX, y: shadeBottomY + 86)
            )
        )

        // 2. Soft warm halo right beneath the glass shade opening
        let haloCenter = CGPoint(x: shadeX, y: shadeBottomY + 6)
        let haloRect = CGRect(x: haloCenter.x - 24, y: haloCenter.y - 16, width: 48, height: 32)
        context.fill(
            Path(ellipseIn: haloRect),
            with: .radialGradient(
                Gradient(colors: [
                    warmGlow.opacity(0.30 * intensity),
                    warmGlow.opacity(0.10 * intensity),
                    warmGlow.opacity(0.0)
                ]),
                center: haloCenter,
                startRadius: 2,
                endRadius: 24
            )
        )
    }

    /// Renders cozy procedural seasonal accents for Fall, Halloween, and Winter themes.
    private func drawSeasonalThemeAccents(context: inout GraphicsContext, layout: SalonFloorLayout) {
        let h = CGFloat(layout.roomTilesH)
        let w = CGFloat(layout.roomTilesW)
        let outline = Color(red: 74 / 255, green: 53 / 255, blue: 40 / 255)

        switch seasonalTheme {
        case .fall:
            // Scattered warm autumn maple leaves near entrances and plants
            let leafCoords: [(CGFloat, CGFloat, Color, Double)] = [
                (1.2, h - 1.5, Color(red: 214 / 255, green: 112 / 255, blue: 52 / 255), 0.3),
                (2.1, h - 0.9, Color(red: 224 / 255, green: 158 / 255, blue: 56 / 255), -0.4),
                (w - 2.6, h - 1.2, Color(red: 196 / 255, green: 84 / 255, blue: 48 / 255), 0.6),
                (w - 1.5, h - 2.1, Color(red: 224 / 255, green: 158 / 255, blue: 56 / 255), -0.2),
                (layout.woodSlatEndTx + 0.9, 1.4, Color(red: 214 / 255, green: 112 / 255, blue: 52 / 255), 0.8)
            ]
            for (tx, ty, color, rot) in leafCoords {
                let pt = SalonFloorLayout.isoToScreen(tx: tx, ty: ty)
                context.drawLayer { layer in
                    layer.translateBy(x: pt.x, y: pt.y)
                    layer.rotate(by: .radians(rot))
                    let leaf = Path(ellipseIn: CGRect(x: -9, y: -5, width: 18, height: 10))
                    layer.fill(leaf, with: .color(color.opacity(0.88)))
                    layer.stroke(leaf, with: .color(outline.opacity(0.65)), lineWidth: 1)
                }
            }

        case .halloween:
            // Cozy miniature jack-o'-lantern pumpkins by the aquarium & reception entrance
            let pumpkinPositions: [CGPoint] = [
                CGPoint(x: layout.aquariumAnchor.x - 102, y: layout.aquariumAnchor.y + 14),
                CGPoint(x: layout.receptionDeskAnchor.x - 148, y: layout.receptionDeskAnchor.y + 38)
            ]
            for pt in pumpkinPositions {
                let shadow = Path(ellipseIn: CGRect(x: pt.x - 20, y: pt.y - 6, width: 40, height: 14))
                context.fill(shadow, with: .color(outline.opacity(0.16)))
                let body = Path(ellipseIn: CGRect(x: pt.x - 18, y: pt.y - 26, width: 36, height: 28))
                context.fill(body, with: .color(Color(red: 232 / 255, green: 126 / 255, blue: 42 / 255)))
                context.stroke(body, with: .color(outline), lineWidth: 1.5)
                var stem = Path()
                stem.move(to: CGPoint(x: pt.x, y: pt.y - 26))
                stem.addLine(to: CGPoint(x: pt.x + 3, y: pt.y - 34))
                context.stroke(stem, with: .color(Color(red: 92 / 255, green: 118 / 255, blue: 62 / 255)), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
                // Glowing eyes & cheerful smile
                let eyeL = Path(ellipseIn: CGRect(x: pt.x - 9, y: pt.y - 18, width: 5, height: 5))
                let eyeR = Path(ellipseIn: CGRect(x: pt.x + 4, y: pt.y - 18, width: 5, height: 5))
                context.fill(eyeL, with: .color(Color(red: 255 / 255, green: 236 / 255, blue: 140 / 255)))
                context.fill(eyeR, with: .color(Color(red: 255 / 255, green: 236 / 255, blue: 140 / 255)))
            }

        case .winter:
            // Delicate icy frost shimmer & snowflakes visible in both left-wall windows
            let snowColor = Color.white.opacity(0.85)
            for winTy in [h * 0.42, h * 0.14] {
                let flakes: [(CGFloat, CGFloat, CGFloat)] = [
                    (-0.22, 220, 3.2), (0.15, 195, 2.6), (-0.08, 150, 3.0),
                    (0.24, 128, 2.4), (-0.28, 98, 2.8), (0.04, 82, 2.5)
                ]
                for (dTy, lift, r) in flakes {
                    let pt = wallPoint(tx: 0, ty: winTy + dTy, liftY: lift)
                    context.fill(Path(ellipseIn: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2)), with: .color(snowColor))
                }
            }

        case .none, .newYear, .lunarNewYear, .summer:
            break
        }
    }

    /// Renders large-format polished cream-beige marble isometric tiles with natural warm taupe-gold veining,
    /// subtle per-tile tonal variation, crisp grout seams, and a gentle glossy surface sheen.
    private func drawCreamMarbleFloorTiles(_ floorLayer: inout GraphicsContext, layout: SalonFloorLayout) {
        let palette: [(Color, Color)] = [
            (Color(red: 247 / 255, green: 241 / 255, blue: 231 / 255), Color(red: 237 / 255, green: 228 / 255, blue: 214 / 255)),
            (Color(red: 243 / 255, green: 234 / 255, blue: 221 / 255), Color(red: 233 / 255, green: 222 / 255, blue: 207 / 255)),
            (Color(red: 250 / 255, green: 245 / 255, blue: 237 / 255), Color(red: 240 / 255, green: 232 / 255, blue: 220 / 255)),
            (Color(red: 239 / 255, green: 229 / 255, blue: 215 / 255), Color(red: 229 / 255, green: 217 / 255, blue: 201 / 255))
        ]
        let primaryVein = Color(red: 194 / 255, green: 175 / 255, blue: 151 / 255)
        let goldVein = Color(red: 206 / 255, green: 185 / 255, blue: 152 / 255)
        let groutColor = Color(red: 190 / 255, green: 173 / 255, blue: 151 / 255)

        for tx in 0..<layout.roomTilesW {
            for ty in 0..<layout.roomTilesH {
                let ftx = CGFloat(tx)
                let fty = CGFloat(ty)
                let pN = SalonFloorLayout.isoToScreen(tx: ftx, ty: fty)
                let pE = SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty)
                let pS = SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty + 1)
                let pW = SalonFloorLayout.isoToScreen(tx: ftx, ty: fty + 1)

                var tilePath = Path()
                tilePath.move(to: pN)
                tilePath.addLine(to: pE)
                tilePath.addLine(to: pS)
                tilePath.addLine(to: pW)
                tilePath.closeSubpath()

                let hash = abs((tx &* 73856093) ^ (ty &* 19349663))
                let (toneLight, toneDeep) = palette[hash % palette.count]

                // Subtle glossy diagonal gradient across each marble slab
                floorLayer.fill(
                    tilePath,
                    with: .linearGradient(
                        Gradient(colors: [toneLight, toneDeep]),
                        startPoint: pW,
                        endPoint: pE
                    )
                )

                // Organic warm marble veining (deterministic per tile so neighbors never look repeated)
                let veinVariant = hash % 4
                var v1 = Path()
                var v2 = Path()
                switch veinVariant {
                case 0:
                    let a = SalonFloorLayout.isoToScreen(tx: ftx + 0.12, ty: fty + 0.78)
                    let b = SalonFloorLayout.isoToScreen(tx: ftx + 0.88, ty: fty + 0.22)
                    let c1 = SalonFloorLayout.isoToScreen(tx: ftx + 0.42, ty: fty + 0.72)
                    let c2 = SalonFloorLayout.isoToScreen(tx: ftx + 0.62, ty: fty + 0.28)
                    v1.move(to: a)
                    v1.addCurve(to: b, control1: c1, control2: c2)

                    let d = SalonFloorLayout.isoToScreen(tx: ftx + 0.46, ty: fty + 0.56)
                    let e = SalonFloorLayout.isoToScreen(tx: ftx + 0.84, ty: fty + 0.68)
                    let c3 = SalonFloorLayout.isoToScreen(tx: ftx + 0.66, ty: fty + 0.54)
                    v2.move(to: d)
                    v2.addQuadCurve(to: e, control: c3)
                case 1:
                    let a = SalonFloorLayout.isoToScreen(tx: ftx + 0.18, ty: fty + 0.16)
                    let b = SalonFloorLayout.isoToScreen(tx: ftx + 0.86, ty: fty + 0.82)
                    let c1 = SalonFloorLayout.isoToScreen(tx: ftx + 0.48, ty: fty + 0.24)
                    let c2 = SalonFloorLayout.isoToScreen(tx: ftx + 0.56, ty: fty + 0.74)
                    v1.move(to: a)
                    v1.addCurve(to: b, control1: c1, control2: c2)

                    let d = SalonFloorLayout.isoToScreen(tx: ftx + 0.22, ty: fty + 0.72)
                    let e = SalonFloorLayout.isoToScreen(tx: ftx + 0.64, ty: fty + 0.52)
                    let c3 = SalonFloorLayout.isoToScreen(tx: ftx + 0.44, ty: fty + 0.66)
                    v2.move(to: d)
                    v2.addQuadCurve(to: e, control: c3)
                case 2:
                    let a = SalonFloorLayout.isoToScreen(tx: ftx + 0.08, ty: fty + 0.44)
                    let b = SalonFloorLayout.isoToScreen(tx: ftx + 0.92, ty: fty + 0.56)
                    let c1 = SalonFloorLayout.isoToScreen(tx: ftx + 0.36, ty: fty + 0.26)
                    let c2 = SalonFloorLayout.isoToScreen(tx: ftx + 0.68, ty: fty + 0.72)
                    v1.move(to: a)
                    v1.addCurve(to: b, control1: c1, control2: c2)

                    let d = SalonFloorLayout.isoToScreen(tx: ftx + 0.38, ty: fty + 0.34)
                    let e = SalonFloorLayout.isoToScreen(tx: ftx + 0.74, ty: fty + 0.16)
                    let c3 = SalonFloorLayout.isoToScreen(tx: ftx + 0.54, ty: fty + 0.20)
                    v2.move(to: d)
                    v2.addQuadCurve(to: e, control: c3)
                default:
                    let a = SalonFloorLayout.isoToScreen(tx: ftx + 0.24, ty: fty + 0.90)
                    let b = SalonFloorLayout.isoToScreen(tx: ftx + 0.76, ty: fty + 0.10)
                    let c1 = SalonFloorLayout.isoToScreen(tx: ftx + 0.32, ty: fty + 0.52)
                    let c2 = SalonFloorLayout.isoToScreen(tx: ftx + 0.70, ty: fty + 0.44)
                    v1.move(to: a)
                    v1.addCurve(to: b, control1: c1, control2: c2)

                    let d = SalonFloorLayout.isoToScreen(tx: ftx + 0.14, ty: fty + 0.34)
                    let e = SalonFloorLayout.isoToScreen(tx: ftx + 0.52, ty: fty + 0.48)
                    let c3 = SalonFloorLayout.isoToScreen(tx: ftx + 0.30, ty: fty + 0.44)
                    v2.move(to: d)
                    v2.addQuadCurve(to: e, control: c3)
                }

                floorLayer.stroke(v1, with: .color(primaryVein.opacity(0.32)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                floorLayer.stroke(v2, with: .color(goldVein.opacity(0.22)), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))

                // Delicate bright bevel along the upper-left polished edges
                var bevel = Path()
                bevel.move(to: pW)
                bevel.addLine(to: pN)
                bevel.addLine(to: pE)
                floorLayer.stroke(bevel, with: .color(Color.white.opacity(0.36)), lineWidth: 0.75)
            }
        }

        // Crisp warm stone grout grid along both isometric axes
        let w = CGFloat(layout.roomTilesW)
        let h = CGFloat(layout.roomTilesH)
        for tx in 1..<layout.roomTilesW {
            var line = Path()
            line.move(to: SalonFloorLayout.isoToScreen(tx: CGFloat(tx), ty: 0))
            line.addLine(to: SalonFloorLayout.isoToScreen(tx: CGFloat(tx), ty: h))
            floorLayer.stroke(line, with: .color(groutColor.opacity(0.58)), lineWidth: 1.1)
        }
        for ty in 1..<layout.roomTilesH {
            var line = Path()
            line.move(to: SalonFloorLayout.isoToScreen(tx: 0, ty: CGFloat(ty)))
            line.addLine(to: SalonFloorLayout.isoToScreen(tx: w, ty: CGFloat(ty)))
            floorLayer.stroke(line, with: .color(groutColor.opacity(0.58)), lineWidth: 1.1)
        }

        // Subtle glossy diagonal sheen across the polished marble floor
        let sheen1A = SalonFloorLayout.isoToScreen(tx: 0, ty: h * 0.20)
        let sheen1B = SalonFloorLayout.isoToScreen(tx: w * 0.65, ty: h)
        let sheen1C = SalonFloorLayout.isoToScreen(tx: w * 0.85, ty: h)
        let sheen1D = SalonFloorLayout.isoToScreen(tx: w * 0.18, ty: 0)
        var sheenBand = Path()
        sheenBand.move(to: sheen1A)
        sheenBand.addLine(to: sheen1D)
        sheenBand.addLine(to: sheen1C)
        sheenBand.addLine(to: sheen1B)
        sheenBand.closeSubpath()
        floorLayer.fill(
            sheenBand,
            with: .linearGradient(
                Gradient(colors: [
                    Color.white.opacity(0.0),
                    Color.white.opacity(0.14),
                    Color.white.opacity(0.0)
                ]),
                startPoint: sheen1A,
                endPoint: sheen1C
            )
        )
    }

    private func drawBlushCheckerFloorTiles(_ floorLayer: inout GraphicsContext, layout: SalonFloorLayout) {
        let ivory = Color(red: 250 / 255, green: 244 / 255, blue: 236 / 255)
        let blush = Color(red: 236 / 255, green: 215 / 255, blue: 206 / 255)
        let grout = Color(red: 214 / 255, green: 196 / 255, blue: 186 / 255)

        for tx in 0..<layout.roomTilesW {
            for ty in 0..<layout.roomTilesH {
                let ftx = CGFloat(tx)
                let fty = CGFloat(ty)
                let pN = SalonFloorLayout.isoToScreen(tx: ftx, ty: fty)
                let pE = SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty)
                let pS = SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty + 1)
                let pW = SalonFloorLayout.isoToScreen(tx: ftx, ty: fty + 1)
                var tile = Path()
                tile.move(to: pN)
                tile.addLine(to: pE)
                tile.addLine(to: pS)
                tile.addLine(to: pW)
                tile.closeSubpath()
                floorLayer.fill(tile, with: .color((tx + ty) % 2 == 0 ? ivory : blush))
            }
        }
        drawIsoGroutGrid(&floorLayer, layout: layout, color: grout.opacity(0.75), lineWidth: 1.0)
    }

    private func drawSlatePorcelainFloorTiles(_ floorLayer: inout GraphicsContext, layout: SalonFloorLayout) {
        let tones: [Color] = [
            Color(red: 112 / 255, green: 116 / 255, blue: 121 / 255),
            Color(red: 104 / 255, green: 108 / 255, blue: 113 / 255),
            Color(red: 118 / 255, green: 121 / 255, blue: 125 / 255),
            Color(red: 108 / 255, green: 112 / 255, blue: 116 / 255)
        ]
        let streak = Color(red: 138 / 255, green: 142 / 255, blue: 147 / 255)
        let grout = Color(red: 152 / 255, green: 150 / 255, blue: 146 / 255)

        for tx in 0..<layout.roomTilesW {
            for ty in 0..<layout.roomTilesH {
                let ftx = CGFloat(tx)
                let fty = CGFloat(ty)
                let pN = SalonFloorLayout.isoToScreen(tx: ftx, ty: fty)
                let pE = SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty)
                let pS = SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty + 1)
                let pW = SalonFloorLayout.isoToScreen(tx: ftx, ty: fty + 1)
                var tile = Path()
                tile.move(to: pN)
                tile.addLine(to: pE)
                tile.addLine(to: pS)
                tile.addLine(to: pW)
                tile.closeSubpath()
                let idx = abs(tx * 7 + ty * 3) % tones.count
                floorLayer.fill(tile, with: .color(tones[idx]))

                let v1 = CGFloat((abs(tx * 17 + ty * 31) % 60) + 20) / 100.0
                let v2 = CGFloat((abs(tx * 29 + ty * 13) % 60) + 20) / 100.0
                var mineral = Path()
                mineral.move(to: SalonFloorLayout.isoToScreen(tx: ftx + 0.14, ty: fty + v1))
                mineral.addLine(to: SalonFloorLayout.isoToScreen(tx: ftx + 0.86, ty: fty + v2))
                floorLayer.stroke(mineral, with: .color(streak.opacity(0.45)), lineWidth: 1.0)
            }
        }
        drawIsoGroutGrid(&floorLayer, layout: layout, color: grout.opacity(0.52), lineWidth: 1.0)
    }

    private func drawSageCeramicFloorTiles(_ floorLayer: inout GraphicsContext, layout: SalonFloorLayout) {
        let tones: [Color] = [
            Color(red: 207 / 255, green: 217 / 255, blue: 207 / 255),
            Color(red: 198 / 255, green: 210 / 255, blue: 199 / 255),
            Color(red: 213 / 255, green: 222 / 255, blue: 213 / 255),
            Color(red: 202 / 255, green: 213 / 255, blue: 203 / 255)
        ]
        let grout = Color(red: 238 / 255, green: 233 / 255, blue: 224 / 255)

        for tx in 0..<layout.roomTilesW {
            for ty in 0..<layout.roomTilesH {
                let ftx = CGFloat(tx)
                let fty = CGFloat(ty)
                let pN = SalonFloorLayout.isoToScreen(tx: ftx, ty: fty)
                let pE = SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty)
                let pS = SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty + 1)
                let pW = SalonFloorLayout.isoToScreen(tx: ftx, ty: fty + 1)
                var tile = Path()
                tile.move(to: pN)
                tile.addLine(to: pE)
                tile.addLine(to: pS)
                tile.addLine(to: pW)
                tile.closeSubpath()
                let idx = abs(tx * 5 + ty * 11) % tones.count
                floorLayer.fill(tile, with: .color(tones[idx]))

                var bevel = Path()
                bevel.move(to: pW)
                bevel.addLine(to: pN)
                bevel.addLine(to: pE)
                floorLayer.stroke(bevel, with: .color(Color.white.opacity(0.24)), lineWidth: 0.75)
            }
        }
        drawIsoGroutGrid(&floorLayer, layout: layout, color: grout.opacity(0.82), lineWidth: 1.1)
    }

    private func drawTravertineSandFloorTiles(_ floorLayer: inout GraphicsContext, layout: SalonFloorLayout) {
        let tones: [Color] = [
            Color(red: 232 / 255, green: 220 / 255, blue: 200 / 255),
            Color(red: 225 / 255, green: 212 / 255, blue: 191 / 255),
            Color(red: 236 / 255, green: 226 / 255, blue: 208 / 255),
            Color(red: 228 / 255, green: 215 / 255, blue: 195 / 255)
        ]
        let vein = Color(red: 205 / 255, green: 190 / 255, blue: 166 / 255)
        let grout = Color(red: 198 / 255, green: 184 / 255, blue: 162 / 255)

        for tx in 0..<layout.roomTilesW {
            for ty in 0..<layout.roomTilesH {
                let ftx = CGFloat(tx)
                let fty = CGFloat(ty)
                let pN = SalonFloorLayout.isoToScreen(tx: ftx, ty: fty)
                let pE = SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty)
                let pS = SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty + 1)
                let pW = SalonFloorLayout.isoToScreen(tx: ftx, ty: fty + 1)
                var tile = Path()
                tile.move(to: pN)
                tile.addLine(to: pE)
                tile.addLine(to: pS)
                tile.addLine(to: pW)
                tile.closeSubpath()
                let idx = abs(tx * 3 + ty * 7) % tones.count
                floorLayer.fill(tile, with: .color(tones[idx]))

                for s in 0..<3 {
                    let seed = abs(tx * 37 + ty * 53 + s * 19)
                    let v = CGFloat(18 + (seed % 64)) / 100.0
                    let u0 = CGFloat(8 + ((seed * 3) % 26)) / 100.0
                    let u1 = CGFloat(62 + ((seed * 5) % 30)) / 100.0
                    var striation = Path()
                    striation.move(to: SalonFloorLayout.isoToScreen(tx: ftx + u0, ty: fty + v))
                    striation.addLine(to: SalonFloorLayout.isoToScreen(tx: ftx + u1, ty: fty + v))
                    floorLayer.stroke(striation, with: .color(vein.opacity(0.62)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                }
            }
        }
        drawIsoGroutGrid(&floorLayer, layout: layout, color: grout.opacity(0.70), lineWidth: 1.05)
    }

    private func drawIsoGroutGrid(_ floorLayer: inout GraphicsContext, layout: SalonFloorLayout, color: Color, lineWidth: CGFloat) {
        let w = CGFloat(layout.roomTilesW)
        let h = CGFloat(layout.roomTilesH)
        for tx in 1..<layout.roomTilesW {
            var line = Path()
            line.move(to: SalonFloorLayout.isoToScreen(tx: CGFloat(tx), ty: 0))
            line.addLine(to: SalonFloorLayout.isoToScreen(tx: CGFloat(tx), ty: h))
            floorLayer.stroke(line, with: .color(color), lineWidth: lineWidth)
        }
        for ty in 1..<layout.roomTilesH {
            var line = Path()
            line.move(to: SalonFloorLayout.isoToScreen(tx: 0, ty: CGFloat(ty)))
            line.addLine(to: SalonFloorLayout.isoToScreen(tx: w, ty: CGFloat(ty)))
            floorLayer.stroke(line, with: .color(color), lineWidth: lineWidth)
        }
    }

    /// Renders warm downward-angled volumetric sunbeam shafts streaming from the two left-wall sunlit windows.
    private func drawWindowSunlightRays(context: inout GraphicsContext, layout: SalonFloorLayout) {
        let h = CGFloat(layout.roomTilesH)
        let sunColor = Color(red: 1.0, green: 0.93, blue: 0.68)

        for winTy in [h * 0.42, h * 0.14] {
            // Main volumetric light shaft from the window glass down onto the floor
            let topNE = wallPoint(tx: 0.0, ty: winTy - 0.46, liftY: 252)
            let bottomSW = wallPoint(tx: 0.0, ty: winTy + 0.46, liftY: 52)
            let floorSW = SalonFloorLayout.isoToScreen(tx: 4.05, ty: winTy + 0.74)
            let floorNE = SalonFloorLayout.isoToScreen(tx: 4.05, ty: winTy - 0.18)

            var mainBeam = Path()
            mainBeam.move(to: topNE)
            mainBeam.addLine(to: floorNE)
            mainBeam.addLine(to: floorSW)
            mainBeam.addLine(to: bottomSW)
            mainBeam.closeSubpath()

            context.fill(
                mainBeam,
                with: .linearGradient(
                    Gradient(colors: [
                        sunColor.opacity(0.34),
                        sunColor.opacity(0.18),
                        sunColor.opacity(0.0)
                    ]),
                    startPoint: wallPoint(tx: 0.0, ty: winTy, liftY: 165),
                    endPoint: SalonFloorLayout.isoToScreen(tx: 4.0, ty: winTy + 0.26)
                )
            )

            // Two crisp inner sunbeam streaks echoing the upper & lower window panes
            let subStreaks: [(tyA: CGFloat, liftA: CGFloat, tyB: CGFloat, liftB: CGFloat, reachTx: CGFloat)] = [
                (winTy - 0.36, 238, winTy - 0.06, 152, 3.65),
                (winTy + 0.06, 174, winTy + 0.36, 70, 3.45)
            ]
            for streak in subStreaks {
                let p1 = wallPoint(tx: 0.0, ty: streak.tyA, liftY: streak.liftA)
                let p2 = wallPoint(tx: 0.0, ty: streak.tyB, liftY: streak.liftB)
                let f2 = SalonFloorLayout.isoToScreen(tx: streak.reachTx, ty: streak.tyB + 0.22)
                let f1 = SalonFloorLayout.isoToScreen(tx: streak.reachTx, ty: streak.tyA + 0.22)

                var ray = Path()
                ray.move(to: p1)
                ray.addLine(to: f1)
                ray.addLine(to: f2)
                ray.addLine(to: p2)
                ray.closeSubpath()

                context.fill(
                    ray,
                    with: .linearGradient(
                        Gradient(colors: [
                            sunColor.opacity(0.24),
                            sunColor.opacity(0.11),
                            sunColor.opacity(0.0)
                        ]),
                        startPoint: CGPoint(x: (p1.x + p2.x) * 0.5, y: (p1.y + p2.y) * 0.5),
                        endPoint: CGPoint(x: (f1.x + f2.x) * 0.5, y: (f1.y + f2.y) * 0.5)
                    )
                )
            }
        }
    }

    // MARK: - Depth-Sorted Floor Entities (Painter's Algorithm)

    private enum DrawableFloorItem {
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
                drawPedicureStation(context: &context, slot: slot, elapsed: elapsed)
            case .pedicureCaddy(let pos):
                drawFurniture(&context, id: "pedicure_side_caddy", angle: .sw, at: pos)
            case .nailStation(let slot):
                drawNailDeskStation(context: &context, slot: slot, elapsed: elapsed)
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
                if tech.activeTapReactionAnim != nil,
                   let start = clockBox.reactionStartByTechId[tech.id] {
                    techElapsed = max(0, elapsed - start)
                } else {
                    techElapsed = elapsed
                }
                drawIdleTechnician(
                    context: &context,
                    tech: tech,
                    at: pos,
                    facing: facing,
                    anim: anim,
                    elapsed: techElapsed,
                    loop: tech.activeTapReactionAnim == nil
                )
            case .summerFlowerPot(let pos):
                drawFurniture(&context, id: "decor_flower_pot_summer", angle: .se, at: pos)
            }
        }

        // Draw floating tap-reaction props (balloons rising out of the ceiling, air-kiss hearts fading in air)
        drawFloatingReactionProps(context: &context, elapsed: elapsed)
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

    /// Renders a warm downward LED beam and desktop light pool beneath the arched lamp on `nail_desk_unit` (SW) when occupied.
    private func drawNailDeskLampGlow(context: inout GraphicsContext, deskPos: CGPoint) {
        let intensity: Double = 1.0
        let warmLight = Color(red: 1.0, green: 0.93, blue: 0.66)

        // 1. Warm isometric light pool on the wooden tabletop around the wrist rest
        let poolCenter = CGPoint(x: deskPos.x + 2, y: deskPos.y - 80)
        context.drawLayer { layer in
            layer.translateBy(x: poolCenter.x, y: poolCenter.y)
            layer.rotate(by: .degrees(26.5))
            let poolRect = CGRect(x: -44, y: -21, width: 88, height: 42)
            layer.fill(
                Path(ellipseIn: poolRect),
                with: .radialGradient(
                    Gradient(colors: [
                        warmLight.opacity(0.56 * intensity),
                        warmLight.opacity(0.26 * intensity),
                        warmLight.opacity(0.0)
                    ]),
                    center: .zero,
                    startRadius: 2,
                    endRadius: 42
                )
            )
        }

        // 2. Pronounced downward volumetric light cone from the arched LED bar to the desktop
        var beam = Path()
        beam.move(to: CGPoint(x: deskPos.x - 11, y: deskPos.y - 135))   // Lamp head left underside
        beam.addLine(to: CGPoint(x: deskPos.x + 20, y: deskPos.y - 120)) // Lamp head right underside
        beam.addLine(to: CGPoint(x: deskPos.x + 44, y: deskPos.y - 66))  // Desktop right spread
        beam.addLine(to: CGPoint(x: deskPos.x - 36, y: deskPos.y - 84))  // Desktop left spread
        beam.closeSubpath()

        context.fill(
            beam,
            with: .linearGradient(
                Gradient(colors: [
                    warmLight.opacity(0.50 * intensity),
                    warmLight.opacity(0.22 * intensity),
                    warmLight.opacity(0.0)
                ]),
                startPoint: CGPoint(x: deskPos.x + 4, y: deskPos.y - 128),
                endPoint: CGPoint(x: deskPos.x + 4, y: deskPos.y - 72)
            )
        )

        // 3. Bright warm LED filament highlight along the underside of the lamp bar
        var ledStrip = Path()
        ledStrip.move(to: CGPoint(x: deskPos.x - 10, y: deskPos.y - 135))
        ledStrip.addLine(to: CGPoint(x: deskPos.x + 19, y: deskPos.y - 121))
        context.stroke(
            ledStrip,
            with: .color(Color(red: 1.0, green: 0.99, blue: 0.88).opacity(0.95 * intensity)),
            style: StrokeStyle(lineWidth: 2.8, lineCap: .round)
        )
    }

    // MARK: - Pedicure Station (Blender 3D Holdout + Submerged Feet, Directly on Oak Floor)

    private func drawPedicureStation(context: inout GraphicsContext, slot: FloorStationSlot, elapsed: Double) {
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

        let occupant = technicians.first { $0.occupiedSeat == .pedicureChair(index: slot.index) }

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

    private func drawAquariumSingleTank(context: inout GraphicsContext, at anchor: CGPoint, elapsed: Double) {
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

        context.drawLayer { inner in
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

        context.drawLayer { glassLayer in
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
        }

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

        context.drawLayer { bezelLayer in
            bezelLayer.clip(to: bezelClip)
            drawCGImage(&bezelLayer, image: baseSprite.image, in: CGRect(origin: tankOrigin, size: scaledSize), flipX: baseSprite.flipX)
        }
    }

    private func drawAquariumLane(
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
                    context.drawLayer { layer in
                        layer.translateBy(x: pt.x, y: pt.y)
                        layer.rotate(by: .radians(tilt))
                        if sheet.flipX {
                            layer.scaleBy(x: -1, y: 1)
                        }
                        layer.draw(Image(decorative: frame, scale: 1.0), in: drawRect)
                    }
                }
            }
        }
    }

    // MARK: - Corner Spa Water Fountain (Static Sprite + Live Animated Flowing Water & Ripples)

    private func drawWaterFountain(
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

    private func drawReceptionDesk(context: inout GraphicsContext, at anchor: CGPoint) {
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

    private func drawReceptionDeskSalonName(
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

        let resolvedFontSize = max(6.0, baseFontSize * fitRatio)
        let fittedResolved = context.resolve(
            Text(trimmedName)
                .font(.system(size: resolvedFontSize, weight: .semibold, design: .serif))
                .tracking(0.2)
                .foregroundColor(inkColor)
        )
        let fittedSize = fittedResolved.measure(in: CGSize(width: 10_000, height: 10_000))
        let residualScale = min(
            1.0,
            min(
                maxTextWidth / max(1.0, fittedSize.width),
                maxTextHeight / max(1.0, fittedSize.height)
            )
        )

        context.drawLayer { layer in
            layer.translateBy(x: panelCenter.x, y: panelCenter.y)
            // Isometric vertical-plane shear: baseline aligns with the 23.85 deg bezels while vertical stems stay upright.
            layer.concatenate(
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
                layer.scaleBy(x: residualScale, y: residualScale)
            }
            layer.draw(fittedResolved, at: .zero, anchor: .center)
        }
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

    // MARK: - Natural Constant-Speed Collision-Free Isometric-Axis Roaming for Idle Technicians

    /// Free-roam simulation across the entire open salon floor (work area, fish tank, waiting area)
    /// with ambient interactions:
    /// - Mutual wave when two idle techs pass near each other
    /// - Wave at occupied waiting clients when walking past waiting chairs
    /// - Face the Freshwater Aquarium and blow an air kiss (with floating heart) when passing the tank
    /// - User tap reactions immediately take priority and freeze the tech cleanly in place
    private func computeAllIdleRoamStates(
        idleTechs: [FloorTechRenderState],
        layout: SalonFloorLayout,
        elapsed: Double,
        mutateClock: Bool = true
    ) -> [(pos: CGPoint, facing: IsometricAngle, anim: String)] {
        let nodes = layout.roamNodes
        let edges = layout.roamEdges
        guard !nodes.isEmpty, nodes.count == edges.count else {
            return idleTechs.map { (.zero, .se, $0.activeTapReactionAnim ?? "idle") }
        }

        let walkSpeedPtPerSec: CGFloat = 72.0
        var states: [(pos: CGPoint, facing: IsometricAngle, anim: String)] = []
        states.reserveCapacity(idleTechs.count)

        for (idx, tech) in idleTechs.enumerated() {
            // Initialize free-roam agent if new (spread cleanly across the salon graph)
            var agent: IdleRoamAgent
            if let existing = clockBox.roamAgentByTechId[tech.id], existing.fromNode < nodes.count, existing.toNode < nodes.count {
                agent = existing
            } else {
                let startNode = (idx * 3) % nodes.count
                let neighbors = edges[startNode]
                let nextNode = neighbors.randomElement() ?? startNode
                let startPos = nodes[startNode]
                let targetPos = nodes[nextNode]
                agent = IdleRoamAgent(
                    pos: startPos,
                    fromNode: startNode,
                    toNode: nextNode,
                    prevNode: startNode,
                    facing: isometricFacing(dx: targetPos.x - startPos.x, dy: targetPos.y - startPos.y),
                    pauseRemaining: Double(idx % 3) * 0.45,
                    lastUpdateElapsed: elapsed
                )
                if mutateClock {
                    clockBox.roamAgentByTechId[tech.id] = agent
                }
            }

            // Expire finished ambient interaction (or cancel if user tapped this technician)
            if mutateClock, let ambient = clockBox.activeAmbientByTechId[tech.id] {
                if tech.activeTapReactionAnim != nil || elapsed >= ambient.endElapsed {
                    clockBox.activeAmbientByTechId.removeValue(forKey: tech.id)
                }
            }

            // Handle user tap reaction & floating prop spawning
            if let tapAnim = tech.activeTapReactionAnim {
                if mutateClock {
                    let prevAnim = clockBox.activeReactionAnimByTechId[tech.id]
                    if prevAnim != tapAnim {
                        clockBox.activeReactionAnimByTechId[tech.id] = tapAnim
                        clockBox.reactionStartByTechId[tech.id] = elapsed
                        if tapAnim == "balloon" {
                            clockBox.floatingProps.append(
                                FloatingReactionProp(id: UUID(), kind: .balloon, origin: agent.pos, startElapsed: elapsed, duration: 3.2)
                            )
                        } else if tapAnim == "air_kiss" {
                            clockBox.floatingProps.append(
                                FloatingReactionProp(id: UUID(), kind: .heart, origin: agent.pos, startElapsed: elapsed, duration: 1.9)
                            )
                        }
                    }
                    agent.lastUpdateElapsed = elapsed
                    clockBox.roamAgentByTechId[tech.id] = agent
                }
                states.append((pos: agent.pos, facing: .se, anim: tapAnim))
                continue
            } else if mutateClock {
                clockBox.activeReactionAnimByTechId.removeValue(forKey: tech.id)
                clockBox.reactionStartByTechId.removeValue(forKey: tech.id)
            }

            // Active ambient interaction (wave at tech/client, or air-kiss at aquarium)
            if let ambient = clockBox.activeAmbientByTechId[tech.id] {
                if mutateClock {
                    agent.lastUpdateElapsed = elapsed
                    clockBox.roamAgentByTechId[tech.id] = agent
                }
                states.append((pos: agent.pos, facing: ambient.facing, anim: ambient.anim))
                continue
            }

            // Free-roam step along open salon graph
            var anim = "idle"
            if mutateClock {
                let dt = min(0.1, max(0.0, elapsed - agent.lastUpdateElapsed))
                agent.lastUpdateElapsed = elapsed
                if agent.pauseRemaining > 0 {
                    agent.pauseRemaining = max(0, agent.pauseRemaining - dt)
                    anim = "idle"
                } else {
                    let target = nodes[agent.toNode]
                    let dx = target.x - agent.pos.x
                    let dy = target.y - agent.pos.y
                    let dist = hypot(dx, dy)
                    let step = walkSpeedPtPerSec * CGFloat(dt)
                    if dist <= max(1.0, step) {
                        agent.pos = target
                        let arrived = agent.toNode
                        let prev = agent.fromNode
                        agent.prevNode = prev
                        agent.fromNode = arrived
                        let neighbors = edges[arrived]
                        let forwardOptions = neighbors.filter { $0 != prev }
                        agent.toNode = (forwardOptions.isEmpty ? neighbors : forwardOptions).randomElement() ?? arrived
                        // Pause naturally at ~45% of stops so roaming feels organic and unhurried
                        agent.pauseRemaining = Double.random(in: 0...1) < 0.45 ? Double.random(in: 0.9...2.6) : 0.0
                        anim = agent.pauseRemaining > 0 ? "idle" : "walk"
                    } else {
                        agent.pos.x += (dx / dist) * step
                        agent.pos.y += (dy / dist) * step
                        agent.facing = isometricFacing(dx: dx, dy: dy)
                        anim = "walk"
                    }
                }
                clockBox.roamAgentByTechId[tech.id] = agent
            } else {
                anim = agent.pauseRemaining > 0 ? "idle" : "walk"
            }

            states.append((pos: agent.pos, facing: agent.facing, anim: anim))
        }

        // Ambient Live-Mode Interactions
        if mutateClock && renderMode == .live {
            // 1. Mutual wave when two idle techs pass near each other
            let techGreetRadius: CGFloat = 115.0
            for i in 0..<states.count {
                let idI = idleTechs[i].id
                guard idleTechs[i].activeTapReactionAnim == nil,
                      clockBox.activeAmbientByTechId[idI] == nil else { continue }
                for j in (i + 1)..<states.count {
                    let idJ = idleTechs[j].id
                    guard idleTechs[j].activeTapReactionAnim == nil,
                          clockBox.activeAmbientByTechId[idJ] == nil else { continue }
                    let pairKey = idI < idJ ? "tech:\(idI)|\(idJ)" : "tech:\(idJ)|\(idI)"
                    if elapsed < (clockBox.greetingCooldownByKey[pairKey] ?? 0) { continue }

                    let dx = states[j].pos.x - states[i].pos.x
                    let dy = states[j].pos.y - states[i].pos.y
                    if hypot(dx, dy) <= techGreetRadius {
                        clockBox.greetingCooldownByKey[pairKey] = elapsed + 22.0
                        guard Int.random(in: 0..<10) == 0 else { continue }
                        let facingI = isometricFacing(dx: dx, dy: dy)
                        let facingJ = isometricFacing(dx: -dx, dy: -dy)
                        clockBox.activeAmbientByTechId[idI] = ActiveAmbientInteraction(endElapsed: elapsed + 1.85, facing: facingI, anim: "wave")
                        clockBox.activeAmbientByTechId[idJ] = ActiveAmbientInteraction(endElapsed: elapsed + 1.85, facing: facingJ, anim: "wave")
                        states[i] = (pos: states[i].pos, facing: facingI, anim: "wave")
                        states[j] = (pos: states[j].pos, facing: facingJ, anim: "wave")
                        break
                    }
                }
            }

            // 2. Wave at occupied waiting clients when passing the waiting chairs
            let clientGreetRadius: CGFloat = 140.0
            let occupiedWaitingCount = min(waitingClientPresetIds.count, layout.waitingChairs.count)
            if occupiedWaitingCount > 0 {
                for i in 0..<states.count {
                    let techId = idleTechs[i].id
                    guard idleTechs[i].activeTapReactionAnim == nil,
                          clockBox.activeAmbientByTechId[techId] == nil else { continue }
                    for chairIdx in 0..<occupiedWaitingCount {
                        let key = "client:\(techId)|\(chairIdx)"
                        if elapsed < (clockBox.greetingCooldownByKey[key] ?? 0) { continue }
                        let chairPos = layout.waitingChairs[chairIdx].anchorPos
                        let dx = chairPos.x - states[i].pos.x
                        let dy = chairPos.y - states[i].pos.y
                        if hypot(dx, dy) <= clientGreetRadius {
                            clockBox.greetingCooldownByKey[key] = elapsed + 25.0
                            guard Int.random(in: 0..<10) == 0 else { continue }
                            let facing = isometricFacing(dx: dx, dy: dy)
                            clockBox.activeAmbientByTechId[techId] = ActiveAmbientInteraction(endElapsed: elapsed + 1.75, facing: facing, anim: "wave")
                            states[i] = (pos: states[i].pos, facing: facing, anim: "wave")
                            break
                        }
                    }
                }
            }

            // 3. Face the Freshwater Aquarium and blow an air kiss (+ floating heart) when passing by the fish tank
            let aquariumTarget = CGPoint(x: layout.aquariumAnchor.x + 24, y: layout.aquariumAnchor.y - 45)
            let aquariumRadius: CGFloat = 165.0
            for i in 0..<states.count {
                let techId = idleTechs[i].id
                guard idleTechs[i].activeTapReactionAnim == nil,
                      clockBox.activeAmbientByTechId[techId] == nil else { continue }
                let key = "aquarium:\(techId)"
                if elapsed < (clockBox.greetingCooldownByKey[key] ?? 0) { continue }
                let dx = aquariumTarget.x - states[i].pos.x
                let dy = aquariumTarget.y - states[i].pos.y
                if hypot(dx, dy) <= aquariumRadius {
                    clockBox.greetingCooldownByKey[key] = elapsed + 32.0
                    guard Int.random(in: 0..<10) == 0 else { continue }
                    let facing = isometricFacing(dx: dx, dy: dy)
                    clockBox.activeAmbientByTechId[techId] = ActiveAmbientInteraction(endElapsed: elapsed + 1.95, facing: facing, anim: "air_kiss")
                    clockBox.floatingProps.append(
                        FloatingReactionProp(id: UUID(), kind: .heart, origin: states[i].pos, startElapsed: elapsed, duration: 1.9)
                    )
                    states[i] = (pos: states[i].pos, facing: facing, anim: "air_kiss")
                }
            }
        }

        // Pairwise personal-space separation fallback (prevents ghost-overlap while keeping reacting/greeting techs planted)
        let minSpacing: CGFloat = 58.0
        for _ in 0..<2 {
            for i in 0..<states.count {
                for j in (i + 1)..<states.count {
                    let dx = states[j].pos.x - states[i].pos.x
                    let dy = states[j].pos.y - states[i].pos.y
                    let dist = hypot(dx, dy)
                    if dist < minSpacing {
                        let iPlanted = idleTechs[i].activeTapReactionAnim != nil || clockBox.activeAmbientByTechId[idleTechs[i].id] != nil
                        let jPlanted = idleTechs[j].activeTapReactionAnim != nil || clockBox.activeAmbientByTechId[idleTechs[j].id] != nil
                        if iPlanted && jPlanted { continue }
                        let nx: CGFloat = dist > 0.001 ? dx / dist : 0.894
                        let ny: CGFloat = dist > 0.001 ? dy / dist : 0.447
                        if iPlanted {
                            let push = minSpacing - dist
                            states[j].pos.x += nx * push
                            states[j].pos.y += ny * push
                        } else if jPlanted {
                            let push = minSpacing - dist
                            states[i].pos.x -= nx * push
                            states[i].pos.y -= ny * push
                        } else {
                            let push = (minSpacing - dist) * 0.5
                            states[i].pos.x -= nx * push
                            states[i].pos.y -= ny * push
                            states[j].pos.x += nx * push
                            states[j].pos.y += ny * push
                        }
                    }
                }
            }
        }
        return states
    }

    // MARK: - Floating Tap-Reaction Props (Balloon & Air-Kiss Heart)

    private func drawFloatingReactionProps(context: inout GraphicsContext, elapsed: Double) {
        clockBox.floatingProps.removeAll { elapsed - $0.startElapsed > $0.duration || elapsed < $0.startElapsed - 0.1 }
        guard !clockBox.floatingProps.isEmpty else { return }

        let outlineColor = Color(red: 74 / 255, green: 53 / 255, blue: 40 / 255) // #4A3528

        for prop in clockBox.floatingProps {
            let age = max(0, elapsed - prop.startElapsed)
            switch prop.kind {
            case .balloon:
                let releaseDelay = 0.22
                guard age >= releaseDelay else { continue }
                let t = min(1.0, (age - releaseDelay) / max(0.1, prop.duration - releaseDelay))
                let riseEase = pow(t, 1.25)
                let sway = CGFloat(sin((age - releaseDelay) * 3.4) * 14.0 * (0.35 + 0.65 * t))
                let cx = prop.origin.x + 14 + sway
                let cy = prop.origin.y - 88 - CGFloat(riseEase * 440.0)
                let scale = CGFloat(min(1.0, 0.45 + (age - releaseDelay) * 2.2))
                let fadeOut = t > 0.78 ? max(0.0, 1.0 - (t - 0.78) / 0.22) : 1.0

                context.drawLayer { layer in
                    layer.opacity = fadeOut
                    // Gentle wavy string trailing below the knot
                    var stringPath = Path()
                    let knotY = cy + 19 * scale
                    stringPath.move(to: CGPoint(x: cx, y: knotY))
                    let waveX = CGFloat(sin(age * 6.5) * 4.5) * scale
                    stringPath.addCurve(
                        to: CGPoint(x: cx - waveX * 0.6, y: knotY + 30 * scale),
                        control1: CGPoint(x: cx + waveX, y: knotY + 10 * scale),
                        control2: CGPoint(x: cx - waveX, y: knotY + 20 * scale)
                    )
                    layer.stroke(stringPath, with: .color(outlineColor.opacity(0.75)), lineWidth: 1.4)

                    // Balloon knot triangle
                    var knot = Path()
                    knot.move(to: CGPoint(x: cx, y: cy + 15 * scale))
                    knot.addLine(to: CGPoint(x: cx - 3.5 * scale, y: cy + 20 * scale))
                    knot.addLine(to: CGPoint(x: cx + 3.5 * scale, y: cy + 20 * scale))
                    knot.closeSubpath()
                    let balloonFill = Color(red: 242 / 255, green: 139 / 255, blue: 130 / 255) // warm coral-pink
                    layer.fill(knot, with: .color(balloonFill))
                    layer.stroke(knot, with: .color(outlineColor), lineWidth: 1.3)

                    // Plump cel-shaded balloon oval
                    let bw = 28 * scale
                    let bh = 33 * scale
                    let bodyRect = CGRect(x: cx - bw / 2, y: cy - bh / 2, width: bw, height: bh)
                    let bodyPath = Path(ellipseIn: bodyRect)
                    layer.fill(bodyPath, with: .color(balloonFill))

                    // Soft specular shine on top-left
                    let shineRect = CGRect(
                        x: cx - bw * 0.28,
                        y: cy - bh * 0.30,
                        width: bw * 0.22,
                        height: bh * 0.28
                    )
                    layer.fill(Path(ellipseIn: shineRect), with: .color(Color.white.opacity(0.55)))
                    layer.stroke(bodyPath, with: .color(outlineColor), lineWidth: 1.6)
                }

            case .heart:
                let releaseDelay = 0.20
                guard age >= releaseDelay else { continue }
                let t = min(1.0, (age - releaseDelay) / max(0.1, prop.duration - releaseDelay))
                let fadeIn = min(1.0, t / 0.16)
                let fadeOut = t > 0.45 ? max(0.0, 1.0 - (t - 0.45) / 0.55) : 1.0
                let opacity = fadeIn * fadeOut

                let sway = CGFloat(sin((age - releaseDelay) * 4.5) * 8.0)
                let cx = prop.origin.x + 12 + CGFloat(t * 24.0) + sway
                let cy = prop.origin.y - 78 - CGFloat(pow(t, 0.85) * 105.0)
                let scale = CGFloat(0.50 + 0.65 * min(1.0, t * 1.4))

                let heartColor = Color(red: 232 / 255, green: 102 / 255, blue: 118 / 255) // rosy coral

                context.drawLayer { layer in
                    layer.opacity = opacity
                    let mainHeart = heartPath(center: CGPoint(x: cx, y: cy), size: 18 * scale)
                    layer.fill(mainHeart, with: .color(heartColor))
                    layer.stroke(mainHeart, with: .color(outlineColor), lineWidth: 1.4)

                    // Tiny companion heart trailing slightly behind
                    if t > 0.12 {
                        let subT = max(0.0, t - 0.12)
                        let subCenter = CGPoint(
                            x: prop.origin.x + 6 + CGFloat(subT * 14.0) - sway * 0.6,
                            y: prop.origin.y - 68 - CGFloat(pow(subT, 0.85) * 78.0)
                        )
                        let subHeart = heartPath(center: subCenter, size: 10 * scale)
                        layer.fill(subHeart, with: .color(Color(red: 247 / 255, green: 158 / 255, blue: 168 / 255)))
                        layer.stroke(subHeart, with: .color(outlineColor.opacity(0.85)), lineWidth: 1.1)
                    }
                }
            }
        }
    }

    private func heartPath(center: CGPoint, size: CGFloat) -> Path {
        let w = size
        let h = size * 0.92
        let topY = center.y - h * 0.18
        var path = Path()
        path.move(to: CGPoint(x: center.x, y: center.y + h * 0.48))
        path.addCurve(
            to: CGPoint(x: center.x - w * 0.50, y: topY),
            control1: CGPoint(x: center.x - w * 0.12, y: center.y + h * 0.28),
            control2: CGPoint(x: center.x - w * 0.50, y: center.y + h * 0.12)
        )
        path.addCurve(
            to: CGPoint(x: center.x, y: center.y - h * 0.20),
            control1: CGPoint(x: center.x - w * 0.50, y: center.y - h * 0.52),
            control2: CGPoint(x: center.x - w * 0.08, y: center.y - h * 0.52)
        )
        path.addCurve(
            to: CGPoint(x: center.x + w * 0.50, y: topY),
            control1: CGPoint(x: center.x + w * 0.08, y: center.y - h * 0.52),
            control2: CGPoint(x: center.x + w * 0.50, y: center.y - h * 0.52)
        )
        path.addCurve(
            to: CGPoint(x: center.x, y: center.y + h * 0.48),
            control1: CGPoint(x: center.x + w * 0.50, y: center.y + h * 0.12),
            control2: CGPoint(x: center.x + w * 0.12, y: center.y + h * 0.28)
        )
        path.closeSubpath()
        return path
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
        elapsed: Double,
        loop: Bool = true
    ) {
        // Ground shadow ellipse (#3D2B1F at 15% opacity)
        let shadowRect = CGRect(x: pos.x - 18, y: pos.y - 6, width: 36, height: 12)
        context.fill(
            Path(ellipseIn: shadowRect),
            with: .color(Color(red: 61 / 255, green: 43 / 255, blue: 31 / 255).opacity(0.15))
        )
        drawTechSprite(&context, presetId: tech.presetId, anim: anim, angle: facing, at: pos, elapsed: elapsed, loop: loop)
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
        elapsed: Double,
        loop: Bool = true
    ) {
        guard let sheet = characterCache?.techSheet(presetId: presetId, anim: anim, angle: angle) else { return }
        let playbackFPS: Double = (anim == "walk") ? 5.5 : Double(sheet.fps)
        let rawIdx = max(0, Int(elapsed * playbackFPS))
        let frameCount = max(1, sheet.frameCount)
        let frameIdx = loop ? (rawIdx % frameCount) : min(rawIdx, frameCount - 1)
        guard let frame = sheet.croppedFrame(at: frameIdx) else { return }
        let renderImage: CGImage
        if uniformMode == .salonUniform {
            let key = "\(presetId)_\(anim)_\(angle.rawValue)_\(frameIdx)_\(uniformColorHex)"
            renderImage = UniformTintProcessor.tintedClothingImage(
                from: frame,
                uniformHex: uniformColorHex,
                cacheKey: key
            ) ?? frame
        } else {
            renderImage = frame
        }
        let origin = CGPoint(x: anchor.x - sheet.pivotPt.x, y: anchor.y - sheet.pivotPt.y)
        let rect = CGRect(origin: origin, size: sheet.frameSizePt)
        drawCGImage(&context, image: renderImage, in: rect, flipX: sheet.flipX)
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
    var onSingleTap: (CGPoint) -> Void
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
            if gesture.state == .ended, let view = gesture.view {
                parent.onSingleTap(gesture.location(in: view))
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

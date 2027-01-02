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

    public init(
        id: String,
        presetId: String,
        queueState: TechnicianQueueState,
        occupiedSeat: OccupiedSeat? = nil,
        activeClientPresetId: String? = nil,
        isHappyMoment: Bool = false,
        activeTapReactionAnim: String? = nil
    ) {
        self.id = id
        self.presetId = presetId
        self.queueState = queueState
        self.occupiedSeat = occupiedSeat
        self.activeClientPresetId = activeClientPresetId
        self.isHappyMoment = isHappyMoment
        self.activeTapReactionAnim = activeTapReactionAnim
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

    enum FloatingReactionPropKind {
        case balloon
        case heart
    }

    struct FloatingReactionProp {
        let id: UUID
        let kind: FloatingReactionPropKind
        let origin: CGPoint
        let facing: IsometricAngle
        let startElapsed: Double
        let duration: Double
    }

    struct IdleRoamAgent {
        var pos: CGPoint
        var fromNode: Int
        var toNode: Int
        var prevNode: Int
        var facing: IsometricAngle
        var pauseRemaining: Double
        var lastUpdateElapsed: Double
    }

    struct ActiveAmbientInteraction {
        let startElapsed: Double
        let endElapsed: Double
        let facing: IsometricAngle
        let anim: String
    }

    struct StaticRoomShellKey: Equatable {
        let roomTilesW: Int
        let roomTilesH: Int
        let floorTileStyle: FloorTileStyle
        let wallSlatStyle: WallSlatStyle
        let seasonalTheme: SeasonalFloorTheme
        let isShopClosed: Bool
        let hasFurnitureStore: Bool
    }

    struct ReceptionSignLayoutCache {
        let key: String
        let fontSize: CGFloat
        let residualScale: CGFloat
    }

    final class FloorClockBox: ObservableObject {
        var lastElapsed: Double = Date().timeIntervalSinceReferenceDate
        var lastLayoutKey: String?
        var roamAgentByTechId: [String: IdleRoamAgent] = [:]
        var reactionStartByTechId: [String: Double] = [:]
        var activeReactionAnimByTechId: [String: String] = [:]
        var activeAmbientByTechId: [String: ActiveAmbientInteraction] = [:]
        var greetingCooldownByKey: [String: Double] = [:]
        var floatingProps: [FloatingReactionProp] = []
        var wasShopClosed: Bool = false
        var lightFlickerStartElapsed: Double?

        var cachedRoomShellKey: StaticRoomShellKey?
        var cachedRoomShellImage: CGImage?
        var cachedRoomShellBounds: CGRect = .zero
        var cachedSignLayout: ReceptionSignLayoutCache?

        private var memoryWarningObserver: NSObjectProtocol?

        init() {
            memoryWarningObserver = NotificationCenter.default.addObserver(
                forName: UIApplication.didReceiveMemoryWarningNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.clearBakedShell()
            }
        }

        deinit {
            if let memoryWarningObserver {
                NotificationCenter.default.removeObserver(memoryWarningObserver)
            }
        }

        func clearBakedShell() {
            cachedRoomShellKey = nil
            cachedRoomShellImage = nil
            cachedRoomShellBounds = .zero
        }
    }

    static let lightFlickerDuration: Double = 1.65
    static let lightFlickerLeadIn: Double = 0.18
    static let srgbColorSpace = CGColorSpaceCreateDeviceRGB()

    @ObservedObject var themeManager = FairQThemeManager.shared
    @EnvironmentObject var localization: LocalizationManager
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @Environment(\.scenePhase) var scenePhase
    @State var userScale: CGFloat = 1.0
    @State var userOffset: CGSize = .zero
    @State var isAutoIdlePaused: Bool = false
    @State var autoIdleTask: Task<Void, Never>?
    @State var toastTask: Task<Void, Never>?
    @State var floorToastMessage: String?
    @StateObject var clockBox = FloorClockBox()
    @State var turnedOffSconceIds: Set<String> = []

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

    var isLiveAnimationActive: Bool {
        renderMode == .live && !isObscured && scenePhase == .active && !isAutoIdlePaused
    }

    public var body: some View {
        let _ = themeManager.currentTheme
        let layout = SalonFloorLayout.build(activeTechnicianCount: activeTechnicianCount)

        GeometryReader { geo in
            let smartFit = layout.cameraFit(for: geo.size, framing: cameraFraming)
            let effectiveScale = smartFit.scale * userScale
            let effectiveOffset = CGPoint(
                x: smartFit.offset.x + userOffset.width,
                y: smartFit.offset.y + userOffset.height
            )

            TimelineView(.animation(minimumInterval: 1.0 / Self.maxLiveFPS, paused: !isLiveAnimationActive)) { timeline in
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
                        // Static / paused mode (0 fps): freeze all characters & fish in their exact current positions
                        elapsed = clockBox.lastElapsed
                    }

                    var sceneContext = context
                    sceneContext.translateBy(x: effectiveOffset.x, y: effectiveOffset.y)
                    sceneContext.scaleBy(x: effectiveScale, y: effectiveScale)

                    // 1. Baked Static Isometric Room Shell (Floor Tiles, 3D Slab, Walls, Static Fixtures, Rug, Fall Leaves, Winter Snowflakes)
                    if let bakedShell = ensureStaticRoomShell(layout: layout) {
                        sceneContext.draw(Image(decorative: bakedShell.image, scale: 1.0), in: bakedShell.bounds)
                    }

                    // 2. Dynamic Wall Sconces & Warm-Up Flicker / Toggle Glows
                    drawDynamicWallSconces(context: &sceneContext, layout: layout, elapsed: elapsed)

                    // 3. Depth-sorted (Painter's Algorithm) Floor Entities (incl. Halloween pumpkins)
                    drawDepthSortedFloorEntities(context: &sceneContext, layout: layout, elapsed: elapsed)

                    // 4. Gentle downward-angled sunlight rays streaming from the left-wall sunlit windows
                    if !isShopClosed {
                        drawWindowSunlightRays(context: &sceneContext, layout: layout)
                    }

                    let closedOverlayFactor = closedShopOverlayFactor(elapsed: elapsed, layout: layout)
                    if closedOverlayFactor > 0.005 {
                        drawClosedShopOverlay(context: &context, size: size, factor: closedOverlayFactor)
                    }
                }
            }
            .onAppear {
                clockBox.wasShopClosed = isShopClosed
                resetAutoIdleTimer()
            }
            .onDisappear {
                autoIdleTask?.cancel()
                autoIdleTask = nil
                toastTask?.cancel()
                toastTask = nil
                clockBox.lightFlickerStartElapsed = nil
                clockBox.clearBakedShell()
            }
            .onChange(of: renderMode) { newMode in
                if newMode != .live {
                    clockBox.lightFlickerStartElapsed = nil
                }
                resetAutoIdleTimer()
            }
            .onChange(of: isObscured) { newObscured in
                if newObscured {
                    clockBox.lightFlickerStartElapsed = nil
                }
                resetAutoIdleTimer()
            }
            .onChange(of: scenePhase) { newPhase in
                if newPhase != .active {
                    clockBox.lightFlickerStartElapsed = nil
                    autoIdleTask?.cancel()
                    autoIdleTask = nil
                } else {
                    resetAutoIdleTimer()
                }
            }
            .onChange(of: isShopClosed) { newClosed in
                if clockBox.wasShopClosed && !newClosed {
                    turnedOffSconceIds.removeAll()
                    if !reduceMotion && renderMode == .live && !isObscured && scenePhase == .active {
                        let now = Date().timeIntervalSinceReferenceDate
                        clockBox.lightFlickerStartElapsed = now
                        resetAutoIdleTimer()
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
                            resetAutoIdleTimer()
                            let proposed = CGSize(
                                width: userOffset.width + delta.width,
                                height: userOffset.height + delta.height
                            )
                            userOffset = clampedUserOffset(
                                proposed,
                                smartFit: smartFit,
                                scale: effectiveScale,
                                roomBounds: layout.roomBounds,
                                viewportSize: geo.size
                            )
                        },
                        onPinchDelta: { scaleDelta, anchor in
                            resetAutoIdleTimer()
                            let oldScale = userScale
                            let newScale = min(max(oldScale * scaleDelta, 0.4), 7.0)
                            let ratio = newScale / oldScale
                            let oldEffX = smartFit.offset.x + userOffset.width
                            let oldEffY = smartFit.offset.y + userOffset.height
                            let newEffX = anchor.x - (anchor.x - oldEffX) * ratio
                            let newEffY = anchor.y - (anchor.y - oldEffY) * ratio
                            userScale = newScale
                            let nextEffectiveScale = smartFit.scale * newScale
                            let proposed = CGSize(
                                width: newEffX - smartFit.offset.x,
                                height: newEffY - smartFit.offset.y
                            )
                            userOffset = clampedUserOffset(
                                proposed,
                                smartFit: smartFit,
                                scale: nextEffectiveScale,
                                roomBounds: layout.roomBounds,
                                viewportSize: geo.size
                            )
                        },
                        onSingleTap: { tapPoint in
                            resetAutoIdleTimer()
                            handleCanvasTap(
                                at: tapPoint,
                                layout: layout,
                                effectiveScale: effectiveScale,
                                effectiveOffset: effectiveOffset
                            )
                        },
                        onDoubleTap: {
                            resetAutoIdleTimer()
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
                        .foregroundColor(FairQTheme.espresso)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(FairQTheme.cardSurface.opacity(0.95))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(FairQTheme.borderWarm, lineWidth: 1))
                        .padding(.top, 8)
                        .allowsHitTesting(false)
                }
            }
        }
    }

    func resetAutoIdleTimer() {
        if isAutoIdlePaused {
            isAutoIdlePaused = false
        }
        autoIdleTask?.cancel()
        guard renderMode == .live, !isObscured, scenePhase == .active else {
            autoIdleTask = nil
            return
        }
        let delayNs = UInt64(Self.autoIdlePowerSaverSeconds * 1_000_000_000)
        autoIdleTask = Task { @MainActor in
            do {
                try await Task.sleep(nanoseconds: delayNs)
            } catch {
                // Expected cancellation when user interacts or view disappears.
                return
            }
            if !Task.isCancelled {
                isAutoIdlePaused = true
            }
        }
    }

    func clampedUserOffset(
        _ proposed: CGSize,
        smartFit: FloorCameraFit,
        scale: CGFloat,
        roomBounds: CGRect,
        viewportSize: CGSize
    ) -> CGSize {
        guard viewportSize.width > 0, viewportSize.height > 0, scale > 0 else { return proposed }
        let minVisibleMargin = min(120.0, min(viewportSize.width, viewportSize.height) * 0.35)
        let minEffX = minVisibleMargin - roomBounds.maxX * scale
        let maxEffX = (viewportSize.width - minVisibleMargin) - roomBounds.minX * scale
        let minEffY = minVisibleMargin - roomBounds.maxY * scale
        let maxEffY = (viewportSize.height - minVisibleMargin) - roomBounds.minY * scale

        let rawEffX = smartFit.offset.x + proposed.width
        let rawEffY = smartFit.offset.y + proposed.height
        let clampedEffX = minEffX <= maxEffX ? min(max(rawEffX, minEffX), maxEffX) : rawEffX
        let clampedEffY = minEffY <= maxEffY ? min(max(rawEffY, minEffY), maxEffY) : rawEffY
        return CGSize(
            width: clampedEffX - smartFit.offset.x,
            height: clampedEffY - smartFit.offset.y
        )
    }

    func handleCanvasTap(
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

        // 2. Hit-test Freshwater Aquarium (1.2x scale — disabled while shop is closed & fish are sleeping)
        if !isShopClosed {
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
    }

    func showFloorToast(_ message: String) {
        floorToastMessage = message
        toastTask?.cancel()
        toastTask = Task { @MainActor in
            do {
                try await Task.sleep(nanoseconds: 2_000_000_000)
            } catch {
                // Expected cancellation when superseded by another toast or view disappears.
                return
            }
            if !Task.isCancelled, floorToastMessage == message {
                floorToastMessage = nil
            }
        }
    }

    func wallPoint(tx: CGFloat, ty: CGFloat, liftY: CGFloat) -> CGPoint {
        let base = SalonFloorLayout.isoToScreen(tx: tx, ty: ty)
        return CGPoint(x: base.x, y: base.y - liftY)
    }

    /// Renders a gentle downward warm wall-wash glow beneath each wall sconce lamp.

    // MARK: - Sprite Drawing Primitives

    func drawFurniture(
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
        drawCGImage(&context, image: sprite.image, in: rect, flipX: sprite.flipX, flipPivotX: anchor.x)
    }

    func drawTechSprite(
        _ context: inout GraphicsContext,
        presetId: String,
        anim: String,
        angle: IsometricAngle,
        at anchor: CGPoint,
        elapsed: Double,
        loop: Bool = true
    ) {
        guard let sheet = characterCache?.techSheet(presetId: presetId, anim: anim, angle: angle) else { return }
        let playbackFPS: Double = (anim == "walk") ? SalonFloorLayout.walkPlaybackFPS : Double(sheet.fps)
        let rawIdx = max(0, Int(elapsed * playbackFPS))
        let frameCount = max(1, sheet.frameCount)
        let frameIdx = loop ? (rawIdx % frameCount) : min(rawIdx, frameCount - 1)
        guard let frame = sheet.croppedFrame(at: frameIdx) else { return }
        let renderImage: CGImage
        if uniformMode == .salonUniform {
            let canonicalAngle = angle.canonicalMirrorMapping.canonical.rawValue
            let key = "\(presetId)_\(anim)_\(canonicalAngle)_\(frameIdx)"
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
        drawCGImage(&context, image: renderImage, in: rect, flipX: sheet.flipX, flipPivotX: anchor.x)
    }

    func drawClientSprite(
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
        drawCGImage(&context, image: frame, in: rect, flipX: sheet.flipX, flipPivotX: anchor.x)
    }

    func drawCGImage(
        _ context: inout GraphicsContext,
        image: CGImage,
        in rect: CGRect,
        flipX: Bool,
        flipPivotX: CGFloat? = nil
    ) {
        let swiftUIImage = Image(decorative: image, scale: 1.0)
        if flipX {
            let pivotX = flipPivotX ?? rect.midX
            var local = context
            local.translateBy(x: pivotX, y: 0)
            local.scaleBy(x: -1, y: 1)
            local.translateBy(x: -pivotX, y: 0)
            local.draw(swiftUIImage, in: rect)
        } else {
            context.draw(swiftUIImage, in: rect)
        }
    }
}

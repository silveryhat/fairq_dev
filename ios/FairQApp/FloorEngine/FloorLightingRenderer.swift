import SwiftUI

extension SalonFloorView {
    func drawDynamicWallSconces(context: inout GraphicsContext, layout: SalonFloorLayout, elapsed: Double) {
        let sconceId: String
        switch seasonalTheme {
        case .newYear:
            sconceId = "wall_sconce_firework"
        case .lunarNewYear:
            sconceId = "wall_lantern_lunar"
        case .summer, .fall, .halloween, .winter, .none:
            sconceId = "wall_sconce_classic"
        }

        for sconce in wallSconceSpecs(layout: layout) {
            let intensity = wallLightIntensity(for: sconce.id, elapsed: elapsed)
            if intensity > 0.01 {
                drawWallLampGlow(context: &context, at: sconce.anchor, angle: sconce.angle, intensity: intensity)
            }
            drawFurniture(&context, id: sconceId, angle: sconce.angle, at: sconce.anchor)
        }
    }

    func wallSconceSpecs(layout: SalonFloorLayout) -> [(id: String, anchor: CGPoint, angle: IsometricAngle)] {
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

    func wallLightStagger(for sconceId: String) -> Double {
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
    func wallLightIntensity(for sconceId: String, elapsed: Double) -> Double {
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

    func closedShopOverlayFactor(elapsed: Double, layout: SalonFloorLayout) -> Double {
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

    func drawClosedShopOverlay(context: inout GraphicsContext, size: CGSize, factor: Double) {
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

    func drawWallLampGlow(context: inout GraphicsContext, at anchor: CGPoint, angle: IsometricAngle, intensity: Double = 1.0) {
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

    /// Renders a depth-sorted cozy miniature jack-o'-lantern pumpkin for the Halloween seasonal theme.

    func drawWindowSunlightRays(context: inout GraphicsContext, layout: SalonFloorLayout) {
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

    /// Renders a warm downward LED beam and desktop light pool beneath the arched lamp on `nail_desk_unit` (SW) when occupied.
    func drawNailDeskLampGlow(context: inout GraphicsContext, deskPos: CGPoint) {
        let intensity: Double = 1.0
        let warmLight = Color(red: 1.0, green: 0.93, blue: 0.66)

        // 1. Warm isometric light pool on the wooden tabletop around the wrist rest
        let poolCenter = CGPoint(x: deskPos.x + 2, y: deskPos.y - 80)
        var poolContext = context
        poolContext.translateBy(x: poolCenter.x, y: poolCenter.y)
        poolContext.rotate(by: .degrees(26.5))
        let poolRect = CGRect(x: -44, y: -21, width: 88, height: 42)
        poolContext.fill(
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
}

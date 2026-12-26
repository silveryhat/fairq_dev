import SwiftUI
import UIKit

extension SalonFloorView {
    // MARK: - Baked Static Isometric Room Shell (Floor Tiles, 3D Slab Edge, Back Walls, Static Fixtures, Rug, Seasonal Wall/Floor)

    func ensureStaticRoomShell(layout: SalonFloorLayout) -> (image: CGImage, bounds: CGRect)? {
        let key = StaticRoomShellKey(
            roomTilesW: layout.roomTilesW,
            roomTilesH: layout.roomTilesH,
            floorTileStyle: floorTileStyle,
            wallSlatStyle: wallSlatStyle,
            seasonalTheme: seasonalTheme,
            isShopClosed: isShopClosed,
            hasFurnitureStore: furnitureStore != nil
        )
        if clockBox.cachedRoomShellKey == key,
           let cached = clockBox.cachedRoomShellImage {
            return (cached, clockBox.cachedRoomShellBounds)
        }
        guard let baked = bakeStaticRoomShell(layout: layout) else { return nil }
        clockBox.cachedRoomShellKey = key
        clockBox.cachedRoomShellImage = baked.image
        clockBox.cachedRoomShellBounds = baked.bounds
        return baked
    }

    static func uiRGB(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> UIColor {
        UIColor(red: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a)
    }

    static func cgPolygonPath(_ points: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        guard let first = points.first else { return path }
        path.move(to: first)
        for pt in points.dropFirst() {
            path.addLine(to: pt)
        }
        path.closeSubpath()
        return path
    }

    static func fillCGPath(_ cg: CGContext, _ path: CGPath, color: UIColor) {
        cg.setFillColor(color.cgColor)
        cg.addPath(path)
        cg.fillPath()
    }

    static func strokeCGPath(
        _ cg: CGContext,
        _ path: CGPath,
        color: UIColor,
        lineWidth: CGFloat,
        lineCap: CGLineCap = .butt
    ) {
        cg.setStrokeColor(color.cgColor)
        cg.setLineWidth(lineWidth)
        cg.setLineCap(lineCap)
        cg.addPath(path)
        cg.strokePath()
    }

    static func fillCGLinearGradient(
        _ cg: CGContext,
        path: CGPath,
        colors: [UIColor],
        start: CGPoint,
        end: CGPoint
    ) {
        cg.saveGState()
        cg.addPath(path)
        cg.clip()
        let cgColors = colors.map(\.cgColor) as CFArray
        if let gradient = CGGradient(colorsSpace: Self.srgbColorSpace, colors: cgColors, locations: nil) {
            cg.drawLinearGradient(
                gradient,
                start: start,
                end: end,
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }
        cg.restoreGState()
    }

    func drawCGFurniture(
        _ cg: CGContext,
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
        if sprite.flipX {
            cg.saveGState()
            cg.translateBy(x: anchor.x, y: 0)
            cg.scaleBy(x: -1, y: 1)
            cg.translateBy(x: -anchor.x, y: 0)
            UIImage(cgImage: sprite.image).draw(in: rect)
            cg.restoreGState()
        } else {
            UIImage(cgImage: sprite.image).draw(in: rect)
        }
    }

    func bakeStaticRoomShell(layout: SalonFloorLayout) -> (image: CGImage, bounds: CGRect)? {
        let bakeBounds = layout.roomBounds.insetBy(dx: -48, dy: -48)
        guard bakeBounds.width > 1, bakeBounds.height > 1 else { return nil }
        let maxDim = max(bakeBounds.width, bakeBounds.height)
        let renderScale = max(0.75, min(2.0, 2048.0 / max(1.0, maxDim)))

        let format = UIGraphicsImageRendererFormat()
        format.scale = renderScale
        format.opaque = false

        let renderer = UIGraphicsImageRenderer(size: bakeBounds.size, format: format)
        let rendered = renderer.image { rendererCtx in
            let cg = rendererCtx.cgContext
            cg.translateBy(x: -bakeBounds.origin.x, y: -bakeBounds.origin.y)
            cg.setAllowsAntialiasing(true)
            cg.setShouldAntialias(true)
            cg.interpolationQuality = .high

            let outlineColor = Self.uiRGB(74, 53, 40) // #4A3528
            let wallCream = Self.uiRGB(249, 242, 229)
            let wallCapCream = Self.uiRGB(240, 230, 214)
            let (floorBaseColor, slabFrontLeft, slabFrontRight): (UIColor, UIColor, UIColor)
            switch floorTileStyle {
            case .oakPlank:
                floorBaseColor = Self.uiRGB(223, 192, 151)
                slabFrontLeft = Self.uiRGB(196, 154, 108)
                slabFrontRight = Self.uiRGB(168, 125, 82)
            case .creamMarble:
                floorBaseColor = Self.uiRGB(243, 235, 223)
                slabFrontLeft = Self.uiRGB(222, 210, 193)
                slabFrontRight = Self.uiRGB(199, 185, 165)
            case .blushChecker:
                floorBaseColor = Self.uiRGB(245, 232, 225)
                slabFrontLeft = Self.uiRGB(222, 201, 192)
                slabFrontRight = Self.uiRGB(199, 175, 165)
            case .slatePorcelain:
                floorBaseColor = Self.uiRGB(112, 116, 121)
                slabFrontLeft = Self.uiRGB(90, 94, 99)
                slabFrontRight = Self.uiRGB(72, 76, 81)
            case .sageCeramic:
                floorBaseColor = Self.uiRGB(207, 217, 207)
                slabFrontLeft = Self.uiRGB(178, 190, 178)
                slabFrontRight = Self.uiRGB(152, 166, 153)
            case .travertineSand:
                floorBaseColor = Self.uiRGB(232, 220, 200)
                slabFrontLeft = Self.uiRGB(207, 192, 169)
                slabFrontRight = Self.uiRGB(183, 166, 141)
            }
            let woodSlatBase: UIColor
            let woodSlatGroove: UIColor
            switch wallSlatStyle {
            case .warmOak:
                woodSlatBase = Self.uiRGB(204, 156, 108)
                woodSlatGroove = Self.uiRGB(148, 104, 64)
            case .spaceGray:
                woodSlatBase = Self.uiRGB(96, 100, 108)
                woodSlatGroove = Self.uiRGB(56, 60, 66)
            case .sageGreen:
                woodSlatBase = Self.uiRGB(94, 122, 116)
                woodSlatGroove = Self.uiRGB(54, 72, 66)
            case .warmBeige:
                woodSlatBase = Self.uiRGB(217, 206, 193)
                woodSlatGroove = Self.uiRGB(156, 142, 126)
            }
            let baseboardColor = Self.uiRGB(230, 216, 196)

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

            // 1. Floor Diamond clipped & tiled
            let floorDiamond = Self.cgPolygonPath([top, right, bottom, left])
            Self.fillCGPath(cg, floorDiamond, color: floorBaseColor)

            cg.saveGState()
            cg.addPath(floorDiamond)
            cg.clip()
            switch floorTileStyle {
            case .oakPlank:
                if let tileSprite = furnitureStore?.sprite(id: "floor_tile_oak_plank", angle: .se) {
                    let tileUIImage = UIImage(cgImage: tileSprite.image)
                    let tileW: CGFloat = 128
                    let tileH: CGFloat = 73
                    for tx in 0..<layout.roomTilesW {
                        for ty in 0..<layout.roomTilesH {
                            let center = SalonFloorLayout.isoToScreen(tx: CGFloat(tx) + 0.5, ty: CGFloat(ty) + 0.5)
                            let rect = CGRect(x: center.x - tileW / 2, y: center.y - tileH / 2, width: tileW, height: tileH)
                            tileUIImage.draw(in: rect)
                        }
                    }
                }
                let seams = CGMutablePath()
                for tyStep in stride(from: CGFloat(0.5), to: h, by: 0.5) {
                    seams.move(to: SalonFloorLayout.isoToScreen(tx: 0, ty: tyStep))
                    seams.addLine(to: SalonFloorLayout.isoToScreen(tx: w, ty: tyStep))
                }
                Self.strokeCGPath(cg, seams, color: outlineColor.withAlphaComponent(0.10), lineWidth: 1)

            case .creamMarble:
                bakeCreamMarbleFloorTiles(cg, layout: layout)
            case .blushChecker:
                bakeBlushCheckerFloorTiles(cg, layout: layout)
            case .slatePorcelain:
                bakeSlatePorcelainFloorTiles(cg, layout: layout)
            case .sageCeramic:
                bakeSageCeramicFloorTiles(cg, layout: layout)
            case .travertineSand:
                bakeTravertineSandFloorTiles(cg, layout: layout)
            }

            if !isShopClosed {
                let warmSun = UIColor(red: 1.0, green: 0.92, blue: 0.64, alpha: 1.0)
                for winTy in [h * 0.42, h * 0.14] {
                    let nearNE = SalonFloorLayout.isoToScreen(tx: 0.04, ty: winTy - 0.48)
                    let nearSW = SalonFloorLayout.isoToScreen(tx: 0.04, ty: winTy + 0.48)
                    let farSW = SalonFloorLayout.isoToScreen(tx: 4.10, ty: winTy + 0.76)
                    let farNE = SalonFloorLayout.isoToScreen(tx: 4.10, ty: winTy - 0.20)
                    let patch = Self.cgPolygonPath([nearNE, farNE, farSW, nearSW])
                    Self.fillCGLinearGradient(
                        cg,
                        path: patch,
                        colors: [
                            warmSun.withAlphaComponent(0.42),
                            warmSun.withAlphaComponent(0.22),
                            warmSun.withAlphaComponent(0.0)
                        ],
                        start: SalonFloorLayout.isoToScreen(tx: 0.05, ty: winTy),
                        end: SalonFloorLayout.isoToScreen(tx: 4.10, ty: winTy + 0.28)
                    )
                }
            }
            cg.restoreGState()

            // 2. 3D Wooden Floor Slab Front Edges
            let leftSlab = Self.cgPolygonPath([
                left,
                bottom,
                CGPoint(x: bottom.x, y: bottom.y + slabH),
                CGPoint(x: left.x, y: left.y + slabH)
            ])
            Self.fillCGPath(cg, leftSlab, color: slabFrontLeft)
            Self.strokeCGPath(cg, leftSlab, color: outlineColor, lineWidth: 1.8)

            let rightSlab = Self.cgPolygonPath([
                bottom,
                right,
                CGPoint(x: right.x, y: right.y + slabH),
                CGPoint(x: bottom.x, y: bottom.y + slabH)
            ])
            Self.fillCGPath(cg, rightSlab, color: slabFrontRight)
            Self.strokeCGPath(cg, rightSlab, color: outlineColor, lineWidth: 1.8)

            // 3. Left Back Wall (SW->NE, Cream Plaster) + Baseboard
            let leftWall = Self.cgPolygonPath([left, top, topTop, leftTop])
            Self.fillCGPath(cg, leftWall, color: wallCream)

            let leftBaseboard = Self.cgPolygonPath([
                left,
                top,
                CGPoint(x: top.x, y: top.y - 12),
                CGPoint(x: left.x, y: left.y - 12)
            ])
            Self.fillCGPath(cg, leftBaseboard, color: baseboardColor)
            Self.strokeCGPath(cg, leftWall, color: outlineColor, lineWidth: 2)

            // 4. Right Back Wall (NW->SE, Wood Slat wall)
            let slatWall = Self.cgPolygonPath([top, right, rightTop, topTop])
            Self.fillCGPath(cg, slatWall, color: woodSlatBase)

            let slatCount = max(24, Int(w * 6.5))
            let grooves = CGMutablePath()
            for i in 1..<slatCount {
                let frac = CGFloat(i) / CGFloat(slatCount)
                let bx = top.x + (right.x - top.x) * frac
                let by = top.y + (right.y - top.y) * frac
                grooves.move(to: CGPoint(x: bx, y: by))
                grooves.addLine(to: CGPoint(x: bx, y: by - wallH))
            }
            Self.strokeCGPath(cg, grooves, color: woodSlatGroove.withAlphaComponent(0.65), lineWidth: 1.2)
            Self.strokeCGPath(cg, slatWall, color: outlineColor, lineWidth: 2)

            // 5. Architectural Top Wall Trim Cap & 3D Cutaway Wall Thickness Faces
            let capLift: CGFloat = 10
            let leftWallOuterTop = CGPoint(x: leftTop.x - 10, y: leftTop.y - capLift + 5)
            let leftWallOuterBottom = CGPoint(x: left.x - 10, y: left.y + slabH - capLift + 5)
            let leftEndFace = Self.cgPolygonPath([
                leftTop,
                leftWallOuterTop,
                leftWallOuterBottom,
                CGPoint(x: left.x, y: left.y + slabH)
            ])
            Self.fillCGPath(cg, leftEndFace, color: Self.uiRGB(228, 215, 196))
            Self.strokeCGPath(cg, leftEndFace, color: outlineColor, lineWidth: 1.8)

            let rightWallOuterTop = CGPoint(x: rightTop.x + 10, y: rightTop.y - capLift + 5)
            let rightWallOuterBottom = CGPoint(x: right.x + 10, y: right.y + slabH - capLift + 5)
            let rightEndFace = Self.cgPolygonPath([
                rightTop,
                rightWallOuterTop,
                rightWallOuterBottom,
                CGPoint(x: right.x, y: right.y + slabH)
            ])
            Self.fillCGPath(cg, rightEndFace, color: Self.uiRGB(216, 202, 182))
            Self.strokeCGPath(cg, rightEndFace, color: outlineColor, lineWidth: 1.8)

            let leftCap = Self.cgPolygonPath([
                leftTop,
                topTop,
                CGPoint(x: topTop.x, y: topTop.y - capLift),
                leftWallOuterTop
            ])
            Self.fillCGPath(cg, leftCap, color: wallCapCream)
            Self.strokeCGPath(cg, leftCap, color: outlineColor, lineWidth: 1.6)

            let rightCap = Self.cgPolygonPath([
                topTop,
                rightTop,
                rightWallOuterTop,
                CGPoint(x: topTop.x, y: topTop.y - capLift)
            ])
            Self.fillCGPath(cg, rightCap, color: wallCapCream)
            Self.strokeCGPath(cg, rightCap, color: outlineColor, lineWidth: 1.6)

            // 6. Static Wall Fixtures (sconces & glows render dynamically per-frame for toggle/flicker)
            let wallArtId: String
            switch seasonalTheme {
            case .newYear, .winter:
                wallArtId = "wall_art_seasonal_winter"
            case .lunarNewYear:
                wallArtId = "wall_art_seasonal_spring"
            case .summer:
                wallArtId = "wall_art_seasonal_summer"
            case .fall, .halloween:
                wallArtId = "wall_art_seasonal_autumn"
            case .none:
                wallArtId = "wall_art_zen"
            }

            drawCGFurniture(cg, id: "wall_mirror_oval", angle: .se, at: wallPoint(tx: 0, ty: h * 0.68, liftY: 62))
            drawCGFurniture(cg, id: "wall_window_sunlit", angle: .se, at: wallPoint(tx: 0, ty: h * 0.42, liftY: 32))
            drawCGFurniture(cg, id: "wall_frame_botanical_small", angle: .sw, at: wallPoint(tx: 0, ty: h * 0.28, liftY: 112))
            drawCGFurniture(cg, id: "wall_window_sunlit", angle: .se, at: wallPoint(tx: 0, ty: h * 0.14, liftY: 32))

            // Winter snowflakes belong on the window glass (wall layer, behind entities & sunbeams)
            if seasonalTheme == .winter {
                let snowColor = UIColor.white.withAlphaComponent(0.85)
                let flakes: [(CGFloat, CGFloat, CGFloat)] = [
                    (-0.22, 220, 3.2), (0.15, 195, 2.6), (-0.08, 150, 3.0),
                    (0.24, 128, 2.4), (-0.28, 98, 2.8), (0.04, 82, 2.5)
                ]
                cg.setFillColor(snowColor.cgColor)
                for winTy in [h * 0.42, h * 0.14] {
                    for (dTy, lift, r) in flakes {
                        let pt = wallPoint(tx: 0, ty: winTy + dTy, liftY: lift)
                        cg.fillEllipse(in: CGRect(x: pt.x - r, y: pt.y - r, width: r * 2, height: r * 2))
                    }
                }
            }

            let creamSpan = max(2.0, w - layout.woodSlatEndTx)
            drawCGFurniture(cg, id: wallArtId, angle: .sw, at: wallPoint(tx: layout.woodSlatEndTx + creamSpan * 0.34, ty: 0, liftY: 66), scale: 1.3)
            drawCGFurniture(cg, id: "wall_polish_rack", angle: .sw, at: wallPoint(tx: layout.woodSlatEndTx + creamSpan * 0.74, ty: 0, liftY: 62), scale: 1.2)

            // 7. Floor-level Circular Waiting Rug
            drawCGFurniture(cg, id: "waiting_rug_circular", angle: .se, at: layout.waitingRugAnchor, scale: 1.42)

            // 8. Fall leaves lie on the floor (underneath walking technicians and furniture)
            if seasonalTheme == .fall {
                let leafCoords: [(CGFloat, CGFloat, UIColor, CGFloat)] = [
                    (1.2, h - 1.5, Self.uiRGB(214, 112, 52), 0.3),
                    (2.1, h - 0.9, Self.uiRGB(224, 158, 56), -0.4),
                    (w - 2.6, h - 1.2, Self.uiRGB(196, 84, 48), 0.6),
                    (w - 1.5, h - 2.1, Self.uiRGB(224, 158, 56), -0.2),
                    (layout.woodSlatEndTx + 0.9, 1.4, Self.uiRGB(214, 112, 52), 0.8)
                ]
                for (tx, ty, color, rot) in leafCoords {
                    let pt = SalonFloorLayout.isoToScreen(tx: tx, ty: ty)
                    cg.saveGState()
                    cg.translateBy(x: pt.x, y: pt.y)
                    cg.rotate(by: rot)
                    let rect = CGRect(x: -9, y: -5, width: 18, height: 10)
                    cg.setFillColor(color.withAlphaComponent(0.88).cgColor)
                    cg.fillEllipse(in: rect)
                    cg.setStrokeColor(outlineColor.withAlphaComponent(0.65).cgColor)
                    cg.setLineWidth(1)
                    cg.strokeEllipse(in: rect)
                    cg.restoreGState()
                }
            }
        }

        guard let cgImage = rendered.cgImage else { return nil }
        return (cgImage, bakeBounds)
    }

    func bakeCreamMarbleFloorTiles(_ cg: CGContext, layout: SalonFloorLayout) {
        let palette: [(UIColor, UIColor)] = [
            (Self.uiRGB(247, 241, 231), Self.uiRGB(237, 228, 214)),
            (Self.uiRGB(243, 234, 221), Self.uiRGB(233, 222, 207)),
            (Self.uiRGB(250, 245, 237), Self.uiRGB(240, 232, 220)),
            (Self.uiRGB(239, 229, 215), Self.uiRGB(229, 217, 201))
        ]
        let primaryVein = Self.uiRGB(194, 175, 151, 0.32)
        let goldVein = Self.uiRGB(206, 185, 152, 0.22)
        let groutColor = Self.uiRGB(190, 173, 151, 0.58)
        let bevelColor = UIColor.white.withAlphaComponent(0.36)

        let v1All = CGMutablePath()
        let v2All = CGMutablePath()
        let bevels = CGMutablePath()

        for tx in 0..<layout.roomTilesW {
            for ty in 0..<layout.roomTilesH {
                let ftx = CGFloat(tx)
                let fty = CGFloat(ty)
                let pN = SalonFloorLayout.isoToScreen(tx: ftx, ty: fty)
                let pE = SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty)
                let pS = SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty + 1)
                let pW = SalonFloorLayout.isoToScreen(tx: ftx, ty: fty + 1)
                let tilePath = Self.cgPolygonPath([pN, pE, pS, pW])

                let hash = abs((tx &* 73856093) ^ (ty &* 19349663))
                let (toneLight, toneDeep) = palette[hash % palette.count]
                Self.fillCGLinearGradient(cg, path: tilePath, colors: [toneLight, toneDeep], start: pW, end: pE)

                switch hash % 4 {
                case 0:
                    v1All.move(to: SalonFloorLayout.isoToScreen(tx: ftx + 0.12, ty: fty + 0.78))
                    v1All.addCurve(
                        to: SalonFloorLayout.isoToScreen(tx: ftx + 0.88, ty: fty + 0.22),
                        control1: SalonFloorLayout.isoToScreen(tx: ftx + 0.42, ty: fty + 0.72),
                        control2: SalonFloorLayout.isoToScreen(tx: ftx + 0.62, ty: fty + 0.28)
                    )
                    v2All.move(to: SalonFloorLayout.isoToScreen(tx: ftx + 0.46, ty: fty + 0.56))
                    v2All.addQuadCurve(
                        to: SalonFloorLayout.isoToScreen(tx: ftx + 0.84, ty: fty + 0.68),
                        control: SalonFloorLayout.isoToScreen(tx: ftx + 0.66, ty: fty + 0.54)
                    )
                case 1:
                    v1All.move(to: SalonFloorLayout.isoToScreen(tx: ftx + 0.18, ty: fty + 0.16))
                    v1All.addCurve(
                        to: SalonFloorLayout.isoToScreen(tx: ftx + 0.86, ty: fty + 0.82),
                        control1: SalonFloorLayout.isoToScreen(tx: ftx + 0.48, ty: fty + 0.24),
                        control2: SalonFloorLayout.isoToScreen(tx: ftx + 0.56, ty: fty + 0.74)
                    )
                    v2All.move(to: SalonFloorLayout.isoToScreen(tx: ftx + 0.22, ty: fty + 0.72))
                    v2All.addQuadCurve(
                        to: SalonFloorLayout.isoToScreen(tx: ftx + 0.64, ty: fty + 0.52),
                        control: SalonFloorLayout.isoToScreen(tx: ftx + 0.44, ty: fty + 0.66)
                    )
                case 2:
                    v1All.move(to: SalonFloorLayout.isoToScreen(tx: ftx + 0.08, ty: fty + 0.44))
                    v1All.addCurve(
                        to: SalonFloorLayout.isoToScreen(tx: ftx + 0.92, ty: fty + 0.56),
                        control1: SalonFloorLayout.isoToScreen(tx: ftx + 0.36, ty: fty + 0.26),
                        control2: SalonFloorLayout.isoToScreen(tx: ftx + 0.68, ty: fty + 0.72)
                    )
                    v2All.move(to: SalonFloorLayout.isoToScreen(tx: ftx + 0.38, ty: fty + 0.34))
                    v2All.addQuadCurve(
                        to: SalonFloorLayout.isoToScreen(tx: ftx + 0.74, ty: fty + 0.16),
                        control: SalonFloorLayout.isoToScreen(tx: ftx + 0.54, ty: fty + 0.20)
                    )
                default:
                    v1All.move(to: SalonFloorLayout.isoToScreen(tx: ftx + 0.24, ty: fty + 0.90))
                    v1All.addCurve(
                        to: SalonFloorLayout.isoToScreen(tx: ftx + 0.76, ty: fty + 0.10),
                        control1: SalonFloorLayout.isoToScreen(tx: ftx + 0.32, ty: fty + 0.52),
                        control2: SalonFloorLayout.isoToScreen(tx: ftx + 0.70, ty: fty + 0.44)
                    )
                    v2All.move(to: SalonFloorLayout.isoToScreen(tx: ftx + 0.14, ty: fty + 0.34))
                    v2All.addQuadCurve(
                        to: SalonFloorLayout.isoToScreen(tx: ftx + 0.52, ty: fty + 0.48),
                        control: SalonFloorLayout.isoToScreen(tx: ftx + 0.30, ty: fty + 0.44)
                    )
                }

                bevels.move(to: pW)
                bevels.addLine(to: pN)
                bevels.addLine(to: pE)
            }
        }

        Self.strokeCGPath(cg, v1All, color: primaryVein, lineWidth: 1.5, lineCap: .round)
        Self.strokeCGPath(cg, v2All, color: goldVein, lineWidth: 0.9, lineCap: .round)
        Self.strokeCGPath(cg, bevels, color: bevelColor, lineWidth: 0.75)
        bakeIsoGroutGrid(cg, layout: layout, color: groutColor, lineWidth: 1.1)

        let w = CGFloat(layout.roomTilesW)
        let h = CGFloat(layout.roomTilesH)
        let sheen1A = SalonFloorLayout.isoToScreen(tx: 0, ty: h * 0.20)
        let sheen1B = SalonFloorLayout.isoToScreen(tx: w * 0.65, ty: h)
        let sheen1C = SalonFloorLayout.isoToScreen(tx: w * 0.85, ty: h)
        let sheen1D = SalonFloorLayout.isoToScreen(tx: w * 0.18, ty: 0)
        let sheenBand = Self.cgPolygonPath([sheen1A, sheen1D, sheen1C, sheen1B])
        Self.fillCGLinearGradient(
            cg,
            path: sheenBand,
            colors: [
                UIColor.white.withAlphaComponent(0.0),
                UIColor.white.withAlphaComponent(0.14),
                UIColor.white.withAlphaComponent(0.0)
            ],
            start: sheen1A,
            end: sheen1C
        )
    }

    func bakeBlushCheckerFloorTiles(_ cg: CGContext, layout: SalonFloorLayout) {
        let ivory = Self.uiRGB(250, 244, 236)
        let blush = Self.uiRGB(236, 215, 206)
        let grout = Self.uiRGB(214, 196, 186, 0.75)

        for tx in 0..<layout.roomTilesW {
            for ty in 0..<layout.roomTilesH {
                let ftx = CGFloat(tx)
                let fty = CGFloat(ty)
                let tile = Self.cgPolygonPath([
                    SalonFloorLayout.isoToScreen(tx: ftx, ty: fty),
                    SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty),
                    SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty + 1),
                    SalonFloorLayout.isoToScreen(tx: ftx, ty: fty + 1)
                ])
                Self.fillCGPath(cg, tile, color: (tx + ty) % 2 == 0 ? ivory : blush)
            }
        }
        bakeIsoGroutGrid(cg, layout: layout, color: grout, lineWidth: 1.0)
    }

    func bakeSlatePorcelainFloorTiles(_ cg: CGContext, layout: SalonFloorLayout) {
        let tones: [UIColor] = [
            Self.uiRGB(112, 116, 121),
            Self.uiRGB(104, 108, 113),
            Self.uiRGB(118, 121, 125),
            Self.uiRGB(108, 112, 116)
        ]
        let streak = Self.uiRGB(138, 142, 147, 0.45)
        let grout = Self.uiRGB(152, 150, 146, 0.52)
        let minerals = CGMutablePath()

        for tx in 0..<layout.roomTilesW {
            for ty in 0..<layout.roomTilesH {
                let ftx = CGFloat(tx)
                let fty = CGFloat(ty)
                let tile = Self.cgPolygonPath([
                    SalonFloorLayout.isoToScreen(tx: ftx, ty: fty),
                    SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty),
                    SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty + 1),
                    SalonFloorLayout.isoToScreen(tx: ftx, ty: fty + 1)
                ])
                let idx = abs(tx * 7 + ty * 3) % tones.count
                Self.fillCGPath(cg, tile, color: tones[idx])

                let v1 = CGFloat((abs(tx * 17 + ty * 31) % 60) + 20) / 100.0
                let v2 = CGFloat((abs(tx * 29 + ty * 13) % 60) + 20) / 100.0
                minerals.move(to: SalonFloorLayout.isoToScreen(tx: ftx + 0.14, ty: fty + v1))
                minerals.addLine(to: SalonFloorLayout.isoToScreen(tx: ftx + 0.86, ty: fty + v2))
            }
        }
        Self.strokeCGPath(cg, minerals, color: streak, lineWidth: 1.0)
        bakeIsoGroutGrid(cg, layout: layout, color: grout, lineWidth: 1.0)
    }

    func bakeSageCeramicFloorTiles(_ cg: CGContext, layout: SalonFloorLayout) {
        let tones: [UIColor] = [
            Self.uiRGB(207, 217, 207),
            Self.uiRGB(198, 210, 199),
            Self.uiRGB(213, 222, 213),
            Self.uiRGB(202, 213, 203)
        ]
        let grout = Self.uiRGB(238, 233, 224, 0.82)
        let bevels = CGMutablePath()

        for tx in 0..<layout.roomTilesW {
            for ty in 0..<layout.roomTilesH {
                let ftx = CGFloat(tx)
                let fty = CGFloat(ty)
                let pN = SalonFloorLayout.isoToScreen(tx: ftx, ty: fty)
                let pE = SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty)
                let pS = SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty + 1)
                let pW = SalonFloorLayout.isoToScreen(tx: ftx, ty: fty + 1)
                let tile = Self.cgPolygonPath([pN, pE, pS, pW])
                let idx = abs(tx * 5 + ty * 11) % tones.count
                Self.fillCGPath(cg, tile, color: tones[idx])

                bevels.move(to: pW)
                bevels.addLine(to: pN)
                bevels.addLine(to: pE)
            }
        }
        Self.strokeCGPath(cg, bevels, color: UIColor.white.withAlphaComponent(0.24), lineWidth: 0.75)
        bakeIsoGroutGrid(cg, layout: layout, color: grout, lineWidth: 1.1)
    }

    func bakeTravertineSandFloorTiles(_ cg: CGContext, layout: SalonFloorLayout) {
        let tones: [UIColor] = [
            Self.uiRGB(232, 220, 200),
            Self.uiRGB(225, 212, 191),
            Self.uiRGB(236, 226, 208),
            Self.uiRGB(228, 215, 195)
        ]
        let vein = Self.uiRGB(205, 190, 166, 0.62)
        let grout = Self.uiRGB(198, 184, 162, 0.70)
        let striations = CGMutablePath()

        for tx in 0..<layout.roomTilesW {
            for ty in 0..<layout.roomTilesH {
                let ftx = CGFloat(tx)
                let fty = CGFloat(ty)
                let tile = Self.cgPolygonPath([
                    SalonFloorLayout.isoToScreen(tx: ftx, ty: fty),
                    SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty),
                    SalonFloorLayout.isoToScreen(tx: ftx + 1, ty: fty + 1),
                    SalonFloorLayout.isoToScreen(tx: ftx, ty: fty + 1)
                ])
                let idx = abs(tx * 3 + ty * 7) % tones.count
                Self.fillCGPath(cg, tile, color: tones[idx])

                for s in 0..<3 {
                    let seed = abs(tx * 37 + ty * 53 + s * 19)
                    let v = CGFloat(18 + (seed % 64)) / 100.0
                    let u0 = CGFloat(8 + ((seed * 3) % 26)) / 100.0
                    let u1 = CGFloat(62 + ((seed * 5) % 30)) / 100.0
                    striations.move(to: SalonFloorLayout.isoToScreen(tx: ftx + u0, ty: fty + v))
                    striations.addLine(to: SalonFloorLayout.isoToScreen(tx: ftx + u1, ty: fty + v))
                }
            }
        }
        Self.strokeCGPath(cg, striations, color: vein, lineWidth: 1.5, lineCap: .round)
        bakeIsoGroutGrid(cg, layout: layout, color: grout, lineWidth: 1.05)
    }

    func bakeIsoGroutGrid(_ cg: CGContext, layout: SalonFloorLayout, color: UIColor, lineWidth: CGFloat) {
        let w = CGFloat(layout.roomTilesW)
        let h = CGFloat(layout.roomTilesH)
        let grid = CGMutablePath()
        for tx in 1..<layout.roomTilesW {
            grid.move(to: SalonFloorLayout.isoToScreen(tx: CGFloat(tx), ty: 0))
            grid.addLine(to: SalonFloorLayout.isoToScreen(tx: CGFloat(tx), ty: h))
        }
        for ty in 1..<layout.roomTilesH {
            grid.move(to: SalonFloorLayout.isoToScreen(tx: 0, ty: CGFloat(ty)))
            grid.addLine(to: SalonFloorLayout.isoToScreen(tx: w, ty: CGFloat(ty)))
        }
        Self.strokeCGPath(cg, grid, color: color, lineWidth: lineWidth)
    }

    func drawHalloweenPumpkin(context: inout GraphicsContext, at pt: CGPoint) {
        let outline = Color(red: 74 / 255, green: 53 / 255, blue: 40 / 255)
        let shadow = Path(ellipseIn: CGRect(x: pt.x - 20, y: pt.y - 6, width: 40, height: 14))
        context.fill(shadow, with: .color(outline.opacity(0.16)))
        let body = Path(ellipseIn: CGRect(x: pt.x - 18, y: pt.y - 26, width: 36, height: 28))
        context.fill(body, with: .color(Color(red: 232 / 255, green: 126 / 255, blue: 42 / 255)))
        context.stroke(body, with: .color(outline), lineWidth: 1.5)
        var stem = Path()
        stem.move(to: CGPoint(x: pt.x, y: pt.y - 26))
        stem.addLine(to: CGPoint(x: pt.x + 3, y: pt.y - 34))
        context.stroke(stem, with: .color(Color(red: 92 / 255, green: 118 / 255, blue: 62 / 255)), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
        let eyeL = Path(ellipseIn: CGRect(x: pt.x - 9, y: pt.y - 18, width: 5, height: 5))
        let eyeR = Path(ellipseIn: CGRect(x: pt.x + 4, y: pt.y - 18, width: 5, height: 5))
        context.fill(eyeL, with: .color(Color(red: 255 / 255, green: 236 / 255, blue: 140 / 255)))
        context.fill(eyeR, with: .color(Color(red: 255 / 255, green: 236 / 255, blue: 140 / 255)))
    }

    /// Renders warm downward-angled volumetric sunbeam shafts streaming from the two left-wall sunlit windows.
}

import SwiftUI
import UIKit

extension SalonFloorView {
    // MARK: - Natural Constant-Speed Collision-Free Isometric-Axis Roaming for Idle Technicians

    /// Free-roam simulation across the entire open salon floor (work area, fish tank, waiting area)
    /// with ambient interactions:
    /// - Mutual wave when two idle techs pass near each other
    /// - Wave at occupied waiting clients when walking past waiting chairs
    /// - Face the Freshwater Aquarium and blow an air kiss (with floating heart) when passing the tank
    /// - User tap reactions immediately take priority and freeze the tech cleanly in place
    func computeAllIdleRoamStates(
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

        if mutateClock {
            // Remap existing roam agents when room dimensions change (e.g., roster grows across 4->5 or 9->10 techs)
            let layoutKey = "\(layout.roomTilesW)x\(layout.roomTilesH)"
            if let prevKey = clockBox.lastLayoutKey, prevKey != layoutKey {
                for (techId, existing) in clockBox.roamAgentByTechId {
                    var nearestIdx = 0
                    var bestDistSq = CGFloat.greatestFiniteMagnitude
                    for (nodeIdx, nodePt) in nodes.enumerated() {
                        let dx = nodePt.x - existing.pos.x
                        let dy = nodePt.y - existing.pos.y
                        let distSq = dx * dx + dy * dy
                        if distSq < bestDistSq {
                            bestDistSq = distSq
                            nearestIdx = nodeIdx
                        }
                    }
                    let nextNode = edges[nearestIdx].randomElement() ?? nearestIdx
                    let startPos = nodes[nearestIdx]
                    let targetPos = nodes[nextNode]
                    clockBox.roamAgentByTechId[techId] = IdleRoamAgent(
                        pos: startPos,
                        fromNode: nearestIdx,
                        toNode: nextNode,
                        prevNode: nearestIdx,
                        facing: isometricFacing(dx: targetPos.x - startPos.x, dy: targetPos.y - startPos.y),
                        pauseRemaining: existing.pauseRemaining,
                        lastUpdateElapsed: elapsed
                    )
                }
            }
            clockBox.lastLayoutKey = layoutKey

            // Prune departed / non-idle tech state and expired greeting cooldowns
            let activeIdleIds = Set(idleTechs.map(\.id))
            if clockBox.roamAgentByTechId.count > activeIdleIds.count {
                clockBox.roamAgentByTechId = clockBox.roamAgentByTechId.filter { activeIdleIds.contains($0.key) }
                clockBox.reactionStartByTechId = clockBox.reactionStartByTechId.filter { activeIdleIds.contains($0.key) }
                clockBox.activeReactionAnimByTechId = clockBox.activeReactionAnimByTechId.filter { activeIdleIds.contains($0.key) }
                clockBox.activeAmbientByTechId = clockBox.activeAmbientByTechId.filter { activeIdleIds.contains($0.key) }
            }
            if clockBox.greetingCooldownByKey.count > 64 {
                clockBox.greetingCooldownByKey = clockBox.greetingCooldownByKey.filter { $0.value > elapsed }
            }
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
                                FloatingReactionProp(id: UUID(), kind: .balloon, origin: agent.pos, facing: .se, startElapsed: elapsed, duration: 3.2)
                            )
                        } else if tapAnim == "air_kiss" {
                            clockBox.floatingProps.append(
                                FloatingReactionProp(id: UUID(), kind: .heart, origin: agent.pos, facing: .se, startElapsed: elapsed, duration: 1.9)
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
                        clockBox.activeAmbientByTechId[idI] = ActiveAmbientInteraction(startElapsed: elapsed, endElapsed: elapsed + 1.85, facing: facingI, anim: "wave")
                        clockBox.activeAmbientByTechId[idJ] = ActiveAmbientInteraction(startElapsed: elapsed, endElapsed: elapsed + 1.85, facing: facingJ, anim: "wave")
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
                            clockBox.activeAmbientByTechId[techId] = ActiveAmbientInteraction(startElapsed: elapsed, endElapsed: elapsed + 1.75, facing: facing, anim: "wave")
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
                    clockBox.activeAmbientByTechId[techId] = ActiveAmbientInteraction(startElapsed: elapsed, endElapsed: elapsed + 1.95, facing: facing, anim: "air_kiss")
                    clockBox.floatingProps.append(
                        FloatingReactionProp(id: UUID(), kind: .heart, origin: states[i].pos, facing: facing, startElapsed: elapsed, duration: 1.9)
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

    func drawFloatingReactionProps(context: inout GraphicsContext, elapsed: Double) {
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

                let dirX: CGFloat = (prop.facing == .sw || prop.facing == .nw) ? -1.0 : 1.0
                let sway = CGFloat(sin((age - releaseDelay) * 4.5) * 8.0)
                let cx = prop.origin.x + dirX * (12 + CGFloat(t * 24.0)) + sway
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
                            x: prop.origin.x + dirX * (6 + CGFloat(subT * 14.0)) - sway * 0.6,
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

    func heartPath(center: CGPoint, size: CGFloat) -> Path {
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

    func isometricFacing(dx: CGFloat, dy: CGFloat) -> IsometricAngle {
        if dy >= 0 {
            return dx >= 0 ? .se : .sw
        } else {
            return dx >= 0 ? .ne : .nw
        }
    }

    func drawIdleTechnician(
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
}

/// Native UIKit gesture overlay providing true finger-anchored pinch-to-zoom (`UIPinchGestureRecognizer.location`)
/// + simultaneous pan + double-tap reset + single-tap aquarium feed on iOS 15+.
struct FloorPinchPanOverlay: UIViewRepresentable {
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

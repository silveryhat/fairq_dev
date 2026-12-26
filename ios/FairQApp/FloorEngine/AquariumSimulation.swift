import CoreGraphics
import Foundation

public enum KoiSpecies: String, CaseIterable, Codable, Sendable {
    case gold = "fish_gold"
    case yellow = "fish_yellow"
    case blue = "fish_blue"
}

public enum AquariumDepthLane: Int, Codable, Sendable {
    case back = 0
    case front = 1
}

public struct AquariumKoi: Identifiable, Equatable, Sendable {
    public let id: String
    public var species: KoiSpecies
    /// Normalized position along tank length `u` (`0...1`, Left-Back SW -> Right-Back NE).
    public var x: Double
    /// Normalized vertical depth (`0 = water surface`, `1 = sand floor`).
    public var y: Double
    /// Normalized front-to-back depth `v` (`0 = back glass`, `1 = front glass`).
    public var depthV: Double
    /// Heading angle in tank horizontal `(u, v)` plane (radians).
    public var theta: Double
    public var wanderAngle: Double
    public var wanderTimer: Double
    public var burstPhase: Double
    public var baseSpeed: Double
    public var speed: Double
    public var targetY: Double
    public var animTime: Double
    public var vx: Double
    public var vy: Double
    public var scale: Double
    public var lane: AquariumDepthLane
    public var hasSpawnedAtMax: Bool

    /// True isometric facing angle derived from exact projected screen-space velocity
    /// matching `aquarium_preview.html` (`u` scaled by `tankLen`, `v` scaled by `tankDepth`).
    public var facingAngle: IsometricAngle {
        let du = cos(theta) / 3.6
        let dv = sin(theta) / 1.05
        let screenDx = du * 186.0 + dv * 54.0
        let screenDy = du * -93.5 + dv * 29.5
        if screenDy >= 0 {
            return screenDx >= 0 ? .se : .sw
        } else {
            return screenDx >= 0 ? .ne : .nw
        }
    }
}

public struct AquariumPellet: Identifiable, Equatable, Sendable {
    public let id: String
    public var x: Double
    public var y: Double
    public var depthV: Double
    public var vy: Double
}

public struct AquariumBubble: Identifiable, Equatable, Sendable {
    public let id: String
    public var x: Double
    public var y: Double
    public var depthV: Double
    public var radius: Double
    public var speed: Double
    public var wobblePhase: Double
    public var lane: AquariumDepthLane
}

/// Interactive Freshwater Aquarium simulation ported 1:1 from `aquarium_preview.html` & Section 5C:
/// - 5 starter koi (`0.26x`) across 3 species at calm `0.6x` pace
/// - Organic glide/burst swimming rhythm, curved wandering, soft glass-boundary steering, fish separation,
///   variable tail-swish speed, and nose pitch tilt
/// - Tap-to-feed capped at 7 feedings per rolling hour
/// - Eating pellets grows koi (`+0.07x`) up to `0.70x` (1/4 tank length)
/// - Reaching max size spawns a baby koi (`0.18x`) up to 20 fish max
public final class AquariumSimulation: @unchecked Sendable {
    public static let starterFishCount = 5
    public static let starterScale = 0.26
    public static let babyScale = 0.18
    public static let growthPerPellet = 0.07
    public static let maxScale = 0.70
    public static let maxFishCount = 20
    public static let maxFeedingsPerHour = 7
    public static let defaultPaceMultiplier = 0.6

    private static let tankLen: Double = 3.6
    private static let tankDepth: Double = 1.05

    private let lock = NSLock()
    private var _fishes: [AquariumKoi] = []
    private var _pellets: [AquariumPellet] = []
    private var _bubbles: [AquariumBubble] = []
    private var _feedingTimestamps: [TimeInterval] = []
    private var nextFishSeq: Int = 1
    private var lastStepTimestamp: TimeInterval?

    public var fishes: [AquariumKoi] {
        lock.lock()
        defer { lock.unlock() }
        return _fishes
    }

    public var pellets: [AquariumPellet] {
        lock.lock()
        defer { lock.unlock() }
        return _pellets
    }

    public var bubbles: [AquariumBubble] {
        lock.lock()
        defer { lock.unlock() }
        return _bubbles
    }

    public var feedingTimestamps: [TimeInterval] {
        lock.lock()
        defer { lock.unlock() }
        return _feedingTimestamps
    }

    public init() {
        resetStarterTank()
    }

    public func resetStarterTank() {
        lock.lock()
        defer { lock.unlock() }
        _fishes.removeAll()
        _pellets.removeAll()
        _bubbles.removeAll()
        _feedingTimestamps.removeAll()
        nextFishSeq = 1
        lastStepTimestamp = nil

        let starterSpecies: [KoiSpecies] = [.gold, .yellow, .blue, .gold, .blue]
        for (i, species) in starterSpecies.enumerated() {
            let initialTheta: Double = (i % 2 == 0) ? 0.12 : (.pi - 0.12)
            let depthV: Double = (i % 2 == 0) ? 0.30 : 0.70
            let y: Double = 0.32 + Double(i % 3) * 0.18
            let baseSpeed: Double = (0.28 + Double(i % 3) * 0.035) * Self.defaultPaceMultiplier
            _fishes.append(
                AquariumKoi(
                    id: "koi-\(nextFishSeq)",
                    species: species,
                    x: 0.20 + Double(i) * 0.15,
                    y: y,
                    depthV: depthV,
                    theta: initialTheta,
                    wanderAngle: initialTheta,
                    wanderTimer: 0.8 + Double(i) * 0.55,
                    burstPhase: Double(i) * 1.3,
                    baseSpeed: baseSpeed,
                    speed: baseSpeed,
                    targetY: y,
                    animTime: Double(i) * 0.9,
                    vx: cos(initialTheta) * baseSpeed / Self.tankLen,
                    vy: 0,
                    scale: Self.starterScale,
                    lane: depthV < 0.5 ? .back : .front,
                    hasSpawnedAtMax: false
                )
            )
            nextFishSeq += 1
        }

        for i in 0..<18 {
            let v = 0.16 + Double(i % 5) * 0.17
            _bubbles.append(
                AquariumBubble(
                    id: "bubble-\(i)",
                    x: 0.10 + Double(i) * 0.045,
                    y: 0.12 + Double(i % 6) * 0.14,
                    depthV: v,
                    radius: 1.4 + Double(i % 3) * 0.65,
                    speed: 0.10 + Double(i % 3) * 0.035,
                    wobblePhase: Double(i) * 0.9,
                    lane: v < 0.5 ? .back : .front
                )
            )
        }
    }

    public func remainingFeedingsInCurrentHour(now: TimeInterval) -> Int {
        lock.lock()
        defer { lock.unlock() }
        let cutoff = now - 3600
        let activeCount = _feedingTimestamps.filter { $0 > cutoff && $0 <= now }.count
        return max(0, Self.maxFeedingsPerHour - activeCount)
    }

    /// Drops sinking food pellets if under the 7 feedings/hour rolling cap.
    @discardableResult
    public func feed(at now: TimeInterval, pelletCount: Int = 4) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let cutoff = now - 3600
        _feedingTimestamps.removeAll { $0 <= cutoff || $0 > now }
        guard _feedingTimestamps.count < Self.maxFeedingsPerHour else {
            return false
        }
        _feedingTimestamps.append(now)

        for i in 0..<max(1, pelletCount) {
            let spread = 0.24 + Double(i) * (0.52 / Double(max(1, pelletCount)))
            let depthV = 0.32 + Double(i % 3) * 0.18
            _pellets.append(
                AquariumPellet(
                    id: "pellet-\(now)-\(i)",
                    x: min(0.84, max(0.16, spread)),
                    y: 0.10,
                    depthV: depthV,
                    vy: 0.085
                )
            )
        }
        return true
    }

    private static let plantClusterUs: [Double] = [0.24, 0.54, 0.76]

    /// Advances simulation using wall/timeline timestamp without mutating SwiftUI `@State`.
    public func step(at timestamp: TimeInterval, isResting: Bool = false) {
        lock.lock()
        defer { lock.unlock() }
        if let prev = lastStepTimestamp {
            let dt = min(0.1, max(0, timestamp - prev))
            lastStepTimestamp = timestamp
            if dt > 0 {
                stepLocked(dt: dt, isResting: isResting)
            }
        } else {
            lastStepTimestamp = timestamp
            if isResting {
                placeFishesAtPlantBasesLocked()
            }
        }
    }

    public func ensureRestingAtPlantBasesIfUnstarted() {
        lock.lock()
        defer { lock.unlock() }
        guard lastStepTimestamp == nil else { return }
        placeFishesAtPlantBasesLocked()
    }

    public func placeFishesAtPlantBases() {
        lock.lock()
        defer { lock.unlock() }
        placeFishesAtPlantBasesLocked()
    }

    private func placeFishesAtPlantBasesLocked() {
        for i in _fishes.indices {
            let spot = Self.restingSpot(forFishIndex: i)
            _fishes[i].x = spot.u
            _fishes[i].depthV = spot.v
            _fishes[i].y = spot.y
            _fishes[i].targetY = spot.y
            _fishes[i].theta = spot.theta
            _fishes[i].wanderAngle = spot.theta
            _fishes[i].speed = 0
            _fishes[i].vx = 0
            _fishes[i].vy = 0
            _fishes[i].lane = spot.v < 0.50 ? .back : .front
        }
    }

    private static func restingSpot(forFishIndex index: Int) -> (u: Double, v: Double, y: Double, theta: Double) {
        let plantU = plantClusterUs[index % plantClusterUs.count]
        let groupIdx = index / plantClusterUs.count
        let sideSign: Double = (groupIdx % 2 == 0) ? -1.0 : 1.0
        let uOffset = sideSign * (0.045 + Double(groupIdx / 2) * 0.024)
        let u = min(0.84, max(0.16, plantU + uOffset))
        let v: Double = (index % 2 == 0)
            ? (0.56 + Double((index / 2) % 2) * 0.06)
            : (0.36 - Double((index / 2) % 2) * 0.05)
        let y = 0.80 + Double(index % 3) * 0.016
        let theta = (index % 2 == 0) ? 0.22 : (.pi - 0.22)
        return (u, v, y, theta)
    }

    public func step(dt: TimeInterval, isResting: Bool = false) {
        lock.lock()
        defer { lock.unlock() }
        stepLocked(dt: dt, isResting: isResting)
    }

    private func stepLocked(dt: TimeInterval, isResting: Bool) {
        let clampedDt = min(max(dt, 0), 0.15)
        guard clampedDt > 0 else { return }

        // 1. Update rising micro-bubbles with gentle horizontal wobble
        let bubblePace = isResting ? 0.45 : 1.0
        for i in _bubbles.indices {
            _bubbles[i].wobblePhase += clampedDt * 2.2 * bubblePace
            _bubbles[i].y -= _bubbles[i].speed * bubblePace * clampedDt
            if _bubbles[i].y < 0.05 {
                _bubbles[i].y = 0.95
            }
        }

        // 2. Sink pellets
        if !_pellets.isEmpty {
            for i in _pellets.indices {
                _pellets[i].y += _pellets[i].vy * clampedDt
            }
            _pellets.removeAll { $0.y >= 0.95 }
        }

        // 2b. Closed-shop resting behavior: fishes settle gracefully at the base of the plants
        if isResting {
            for i in _fishes.indices {
                let spot = Self.restingSpot(forFishIndex: i)
                let dx = (spot.u - _fishes[i].x) * Self.tankLen
                let dv = (spot.v - _fishes[i].depthV) * Self.tankDepth
                let distUV = sqrt(dx * dx + dv * dv)
                _fishes[i].burstPhase += clampedDt * 0.85

                if distUV > 0.045 {
                    let targetTheta = atan2(dv, dx)
                    let diff = normalizeAngle(targetTheta - _fishes[i].theta)
                    let maxTurn = 2.4 * clampedDt
                    _fishes[i].theta = normalizeAngle(_fishes[i].theta + max(-maxTurn, min(maxTurn, diff)))

                    let desiredSpeed = _fishes[i].baseSpeed * 0.85 * min(1.0, max(0.35, distUV / 0.25))
                    _fishes[i].speed += (desiredSpeed - _fishes[i].speed) * min(1.0, clampedDt * 3.5)

                    let stepU = (cos(_fishes[i].theta) * _fishes[i].speed / Self.tankLen) * clampedDt
                    let stepV = (sin(_fishes[i].theta) * _fishes[i].speed / Self.tankDepth) * clampedDt
                    _fishes[i].x = min(0.90, max(0.10, _fishes[i].x + stepU))
                    _fishes[i].depthV = min(0.85, max(0.15, _fishes[i].depthV + stepV))
                    _fishes[i].vx = stepU / clampedDt
                    _fishes[i].targetY = spot.y

                    let tailFps = 2.8 + (_fishes[i].speed / max(0.01, _fishes[i].baseSpeed)) * 2.0
                    _fishes[i].animTime += clampedDt * tailFps
                } else {
                    _fishes[i].speed *= max(0.0, 1.0 - clampedDt * 5.0)
                    if _fishes[i].speed < 0.002 {
                        _fishes[i].speed = 0
                    }
                    let diff = normalizeAngle(spot.theta - _fishes[i].theta)
                    let maxTurn = 1.4 * clampedDt
                    _fishes[i].theta = normalizeAngle(_fishes[i].theta + max(-maxTurn, min(maxTurn, diff)))
                    _fishes[i].vx = 0
                    _fishes[i].targetY = spot.y + sin(_fishes[i].burstPhase) * 0.010
                    _fishes[i].animTime += clampedDt * 1.6
                }

                let yDiff = _fishes[i].targetY - _fishes[i].y
                let targetVy = yDiff * 1.4
                _fishes[i].vy += (targetVy - _fishes[i].vy) * min(1.0, clampedDt * 2.5)
                _fishes[i].y = min(0.84, max(0.28, _fishes[i].y + _fishes[i].vy * clampedDt))
                _fishes[i].lane = _fishes[i].depthV < 0.50 ? .back : .front
            }
            return
        }

        // 3. Natural glide/burst swimming, curved boundary steering, separation & pellet seeking
        let snapshot = _fishes
        let hasPellets = !_pellets.isEmpty
        var spawnedBabies: [AquariumKoi] = []
        var eatenPelletIds: Set<String> = []
        let sepRadiusSq = 0.42 * 0.42

        for i in _fishes.indices {
            _fishes[i].burstPhase += clampedDt * (1.2 + Double(i % 3) * 0.22)
            _fishes[i].wanderTimer -= clampedDt

            var desiredSpeed = _fishes[i].baseSpeed * (0.78 + 0.34 * sin(_fishes[i].burstPhase))

            if hasPellets, let nearestIdx = nearestPelletIndexLocked(to: _fishes[i], excluding: eatenPelletIds) {
                let target = _pellets[nearestIdx]
                let dx = (target.x - _fishes[i].x) * Self.tankLen
                let dv = (target.depthV - _fishes[i].depthV) * Self.tankDepth
                let dy = target.y - _fishes[i].y
                let distSq = dx * dx + dv * dv + dy * dy

                if distSq < 0.24 * 0.24 {
                    eatenPelletIds.insert(target.id)
                    _fishes[i].scale = min(Self.maxScale, _fishes[i].scale + Self.growthPerPellet)
                    if _fishes[i].scale >= Self.maxScale - 0.0001 && !_fishes[i].hasSpawnedAtMax {
                        _fishes[i].hasSpawnedAtMax = true
                        if _fishes.count + spawnedBabies.count < Self.maxFishCount {
                            let babyTheta = normalizeAngle(_fishes[i].theta + .pi * 0.65)
                            let babyDepth = _fishes[i].depthV < 0.5 ? 0.68 : 0.32
                            let baby = AquariumKoi(
                                id: "koi-\(nextFishSeq)",
                                species: _fishes[i].species,
                                x: _fishes[i].x,
                                y: min(0.82, _fishes[i].y + 0.05),
                                depthV: babyDepth,
                                theta: babyTheta,
                                wanderAngle: babyTheta,
                                wanderTimer: 1.5,
                                burstPhase: Double(nextFishSeq) * 0.8,
                                baseSpeed: 0.26 * Self.defaultPaceMultiplier,
                                speed: 0.26 * Self.defaultPaceMultiplier,
                                targetY: min(0.75, _fishes[i].y + 0.05),
                                animTime: 0,
                                vx: cos(babyTheta) * 0.26 * Self.defaultPaceMultiplier / Self.tankLen,
                                vy: 0,
                                scale: Self.babyScale,
                                lane: babyDepth < 0.5 ? .back : .front,
                                hasSpawnedAtMax: false
                            )
                            nextFishSeq += 1
                            spawnedBabies.append(baby)
                        }
                    }
                } else {
                    _fishes[i].wanderAngle = atan2(dv, dx)
                    _fishes[i].targetY = target.y
                    desiredSpeed = _fishes[i].baseSpeed * 1.45
                }
            } else {
                if _fishes[i].wanderTimer <= 0 {
                    _fishes[i].wanderTimer = 1.6 + Double((i * 7 + Int(_fishes[i].burstPhase * 10)) % 22) * 0.12
                    let turnSign = sin(_fishes[i].burstPhase * 1.7 + Double(i) * 2.1)
                    _fishes[i].wanderAngle = normalizeAngle(_fishes[i].wanderAngle + turnSign * 0.85)
                    _fishes[i].targetY = 0.26 + abs(cos(_fishes[i].burstPhase * 0.9 + Double(i))) * 0.48
                }
                _fishes[i].wanderAngle = normalizeAngle(
                    _fishes[i].wanderAngle + sin(_fishes[i].burstPhase * 0.45 + Double(i)) * 0.35 * clampedDt
                )
            }

            // Soft boundary steering (curves fish away gracefully before touching glass)
            let marginU = 0.14
            let marginV = 0.20
            var steerX = cos(_fishes[i].wanderAngle)
            var steerV = sin(_fishes[i].wanderAngle)

            if _fishes[i].x < marginU { steerX += (marginU - _fishes[i].x) / marginU * 2.4 }
            if _fishes[i].x > 1.0 - marginU { steerX -= (_fishes[i].x - (1.0 - marginU)) / marginU * 2.4 }
            if _fishes[i].depthV < marginV { steerV += (marginV - _fishes[i].depthV) / marginV * 2.4 }
            if _fishes[i].depthV > 1.0 - marginV { steerV -= (_fishes[i].depthV - (1.0 - marginV)) / marginV * 2.4 }

            // Soft separation from other koi (squared distance check avoids unnecessary sqrt calls)
            let myId = _fishes[i].id
            let myX = _fishes[i].x
            let myV = _fishes[i].depthV
            let myY = _fishes[i].y
            for other in snapshot where other.id != myId {
                let dx = (myX - other.x) * Self.tankLen
                let dv = (myV - other.depthV) * Self.tankDepth
                let dy = (myY - other.y) * 0.8
                let distSq = dx * dx + dv * dv + dy * dy
                if distSq > 0.000001 && distSq < sepRadiusSq {
                    let d = sqrt(distSq)
                    let push = (0.42 - d) / 0.42 * 1.1
                    steerX += (dx / d) * push
                    steerV += (dv / d) * push
                }
            }

            let targetTheta = atan2(steerV, steerX)
            let diff = normalizeAngle(targetTheta - _fishes[i].theta)
            let maxTurn = 1.95 * clampedDt
            _fishes[i].theta = normalizeAngle(_fishes[i].theta + max(-maxTurn, min(maxTurn, diff)))

            let turnSlowdown = 1.0 - min(0.35, abs(diff) * 0.25)
            _fishes[i].speed += (desiredSpeed * turnSlowdown - _fishes[i].speed) * min(1.0, clampedDt * 3.5)

            let stepU = (cos(_fishes[i].theta) * _fishes[i].speed / Self.tankLen) * clampedDt
            let stepV = (sin(_fishes[i].theta) * _fishes[i].speed / Self.tankDepth) * clampedDt
            _fishes[i].x = min(0.90, max(0.10, _fishes[i].x + stepU))
            _fishes[i].depthV = min(0.85, max(0.15, _fishes[i].depthV + stepV))
            _fishes[i].vx = stepU / clampedDt

            // Smooth vertical spring glide + tail-swish cadence matching aquarium_preview.html
            let yDiff = _fishes[i].targetY - _fishes[i].y
            let targetVy = yDiff * 1.4
            _fishes[i].vy += (targetVy - _fishes[i].vy) * min(1.0, clampedDt * 2.5)
            _fishes[i].y = min(0.84, max(0.28, _fishes[i].y + _fishes[i].vy * clampedDt))
            _fishes[i].lane = _fishes[i].depthV < 0.50 ? .back : .front

            let tailFps = 4.5 + (_fishes[i].speed / max(0.01, _fishes[i].baseSpeed)) * 4.0
            _fishes[i].animTime += clampedDt * tailFps
        }

        if !eatenPelletIds.isEmpty {
            _pellets.removeAll { eatenPelletIds.contains($0.id) }
        }
        if !spawnedBabies.isEmpty {
            _fishes.append(contentsOf: spawnedBabies)
        }
    }

    private func normalizeAngle(_ a: Double) -> Double {
        guard a.isFinite else { return 0 }
        return atan2(sin(a), cos(a))
    }

    private func nearestPelletIndexLocked(to fish: AquariumKoi, excluding eatenIds: Set<String>) -> Int? {
        guard !_pellets.isEmpty else { return nil }
        var bestIndex: Int?
        var bestDistSq = Double.greatestFiniteMagnitude
        for (idx, p) in _pellets.enumerated() where !eatenIds.contains(p.id) {
            let dx = (p.x - fish.x) * Self.tankLen
            let dv = (p.depthV - fish.depthV) * Self.tankDepth
            let dy = p.y - fish.y
            let dSq = dx * dx + dv * dv + dy * dy
            if dSq < bestDistSq {
                bestDistSq = dSq
                bestIndex = idx
            }
        }
        return bestIndex
    }
}

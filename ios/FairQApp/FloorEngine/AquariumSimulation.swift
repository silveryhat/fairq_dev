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
    /// Normalized position inside inner tank glass `(0...1, 0...1)`.
    public var x: Double
    public var y: Double
    public var vx: Double
    public var vy: Double
    public var scale: Double
    public var lane: AquariumDepthLane
    public var hasSpawnedAtMax: Bool

    public var facingAngle: IsometricAngle {
        vx >= 0 ? .se : .nw
    }
}

public struct AquariumPellet: Identifiable, Equatable, Sendable {
    public let id: String
    public var x: Double
    public var y: Double
    public var vy: Double
}

public struct AquariumBubble: Identifiable, Equatable, Sendable {
    public let id: String
    public var x: Double
    public var y: Double
    public var radius: Double
    public var speed: Double
    public var lane: AquariumDepthLane
}

/// Interactive Freshwater Aquarium simulation matching `aquarium_preview.html` & Section 5C:
/// - 5 starter koi (`0.26x`) across 3 species at calm `0.6x` pace
/// - Tap-to-feed capped at 3 feedings per rolling hour
/// - Eating pellets grows koi (`+0.07x`) up to `0.70x` (1/4 tank length)
/// - Reaching max size spawns a baby koi (`0.18x`) up to 20 fish max
public final class AquariumSimulation: @unchecked Sendable {
    public static let starterFishCount = 5
    public static let starterScale = 0.26
    public static let babyScale = 0.18
    public static let growthPerPellet = 0.07
    public static let maxScale = 0.70
    public static let maxFishCount = 20
    public static let maxFeedingsPerHour = 3
    public static let defaultPaceMultiplier = 0.6

    public private(set) var fishes: [AquariumKoi] = []
    public private(set) var pellets: [AquariumPellet] = []
    public private(set) var bubbles: [AquariumBubble] = []
    public private(set) var feedingTimestamps: [TimeInterval] = []
    private var nextFishSeq: Int = 1

    public init() {
        resetStarterTank()
    }

    public func resetStarterTank() {
        fishes.removeAll()
        pellets.removeAll()
        bubbles.removeAll()
        feedingTimestamps.removeAll()
        nextFishSeq = 1

        let starterSpecies: [KoiSpecies] = [.gold, .yellow, .blue, .gold, .blue]
        for (i, species) in starterSpecies.enumerated() {
            let dir: Double = (i % 2 == 0) ? 1.0 : -1.0
            fishes.append(
                AquariumKoi(
                    id: "koi-\(nextFishSeq)",
                    species: species,
                    x: 0.18 + Double(i) * 0.16,
                    y: 0.28 + Double(i % 3) * 0.22,
                    vx: dir * (0.08 + Double(i % 2) * 0.025) * Self.defaultPaceMultiplier,
                    vy: (i % 2 == 0 ? 0.015 : -0.015) * Self.defaultPaceMultiplier,
                    scale: Self.starterScale,
                    lane: i % 2 == 0 ? .back : .front,
                    hasSpawnedAtMax: false
                )
            )
            nextFishSeq += 1
        }

        for i in 0..<8 {
            bubbles.append(
                AquariumBubble(
                    id: "bubble-\(i)",
                    x: 0.12 + Double(i) * 0.11,
                    y: 0.2 + Double(i % 4) * 0.2,
                    radius: 1.5 + Double(i % 3) * 0.8,
                    speed: 0.06 + Double(i % 3) * 0.02,
                    lane: i % 2 == 0 ? .back : .front
                )
            )
        }
    }

    public func remainingFeedingsInCurrentHour(now: TimeInterval) -> Int {
        let cutoff = now - 3600
        let activeCount = feedingTimestamps.filter { $0 > cutoff }.count
        return max(0, Self.maxFeedingsPerHour - activeCount)
    }

    /// Drops sinking food pellets if under the 3 feedings/hour rolling cap.
    @discardableResult
    public func feed(at now: TimeInterval, pelletCount: Int = 4) -> Bool {
        let cutoff = now - 3600
        feedingTimestamps.removeAll { $0 <= cutoff }
        guard feedingTimestamps.count < Self.maxFeedingsPerHour else {
            return false
        }
        feedingTimestamps.append(now)

        for i in 0..<max(1, pelletCount) {
            let spread = 0.25 + Double(i) * (0.5 / Double(max(1, pelletCount)))
            pellets.append(
                AquariumPellet(
                    id: "pellet-\(now)-\(i)",
                    x: min(0.85, max(0.15, spread)),
                    y: 0.12,
                    vy: 0.09
                )
            )
        }
        return true
    }

    public func step(dt: TimeInterval) {
        let clampedDt = min(max(dt, 0), 0.2)
        guard clampedDt > 0 else { return }

        // 1. Update rising micro-bubbles
        for i in bubbles.indices {
            bubbles[i].y -= bubbles[i].speed * clampedDt
            if bubbles[i].y < 0.06 {
                bubbles[i].y = 0.94
            }
        }

        // 2. Sink pellets
        for i in pellets.indices {
            pellets[i].y += pellets[i].vy * clampedDt
        }
        pellets.removeAll { $0.y >= 0.95 }

        // 3. Steer koi toward nearest pellet (or gentle curved roaming) & handle growth/spawning
        var spawnedBabies: [AquariumKoi] = []
        for i in fishes.indices {
            if let nearestIdx = nearestPelletIndex(to: fishes[i]) {
                let target = pellets[nearestIdx]
                let dx = target.x - fishes[i].x
                let dy = target.y - fishes[i].y
                let dist = hypot(dx, dy)
                if dist < 0.06 {
                    // Eat pellet
                    pellets.remove(at: nearestIdx)
                    fishes[i].scale = min(Self.maxScale, fishes[i].scale + Self.growthPerPellet)
                    if fishes[i].scale >= Self.maxScale - 0.0001 && !fishes[i].hasSpawnedAtMax {
                        fishes[i].hasSpawnedAtMax = true
                        if fishes.count + spawnedBabies.count < Self.maxFishCount {
                            let baby = AquariumKoi(
                                id: "koi-\(nextFishSeq)",
                                species: fishes[i].species,
                                x: fishes[i].x,
                                y: min(0.85, fishes[i].y + 0.05),
                                vx: -fishes[i].vx,
                                vy: 0.012,
                                scale: Self.babyScale,
                                lane: fishes[i].lane == .back ? .front : .back,
                                hasSpawnedAtMax: false
                            )
                            nextFishSeq += 1
                            spawnedBabies.append(baby)
                        }
                    }
                } else {
                    let speed = 0.14 * Self.defaultPaceMultiplier
                    fishes[i].vx = (dx / dist) * speed
                    fishes[i].vy = (dy / dist) * speed
                }
            }

            fishes[i].x += fishes[i].vx * clampedDt
            fishes[i].y += fishes[i].vy * clampedDt

            if fishes[i].x < 0.10 {
                fishes[i].x = 0.10
                fishes[i].vx = abs(fishes[i].vx)
            } else if fishes[i].x > 0.90 {
                fishes[i].x = 0.90
                fishes[i].vx = -abs(fishes[i].vx)
            }

            if fishes[i].y < 0.18 {
                fishes[i].y = 0.18
                fishes[i].vy = abs(fishes[i].vy)
            } else if fishes[i].y > 0.84 {
                fishes[i].y = 0.84
                fishes[i].vy = -abs(fishes[i].vy)
            }
        }

        fishes.append(contentsOf: spawnedBabies)
    }

    private func nearestPelletIndex(to fish: AquariumKoi) -> Int? {
        guard !pellets.isEmpty else { return nil }
        var bestIndex: Int?
        var bestDist = Double.greatestFiniteMagnitude
        for (idx, p) in pellets.enumerated() {
            let d = hypot(p.x - fish.x, p.y - fish.y)
            if d < bestDist {
                bestDist = d
                bestIndex = idx
            }
        }
        return bestIndex
    }
}

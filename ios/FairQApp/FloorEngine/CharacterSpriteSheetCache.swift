import CoreGraphics
import Foundation
import UIKit

public struct CharactersManifest: Codable, Equatable, Sendable {
    public struct SheetSpec: Codable, Equatable, Sendable {
        public let file: String
        public let frameW: Int
        public let frameH: Int
        public let frameCount: Int
        public let fps: Int

        enum CodingKeys: String, CodingKey {
            case file
            case frameW = "frame_w"
            case frameH = "frame_h"
            case frameCount = "frame_count"
            case fps
        }
    }

    public let schemaVersion: String
    public let format: String
    public let scale: Double
    public let pivotPx: ManifestPoint
    public let fishPivotPx: ManifestPoint
    public let techs: [String: [String: [String: SheetSpec]]]
    public let clients: [String: [String: [String: SheetSpec]]]
    public let fish: [String: [String: SheetSpec]]
    public let avatars2d: [String: String]

    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case format
        case scale
        case pivotPx = "pivot_px"
        case fishPivotPx = "fish_pivot_px"
        case techs
        case clients
        case fish
        case avatars2d = "avatars_2d"
    }
}

public struct LoadedSpriteSheet {
    public let image: CGImage
    public let frameW: Int
    public let frameH: Int
    public let frameCount: Int
    public let fps: Int
    /// Logical `@1x` frame size in points (`frameW / scale`, `frameH / scale`).
    public let frameSizePt: CGSize
    /// Logical `@1x` anchor pivot in points.
    public let pivotPt: CGPoint
    public let flipX: Bool

    /// Returns the pixel source rect inside the horizontal sprite sheet for `frameIndex`.
    public func sourcePixelRect(for frameIndex: Int) -> CGRect {
        let clamped = abs(frameIndex) % max(1, frameCount)
        return CGRect(x: clamped * frameW, y: 0, width: frameW, height: frameH)
    }

    public func croppedFrame(at frameIndex: Int) -> CGImage? {
        image.cropping(to: sourcePixelRect(for: frameIndex))
    }
}

/// Memory-bounded `@2x` PNG sprite-sheet texture cache designed for Pro 25-tech safety:
/// - Only canonical `SE` and `NW` sheets are loaded from disk; `SW` and `NE` use GPU horizontal mirror.
/// - Core sheets (`idle`, `walk`, `seated_work`, `seated_happy`) are state-scoped per active tech.
/// - Tap-reaction sheets (`wave`, `air_kiss`, `balloon`, `tickled`, `dodge`) are lazy-loaded with LRU eviction.
/// - Neutral client presets (`client_f_01..02`, `client_m_01..02`) are pooled and shared across all clients.
/// - Koi swim sheets and 2D bust portraits (`avatars_2d/`) are cached once on load.
public final class CharacterSpriteSheetCache: @unchecked Sendable {
    public static let tapReactionAnims: Set<String> = ["wave", "air_kiss", "balloon", "tickled", "dodge"]
    public static let neutralClientPresetIds: [String] = ["client_f_01", "client_f_02", "client_m_01", "client_m_02"]

    public let manifest: CharactersManifest
    public let maxTapReactionEntries: Int

    private let assetsRootURL: URL
    private let lock = NSLock()
    private var coreTechCache: [String: LoadedSpriteSheet] = [:]
    private var tapReactionCache: [String: LoadedSpriteSheet] = [:]
    private var tapReactionLRUOrder: [String] = []
    private var clientPoolCache: [String: LoadedSpriteSheet] = [:]
    private var fishCache: [String: LoadedSpriteSheet] = [:]
    private var bustAvatarCache: [String: CGImage] = [:]

    public init(assetsRootURL: URL, maxTapReactionEntries: Int = 12) throws {
        self.assetsRootURL = assetsRootURL
        self.maxTapReactionEntries = max(1, maxTapReactionEntries)
        let manifestURL = assetsRootURL.appendingPathComponent("characters/characters_manifest.json")
        let data = try Data(contentsOf: manifestURL)
        self.manifest = try JSONDecoder().decode(CharactersManifest.self, from: data)
    }

    public static func fromMainBundle(bundle: Bundle = .main) throws -> CharacterSpriteSheetCache {
        guard let assetsURL = bundle.url(forResource: "Assets", withExtension: nil) else {
            throw NSError(domain: "CharacterSpriteSheetCache", code: 1, userInfo: [NSLocalizedDescriptionKey: "Assets folder not found in bundle"])
        }
        return try CharacterSpriteSheetCache(assetsRootURL: assetsURL)
    }

    public var cachedTapReactionCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return tapReactionCache.count
    }

    public var cachedCoreTechCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return coreTechCache.count
    }

    public func techSheet(presetId: String, anim: String, angle: IsometricAngle) -> LoadedSpriteSheet? {
        let mapping = angle.canonicalMirrorMapping
        let cacheKey = "\(presetId)::\(anim)::\(mapping.canonical.rawValue)"
        let isTapReaction = Self.tapReactionAnims.contains(anim)

        lock.lock()
        if isTapReaction, let hit = tapReactionCache[cacheKey] {
            touchLRU(cacheKey)
            lock.unlock()
            return withMirror(hit, flipX: mapping.flipX)
        } else if !isTapReaction, let hit = coreTechCache[cacheKey] {
            lock.unlock()
            return withMirror(hit, flipX: mapping.flipX)
        }
        lock.unlock()

        guard let spec = manifest.techs[presetId]?[anim]?[mapping.canonical.rawValue],
              let sheet = loadSheet(spec: spec, pivotPx: manifest.pivotPx, flipX: false) else {
            return nil
        }

        lock.lock()
        if isTapReaction {
            tapReactionCache[cacheKey] = sheet
            touchLRU(cacheKey)
            while tapReactionLRUOrder.count > maxTapReactionEntries {
                let oldest = tapReactionLRUOrder.removeFirst()
                tapReactionCache.removeValue(forKey: oldest)
            }
        } else {
            coreTechCache[cacheKey] = sheet
        }
        lock.unlock()

        return withMirror(sheet, flipX: mapping.flipX)
    }

    public func clientSheet(clientPresetId: String, anim: String, angle: IsometricAngle) -> LoadedSpriteSheet? {
        let mapping = angle.canonicalMirrorMapping
        let cacheKey = "\(clientPresetId)::\(anim)::\(mapping.canonical.rawValue)"

        lock.lock()
        if let hit = clientPoolCache[cacheKey] {
            lock.unlock()
            return withMirror(hit, flipX: mapping.flipX)
        }
        lock.unlock()

        guard let spec = manifest.clients[clientPresetId]?[anim]?[mapping.canonical.rawValue],
              let sheet = loadSheet(spec: spec, pivotPx: manifest.pivotPx, flipX: false) else {
            return nil
        }

        lock.lock()
        clientPoolCache[cacheKey] = sheet
        lock.unlock()
        return withMirror(sheet, flipX: mapping.flipX)
    }

    public func fishSheet(fishId: String, angle: IsometricAngle) -> LoadedSpriteSheet? {
        let mapping = angle.canonicalMirrorMapping
        let cacheKey = "\(fishId)::\(mapping.canonical.rawValue)"

        lock.lock()
        if let hit = fishCache[cacheKey] {
            lock.unlock()
            return withMirror(hit, flipX: mapping.flipX)
        }
        lock.unlock()

        guard let spec = manifest.fish[fishId]?[mapping.canonical.rawValue],
              let sheet = loadSheet(spec: spec, pivotPx: manifest.fishPivotPx, flipX: false) else {
            return nil
        }

        lock.lock()
        fishCache[cacheKey] = sheet
        lock.unlock()
        return withMirror(sheet, flipX: mapping.flipX)
    }

    public func bustAvatar2D(presetId: String) -> CGImage? {
        lock.lock()
        if let hit = bustAvatarCache[presetId] {
            lock.unlock()
            return hit
        }
        lock.unlock()

        guard let relPath = manifest.avatars2d[presetId] else { return nil }
        let url = assetsRootURL.appendingPathComponent(relPath)
        guard let uiImage = UIImage(contentsOfFile: url.path), let cg = uiImage.cgImage else {
            return nil
        }

        lock.lock()
        bustAvatarCache[presetId] = cg
        lock.unlock()
        return cg
    }

    /// Evicts floor textures for a specific technician (called on Break / Done / soft-delete).
    public func evictTech(presetId: String) {
        let prefix = "\(presetId)::"
        lock.lock()
        coreTechCache = coreTechCache.filter { !$0.key.hasPrefix(prefix) }
        tapReactionCache = tapReactionCache.filter { !$0.key.hasPrefix(prefix) }
        tapReactionLRUOrder.removeAll { $0.hasPrefix(prefix) }
        lock.unlock()
    }

    /// Evicts all floor tech sheets (called on Midnight Auto-Reset or memory warning).
    public func evictAllFloorTechSheets() {
        lock.lock()
        coreTechCache.removeAll()
        tapReactionCache.removeAll()
        tapReactionLRUOrder.removeAll()
        lock.unlock()
    }

    /// Deterministic neutral client preset selection keyed to `rootClientGroupId`.
    public static func pooledClientPresetId(forRootClientGroupId rootId: String) -> String {
        var hash: UInt64 = 5381
        for byte in rootId.utf8 {
            hash = ((hash << 5) &+ hash) &+ UInt64(byte)
        }
        return neutralClientPresetIds[Int(hash % UInt64(neutralClientPresetIds.count))]
    }

    private func touchLRU(_ key: String) {
        tapReactionLRUOrder.removeAll { $0 == key }
        tapReactionLRUOrder.append(key)
    }

    private func withMirror(_ sheet: LoadedSpriteSheet, flipX: Bool) -> LoadedSpriteSheet {
        LoadedSpriteSheet(
            image: sheet.image,
            frameW: sheet.frameW,
            frameH: sheet.frameH,
            frameCount: sheet.frameCount,
            fps: sheet.fps,
            frameSizePt: sheet.frameSizePt,
            pivotPt: sheet.pivotPt,
            flipX: flipX
        )
    }

    private func loadSheet(spec: CharactersManifest.SheetSpec, pivotPx: ManifestPoint, flipX: Bool) -> LoadedSpriteSheet? {
        let url = assetsRootURL.appendingPathComponent(spec.file)
        guard let uiImage = UIImage(contentsOfFile: url.path), let cg = uiImage.cgImage else {
            return nil
        }
        let scale = max(1.0, manifest.scale)
        return LoadedSpriteSheet(
            image: cg,
            frameW: spec.frameW,
            frameH: spec.frameH,
            frameCount: spec.frameCount,
            fps: spec.fps,
            frameSizePt: CGSize(width: Double(spec.frameW) / scale, height: Double(spec.frameH) / scale),
            pivotPt: CGPoint(x: pivotPx.x / scale, y: pivotPx.y / scale),
            flipX: flipX
        )
    }
}

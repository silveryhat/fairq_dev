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
    /// Pre-sliced individual animation frames preserving stable `CGImage` identity for Metal texture caching.
    public let frames: [CGImage]
    public let frameW: Int
    public let frameH: Int
    public let frameCount: Int
    public let fps: Int
    /// Logical `@1x` frame size in points (`frameW / scale`, `frameH / scale`).
    public let frameSizePt: CGSize
    /// Logical `@1x` anchor pivot in points.
    public let pivotPt: CGPoint
    public let flipX: Bool

    public init(
        image: CGImage,
        frames: [CGImage]? = nil,
        frameW: Int,
        frameH: Int,
        frameCount: Int,
        fps: Int,
        frameSizePt: CGSize,
        pivotPt: CGPoint,
        flipX: Bool
    ) {
        self.image = image
        self.frameW = frameW
        self.frameH = frameH
        self.frameCount = frameCount
        self.fps = fps
        self.frameSizePt = frameSizePt
        self.pivotPt = pivotPt
        self.flipX = flipX
        if let frames {
            self.frames = frames
        } else {
            let count = max(1, frameCount)
            var sliced: [CGImage] = []
            sliced.reserveCapacity(count)
            for idx in 0..<count {
                let rect = CGRect(x: idx * frameW, y: 0, width: frameW, height: frameH)
                if let frame = image.cropping(to: rect) {
                    sliced.append(frame)
                }
            }
            self.frames = sliced
        }
    }

    /// Returns the pixel source rect inside the horizontal sprite sheet for `frameIndex`.
    public func sourcePixelRect(for frameIndex: Int) -> CGRect {
        let clamped = abs(frameIndex) % max(1, frameCount)
        return CGRect(x: clamped * frameW, y: 0, width: frameW, height: frameH)
    }

    public func croppedFrame(at frameIndex: Int) -> CGImage? {
        if !frames.isEmpty {
            let clamped = abs(frameIndex) % frames.count
            return frames[clamped]
        }
        return image.cropping(to: sourcePixelRect(for: frameIndex))
    }
}

/// Memory-bounded `@2x` WebP/PNG sprite-sheet texture cache designed for Pro 25-tech safety on 3–4 GB iOS 15 devices:
/// - Only canonical `SE` and `NW` sheets are loaded from disk; `SW` and `NE` use GPU horizontal mirror.
/// - Frames are pre-sliced once on sheet load for zero per-frame `CGImage.cropping(to:)` churn.
/// - Core sheets (`idle`, `walk`, `seated_work`, `seated_happy`) and tap-reaction sheets use bounded LRU eviction.
/// - Automatically purges cached sheets on `UIApplication.didReceiveMemoryWarningNotification`.
public final class CharacterSpriteSheetCache: @unchecked Sendable {
    public static let tapReactionAnims: Set<String> = ["wave", "air_kiss", "balloon", "tickled", "dodge"]
    public static let neutralClientPresetIds: [String] = ["client_f_01", "client_f_02", "client_m_01", "client_m_02"]

    public let manifest: CharactersManifest
    public let maxCoreTechEntries: Int
    public let maxTapReactionEntries: Int

    private let assetsRootURL: URL
    private let lock = NSLock()
    private var coreTechCache: [String: LoadedSpriteSheet] = [:]
    private var coreTechLRUOrder: [String] = []
    private var tapReactionCache: [String: LoadedSpriteSheet] = [:]
    private var tapReactionLRUOrder: [String] = []
    private var clientPoolCache: [String: LoadedSpriteSheet] = [:]
    private var fishCache: [String: LoadedSpriteSheet] = [:]
    private var bustAvatarCache: [String: CGImage] = [:]
    private var memoryWarningObserver: NSObjectProtocol?

    public init(
        assetsRootURL: URL,
        maxTapReactionEntries: Int = 12,
        maxCoreTechEntries: Int = 36
    ) throws {
        self.assetsRootURL = assetsRootURL
        self.maxTapReactionEntries = max(1, maxTapReactionEntries)
        self.maxCoreTechEntries = max(4, maxCoreTechEntries)
        let manifestURL = assetsRootURL.appendingPathComponent("characters/characters_manifest.json")
        let data = try Data(contentsOf: manifestURL)
        self.manifest = try JSONDecoder().decode(CharactersManifest.self, from: data)
        self.memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.handleMemoryWarning()
        }
    }

    deinit {
        if let observer = memoryWarningObserver {
            NotificationCenter.default.removeObserver(observer)
        }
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
            touchTapLRU(cacheKey)
            lock.unlock()
            return withMirror(hit, flipX: mapping.flipX)
        } else if !isTapReaction, let hit = coreTechCache[cacheKey] {
            touchCoreLRU(cacheKey)
            lock.unlock()
            return withMirror(hit, flipX: mapping.flipX)
        }
        lock.unlock()

        guard let spec = manifest.techs[presetId]?[anim]?[mapping.canonical.rawValue],
              let sheet = loadSheet(spec: spec, pivotPx: manifest.pivotPx, flipX: false) else {
            NSLog("[FairQ Floor] Missing tech sprite sheet: %@/%@/%@", presetId, anim, mapping.canonical.rawValue)
            return nil
        }

        lock.lock()
        if isTapReaction {
            tapReactionCache[cacheKey] = sheet
            touchTapLRU(cacheKey)
            while tapReactionLRUOrder.count > maxTapReactionEntries {
                let oldest = tapReactionLRUOrder.removeFirst()
                tapReactionCache.removeValue(forKey: oldest)
            }
        } else {
            coreTechCache[cacheKey] = sheet
            touchCoreLRU(cacheKey)
            while coreTechLRUOrder.count > maxCoreTechEntries {
                let oldest = coreTechLRUOrder.removeFirst()
                coreTechCache.removeValue(forKey: oldest)
            }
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
            NSLog("[FairQ Floor] Missing client sprite sheet: %@/%@/%@", clientPresetId, anim, mapping.canonical.rawValue)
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
            NSLog("[FairQ Floor] Missing fish sprite sheet: %@/%@", fishId, mapping.canonical.rawValue)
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
            NSLog("[FairQ Floor] Failed loading 2D bust avatar: %@", relPath)
            return nil
        }

        lock.lock()
        bustAvatarCache[presetId] = cg
        lock.unlock()
        return cg
    }

    /// Evicts floor textures for a specific technician (called on Break / Done / soft-delete when no other active tech shares the preset).
    public func evictTech(presetId: String) {
        let prefix = "\(presetId)::"
        lock.lock()
        coreTechCache = coreTechCache.filter { !$0.key.hasPrefix(prefix) }
        coreTechLRUOrder.removeAll { $0.hasPrefix(prefix) }
        tapReactionCache = tapReactionCache.filter { !$0.key.hasPrefix(prefix) }
        tapReactionLRUOrder.removeAll { $0.hasPrefix(prefix) }
        lock.unlock()
    }

    /// Evicts cached tech sheets whose preset is not currently active on the floor.
    public func evictUnusedTechPresets(keeping activePresets: Set<String>) {
        lock.lock()
        coreTechCache = coreTechCache.filter { key, _ in
            guard let preset = key.split(separator: ":").first else { return false }
            return activePresets.contains(String(preset))
        }
        coreTechLRUOrder.removeAll { key in
            guard let preset = key.split(separator: ":").first else { return true }
            return !activePresets.contains(String(preset))
        }
        tapReactionCache = tapReactionCache.filter { key, _ in
            guard let preset = key.split(separator: ":").first else { return false }
            return activePresets.contains(String(preset))
        }
        tapReactionLRUOrder.removeAll { key in
            guard let preset = key.split(separator: ":").first else { return true }
            return !activePresets.contains(String(preset))
        }
        lock.unlock()
    }

    /// Evicts all floor tech sheets (called on Midnight Auto-Reset, Factory Reset, or memory warning).
    public func evictAllFloorTechSheets() {
        lock.lock()
        coreTechCache.removeAll()
        coreTechLRUOrder.removeAll()
        tapReactionCache.removeAll()
        tapReactionLRUOrder.removeAll()
        lock.unlock()
    }

    private func handleMemoryWarning() {
        lock.lock()
        tapReactionCache.removeAll()
        tapReactionLRUOrder.removeAll()
        coreTechCache.removeAll()
        coreTechLRUOrder.removeAll()
        clientPoolCache.removeAll()
        lock.unlock()
        UniformTintProcessor.clearCache()
    }

    /// Deterministic neutral client preset selection keyed to `rootClientGroupId`.
    public static func pooledClientPresetId(forRootClientGroupId rootId: String) -> String {
        var hash: UInt64 = 5381
        for byte in rootId.utf8 {
            hash = ((hash << 5) &+ hash) &+ UInt64(byte)
        }
        return neutralClientPresetIds[Int(hash % UInt64(neutralClientPresetIds.count))]
    }

    private func touchCoreLRU(_ key: String) {
        coreTechLRUOrder.removeAll { $0 == key }
        coreTechLRUOrder.append(key)
    }

    private func touchTapLRU(_ key: String) {
        tapReactionLRUOrder.removeAll { $0 == key }
        tapReactionLRUOrder.append(key)
    }

    private func withMirror(_ sheet: LoadedSpriteSheet, flipX: Bool) -> LoadedSpriteSheet {
        LoadedSpriteSheet(
            image: sheet.image,
            frames: sheet.frames,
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
            NSLog("[FairQ Floor] Failed decoding sprite sheet file: %@", spec.file)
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

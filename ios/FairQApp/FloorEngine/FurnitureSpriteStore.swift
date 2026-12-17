import CoreGraphics
import Foundation
import UIKit

public enum IsometricAngle: String, Codable, CaseIterable, Sendable {
    case se = "SE"
    case sw = "SW"
    case nw = "NW"
    case ne = "NE"

    /// Canonical disk angle + horizontal GPU mirror flag (`SW = mirror_x(SE)`, `NE = mirror_x(NW)`).
    public var canonicalMirrorMapping: (canonical: IsometricAngle, flipX: Bool) {
        switch self {
        case .se: return (.se, false)
        case .sw: return (.se, true)
        case .nw: return (.nw, false)
        case .ne: return (.nw, true)
        }
    }

    /// Horizontal mirror opposite (`SE <-> SW`, `NE <-> NW`).
    public var horizontalMirror: IsometricAngle {
        switch self {
        case .se: return .sw
        case .sw: return .se
        case .nw: return .ne
        case .ne: return .nw
        }
    }
}

public struct ManifestPoint: Codable, Equatable, Sendable {
    public let x: Double
    public let y: Double

    public var cgPoint: CGPoint { CGPoint(x: x, y: y) }
}

public struct FurnitureManifest: Codable, Equatable, Sendable {
    public struct TileSize: Codable, Equatable, Sendable {
        public let width: Double
        public let height: Double
    }

    public struct AngleEntry: Codable, Equatable, Sendable {
        public let file: String
        public let w: Double
        public let h: Double
        public let pivotPx: ManifestPoint

        enum CodingKeys: String, CodingKey {
            case file, w, h
            case pivotPx = "pivot_px"
        }
    }

    public struct AssetEntry: Codable, Equatable, Sendable {
        public let category: String
        public let layerRole: String
        public let canonicalAngles: [String]
        public let source3d: Bool?
        public let angles: [String: AngleEntry]

        enum CodingKeys: String, CodingKey {
            case category
            case layerRole = "layer_role"
            case canonicalAngles = "canonical_angles"
            case source3d = "source_3d"
            case angles
        }
    }

    public let schemaVersion: String
    public let projection: String
    public let tileSizePx: TileSize
    public let outlineHex: String
    public let assets: [String: AssetEntry]

    enum CodingKeys: String, CodingKey {
        case schemaVersion = "schema_version"
        case projection
        case tileSizePx = "tile_size_px"
        case outlineHex = "outline_hex"
        case assets
    }
}

public struct LoadedFurnitureSprite {
    public let image: CGImage
    /// Logical `@1x` size in points.
    public let sizePt: CGSize
    /// Logical `@1x` anchor pivot in points.
    public let pivotPt: CGPoint
    public let flipX: Bool
}

/// Loads and caches `@1x/@2x/@3x` canonical furniture PNGs and `furniture_manifest.json`
/// with zero per-frame PNG decoding.
public final class FurnitureSpriteStore: @unchecked Sendable {
    public let manifest: FurnitureManifest
    private let assetsRootURL: URL
    private let preferredScale: Int
    private let lock = NSLock()
    private var cache: [String: LoadedFurnitureSprite] = [:]

    public init(assetsRootURL: URL, preferredScale: Int = 2) throws {
        self.assetsRootURL = assetsRootURL
        self.preferredScale = min(max(preferredScale, 1), 3)
        let manifestURL = assetsRootURL.appendingPathComponent("furniture/furniture_manifest.json")
        let data = try Data(contentsOf: manifestURL)
        self.manifest = try JSONDecoder().decode(FurnitureManifest.self, from: data)
    }

    public static func fromMainBundle(bundle: Bundle = .main) throws -> FurnitureSpriteStore {
        guard let assetsURL = bundle.url(forResource: "Assets", withExtension: nil) else {
            throw NSError(domain: "FurnitureSpriteStore", code: 1, userInfo: [NSLocalizedDescriptionKey: "Assets folder not found in bundle"])
        }
        return try FurnitureSpriteStore(assetsRootURL: assetsURL)
    }

    public func sprite(id: String, angle: IsometricAngle) -> LoadedFurnitureSprite? {
        let cacheKey = "\(id)_\(angle.rawValue)"
        lock.lock()
        if let hit = cache[cacheKey] {
            lock.unlock()
            return hit
        }
        lock.unlock()

        guard let asset = manifest.assets[id] else { return nil }

        let resolvedEntry: FurnitureManifest.AngleEntry
        let flipX: Bool
        if let direct = asset.angles[angle.rawValue] {
            resolvedEntry = direct
            flipX = false
        } else if let mirrored = asset.angles[angle.horizontalMirror.rawValue] {
            resolvedEntry = mirrored
            flipX = true
        } else {
            let mapping = angle.canonicalMirrorMapping
            guard let fallback = asset.angles[mapping.canonical.rawValue] ?? asset.angles.values.first else {
                return nil
            }
            resolvedEntry = fallback
            flipX = mapping.flipX
        }

        guard let cgImage = loadScaledCGImage(relativePath: resolvedEntry.file) else {
            return nil
        }

        let loaded = LoadedFurnitureSprite(
            image: cgImage,
            sizePt: CGSize(width: resolvedEntry.w, height: resolvedEntry.h),
            pivotPt: resolvedEntry.pivotPx.cgPoint,
            flipX: flipX
        )

        lock.lock()
        cache[cacheKey] = loaded
        lock.unlock()
        return loaded
    }

    public func evictAll() {
        lock.lock()
        cache.removeAll()
        lock.unlock()
    }

    private func loadScaledCGImage(relativePath: String) -> CGImage? {
        let baseURL = assetsRootURL.appendingPathComponent(relativePath)
        let ext = baseURL.pathExtension
        let stem = baseURL.deletingPathExtension().path

        let candidates: [URL]
        switch preferredScale {
        case 3:
            candidates = [
                URL(fileURLWithPath: "\(stem)@3x.\(ext)"),
                URL(fileURLWithPath: "\(stem)@2x.\(ext)"),
                baseURL
            ]
        case 2:
            candidates = [
                URL(fileURLWithPath: "\(stem)@2x.\(ext)"),
                baseURL,
                URL(fileURLWithPath: "\(stem)@3x.\(ext)")
            ]
        default:
            candidates = [
                baseURL,
                URL(fileURLWithPath: "\(stem)@2x.\(ext)")
            ]
        }

        for url in candidates where FileManager.default.fileExists(atPath: url.path) {
            if let uiImage = UIImage(contentsOfFile: url.path), let cg = uiImage.cgImage {
                return cg
            }
        }
        return nil
    }
}

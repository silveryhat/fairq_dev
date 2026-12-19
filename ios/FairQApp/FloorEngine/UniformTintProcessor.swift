import CoreGraphics
import Foundation

/// Recolors only the clothing region of a character sprite to the salon's chosen uniform hex color,
/// preserving head/face/hair, hands/skin tones, dark `#4A3528` outlines, and 3D cloth fold shading.
public enum UniformTintProcessor {
    private static let cacheLock = NSLock()
    private static var cache: [String: CGImage] = [:]
    private static var cacheOrder: [String] = []
    private static var lastCachedHex: String?
    private static let maxCacheEntries = 512

    /// Parses `#RRGGBB` or `RRGGBB` into normalized `(r, g, b)` components in `0...1`.
    public static func parseHexRGB(_ hex: String) -> (r: Double, g: Double, b: Double)? {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else {
            return nil
        }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return (r, g, b)
    }

    /// Returns a copy of `source` where only the clothing pixels are tinted to `uniformHex`.
    public static func tintedClothingImage(
        from source: CGImage,
        uniformHex: String,
        cacheKey: String? = nil
    ) -> CGImage? {
        if let cacheKey {
            cacheLock.lock()
            let hit = cache[cacheKey]
            cacheLock.unlock()
            if let hit {
                return hit
            }
        }

        guard let target = parseHexRGB(uniformHex) else {
            return source
        }

        let width = source.width
        let height = source.height
        guard width > 0, height > 0 else { return source }

        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue

        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return source
        }

        context.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))

        // 1. Locate non-transparent vertical bounds of the character
        var minY = height
        var maxY = -1
        for y in 0..<height {
            let rowOffset = y * bytesPerRow
            for x in 0..<width {
                if pixels[rowOffset + x * bytesPerPixel + 3] >= 20 {
                    if y < minY { minY = y }
                    if y > maxY { maxY = y }
                }
            }
        }
        guard maxY >= minY else { return source }

        // 2. Clothing band: exclude head/face/hair (top 37%) and shoes (bottom 14%)
        let bboxHeight = Double(maxY - minY + 1)
        let clothingTopY = minY + Int(bboxHeight * 0.37)
        let clothingBottomY = minY + Int(bboxHeight * 0.86)
        guard clothingBottomY > clothingTopY else { return source }

        for y in clothingTopY...min(height - 1, clothingBottomY) {
            let rowOffset = y * bytesPerRow
            for x in 0..<width {
                let idx = rowOffset + x * bytesPerPixel
                let aByte = pixels[idx + 3]
                guard aByte >= 20 else { continue }

                let alpha = Double(aByte) / 255.0
                let r = min(1.0, Double(pixels[idx]) / 255.0 / alpha)
                let g = min(1.0, Double(pixels[idx + 1]) / 255.0 / alpha)
                let b = min(1.0, Double(pixels[idx + 2]) / 255.0 / alpha)

                let lum = 0.299 * r + 0.587 * g + 0.114 * b

                // Preserve dark hand-drawn outlines and deepest crevices
                guard lum >= 0.22 else { continue }

                // Preserve skin tones (hands, wrists, forearms, lower neck)
                if isSkinTone(r: r, g: g, b: b) {
                    continue
                }

                // Luminance-preserving tint keeps 3D cloth folds natural
                let shade = 0.45 + 0.85 * lum
                let shadedR = min(1.0, max(0.0, target.r * shade))
                let shadedG = min(1.0, max(0.0, target.g * shade))
                let shadedB = min(1.0, max(0.0, target.b * shade))

                let outR = shadedR * 0.85 + r * 0.15
                let outG = shadedG * 0.85 + g * 0.15
                let outB = shadedB * 0.85 + b * 0.15

                pixels[idx] = UInt8(min(255.0, max(0.0, (outR * alpha * 255.0).rounded())))
                pixels[idx + 1] = UInt8(min(255.0, max(0.0, (outG * alpha * 255.0).rounded())))
                pixels[idx + 2] = UInt8(min(255.0, max(0.0, (outB * alpha * 255.0).rounded())))
            }
        }

        let result = context.makeImage()
        if let cacheKey, let result {
            storeInCache(image: result, key: cacheKey, hex: uniformHex)
        }
        return result ?? source
    }

    /// Clears the in-memory uniform tint cache (useful for tests or memory pressure).
    public static func clearCache() {
        cacheLock.lock()
        cache.removeAll()
        cacheOrder.removeAll()
        lastCachedHex = nil
        cacheLock.unlock()
    }

    private static func isSkinTone(r: Double, g: Double, b: Double) -> Bool {
        guard r > g && g >= b * 0.92 else { return false }
        let maxC = max(r, max(g, b))
        let minC = min(r, min(g, b))
        let delta = maxC - minC
        guard maxC > 0.36, delta > 0.04 else { return false }

        let sat = delta / maxC
        guard sat >= 0.14 && sat <= 0.68 else { return false }

        let hue: Double
        if maxC == r {
            var h = 60.0 * ((g - b) / delta)
            if h < 0 { h += 360.0 }
            hue = h
        } else if maxC == g {
            hue = 60.0 * (((b - r) / delta) + 2.0)
        } else {
            hue = 60.0 * (((r - g) / delta) + 4.0)
        }

        return hue >= 8.0 && hue <= 48.0
    }

    private static func storeInCache(image: CGImage, key: String, hex: String) {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        let normalizedHex = hex.uppercased()
        if let prev = lastCachedHex, prev != normalizedHex {
            cache.removeAll()
            cacheOrder.removeAll()
        }
        lastCachedHex = normalizedHex
        if cache[key] == nil {
            cacheOrder.append(key)
            if cacheOrder.count > maxCacheEntries, let oldest = cacheOrder.first {
                cacheOrder.removeFirst()
                cache.removeValue(forKey: oldest)
            }
        }
        cache[key] = image
    }
}

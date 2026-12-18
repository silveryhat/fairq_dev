import SwiftUI

/// Visual palette and typography matching `shared/concept_salon.png` (warm spa aesthetic).
public enum FairQTheme {
    public static let ivoryBackground = Color(red: 250 / 255, green: 243 / 255, blue: 232 / 255) // #FAF3E8
    public static let cardSurface = Color(red: 255 / 255, green: 253 / 255, blue: 249 / 255)     // #FFFDF9
    public static let busyCardSurface = Color(red: 247 / 255, green: 239 / 255, blue: 228 / 255) // #F7EFE4
    public static let onBreakCardSurface = Color(red: 239 / 255, green: 234 / 255, blue: 228 / 255)
    public static let chromeSurface = Color(red: 245 / 255, green: 236 / 255, blue: 224 / 255)

    public static let sageTeal = Color(red: 111 / 255, green: 153 / 255, blue: 142 / 255)        // #6F998E
    public static let espresso = Color(red: 74 / 255, green: 53 / 255, blue: 40 / 255)           // #4A3528
    public static let espressoSecondary = Color(red: 122 / 255, green: 99 / 255, blue: 85 / 255)
    public static let borderWarm = Color(red: 228 / 255, green: 214 / 255, blue: 195 / 255)

    public static let upNextCoralBg = Color(red: 247 / 255, green: 214 / 255, blue: 204 / 255)
    public static let upNextCoralText = Color(red: 138 / 255, green: 51 / 255, blue: 36 / 255)
    public static let upNextGoldBg = Color(red: 251 / 255, green: 233 / 255, blue: 196 / 255)
    public static let upNextGoldText = Color(red: 138 / 255, green: 86 / 255, blue: 20 / 255)
    public static let statIdleBg = Color(red: 221 / 255, green: 236 / 255, blue: 231 / 255)
    public static let statIdleText = Color(red: 58 / 255, green: 102 / 255, blue: 91 / 255)
    public static let statLateGrayBg = Color(red: 232 / 255, green: 231 / 255, blue: 228 / 255)
    public static let statLateGrayText = Color(red: 92 / 255, green: 90 / 255, blue: 88 / 255)
    public static let lateAmberBg = Color(red: 245 / 255, green: 229 / 255, blue: 184 / 255)
    public static let lateAmberText = Color(red: 122 / 255, green: 88 / 255, blue: 16 / 255)
    public static let highlightGlow = Color(red: 244 / 255, green: 185 / 255, blue: 123 / 255)
}

/// Renders a technician's cached 2D circular bust portrait from `avatars_2d/<preset_id>@2x.png`.
public struct BustAvatarView: View {
    public let presetId: String
    public let displayName: String
    public let size: CGFloat
    public let cache: CharacterSpriteSheetCache?

    public init(presetId: String, displayName: String, size: CGFloat = 44, cache: CharacterSpriteSheetCache?) {
        self.presetId = presetId
        self.displayName = displayName
        self.size = size
        self.cache = cache
    }

    public var body: some View {
        Group {
            if let cgImage = cache?.bustAvatar2D(presetId: presetId) {
                Image(decorative: cgImage, scale: 2.0)
                    .resizable()
                    .scaledToFill()
                    .scaleEffect(1.18, anchor: .bottom)
            } else {
                ZStack {
                    Circle().fill(FairQTheme.chromeSurface)
                    Text(String(displayName.prefix(1)).uppercased())
                        .font(.system(size: size * 0.42, weight: .bold))
                        .foregroundColor(FairQTheme.espresso)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(
            Circle().stroke(FairQTheme.borderWarm, lineWidth: 1.5)
        )
    }
}

/// Delicate vector lotus petal emblem used as the default salon logo in the header.
private struct SpaLotusEmblemShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let cx = rect.midX
        let baseY = rect.minY + h * 0.78
        var p = Path()

        // Center tall petal
        p.move(to: CGPoint(x: cx, y: baseY))
        p.addQuadCurve(
            to: CGPoint(x: cx, y: rect.minY + h * 0.16),
            control: CGPoint(x: cx - w * 0.24, y: rect.minY + h * 0.46)
        )
        p.addQuadCurve(
            to: CGPoint(x: cx, y: baseY),
            control: CGPoint(x: cx + w * 0.24, y: rect.minY + h * 0.46)
        )

        // Left petal
        p.move(to: CGPoint(x: cx - w * 0.04, y: baseY))
        p.addQuadCurve(
            to: CGPoint(x: rect.minX + w * 0.14, y: rect.minY + h * 0.36),
            control: CGPoint(x: rect.minX + w * 0.14, y: rect.minY + h * 0.68)
        )
        p.addQuadCurve(
            to: CGPoint(x: cx - w * 0.04, y: baseY),
            control: CGPoint(x: cx - w * 0.14, y: rect.minY + h * 0.46)
        )

        // Right petal
        p.move(to: CGPoint(x: cx + w * 0.04, y: baseY))
        p.addQuadCurve(
            to: CGPoint(x: rect.maxX - w * 0.14, y: rect.minY + h * 0.36),
            control: CGPoint(x: cx + w * 0.14, y: rect.minY + h * 0.46)
        )
        p.addQuadCurve(
            to: CGPoint(x: cx + w * 0.04, y: baseY),
            control: CGPoint(x: rect.maxX - w * 0.14, y: rect.minY + h * 0.68)
        )

        return p
    }
}

/// Default boutique nail-spa medallion logo rendered alongside the salon name.
public struct DefaultSalonLogoView: View {
    public let size: CGFloat

    public init(size: CGFloat = 28) {
        self.size = size
    }

    public var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [FairQTheme.cardSurface, FairQTheme.chromeSurface],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            SpaLotusEmblemShape()
                .fill(FairQTheme.sageTeal)
                .padding(size * 0.15)

            Circle()
                .fill(FairQTheme.highlightGlow)
                .frame(width: size * 0.13, height: size * 0.13)
                .offset(y: -size * 0.30)
        }
        .frame(width: size, height: size)
        .overlay(
            Circle().stroke(FairQTheme.sageTeal.opacity(0.45), lineWidth: 1.2)
        )
        .accessibilityHidden(true)
    }
}

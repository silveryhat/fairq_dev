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

import SwiftUI

/// Shared currency formatter for service prices & split previews (`$35` for whole dollars, `$35.50` otherwise).
public enum FairQCurrencyFormat {
    public static func dollars(cents: Int) -> String {
        let value = Double(cents) / 100.0
        if cents % 100 == 0 {
            return String(format: "$%.0f", value)
        }
        return String(format: "$%.2f", value)
    }
}

/// Shared pulsing amber/gold highlight notice banner used for empty-roster guidance
/// and Live Display screen-awake warnings.
public struct FairQGlowingNoticeBanner: View {
    public let systemImage: String
    public let text: String
    public let reduceMotion: Bool
    @State private var isGlowing: Bool = false

    public init(systemImage: String, text: String, reduceMotion: Bool) {
        self.systemImage = systemImage
        self.text = text
        self.reduceMotion = reduceMotion
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(FairQTheme.lateAmberText)
            Text(text)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(FairQTheme.espresso)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FairQTheme.upNextGoldBg)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(
                    FairQTheme.highlightGlow.opacity(isGlowing ? 0.95 : 0.45),
                    lineWidth: isGlowing ? 1.8 : 1.1
                )
        )
        .shadow(
            color: FairQTheme.highlightGlow.opacity(isGlowing ? 0.52 : 0.14),
            radius: isGlowing ? 10 : 3,
            x: 0,
            y: 0
        )
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                isGlowing = true
            }
        }
    }
}

/// Shared 5-picker Salon Floor Design block (Wall Slats, Floor Tile, Water Fountain, Ông Địa Altar,
/// Seasonal Decorations) reused across Salon Settings and Interactive Demo Settings.
public struct FairQFloorDesignPickersView: View {
    @Binding public var wallSlatStyle: WallSlatStyle
    @Binding public var floorTileStyle: FloorTileStyle
    @Binding public var waterFountainStyle: WaterFountainStyle
    @Binding public var ongDiaAltarStyle: OngDiaAltarStyle
    @Binding public var seasonalTheme: SeasonalFloorTheme
    public var onSelect: (() -> Void)?

    @EnvironmentObject private var localization: LocalizationManager

    public init(
        wallSlatStyle: Binding<WallSlatStyle>,
        floorTileStyle: Binding<FloorTileStyle>,
        waterFountainStyle: Binding<WaterFountainStyle>,
        ongDiaAltarStyle: Binding<OngDiaAltarStyle>,
        seasonalTheme: Binding<SeasonalFloorTheme>,
        onSelect: (() -> Void)? = nil
    ) {
        self._wallSlatStyle = wallSlatStyle
        self._floorTileStyle = floorTileStyle
        self._waterFountainStyle = waterFountainStyle
        self._ongDiaAltarStyle = ongDiaAltarStyle
        self._seasonalTheme = seasonalTheme
        self.onSelect = onSelect
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            FairQInlineMenuPickerRow(
                title: localization.string(for: "wall.slats.section"),
                selection: $wallSlatStyle,
                options: [
                    (.warmOak, localization.string(for: "wall.slats.warm_oak")),
                    (.spaceGray, localization.string(for: "wall.slats.space_gray")),
                    (.sageGreen, localization.string(for: "wall.slats.sage_green")),
                    (.warmBeige, localization.string(for: "wall.slats.warm_beige"))
                ],
                onSelect: onSelect
            )

            Divider()

            FairQInlineMenuPickerRow(
                title: localization.string(for: "floor.tile.section"),
                selection: $floorTileStyle,
                options: [
                    (.oakPlank, localization.string(for: "floor.tile.oak_plank")),
                    (.creamMarble, localization.string(for: "floor.tile.cream_marble")),
                    (.blushChecker, localization.string(for: "floor.tile.blush_checker")),
                    (.slatePorcelain, localization.string(for: "floor.tile.slate_porcelain")),
                    (.sageCeramic, localization.string(for: "floor.tile.sage_ceramic")),
                    (.travertineSand, localization.string(for: "floor.tile.travertine_sand"))
                ],
                onSelect: onSelect
            )

            Divider()

            FairQInlineMenuPickerRow(
                title: localization.string(for: "floor.fountain.label"),
                selection: $waterFountainStyle,
                options: [
                    (.none, localization.string(for: "floor.fountain.none")),
                    (.zenBamboo, localization.string(for: "floor.fountain.zen_bamboo")),
                    (.lotusCeramic, localization.string(for: "floor.fountain.lotus_ceramic")),
                    (.terracottaUrn, localization.string(for: "floor.fountain.terracotta_urn")),
                    (.japaneseZen, localization.string(for: "floor.fountain.japanese_zen")),
                    (.karesansuiWaterfall, localization.string(for: "floor.fountain.karesansui_waterfall")),
                    (.chineseBamboo, localization.string(for: "floor.fountain.chinese_bamboo")),
                    (.spinningBall, localization.string(for: "floor.fountain.spinning_ball"))
                ],
                onSelect: onSelect
            )

            Divider()

            FairQInlineMenuPickerRow(
                title: localization.string(for: "floor.altar.label"),
                selection: $ongDiaAltarStyle,
                options: [
                    (.none, localization.string(for: "floor.altar.none")),
                    (.rosewood, localization.string(for: "floor.altar.rosewood")),
                    (.honeyOak, localization.string(for: "floor.altar.honey_oak")),
                    (.creamWalnut, localization.string(for: "floor.altar.cream_walnut"))
                ],
                onSelect: onSelect
            )

            Divider()

            FairQInlineMenuPickerRow(
                title: localization.string(for: "settings.salon.seasonal.label"),
                selection: $seasonalTheme,
                options: [
                    (.none, localization.string(for: "settings.salon.seasonal.none")),
                    (.newYear, localization.string(for: "settings.salon.seasonal.new_year")),
                    (.lunarNewYear, localization.string(for: "settings.salon.seasonal.lunar_new_year")),
                    (.summer, localization.string(for: "settings.salon.seasonal.summer")),
                    (.fall, localization.string(for: "settings.salon.seasonal.fall")),
                    (.halloween, localization.string(for: "settings.salon.seasonal.halloween")),
                    (.winter, localization.string(for: "settings.salon.seasonal.winter"))
                ],
                onSelect: onSelect
            )
        }
    }
}

/// Shared password / secret field with visibility toggle that preserves keyboard focus on eye tap.
public struct FairQPasswordField: View {
    public let placeholder: String
    @Binding public var text: String
    @Binding public var reveal: Bool
    public var onToggleVisibility: (() -> Void)?

    public init(
        placeholder: String,
        text: Binding<String>,
        reveal: Binding<Bool>,
        onToggleVisibility: (() -> Void)? = nil
    ) {
        self.placeholder = placeholder
        self._text = text
        self._reveal = reveal
        self.onToggleVisibility = onToggleVisibility
    }

    public var body: some View {
        HStack(spacing: 8) {
            Group {
                if reveal {
                    TextField(placeholder, text: $text)
                } else {
                    SecureField(placeholder, text: $text)
                }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled(true)

            Button {
                reveal.toggle()
                onToggleVisibility?()
            } label: {
                Image(systemName: reveal ? "eye.slash" : "eye")
                    .foregroundColor(FairQTheme.espressoSecondary)
                    .frame(minWidth: 40, minHeight: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("fairq.keepKeyboardOnTap")
            .accessibilityLabel(reveal ? "Hide password" : "Show password")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(FairQTheme.ivoryBackground)
        .cornerRadius(9)
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(FairQTheme.borderWarm, lineWidth: 1)
        )
    }
}

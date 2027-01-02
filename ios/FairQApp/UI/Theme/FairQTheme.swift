import SwiftUI
import UIKit

public extension Color {
    /// Parses a `#RRGGBB` hex string into a SwiftUI `Color`.
    static func fromHex(_ hex: String, fallback: Color = FairQTheme.sageTeal) -> Color {
        let cleaned = hex.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else {
            return fallback
        }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return Color(red: r, green: g, blue: b)
    }

    /// Converts a SwiftUI `Color` to an uppercase `#RRGGBB` hex string (sRGB-converted for Display-P3 compatibility).
    func toHexString() -> String {
        let uiColor = UIColor(self)
        if let srgbSpace = CGColorSpace(name: CGColorSpace.sRGB),
           let srgbColor = uiColor.cgColor.converted(to: srgbSpace, intent: .defaultIntent, options: nil),
           let components = srgbColor.components,
           components.count >= 3 {
            return String(
                format: "#%02X%02X%02X",
                Int(round(min(max(components[0], 0), 1) * 255)),
                Int(round(min(max(components[1], 0), 1) * 255)),
                Int(round(min(max(components[2], 0), 1) * 255))
            )
        }
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        guard uiColor.getRed(&r, green: &g, blue: &b, alpha: &a) else {
            return "#6F998E"
        }
        return String(
            format: "#%02X%02X%02X",
            Int(round(min(max(r, 0), 1) * 255)),
            Int(round(min(max(g, 0), 1) * 255)),
            Int(round(min(max(b, 0), 1) * 255))
        )
    }
}

/// Selectable interface color themes for Nail Salon FairQ.
public enum InterfaceTheme: String, Codable, CaseIterable, Sendable {
    case warmSpa = "warm_spa"
    case roseQuartz = "rose_quartz"
    case terracottaOlive = "terracotta_olive"
    case lavenderCashmere = "lavender_cashmere"
    case midnightChampagne = "midnight_champagne"
    case noirRose = "noir_rose"
    case midnightSapphire = "midnight_sapphire"

    public var isDark: Bool {
        switch self {
        case .midnightChampagne, .noirRose, .midnightSapphire:
            return true
        case .warmSpa, .roseQuartz, .terracottaOlive, .lavenderCashmere:
            return false
        }
    }

    public var localizationKey: String {
        switch self {
        case .warmSpa: return "theme.warm_spa"
        case .roseQuartz: return "theme.rose_quartz"
        case .terracottaOlive: return "theme.terracotta_olive"
        case .lavenderCashmere: return "theme.lavender_cashmere"
        case .midnightChampagne: return "theme.midnight_champagne"
        case .noirRose: return "theme.noir_rose"
        case .midnightSapphire: return "theme.midnight_sapphire"
        }
    }
}

public struct FairQThemePalette: Sendable {
    public let ivoryBackground: Color
    public let cardSurface: Color
    public let busyCardSurface: Color
    public let onBreakCardSurface: Color
    public let chromeSurface: Color
    public let sageTeal: Color
    public let espresso: Color
    public let espressoSecondary: Color
    public let borderWarm: Color
    public let upNextCoralBg: Color
    public let upNextCoralText: Color
    public let upNextGoldBg: Color
    public let upNextGoldText: Color
    public let statIdleBg: Color
    public let statIdleText: Color
    public let statLateGrayBg: Color
    public let statLateGrayText: Color
    public let lateAmberBg: Color
    public let lateAmberText: Color
    public let highlightGlow: Color

    private static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color {
        Color(red: r / 255, green: g / 255, blue: b / 255)
    }

    public static func palette(for theme: InterfaceTheme) -> FairQThemePalette {
        switch theme {
        case .warmSpa:
            return FairQThemePalette(
                ivoryBackground: rgb(250, 243, 232),
                cardSurface: rgb(255, 253, 249),
                busyCardSurface: rgb(247, 239, 228),
                onBreakCardSurface: rgb(239, 234, 228),
                chromeSurface: rgb(245, 236, 224),
                sageTeal: rgb(111, 153, 142),
                espresso: rgb(74, 53, 40),
                espressoSecondary: rgb(122, 99, 85),
                borderWarm: rgb(228, 214, 195),
                upNextCoralBg: rgb(247, 214, 204),
                upNextCoralText: rgb(138, 51, 36),
                upNextGoldBg: rgb(251, 233, 196),
                upNextGoldText: rgb(138, 86, 20),
                statIdleBg: rgb(221, 236, 231),
                statIdleText: rgb(58, 102, 91),
                statLateGrayBg: rgb(232, 231, 228),
                statLateGrayText: rgb(92, 90, 88),
                lateAmberBg: rgb(245, 229, 184),
                lateAmberText: rgb(122, 88, 16),
                highlightGlow: rgb(244, 185, 123)
            )
        case .roseQuartz:
            return FairQThemePalette(
                ivoryBackground: rgb(251, 246, 244),
                cardSurface: rgb(255, 253, 252),
                busyCardSurface: rgb(244, 234, 232),
                onBreakCardSurface: rgb(236, 228, 226),
                chromeSurface: rgb(246, 236, 234),
                sageTeal: rgb(168, 100, 110),
                espresso: rgb(70, 50, 53),
                espressoSecondary: rgb(123, 97, 101),
                borderWarm: rgb(229, 211, 208),
                upNextCoralBg: rgb(249, 223, 216),
                upNextCoralText: rgb(138, 60, 70),
                upNextGoldBg: rgb(249, 223, 216),
                upNextGoldText: rgb(138, 60, 70),
                statIdleBg: rgb(228, 236, 232),
                statIdleText: rgb(65, 99, 87),
                statLateGrayBg: rgb(234, 229, 229),
                statLateGrayText: rgb(97, 88, 90),
                lateAmberBg: rgb(247, 228, 198),
                lateAmberText: rgb(123, 86, 27),
                highlightGlow: rgb(230, 169, 151)
            )
        case .terracottaOlive:
            return FairQThemePalette(
                ivoryBackground: rgb(248, 242, 236),
                cardSurface: rgb(255, 253, 249),
                busyCardSurface: rgb(243, 230, 221),
                onBreakCardSurface: rgb(234, 224, 217),
                chromeSurface: rgb(244, 233, 223),
                sageTeal: rgb(184, 101, 75),
                espresso: rgb(72, 50, 38),
                espressoSecondary: rgb(122, 96, 82),
                borderWarm: rgb(227, 207, 193),
                upNextCoralBg: rgb(247, 223, 194),
                upNextCoralText: rgb(138, 71, 34),
                upNextGoldBg: rgb(247, 223, 194),
                upNextGoldText: rgb(138, 71, 34),
                statIdleBg: rgb(227, 233, 222),
                statIdleText: rgb(74, 94, 62),
                statLateGrayBg: rgb(232, 227, 223),
                statLateGrayText: rgb(94, 87, 82),
                lateAmberBg: rgb(245, 226, 184),
                lateAmberText: rgb(122, 85, 18),
                highlightGlow: rgb(236, 157, 114)
            )
        case .lavenderCashmere:
            return FairQThemePalette(
                ivoryBackground: rgb(246, 244, 247),
                cardSurface: rgb(254, 252, 255),
                busyCardSurface: rgb(236, 231, 239),
                onBreakCardSurface: rgb(227, 223, 230),
                chromeSurface: rgb(239, 234, 242),
                sageTeal: rgb(120, 98, 132),
                espresso: rgb(60, 47, 61),
                espressoSecondary: rgb(109, 94, 112),
                borderWarm: rgb(217, 208, 223),
                upNextCoralBg: rgb(243, 225, 196),
                upNextCoralText: rgb(115, 79, 28),
                upNextGoldBg: rgb(243, 225, 196),
                upNextGoldText: rgb(115, 79, 28),
                statIdleBg: rgb(225, 236, 231),
                statIdleText: rgb(62, 99, 86),
                statLateGrayBg: rgb(229, 227, 232),
                statLateGrayText: rgb(90, 86, 96),
                lateAmberBg: rgb(244, 226, 190),
                lateAmberText: rgb(117, 82, 24),
                highlightGlow: rgb(226, 172, 107)
            )
        case .midnightChampagne:
            return FairQThemePalette(
                ivoryBackground: rgb(20, 19, 22),
                cardSurface: rgb(30, 28, 33),
                busyCardSurface: rgb(39, 36, 42),
                onBreakCardSurface: rgb(26, 24, 29),
                chromeSurface: rgb(36, 33, 40),
                sageTeal: rgb(158, 123, 59),
                espresso: rgb(243, 239, 232),
                espressoSecondary: rgb(179, 171, 160),
                borderWarm: rgb(51, 46, 54),
                upNextCoralBg: rgb(61, 35, 32),
                upNextCoralText: rgb(242, 168, 155),
                upNextGoldBg: rgb(59, 48, 27),
                upNextGoldText: rgb(242, 206, 130),
                statIdleBg: rgb(30, 51, 43),
                statIdleText: rgb(138, 209, 183),
                statLateGrayBg: rgb(44, 41, 48),
                statLateGrayText: rgb(180, 174, 168),
                lateAmberBg: rgb(58, 45, 22),
                lateAmberText: rgb(236, 196, 118),
                highlightGlow: rgb(229, 197, 133)
            )
        case .noirRose:
            return FairQThemePalette(
                ivoryBackground: rgb(22, 19, 21),
                cardSurface: rgb(33, 28, 31),
                busyCardSurface: rgb(43, 36, 40),
                onBreakCardSurface: rgb(27, 23, 25),
                chromeSurface: rgb(39, 33, 37),
                sageTeal: rgb(158, 82, 98),
                espresso: rgb(246, 239, 241),
                espressoSecondary: rgb(184, 165, 170),
                borderWarm: rgb(55, 45, 50),
                upNextCoralBg: rgb(64, 34, 41),
                upNextCoralText: rgb(242, 164, 176),
                upNextGoldBg: rgb(58, 46, 30),
                upNextGoldText: rgb(240, 203, 138),
                statIdleBg: rgb(30, 50, 44),
                statIdleText: rgb(140, 205, 183),
                statLateGrayBg: rgb(46, 40, 43),
                statLateGrayText: rgb(184, 172, 176),
                lateAmberBg: rgb(56, 43, 24),
                lateAmberText: rgb(232, 190, 120),
                highlightGlow: rgb(221, 168, 176)
            )
        case .midnightSapphire:
            return FairQThemePalette(
                ivoryBackground: rgb(17, 21, 31),
                cardSurface: rgb(26, 32, 46),
                busyCardSurface: rgb(34, 41, 58),
                onBreakCardSurface: rgb(21, 26, 38),
                chromeSurface: rgb(32, 39, 56),
                sageTeal: rgb(71, 104, 158),
                espresso: rgb(238, 242, 248),
                espressoSecondary: rgb(156, 168, 188),
                borderWarm: rgb(45, 54, 74),
                upNextCoralBg: rgb(59, 35, 38),
                upNextCoralText: rgb(242, 165, 172),
                upNextGoldBg: rgb(54, 47, 30),
                upNextGoldText: rgb(238, 208, 142),
                statIdleBg: rgb(27, 49, 48),
                statIdleText: rgb(134, 207, 196),
                statLateGrayBg: rgb(39, 45, 60),
                statLateGrayText: rgb(168, 178, 196),
                lateAmberBg: rgb(54, 43, 25),
                lateAmberText: rgb(232, 194, 122),
                highlightGlow: rgb(199, 214, 238)
            )
        }
    }
}

/// Persists and publishes the active interface theme across the app.
public final class FairQThemeManager: ObservableObject, @unchecked Sendable {
    public static let shared = FairQThemeManager()
    private static let storageKey = "fairq.interface_theme"
    private let lock = NSLock()
    private var _palette: FairQThemePalette

    @Published public var currentTheme: InterfaceTheme {
        didSet {
            UserDefaults.standard.set(currentTheme.rawValue, forKey: Self.storageKey)
            let next = FairQThemePalette.palette(for: currentTheme)
            lock.lock()
            _palette = next
            lock.unlock()
        }
    }

    public var activePalette: FairQThemePalette {
        lock.lock()
        defer { lock.unlock() }
        return _palette
    }

    private init() {
        let raw = UserDefaults.standard.string(forKey: Self.storageKey)
        let resolved = raw.flatMap(InterfaceTheme.init(rawValue:)) ?? .warmSpa
        self.currentTheme = resolved
        self._palette = FairQThemePalette.palette(for: resolved)
    }
}

/// Visual palette and typography matching `shared/concept_salon.png` (warm spa aesthetic) and user-selected themes.
public enum FairQTheme {
    private static var palette: FairQThemePalette { FairQThemeManager.shared.activePalette }

    public static var ivoryBackground: Color { palette.ivoryBackground }
    public static var cardSurface: Color { palette.cardSurface }
    public static var busyCardSurface: Color { palette.busyCardSurface }
    public static var onBreakCardSurface: Color { palette.onBreakCardSurface }
    public static var chromeSurface: Color { palette.chromeSurface }

    public static var sageTeal: Color { palette.sageTeal }
    public static var espresso: Color { palette.espresso }
    public static var espressoSecondary: Color { palette.espressoSecondary }
    public static var borderWarm: Color { palette.borderWarm }

    public static var upNextCoralBg: Color { palette.upNextCoralBg }
    public static var upNextCoralText: Color { palette.upNextCoralText }
    public static var upNextGoldBg: Color { palette.upNextGoldBg }
    public static var upNextGoldText: Color { palette.upNextGoldText }
    public static var statIdleBg: Color { palette.statIdleBg }
    public static var statIdleText: Color { palette.statIdleText }
    public static var statLateGrayBg: Color { palette.statLateGrayBg }
    public static var statLateGrayText: Color { palette.statLateGrayText }
    public static var lateAmberBg: Color { palette.lateAmberBg }
    public static var lateAmberText: Color { palette.lateAmberText }
    public static var highlightGlow: Color { palette.highlightGlow }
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
    @ObservedObject private var themeManager = FairQThemeManager.shared

    public init(size: CGFloat = 28) {
        self.size = size
    }

    public var body: some View {
        let _ = themeManager.currentTheme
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

/// Theme-matched segmented toggle control highlighting the selected option in the active theme's accent color.
public struct FairQSegmentedControl<Option: Hashable>: View {
    @Binding public var selection: Option
    public let options: [(value: Option, label: String)]
    public var onSelect: (() -> Void)?

    public init(
        selection: Binding<Option>,
        options: [(value: Option, label: String)],
        onSelect: (() -> Void)? = nil
    ) {
        self._selection = selection
        self.options = options
        self.onSelect = onSelect
    }

    public var body: some View {
        HStack(spacing: 4) {
            ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                let isSelected = (selection == option.value)
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        selection = option.value
                    }
                    onSelect?()
                } label: {
                    Text(option.label)
                        .font(.subheadline.weight(isSelected ? .bold : .medium))
                        .foregroundColor(isSelected ? .white : FairQTheme.espresso)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .padding(.horizontal, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isSelected ? FairQTheme.sageTeal : Color.clear)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(FairQTheme.ivoryBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(FairQTheme.borderWarm, lineWidth: 1)
        )
    }
}

/// Sophisticated Salon Settings section card with refined serif header typography and a gentle
/// theme-matched border glow whenever the user interacts with any control inside the section.
public struct SalonSettingsSectionCard<Content: View>: View {
    public let id: String
    public let title: String
    @Binding public var activeSection: String?
    public let content: () -> Content

    public init(
        id: String,
        title: String,
        activeSection: Binding<String?>,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.id = id
        self.title = title
        self._activeSection = activeSection
        self.content = content
    }

    private var isActive: Bool {
        activeSection == id
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Capsule()
                    .fill(isActive ? FairQTheme.sageTeal : FairQTheme.sageTeal.opacity(0.65))
                    .frame(width: 4, height: 22)
                Text(title)
                    .font(.system(size: 19, weight: .semibold, design: .serif))
                    .foregroundColor(FairQTheme.espresso)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }

            Divider()
                .background(FairQTheme.borderWarm.opacity(0.85))

            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(FairQTheme.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(
                    isActive ? FairQTheme.sageTeal.opacity(0.85) : FairQTheme.borderWarm,
                    lineWidth: isActive ? 1.8 : 1
                )
        )
        .shadow(
            color: isActive ? FairQTheme.sageTeal.opacity(0.28) : Color.black.opacity(0.03),
            radius: isActive ? 12 : 4,
            x: 0,
            y: isActive ? 2 : 1
        )
        .shadow(
            color: isActive ? FairQTheme.highlightGlow.opacity(0.22) : Color.clear,
            radius: isActive ? 16 : 0,
            x: 0,
            y: 0
        )
        .animation(.easeOut(duration: 0.22), value: isActive)
        .simultaneousGesture(
            TapGesture().onEnded {
                if activeSection != id {
                    activeSection = id
                }
            }
        )
    }
}

/// Responsive sizing helper for blurred-overlay modals (Create My Salon, Restore Salon,
/// Salon Settings, Technician Portal).
/// - Small / compact screens (< 600pt shortest side) and small tablets (< 900pt width): 92% × 92%
/// - Larger tablet screens (>= 900pt width): 75% × 85%
public enum FairQModalLayout {
    public static func overlaySize(
        for containerSize: CGSize,
        horizontalSizeClass: UserInterfaceSizeClass?,
        verticalSizeClass: UserInterfaceSizeClass?
    ) -> CGSize {
        let isSmallScreenOrSmallTablet = horizontalSizeClass == .compact
            || verticalSizeClass == .compact
            || min(containerSize.width, containerSize.height) < 600
            || containerSize.width < 900
        let widthFactor: CGFloat = isSmallScreenOrSmallTablet ? 0.92 : 0.75
        let heightFactor: CGFloat = isSmallScreenOrSmallTablet ? 0.92 : 0.85
        return CGSize(
            width: containerSize.width * widthFactor,
            height: containerSize.height * heightFactor
        )
    }
}

/// Utility to dismiss the iOS on-screen keyboard immediately after form actions succeed.
public enum FairQKeyboardDismiss {
    public static func dismiss() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

/// Attaches a non-canceling tap recognizer on the host `UIWindow` so tapping any toggle,
/// button, picker, or other section automatically dismisses the on-screen keyboard without
/// interfering with taps inside `UITextField` / `UITextView`.
private struct FairQKeyboardDismissInstaller: UIViewRepresentable {
    func makeUIView(context: Context) -> KeyboardDismissInstallerView {
        KeyboardDismissInstallerView()
    }

    func updateUIView(_ uiView: KeyboardDismissInstallerView, context: Context) {}

    static func dismantleUIView(_ uiView: KeyboardDismissInstallerView, coordinator: ()) {
        uiView.detachTapRecognizer()
    }

    final class KeyboardDismissInstallerView: UIView, UIGestureRecognizerDelegate {
        private static let recognizerName = "FairQAutoDismissKeyboardTap"
        private weak var installedWindow: UIWindow?
        private var installedTap: UITapGestureRecognizer?

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
            backgroundColor = .clear
        }

        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func willMove(toWindow newWindow: UIWindow?) {
            super.willMove(toWindow: newWindow)
            if newWindow == nil {
                detachTapRecognizer()
            }
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard let window else {
                detachTapRecognizer()
                return
            }
            if installedWindow === window, installedTap != nil {
                return
            }
            detachTapRecognizer()
            let alreadyInstalled = window.gestureRecognizers?.contains {
                $0.name == Self.recognizerName
            } ?? false
            guard !alreadyInstalled else { return }

            let tap = UITapGestureRecognizer(target: self, action: #selector(handleWindowTap))
            tap.name = Self.recognizerName
            tap.cancelsTouchesInView = false
            tap.delaysTouchesBegan = false
            tap.delaysTouchesEnded = false
            tap.delegate = self
            window.addGestureRecognizer(tap)
            installedWindow = window
            installedTap = tap
        }

        func detachTapRecognizer() {
            if let tap = installedTap {
                installedWindow?.removeGestureRecognizer(tap)
                tap.delegate = nil
            }
            installedTap = nil
            installedWindow = nil
        }

        @objc private func handleWindowTap() {
            FairQKeyboardDismiss.dismiss()
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            var current: UIView? = touch.view
            while let view = current {
                if view is UITextField || view is UITextView || view.accessibilityIdentifier == "fairq.keepKeyboardOnTap" {
                    return false
                }
                current = view.superview
            }
            return true
        }
    }
}

public extension View {
    /// Automatically dismisses the on-screen keyboard when the user taps outside any text input.
    func fairQAutoDismissKeyboard() -> some View {
        background(
            FairQKeyboardDismissInstaller()
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
        )
    }
}

/// Curated timezone list limited to America and Canada identifiers.
public enum FairQTimeZones {
    public static func americaAndCanadaIdentifiers(including currentId: String? = nil) -> [String] {
        var ids = TimeZone.knownTimeZoneIdentifiers.filter {
            $0.hasPrefix("America/") || $0.hasPrefix("Canada/")
        }
        if let currentId, !currentId.isEmpty, !ids.contains(currentId) {
            ids.insert(currentId, at: 0)
        }
        return ids
    }
}

/// Semi-transparent warm-glow checkmark indicator shown briefly at the center of the screen
/// when a technician or service is successfully created.
public struct FairQDoneToastOverlay: View {
    public let title: String
    public let isVisible: Bool
    @ObservedObject private var themeManager = FairQThemeManager.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(title: String, isVisible: Bool) {
        self.title = title
        self.isVisible = isVisible
    }

    public var body: some View {
        if isVisible {
            let warmGlow = Color(red: 245.0 / 255.0, green: 185.0 / 255.0, blue: 113.0 / 255.0)
            VStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 38, weight: .semibold))
                    .foregroundColor(FairQTheme.sageTeal)
                    .shadow(color: warmGlow.opacity(0.65), radius: 10, x: 0, y: 0)

                Text(title)
                    .font(.headline.bold())
                    .foregroundColor(FairQTheme.espresso)
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 18)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(FairQTheme.cardSurface.opacity(0.86))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(warmGlow.opacity(0.55), lineWidth: 1.2)
            )
            .shadow(color: warmGlow.opacity(0.45), radius: 20, x: 0, y: 0)
            .shadow(color: Color.black.opacity(0.14), radius: 10, x: 4, y: 6)
            .allowsHitTesting(false)
            .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.9)))
        }
    }
}

/// Shared modal chrome matching Salon Settings (`cardSurface` persistent header, warm border divider,
/// `ivoryBackground` body) so every sheet/modal across the app shares a unified design.
public struct FairQModalScaffold<HeaderLeading: View, HeaderTrailing: View, Content: View>: View {
    public let title: String
    public let headerLeading: () -> HeaderLeading
    public let headerTrailing: () -> HeaderTrailing
    public let content: () -> Content
    @ObservedObject private var themeManager = FairQThemeManager.shared

    public init(
        title: String,
        @ViewBuilder headerLeading: @escaping () -> HeaderLeading,
        @ViewBuilder headerTrailing: @escaping () -> HeaderTrailing,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.headerLeading = headerLeading
        self.headerTrailing = headerTrailing
        self.content = content
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text(title)
                    .font(.headline)
                    .foregroundColor(FairQTheme.espresso)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 8)
                HStack(spacing: 8) {
                    headerLeading()
                    headerTrailing()
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(FairQTheme.cardSurface)

            Divider().background(FairQTheme.borderWarm)

            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(FairQTheme.ivoryBackground)
        }
        .background(FairQTheme.ivoryBackground.ignoresSafeArea())
        .preferredColorScheme(themeManager.currentTheme.isDark ? .dark : .light)
        .fairQAutoDismissKeyboard()
    }
}

public extension FairQModalScaffold where HeaderLeading == EmptyView {
    init(
        title: String,
        @ViewBuilder headerTrailing: @escaping () -> HeaderTrailing,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.init(
            title: title,
            headerLeading: { EmptyView() },
            headerTrailing: headerTrailing,
            content: content
        )
    }
}

/// Standard pill button used inside `FairQModalScaffold` headers (`Done`, `Cancel`, `Close`, `Save`).
public struct FairQHeaderPillButton: View {
    public enum Style {
        case primary
        case secondary
    }

    public let title: String
    public let style: Style
    public let isEnabled: Bool
    public let action: () -> Void
    @ObservedObject private var themeManager = FairQThemeManager.shared

    public init(
        _ title: String,
        style: Style = .secondary,
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.style = style
        self.isEnabled = isEnabled
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.bold())
                .foregroundColor(style == .primary ? .white : FairQTheme.espresso)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(backgroundColor)
                .cornerRadius(9)
                .frame(minWidth: 44, minHeight: 40)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }

    private var backgroundColor: Color {
        switch style {
        case .primary:
            return isEnabled ? FairQTheme.sageTeal : FairQTheme.espressoSecondary.opacity(0.35)
        case .secondary:
            return FairQTheme.chromeSurface
        }
    }
}

/// Single-line truncated inline menu picker row that prevents option text from wrapping
/// or overlapping description text on compact portrait screens.
public struct FairQInlineMenuPickerRow<Option: Hashable>: View {
    public let title: String
    @Binding public var selection: Option
    public let options: [(value: Option, label: String)]
    public let isBoldTitle: Bool
    public var onSelect: (() -> Void)?

    public init(
        title: String,
        selection: Binding<Option>,
        options: [(value: Option, label: String)],
        isBoldTitle: Bool = false,
        onSelect: (() -> Void)? = nil
    ) {
        self.title = title
        self._selection = selection
        self.options = options
        self.isBoldTitle = isBoldTitle
        self.onSelect = onSelect
    }

    private var selectedLabel: String {
        options.first(where: { $0.value == selection })?.label ?? ""
    }

    public var body: some View {
        HStack(spacing: 10) {
            Text(title)
                .font(.subheadline.weight(isBoldTitle ? .semibold : .medium))
                .foregroundColor(FairQTheme.espresso)
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(1)

            Spacer(minLength: 8)

            Menu {
                ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                    Button {
                        selection = option.value
                        onSelect?()
                    } label: {
                        if option.value == selection {
                            Label(option.label, systemImage: "checkmark")
                        } else {
                            Text(option.label)
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(selectedLabel)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2.weight(.semibold))
                }
                .foregroundColor(FairQTheme.sageTeal)
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
        }
    }
}

/// Renders a crisp furniture photo icon for Nail Desk or Pedicure Chair from `FurnitureSpriteStore`.
public struct StationIconPhotoView: View {
    public let stationType: StationType
    public let furnitureStore: FurnitureSpriteStore?
    public let size: CGFloat
    @EnvironmentObject private var localization: LocalizationManager

    public init(stationType: StationType, furnitureStore: FurnitureSpriteStore?, size: CGFloat = 34) {
        self.stationType = stationType
        self.furnitureStore = furnitureStore
        self.size = size
    }

    public var body: some View {
        let assetId = (stationType == .pedicure) ? "pedicure_chair_basin" : "nail_desk_unit"
        let stationLabel = localization.string(
            for: stationType == .pedicure ? "settings.services.station.pedicure" : "settings.services.station.nail_desk"
        )
        Group {
            if let sprite = furnitureStore?.sprite(id: assetId, angle: .sw) {
                Image(decorative: sprite.image, scale: 2.0)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(x: sprite.flipX ? -1 : 1, y: 1)
            } else {
                Image(systemName: fallbackSystemIconName)
                    .font(.system(size: size * 0.52, weight: .semibold))
                    .foregroundColor(FairQTheme.sageTeal)
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel(stationLabel)
    }

    private var fallbackSystemIconName: String {
        if stationType == .pedicure {
            if #available(iOS 16.0, *) {
                return "chair.lounge.fill"
            }
            return "sparkles"
        }
        return "tablecells.fill"
    }
}

/// Photo-based Station Location toggle showing Nail Desk and Pedicure Chair furniture images.
public struct StationPhotoSegmentedControl: View {
    @Binding public var selection: StationType
    public let furnitureStore: FurnitureSpriteStore?
    public var onSelect: (() -> Void)?
    @EnvironmentObject private var localization: LocalizationManager

    public init(
        selection: Binding<StationType>,
        furnitureStore: FurnitureSpriteStore?,
        onSelect: (() -> Void)? = nil
    ) {
        self._selection = selection
        self.furnitureStore = furnitureStore
        self.onSelect = onSelect
    }

    public var body: some View {
        HStack(spacing: 6) {
            stationOption(.nailDesk, accessibilityTitle: localization.string(for: "settings.services.station.nail_desk"))
            stationOption(.pedicure, accessibilityTitle: localization.string(for: "settings.services.station.pedicure"))
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(FairQTheme.ivoryBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(FairQTheme.borderWarm, lineWidth: 1)
        )
    }

    private func stationOption(_ station: StationType, accessibilityTitle: String) -> some View {
        let isSelected = (selection == station)
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                selection = station
            }
            onSelect?()
        } label: {
            StationIconPhotoView(
                stationType: station,
                furnitureStore: furnitureStore,
                size: 46
            )
            .frame(maxWidth: .infinity, minHeight: 54)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isSelected ? FairQTheme.sageTeal.opacity(0.18) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .stroke(isSelected ? FairQTheme.sageTeal : Color.clear, lineWidth: 2)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityTitle)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

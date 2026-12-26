---
name: Nail Salon FairQ
description: Warm-spa isometric salon floor and calm, high-legibility front-desk turn-rotation kiosk.
colors:
  ivory-bg: "#FAF3E8"
  card-surface: "#FFFDF9"
  busy-surface: "#F7EFE4"
  on-break-surface: "#EFEAE4"
  chrome-surface: "#F5ECE0"
  sage-teal: "#6F998E"
  espresso: "#4A3528"
  espresso-secondary: "#7A6355"
  border-warm: "#E4D6C3"
  up-next-coral-bg: "#F7D6CC"
  up-next-coral-text: "#8A3324"
  late-amber-bg: "#F5E5B8"
  late-amber-text: "#7A5810"
  highlight-glow: "#F4B97B"
typography:
  ui-headline:
    fontFamily: "SF Pro Rounded / System"
    fontSize: "1.125rem"
    fontWeight: 600
  ui-body:
    fontFamily: "SF Pro / System"
    fontSize: "0.9375rem"
    fontWeight: 600
  ui-caption:
    fontFamily: "SF Pro / System"
    fontSize: "0.75rem"
    fontWeight: 500
  pdf-export:
    fontFamily: "NotoSans-Regular.ttf (bundled OFL)"
    fontSize: "11px"
    fontWeight: 400
rounded:
  sm: "8px"
  md: "10px"
  lg: "12px"
  xl: "14px"
  pill: "9999px"
spacing:
  xs: "6px"
  sm: "8px"
  md: "10px"
  lg: "12px"
  xl: "16px"
components:
  button-primary:
    backgroundColor: "{colors.sage-teal}"
    textColor: "#FFFFFF"
    rounded: "{rounded.md}"
    padding: "10px 14px"
  button-secondary:
    backgroundColor: "{colors.card-surface}"
    textColor: "{colors.espresso}"
    rounded: "{rounded.sm}"
    padding: "8px 12px"
  roster-card-idle:
    backgroundColor: "{colors.card-surface}"
    textColor: "{colors.espresso}"
    rounded: "{rounded.lg}"
    padding: "10px"
  roster-card-busy:
    backgroundColor: "{colors.busy-surface}"
    textColor: "{colors.espresso}"
    rounded: "{rounded.lg}"
    padding: "10px"
  pill-up-next:
    backgroundColor: "{colors.up-next-coral-bg}"
    textColor: "{colors.up-next-coral-text}"
    rounded: "{rounded.pill}"
    padding: "4px 11px"
---

# Design System: Nail Salon FairQ

## Overview
**Creative North Star: "The Warm Spa Front Desk"**
Nail Salon FairQ pairs a sunlit, hand-crafted 2.5D isometric salon floor (`shared/concept_salon.png`) with a calm, unmistakable front-desk rotation roster. Built for busy nail salons on shared iPads and smartphones, every control must be legible at arm's length, quick to tap with wet or gloved hands, and free of cold sterile grays or neon SaaS clutter.

**Key Characteristics:**
- Warm ivory (`#FAF3E8`) and cream (`#FFFDF9`) surfaces anchored by deep espresso (`#4A3528`) ink.
- Single primary interactive accent: muted sage-teal (`#6F998E`), reserved for primary CTAs, active segmented pills, and confirm actions.
- High-legibility status pills (`UP NEXT` coral, `Late` amber) that scan immediately without visual noise.
- Cross-platform parity: every token in `FairQTheme.swift` maps 1:1 to Phase 2 Android Jetpack Compose and `BundledFontPDFExporter` (`NotoSans-Regular.ttf`).

## Colors
Warm, organic spa neutrals with one sage-teal interactive accent and two semantic status tints.

### Primary
- **Sage Teal** (`#6F998E`): Primary CTA buttons (`Assign Service`, `View / Open Queue`, `Done`), active pill toggles, and selected states.

### Neutral
- **Ivory Background** (`#FAF3E8`): Root canvas and roster panel backdrop.
- **Card Surface** (`#FFFDF9`): Idle technician cards, top/bottom chrome bars, and modal cards.
- **Busy Surface** (`#F7EFE4`): Subtle tonal step distinguishing Busy technician cards from Idle cards.
- **On-Break Surface** (`#EFEAE4`): Muted recessed surface for On-Break / Done-for-the-Day cards.
- **Chrome Surface** (`#F5ECE0`): Pill toggle tracks, stat chips, and secondary tip-bar buttons.
- **Espresso** (`#4A3528`): Primary text, headings, and `#4A3528` cel-shaded sprite outlines.
- **Espresso Secondary** (`#7A6355`): Supporting metadata, turn points, and timestamps.
- **Border Warm** (`#E4D6C3`): 1pt warm hairline dividers and card borders.

### Semantic Status
- **UP NEXT Coral** (`#F7D6CC` fill / `#8A3324` text): Highlights the next technician in rotation (Light themes; dark themes use Gold `#3B301B` / `#F2CE82`).
- **Late Amber** (`#F5E5B8` fill / `#7A5810` text): `Late` badge, `Queue: N` badge, and `Paused` badge.
- **Highlight Glow** (`#F4B97B`): 3-second post-action roster card ring and highlight.

### Interface Themes (`FairQThemePalette`, 7 Built-In Palettes)
All 7 themes expose the same semantic token slots and derive Live Queue Display web colors automatically via `Color.toHexString()` (sRGB-converted):
- **Light Themes (4):** **Warm Spa** (`warm_spa`, default: `#FAF3E8` ivory / `#6F998E` sage-teal), **Rose Quartz** (`rose_quartz`: `#FBF6F4` / `#A8646E`), **Terracotta Olive** (`terracotta_olive`: `#F8F2EC` / `#B8654B`), **Lavender Cashmere** (`lavender_cashmere`: `#F6F4F7` / `#786284`).
- **Dark Themes (3):** **Midnight Champagne** (`midnight_champagne`: `#141316` / `#9E7B3B`), **Noir Rose** (`noir_rose`: `#161315` / `#9E5262`), **Midnight Sapphire** (`midnight_sapphire`: `#11151F` / `#47689E`).

## Typography
- **UI Chrome:** System San Francisco (`SF Pro`) with Dynamic Type semantic text styles (`headline`, `subheadline`, `body`, `caption`, `caption2`) so text scales cleanly with iOS Accessibility settings. Use `.monospacedDigit()` on turn points, timers, and stats counters so numbers never jitter.
- **PDF Export:** Exclusively bundled `shared/Fonts/NotoSans-Regular.ttf` for identical Vietnamese diacritics and pagination across iOS and Android.

## Layout
- **iPad (`shortestSide >= 768pt`):** Left 2.5D Salon Floor + Right Roster (`Compact` 270pt, `Normal` 360pt, or `Full` 100% width with floor paused at `0 fps`).
  - **Tablet Width Buckets:** Width `< 900pt` defaults to `Compact` roster density, caps `Full` mode grid at **2 columns**, and sizes modals at `92% × 92%` (`FairQModalLayout`). Width `>= 900pt` defaults to `Normal` density, allows **3 columns** in `Full` mode, and sizes modals at `75% × 85%`. Crossing the `900pt` bucket updates the default density automatically.
- **iPhone Portrait (`< 768pt`):** Top Roster + Bottom Salon Floor (`>= 240pt` height); modals sized `92% × 92%`.
- **iPhone Landscape (`< 768pt`):** Left Roster (`>= 260pt` / ~42% width) + Right Salon Floor.
- **Touch Targets:** Minimum `44x44 pt` hit area on every interactive button, toggle, and modal row (`contentShape(Rectangle())` / `.frame(minHeight: 44)`).

## Elevation & Depth
Flat tonal layering (`#FAF3E8` -> `#FFFDF9` / `#F7EFE4` / `#EFEAE4`) paired with `1pt` `borderWarm` (`#E4D6C3`) strokes. Avoid heavy drop shadows; reserve subtle `highlightGlow` (`#F4B97B`) ring/glow exclusively for the 3-second post-action feedback state.

## Shapes
- **Cards:** `12pt`–`14pt` corner radius (`1pt` `borderWarm` stroke).
- **Buttons:** `8pt`–`10pt` corner radius.
- **Status Badges & Segmented Tracks:** Full `Capsule()` pills.
- **Avatars:** Circular `BustAvatarView` (`36pt` compact, `44pt` normal, `40pt`–`84pt` in modals/portals) with `1.5pt` `borderWarm` ring.

## Components
- **Top Quick Control Bar:** Salon title + `Live | Static` toggle + iPad-only `Compact | Normal | Full` toggle.
- **Stats Bar:** `Served`, `Busy`, `Idle`, `Late` chips + `UP NEXT` coral pill + Bell Chime toggle.
- **Pinned Roster Action Bar:** Equal-width `Assign Service` (Sage Teal primary) and `Clock In` (Card Surface + Sage Teal border).
- **Roster Cards:** Idle (with `UP NEXT` / `Late` + `Break`), Busy (with active service + `Finish` / `Modify` / `Transfer`), On Break (dimmed avatar + `Return`).
- **Bottom Tip Bar:** `Salon Portal`, `Technician Portal`, `Event Log`, and latest localized event summary.

## Do's and Don'ts
- **Do** use Dynamic Type text styles (`.headline`, `.subheadline`, `.caption`) and `.monospacedDigit()` instead of fixed pixel sizes where possible.
- **Do** honor `@Environment(\.accessibilityReduceMotion)` by falling back to gentle opacity/crossfade instead of animated scroll/scale jumps.
- **Do** keep `44x44 pt` minimum touch targets on every button in the Quick Control Bar, Stats Bar, Roster Cards, and Tip Bar.
- **Don't** introduce cold blue/gray Tailwind defaults, glassmorphism blur overlays on cards, or emojis in place of SF Symbols.
- **Don't** show banner ads on the Live Queue Screen, unauthenticated Avatar Picker, or when any PIN/Recovery/Backup/Factory Reset modal is open.

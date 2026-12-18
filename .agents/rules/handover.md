---
trigger: always_on
---
# Nail Salon FairQ — Asset Pipeline & iOS Implementation Handoff Note

> **Last Updated:** 2026-12-18 15:03 EST
> **Sync Method:** Google Drive for Desktop (**Mirror files** mode) + GitHub (`main` branch; Milestones T0–T10 CI green, latest iOS QA batch pushed at `204d71e`; `web/` landing page local/uncommitted)
> **Project Root:** Mirrored `fairq_dev` folder inside Google Drive (local OS path varies between Work PC and Home PC — always run commands from the `fairq_dev` root)
> **Source-of-Truth Docs (Synced):** `fairq_app.md`, `shared/nail_salon_fairq_spec.txt`, `shared/concept_salon.png`, `DESIGN.md`
> **Workspace Rules:** `.agents/rules/handover.md`, `.agents/rules/git_workflow.md` (always confirm before `git commit` / `git push`; never stage local `IMG_*` QA captures)

---

## 0. Cross-PC Workflow & Sync Rules (Google Drive Mirror Mode)
- **Active Automation:** This file lives at `.agents/rules/handover.md` (`trigger: always_on`) and is paired with `.agents/skills/handover/SKILL.md` (`/handover`).
- **Before Closing on Any PC:** Run `/handover`, stop dev servers, close Antigravity so no files remain locked, and wait until Google Drive for Desktop shows **"Everything is up to date"**.
- **Before Starting on the Other PC:** Wait for Google Drive for Desktop to finish syncing (**"Everything is up to date"**), then open the mirrored `fairq_dev` folder in Antigravity and start a new chat.
- **Large Asset Batch Caution:** Rendering/packing (`raw_3d/`, `raw_renders/`, `shared/Assets/`) modifies many PNG/GLB files—allow extra sync time after batch runs before switching PCs.

---

## 1. Environment & Stack
- **Work PC (Verified):** Windows PowerShell (`blender` and `git` on PATH), **Blender 5.3.1** (`C:\Program Files\Blender Foundation\Blender 5.3\blender.exe`), **Python 3.15.3** (`google-genai`, `pillow`, `numpy`), `$env:GEMINI_API_KEY`.
- **Home PC (Verified):** **Blender 5.3.1** (`& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe"`), Python (`pillow`, `numpy`, `cryptography 51.0.1`), Git via PowerShell / GitHub Desktop.
- **UI/UX Tooling:** **Impeccable (`v4.13.16`)** skill in `.agents/skills/impeccable/` + locked design tokens in `DESIGN.md`.
- **Asset Pipeline:** Nano Banana 3 -> Meshy (`.glb`) -> Blender Headless (`blender_render_sprites.py`, `ShaderNodeHoldout`) -> `pack_character_sheets.py` (`@2x` sheets + `characters_manifest.json`). Furniture: 29 non-seating 2D assets (`process_sprites.py`) + 6 3D Meshy seating `.glb`s (`--furniture` -> `@1x/@2x/@3x`).

---

## 2. Current Progress Snapshot

### Completed & Validated Assets (`python build_assets.py --target validate` exits `0`)
- **[DONE]** Concept Art, Furniture (`38/35`, incl. 3 SW Ông Địa altars), Koi (`3/3`), Neutral Clients (`4/4`), Technicians (`12/12`, `262` sprite sheets + 2D busts), iOS App Icon (`1024×1024`), Localization (`en.json`/`vi.json` **`154/154` keys matched**, incl. user's manual Vietnamese edits), Bundled Font (`shared/Fonts/NotoSans-Regular.ttf`).
- **Walk Sprite Shoe Fix (`7ab4a3d`):** All 32 `walk_*@2x.png` sheets re-rendered at **`400×528`** (`FRAME_H_WALK = 528`, pivot locked at `(200, 434)`, worst-case `max_y = 490 / 528`) so trailing shoes never clip at the bottom edge.
- **Clean Chair Outlines (`7ab4a3d`):** `pedicure_chair_basin` and `waiting_massage_chair` restored to their clean original Blender renders (`2.25px @3x` `#4A3528`, `inner_opacity=0.35`) matching `nail_desk_unit` — **do not apply thick manual outline post-processing**.

### iOS Implementation & QA Polish (`802e10a` -> `2d92046`, CI Verified through `2f61aea`)
- **[DONE] Core Milestones T0–T10 + HIG Audit:** Persistence, Crypto/Auth, Queue/LateRule/MidnightReset, StoreKit2/Entitlements, 2.5D Floor Engine, Live Queue & Modals, Onboarding/Sandbox, Owner Hub & PDF Export, Backup/Restore/Factory Reset, Tech Portal.
- **[DONE & PUSHED `7ab4a3d` -> `204d71e`] Device QA Polish, Wall Cutaways, Fountains & Status Pills:**
  - **Floor Engine (`SalonFloorView.swift`, `SalonFloorLayout.swift`):** 6 floor tiles + 4 wall slats (`Warm Oak`, `Space Gray`, `Sage Green`, `Warm Beige`) + 3D cutaway wall end-faces; 1.2× SE Ông Địa altar; **3 animated corner water fountains** (`Zen Stone & Bamboo`, `Cream Ceramic Lotus`, `Terracotta Spa Urn`); **7.0× max zoom**; full-salon free-roam (`eastAisleTx = aquariumTx + 1.95` to avoid tank overlap) with waves & aquarium air-kisses; Static tap lock; toggleable sconces; reception POS tablet & vase; localized aquarium feed toasts.
  - **Roster, Modals & Onboarding:** Color-coded status pills (`Busy` soft coral-red, `Idle` soft sage-green, `Late` soft gray, `UP NEXT` champagne-gold with subtle glow); 20%-wider `Assign`; uniform `Break`/`Return` & card buttons; closer `BustAvatarView`; portrait top blur; Assign single-service delta pts override & Transfer dollar-split slider (`173/173` EN/VI keys); Quick Start `.fairqbackup` restore; `QuickSetupWizardView` green-checkmark checkboxes + VI localization; Apple Offer Code `"Redeem Promo Code"` in Owner Hub; `UIUserInterfaceStyle: Light`.

### Standalone HTML5 Landing Page (`web/` — Built & Browser-Verified, Local/Uncommitted)
- **[DONE] Architecture & Design (`web/index.html`, `web/styles.css`, `web/demo.js`):** Static, zero-build-step site built from `DESIGN.md` + `impeccable` (`Spectral` + `Be Vietnam Pro`, warm spa palette, zero kickers/gradient text/emoji icons) with full live **EN | Tiếng Việt** switcher across all sections, modals, service names, and logs.
- **Hero (`#top`):** Editorial intro + `Download on the App Store` (`#app-store-soon` placeholder toast) & `Try Live Demo` CTAs + **5-Configuration Salon Floor Showcase Carousel** (`1320×810` snapshots rendered from the 2.5D engine showing distinct tiles, slats, fountains, altars & tech poses; prev/next, 1–5 pills, touch swipe). Replaced an earlier Three.js 3D diorama & standalone `#showcase` section per user feedback (unused `web/hero3d.js` + decimated `.glb`s in `web/assets/models/` remain on disk if ever wanted later).
- **Interactive Front-Desk Demo (`#demo`):** Large `1050×740` 2.5D Canvas floor starting spacious with **3 active techs** (`Kevin` idle `UP NEXT`, `Tina` at nail desk, `Hannah` at pedicure chair; `Bebe` off-clock for `+ Clock In`), 2 nail desks, 2 pedicure chairs, 2 waiting chairs (1 client), 1 centered left-wall window, 4 sconces, `0.85×` scaled reception desk/rug inside floor perimeter, aquarium plants centered inside glass, and south-aisle free-roam routing clear of stools & fish tank. Full `Assign` (Walk-In/Appt + delta pts), `Transfer` (dollar split slider), `Finish`, `Break`/`Return`, `Reset`, `Live | Static`, and 4 decor dropdowns.
- **Proof Bands, Avatars & Closing CTA:** 1:10 turn ledger + offline/bilingual/Owner Hub band, `1.34×` bottom-anchored `.circle-avatar` framing across all circular avatars, and `#get-fairq` closing CTA card above footer. Browser-verified on `http://localhost:8765` (desktop `1440×900` & mobile `390×844`, 0 console/network errors).

### Hard Guardrails & Known Stubs / Pending External Setup
- **Hard Guardrails ("Do Not Undo"):** Deployment target is **iOS 15.0** (`ios/project.yml`) — wrap iOS 16+/17+ APIs (`offerCodeRedemption`, `contentMargins`) in `#available(...)`; never pass `CODE_SIGNING_ALLOWED=NO` to `xcodebuild test` (Keychain `-34018`); keep `UIUserInterfaceStyle: Light`; never thicken 3D chair outlines manually.
- **Known Stubs / Pending Integrations:**
  - `OwnerHubView.swift` renders `Tab6BackupAndResetView(viewModel: viewModel)` with default no-op `onExportBackup` and `onImportBackupURL` closures (still need wiring to `OfflineBackupArchiveService` share sheet & `SafeRestoreCoordinator`, matching Quick Start's restore flow).
  - App Store Connect Subscription products & **Offer Codes** (1-year free Standard promos) are not yet configured in the Apple portal (live redemption requires TestFlight / signed App Store build or Xcode `.storekit` config).
  - **Phase 2 Android Port:** Deferred until after iOS device QA.

---

## 3. Summary of Key Fixes & Locked Specs
1. **Blender 3D Holdout Seating (`blender_render_sprites.py`):** 6 seating `.glb`s (`--furniture`, `400 px/m @3x` -> `@1x/@2x/@3x`), X-mirrored Holdout seating, depth-aware `#4A3528` outline masking, `FRAME_H_WALK = 528` for `walk` (`ortho_scale = 1.98`, pivot locked at `(200, 434)`), `z_target = 0.64` (`seated_pedi`/`seated_waiting`), `z = 0.340m` spa water, `-18°` waiting pitch, `-36°`/`+22°` gaze tilts.
2. **Locked Station Draw Orders & Exact `@2x` Offsets (Halve for `@1x` Logical Points):**
   - **Nail Desk (5-Layer):** `nail_tech_stool` (`SW`, `tech + (+26, -2)`) -> `nail_desk_unit` (`SW`, `desk`) -> `tech` (`SW`, `desk + (+75, -49)`) -> `nail_client_chair` (`NE`, `client + (-15, +28)`) -> `client` (`NE`, `seated_nail`, `desk + (-87, +23)`).
   - **Pedicure (5-Layer):** `pedicure_platform_module` (`SW`, `pedi + (0, +25)`) -> `pedicure_chair_basin` (`SW`, `pedi`) -> `client` (`SW`, `seated_pedi`, `pedi + (-6, -4)`) -> `pedicure_tech_stool` (`SW`, `pedi_tech + (-23, +11)`) -> `tech` (`NE`, `pedi + (-189, +94)`).
   - **Waiting Chairs (2-Layer):** `waiting_massage_chair` (`SW`, `wchair`) -> `client` (`SW`, `seated_waiting`, `wchair + (-11, +1)`).
3. **Freshwater Aquarium (`AquariumSimulation.swift`, `SalonFloorView.swift`):** 6-layer interleave at `1.2×`, 5 starter koi (`0.26x`), **7 feedings/hour** cap, growth (`+0.07x`/pellet) to `0.70x`, baby koi (`0.18x`) up to 20 max.

---

## 4. Python Pipeline & iOS Codebase Map

### Active Python Pipeline & Visual QA Files
- `generate_char_concepts.py`, `build_assets.py` (`--target validate`), `process_sprites.py`, `blender_render_sprites.py`, `pack_character_sheets.py`, `shared/test_vectors/crypto/generate_vectors.py`.
- Visual QA previews: `_test_client_stations.py`, `station_anim_preview.html`, `aquarium_preview.html`, `salon_stations_animated.gif`.

### Compact iOS Codebase Map (`ios/FairQApp/`)
- **Entry & Theme:** `App/FairQApp.swift` (root routing, light mode, restore callback), `UI/Theme/FairQTheme.swift` (colors, `BustAvatarView`, lotus logo).
- **2.5D Floor Engine:** `FloorEngine/SalonFloorLayout.swift` (`FloorTileStyle`, `WallSlatStyle`, `OngDiaAltarStyle`, isometric anchors/waypoints), `FloorEngine/SalonFloorView.swift` (Canvas renderer, tiles, sconces, tap handler, zoom/pan), `FloorEngine/AquariumSimulation.swift`, `FloorEngine/CharacterSpriteSheetCache.swift`, `FloorEngine/FurnitureSpriteStore.swift`.
- **Queue & Modals:** `UI/LiveQueue/LiveQueueScreen.swift`, `UI/LiveQueue/LiveQueueViewModel.swift`, `UI/Modals/QueueActionModals.swift` (Assign, Finish, Modify, Transfer, Break, EventLog), `Core/Queue/FairTurnQueueEngine.swift` & `QueueMath.swift`.
- **Onboarding & Portals:** `UI/Onboarding/QuickStartAndSandboxViews.swift` (Quick Start, `.fairqbackup` restore sheet, Demo Settings), `UI/Onboarding/OnboardingCoordinator.swift`, `UI/OwnerHub/OwnerHubView.swift` (Tabs 1–5 + Redeem Promo Code), `UI/OwnerHub/Tab6BackupAndResetView.swift`, `UI/TechnicianPortal/TechnicianPortalView.swift`.
- **Monetization, Backup & Localization:** `Core/Monetization/StoreAdapter.swift` & `EntitlementStateMachine.swift`, `Core/Backup/SafeRestoreCoordinator.swift` & `BackupPayloadModels.swift`, `shared/Localization/en.json` & `vi.json`.

### Landing Page (`web/`)
- `web/index.html`, `web/styles.css`, `web/demo.js` (self-contained HTML5 site + 2.5D demo & 5-slide showcase renderer; preview via `python -m http.server 8765 --directory web`; deploy `web/` directly to Cloudflare Pages / Netlify / GitHub Pages).
- `web/assets/`: `app_icon.png` (192×192), `sprites/furniture/` + `furniture_manifest.json`, `sprites/characters/` (`@1x` sheets) + `characters_manifest.json`, `sprites/avatars/tech_*.png` (6 busts). *(Legacy unused `web/hero3d.js` + `web/assets/models/*.glb` remain on disk.)*

---

## 5. Exact Next Steps to Resume in a New Chat
1. **Commit & Deploy `web/` Landing Page (Wait for Explicit User Confirmation):** `web/` is local and untracked (`git status` also has untracked QA images `2026_12_18_13_08_53_IMG_8195.PNG`, `2026_12_18_13_18_13_IMG_8196.JPG`, `lp.JPG`, `web-salon.JPG` — keep those out of git). Swap `#app-store-soon` in `web/index.html` for the live App Store URL when published, and deploy `web/` to Cloudflare Pages / Netlify / GitHub Pages.
2. **Verify `204d71e` CI & Sideload Fresh `.ipa`:** Confirm **iOS Build & XCTest** passes on `204d71e`, run manual workflow with `build_unsigned_ipa = true`, and sideload onto iPad/iPhone for QA.
3. **Wire Owner Hub Tab 6 Backup Export/Import Callbacks:** Connect `Tab6BackupAndResetView`'s `onExportBackup` (via `OfflineBackupArchiveService` + `ActivityShareSheet`) and `onImportBackupURL` (via `SafeRestoreCoordinator`) in `OwnerHubView.swift`.
4. **Session Close Sync:** Stop any running HTTP dev server (`python -m http.server 8765 --directory web`), close Antigravity, and wait until Google Drive for Desktop displays **"Everything is up to date"** before shutting down or switching PCs.

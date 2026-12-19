---
trigger: always_on
---
# Nail Salon FairQ — Asset Pipeline & iOS Implementation Handoff Note

> **Last Updated:** 2026-12-19 09:50 EST
> **Sync Method:** Google Drive for Desktop (**Mirror files** mode) + GitHub (`main` branch; Milestones T0–T11 pushed, prior CI at `ea0b9f8`, SQLite runtime persistence + Salon Settings redesign being committed & pushed now; untracked `IMG_2113.PNG` kept out of git)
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
- **[DONE]** Concept Art, Furniture (`41/35`, incl. 3 SW Ông Địa altars), Koi (`3/3`), Neutral Clients (`4/4`), Technicians (`12/12`, `262` sprite sheets + 2D busts), iOS App Icon (`1024×1024`), Localization (`en.json`/`vi.json` **`251/251` keys matched**, incl. user's manual Vietnamese edits & Live Queue Display), Bundled Font (`shared/Fonts/NotoSans-Regular.ttf`).
- **Walk Sprite Shoe Fix (`7ab4a3d`):** All 32 `walk_*@2x.png` sheets re-rendered at **`400×528`** (`FRAME_H_WALK = 528`, pivot locked at `(200, 434)`, worst-case `max_y = 490 / 528`) so trailing shoes never clip at the bottom edge.
- **Clean Chair Outlines (`7ab4a3d`):** `pedicure_chair_basin` and `waiting_massage_chair` restored to their clean original Blender renders (`2.25px @3x` `#4A3528`, `inner_opacity=0.35`) matching `nail_desk_unit` — **do not apply thick manual outline post-processing**.

### iOS Implementation & QA Polish (`802e10a` -> `2d92046`, CI Verified through `2f61aea`)
- **[DONE] Core Milestones T0–T10 + HIG Audit:** Persistence, Crypto/Auth, Queue/LateRule/MidnightReset, StoreKit2/Entitlements, 2.5D Floor Engine, Live Queue & Modals, Onboarding/Sandbox, Owner Hub & PDF Export, Backup/Restore/Factory Reset, Tech Portal.
- **[DONE & PUSHED `7ab4a3d` -> `204d71e`] Device QA Polish, Wall Cutaways, Fountains & Status Pills:**
  - **Floor Engine (`SalonFloorView.swift`, `SalonFloorLayout.swift`):** 6 floor tiles + 4 wall slats (`Warm Oak`, `Space Gray`, `Sage Green`, `Warm Beige`) + 3D cutaway wall end-faces; 1.2× SE Ông Địa altar; **3 animated corner water fountains** (`Zen Stone & Bamboo`, `Cream Ceramic Lotus`, `Terracotta Spa Urn`); **7.0× max zoom**; full-salon free-roam (`eastAisleTx = aquariumTx + 1.95` to avoid tank overlap) with waves & aquarium air-kisses; Static tap lock; toggleable sconces; reception POS tablet & vase; localized aquarium feed toasts.
  - **Roster, Modals, Onboarding & Themes (`7ab4a3d` -> `ea0b9f8`):** Color-coded status pills (`Busy`, `Idle`, `Late`, `UP NEXT`); Compact mode `UP NEXT` pill moved to full-width bottom of `idleCard` (`ea0b9f8`) so tech name & points never wrap; 20%-wider `Assign`; uniform `Break`/`Return` & card buttons; closer `BustAvatarView`; portrait top blur; single-loop (`1.0s`, clamped) tech tap reactions (`LiveQueueViewModel`, `SalonFloorView`); **tap-to-expand `busyCard` actions** (`Finish`/`Modify`/`Transfer` hidden until tap, `highlightGlow` border/shadow, `10s` auto-hide or tap-other-card dismiss) + bolder `13pt` section headers/dividers (`LiveQueueScreen`); **4 selectable `InterfaceTheme` presets** (`Warm Spa Classic` default, `Rose Quartz & Linen`, `Terracotta & Olive`, `Lavender & Cashmere`) via lock-safe `FairQThemeManager` (`UserDefaults`) with pickers in Owner Hub Salon tab & Demo Settings; `QuickSetupWizardView` polished (serif salon name, `32pt` centered glowing PIN, inline `Copy PIN` + `Regenerate`, single-line `"I have saved my 6-digit Pin"`, `"Salon Recovery Key"`, separate Language+Timezone section above Initial Defaults with `44pt+` custom touchscreen language toggle); Quick Start `.fairqbackup` restore; Apple Offer Code `"Redeem Promo Code"` in Owner Hub; `UIUserInterfaceStyle: Light`.
  - **SQLite Runtime Persistence & Salon Settings Redesign (2026-12-19):**
    - **Full SQLite Persistence (`SalonDatabaseStore.swift`, `DatabaseManager.swift` `v2_runtime_persistence_columns`):** Hydrates `OwnerHubViewModel`, `LiveQueueViewModel`, `LocalizationManager`, and `FairQThemeManager` on launch, after Quick Setup, and after `.fairqbackup` restore; persists all queue actions, technicians, PIN hashes, catalog services, split ledgers, early blockers, event logs, and Midnight Auto-Resets across cold restarts (`PersistenceTests` extended). Interactive Sandbox remains detached (`persistenceStore: nil`).
    - **Salon Settings & Portal UX (`OwnerHubView.swift`, `FairQApp.swift`, `Tab6BackupAndResetView.swift`):** Renamed Owner Management Hub / Salon Portal to **Salon Settings** (`en.json`/`vi.json` `251/251` keys); both Salon Settings & Technician Portal now open in a centered **85% × 85% modal** over a blurred Live Queue background; top-right button renamed to **Close**; default tab is **Salon**; **Dashboard** removed and merged into **History**; **App Language** moved under Timezone; **Live Static Floor Preview** (`isInteractionEnabled: false`, full-floor fit) placed below Interface Theme; **Uniform Settings** separated with native `ColorPicker` wheel + live mini tech preview; **Additional Queue Logics** combines Late Rule + Appointment Point Reduction %; **Technicians** tab adds Gender picker, numeric 4-digit PIN, and `EditTechnicianSheet` (name/gender/avatar/PIN, no `tech_f_01` label); **Services** tab adds `EditServiceSheet` + Delete on all catalog items; **Factory Reset** (`FactoryResetManager.swift`) executes immediately without 1-hour wait.

### Standalone HTML5 Landing Page (`web/` — Built, Browser-Verified & Pushed `1cc5595`)
- **[DONE] Architecture, Design & Deployment Readiness (`web/index.html`, `web/styles.css`, `web/demo.js`, `web/flip3d.js`):** Static, zero-build-step site (`24.30 MB` total; `20.07 MB` excl. legacy `hero3d.js` + `assets/models/*.glb`) with `theme-color`, `apple-touch-icon`, Open Graph/Twitter meta tags, live **EN | Tiếng Việt** switcher, and custom `requestAnimationFrame` smooth anchor scrolling.
- **Navigation & Hero (`#top`):** Top-right App Store button removed; **Live Demo** & **How It Works** pills next to `EN | Tiếng Việt` on desktop, collapsing into a combined **Menu** button (`#mobile-menu-btn`) on `≤ 680px`. Hero features `"Free on the App Store"` CTA only (red `Try Live Demo` buttons removed), centered `.hero-facts` on mobile, and a **5s auto-playing** 5-configuration showcase carousel (arrows removed).
- **Interactive Front-Desk Demo (`#demo`) & CTA (`#get-fairq`):** High-contrast dark espresso backdrop (`#3B2B21`–`#4A3528`), full-width subtitle, defaults locked to **`travertine_sand`** tile + **`sage_green`** slats + **`zen_bamboo`** fountain + **`honey_oak`** altar (all 4 decor pickers removed), `Served/Busy/Idle/Late` + `Reset` grouped on right of top bar (`UP NEXT` pill, floor hint pill, and bottom event strip removed). Pronounced `#get-fairq` sage-gradient CTA banner with gentle glow and scroll parallax/fade sits directly below `#demo`.
- **Combined 3D Proof Card (`#fair-math`), FAQ (`#faq`) & Footer:** `web/flip3d.js` renders a Three.js angled 3D double-sided card (`5:4` responsive `ResizeObserver` scaling, `"Click me!"`, `1.5s` `540°` whoosh spin) flipping between *Fair Turn Ledger Example* and *12 Hand-Crafted 3D-Rendered Tech Avatars* while switching left copy (stacks above copy on `≤ 1040px`). Followed by a lotus `.salon-divider`, 10-question bilingual **Owner FAQ** accordion, and a trust-pillar multi-column **Footer** with a **Privacy** modal (`100%` local-first SQLite, no tracking, AES-256 backups, Keychain PIN). Browser-verified on `http://localhost:8765` (desktop `1440×900` & mobile `390×844`, 0 console/network errors).

### Hard Guardrails & Known Stubs / Pending External Setup
- **Hard Guardrails ("Do Not Undo"):** Deployment target is **iOS 15.0** (`ios/project.yml`) — wrap iOS 16+/17+ APIs (`offerCodeRedemption`, `contentMargins`) in `#available(...)`; never pass `CODE_SIGNING_ALLOWED=NO` to `xcodebuild test` (Keychain `-34018`); keep `UIUserInterfaceStyle: Light`; never thicken 3D chair outlines manually.
- **Known Stubs / Pending Integrations:**
  - **⚠️ PRE-RELEASE SECURITY REMOVAL (`LiveDisplayManager.qaUnlockBypassEnabled`):** Temporarily set to `true` in `ios/FairQApp/Core/LiveDisplay/LiveDisplayManager.swift` (with matching QA warning banner in `LiveDisplaySettingsTabView.swift`) so Live Queue Display can be tested without StoreKit subscriptions prior to App Store launch. **MUST be completely removed before App Store production release** so Standard (2 viewers), Pro (5 viewers), Free-tier lock, and screen-awake acknowledgement are strictly enforced.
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
- **Queue & Modals:** `UI/LiveQueue/LiveQueueScreen.swift`, `UI/LiveQueue/LiveQueueViewModel.swift`, `UI/Modals/QueueActionModals.swift` (Assign, Finish, Modify, Transfer, Break, EventLog), `UI/Modals/LiveDisplayQRModalView.swift`, `Core/Queue/FairTurnQueueEngine.swift` & `QueueMath.swift`.
- **Live Queue Display (Wi-Fi):** `Core/LiveDisplay/LiveDisplayManager.swift` (QA bypass flag), `LiveDisplayHTTPServer.swift`, `LiveDisplayHTMLTemplate.swift`, `LiveDisplayModels.swift`, `LiveDisplayViewerRegistry.swift`, `UI/OwnerHub/LiveDisplaySettingsTabView.swift`.
- **Persistence:** `Core/Persistence/DatabaseManager.swift` (`v1` + `v2`), `DatabaseModels.swift`, `SalonDatabaseStore.swift`, `PersistenceBootstrap.swift`, `KeychainStore.swift`.
- **Onboarding & Portals:** `UI/Onboarding/QuickStartAndSandboxViews.swift` (Quick Start, `.fairqbackup` restore sheet, Demo Settings), `UI/Onboarding/OnboardingCoordinator.swift`, `UI/OwnerHub/OwnerHubView.swift` (Salon Settings: Salon, Technicians, Services, History, Live Display, Membership, Backup & Reset + Redeem Promo Code), `UI/OwnerHub/Tab6BackupAndResetView.swift`, `UI/TechnicianPortal/TechnicianPortalView.swift`.
- **Monetization, Backup & Localization:** `Core/Monetization/StoreAdapter.swift` & `EntitlementStateMachine.swift`, `Core/Backup/SafeRestoreCoordinator.swift` & `BackupPayloadModels.swift`, `shared/Localization/en.json` & `vi.json`.

### Landing Page (`web/`)
- `web/index.html`, `web/styles.css`, `web/demo.js`, `web/flip3d.js` (self-contained HTML5 site + 2.5D demo, Three.js 3D flip card & 5-slide showcase renderer; preview via `python -m http.server 8765 --directory web`; deploy `web/` directly to Cloudflare Pages / Netlify / GitHub Pages).
- `web/assets/`: `app_icon.png` (192×192), `sprites/furniture/` + `furniture_manifest.json`, `sprites/characters/` (`@1x` sheets) + `characters_manifest.json`, `sprites/avatars/tech_*.png` (6 busts). *(Legacy unused `web/hero3d.js` + `web/assets/models/*.glb` remain on disk.)*

---

## 5. Exact Next Steps to Resume in a New Chat
1. **Verify CI & Sideload Fresh `.ipa`:** Confirm **iOS Build & XCTest** + **Build Unsigned .ipa** pass on the latest `main` push, download `FairQApp-unsigned-ipa`, sideload onto iPad, and QA cold-restart SQLite persistence ("Nails by Bebe" -> add/clock-in techs -> assign/finish -> force quit & reopen) and the redesigned **Salon Settings** 85%×85% modal.
2. **⚠️ Remove Pre-Release QA Bypass Before App Store Release:** Delete `LiveDisplayManager.qaUnlockBypassEnabled` and all `TODO(PRE-RELEASE REMOVE)` blocks in `LiveDisplayManager.swift`, `LiveDisplaySettingsTabView.swift`, and `LiveDisplayTests.swift`.
3. **Wire Owner Hub Tab 6 Backup Export/Import Callbacks:** Connect `Tab6BackupAndResetView`'s `onExportBackup` (via `OfflineBackupArchiveService` + `ActivityShareSheet`) and `onImportBackupURL` (via `SafeRestoreCoordinator`) in `OwnerHubView.swift`.
4. **Deploy `web/` Landing Page:** Swap `#app-store-soon` in `web/index.html` for the live App Store URL when published, and deploy `web/` to Cloudflare Pages / Netlify / GitHub Pages. *(Commit `.agents/rules/handover.md` in the next batch upon user confirmation.)*
5. **Session Close Sync:** Stop any running HTTP dev server, close Antigravity, and wait until Google Drive for Desktop displays **"Everything is up to date"** before shutting down or switching PCs.

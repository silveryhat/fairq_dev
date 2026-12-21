---
trigger: always_on
---

# Nail Salon FairQ — Asset Pipeline & iOS Implementation Handoff Note

> **Last Updated:** 2026-12-21 15:52 EST
> **Sync Method:** Google Drive for Desktop (**Mirror files** mode) + GitHub (`main` branch at `4e62540`, CI running on `4e62540`; local doc sync edits in `shared/nail_salon_fairq_spec.txt`, `fairq_app.md`, & `.agents/rules/handover.md` pending next batch commit; untracked `2026_12_20_20_40_IMG_8210.PNG`, `2026_12_20_20_45_IMG_8209.PNG` kept out of git)
> **Project Root:** Mirrored `fairq_dev` folder inside Google Drive (local OS path varies between Work PC and Home PC — always run commands from the `fairq_dev` root)
> **Source-of-Truth Docs (Synced):** `fairq_app.md`, `shared/nail_salon_fairq_spec.txt`, `shared/concept_salon.png`, `DESIGN.md`
> **Workspace Rules:** `.agents/rules/handover.md`, `.agents/rules/git_workflow.md` (always confirm before `git commit` / `git push`; never stage local `IMG_*` QA captures), `.agents/rules/code_quality.md` (`always_on`: no premature abstraction, strict separation of concerns, explicit types & validation, clean error handling, scope discipline)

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
- **[DONE]** Concept Art, Furniture (`45/35`, incl. 3 SW Ông Địa altars & 7 SW water fountains), Koi (`3/3`), Neutral Clients (`4/4`), Technicians (`12/12`, `262` sprite sheets + 2D busts), iOS App Icon (`1024×1024`), Localization (`en.json`/`vi.json` **`400/400` keys matched**), Bundled Font (`shared/Fonts/NotoSans-Regular.ttf`).
- **Walk Sprite Shoe Fix (`7ab4a3d`):** 32 `walk_*@2x.png` sheets at `400×528` (`FRAME_H_WALK = 528`, pivot `(200, 434)`).
- **Clean Chair Outlines (`7ab4a3d`):** `pedicure_chair_basin` & `waiting_massage_chair` use original Blender renders (`2.25px @3x` `#4A3528`) — **no manual thick outline post-processing**.

### iOS Implementation & QA Polish (`802e10a` -> `3e6ede0`, CI running on `3e6ede0`)
- **[DONE] Core Milestones T0–T11 + HIG Audit:** Persistence, Crypto/Auth, Queue/LateRule/MidnightReset, StoreKit2/Entitlements, 2.5D Floor Engine, Live Queue & Modals, Onboarding/Sandbox, Salon Settings & PDF Export, Backup/Restore/Factory Reset, Tech Portal, Local Wi-Fi Live Queue Display.
- **[DONE & PUSHED `7ab4a3d` -> `2b612a3`]:** Floor/wall styles, `SalonDatabaseStore.swift` (`v2`), `SalonSettingsSectionCard`, `UniformTintProcessor.swift` (`33%–95%`), reception desk salon name (`~23.85°`), Create My Salon (`92%×92%` / `75%×85%`), Demo/empty-roster guards, `1.5×`/`1.1×` tab pills, same-session Factory Reset → Restore SQLite fix, unified `FairQModalScaffold`, PIN gates, 3 dark themes, Closed-Shop Floor Mode, hidden-by-default altar/fountain, global `.fairQAutoDismissKeyboard()`, delete confirmation alerts, `FairQDoneToastOverlay` (`"Done!"`), 95%×95% keypad glow, modal bottom-right shadows, Salon Live Stream restructure, and America/Canada timezones.
- **[DONE & PUSHED `0e92956` -> `a64bee1`]:** `SponsorsAdCardView`, updated plan caps/pricing (Free `5`, Standard `$8/mo` `15`, Pro `$15/mo` `25`), interactive `±25%` Membership column sizing, landscape tablet sticky Services 2-column + underlined tap-to-edit names, `1.0s` `"Done!"` toast, theme-reactive `DefaultSalonLogoView`, `OwnerHubAndPDFTests` Free cap `5`, and Milestone T12 AdMob guide.
- **[DONE & PUSHED `3e6ede0` -> `4e62540`] Device QA Polish, Small-Screen Ergonomics & 4 New Water Fountains:**
  - **Tab-Scoped Errors & Compact Controls (`OwnerHubViewModel.swift`, `OwnerHubView.swift`):** Auto-clear `lastErrorTab` on tab switch; non-sticky `SponsorsAdCardView` inside `ScrollView`s; no small-screen queue ad banner; 15%-shorter compact tab pills (`44pt`); `"X"` Delete buttons in both Technicians & Services Catalog cards.
  - **Full-Room Floor Preview & Plant Swap (`SalonFloorLayout.swift`, `OwnerHubView.swift`):** `OwnerHubView` Salon Floor Preview uses `.fitFullRoom` on all screen sizes so both west Ông Địa altar and east water fountain fit in small-screen portrait; swapped `plant_potted_monstera` (now between pedicure & waiting chairs) with `plant_potted_broadleaf` (now north corner).
  - **History Clocked-In Tech Points & 1/10th Idle Reactions (`OwnerHubView.swift`, `SalonFloorView.swift`):** Live shift History card lists each clocked-in active tech's `pts` under Shift Revenue; idle tech ambient waves & aquarium air kisses trigger at `1/10` chance per encounter with cooldowns.
  - **4 New Water Fountains (`WaterFountainStyle`, `SalonFloorView.swift`, `furniture_manifest.json`, `en.json`/`vi.json`):** Added `.japaneseZen` (`fountain_japanese_zen`), `.karesansuiWaterfall` (`fountain_karesansui_waterfall`), `.chineseBamboo` (`fountain_chinese_bamboo`), and `.spinningBall` (`fountain_spinning_ball`) with animated water streams/ripples/splashes.

### Standalone HTML5 Landing Page (`web/` — Built, Browser-Verified & Pushed `1cc5595`)
- **[DONE]** Static, zero-build-step site (`web/index.html`, `web/styles.css`, `web/demo.js`, `web/flip3d.js`; `24.30 MB`) with EN/VI switcher, 5s carousel, dark espresso 2.5D demo, Three.js 3D flip card, 10-question FAQ, and Privacy modal.

### Hard Guardrails & Known Stubs / Pending External Setup
- **Hard Guardrails ("Do Not Undo"):** Deployment target is **iOS 15.0** (`ios/project.yml`) — wrap iOS 16+/17+ APIs (`offerCodeRedemption`, `contentMargins`, `scrollDismissesKeyboard`) in `#available(...)`, avoid `GeometryReader` inside `Form` rows, add explicit `where HeaderLeading == EmptyView` extensions on generic SwiftUI scaffolds; never pass `CODE_SIGNING_ALLOWED=NO` to `xcodebuild test`; keep `UIUserInterfaceStyle: Light`; never thicken 3D chair outlines manually; preserve user's custom `vi.json` edits (`common.done: "X"`, `live_display.awake.footer: ""`, `floor.aquarium.*`).
- **Known Stubs / Pending External Setup:**
  - **⚠️ PRE-RELEASE SECURITY REMOVAL (`LiveDisplayManager.qaUnlockBypassEnabled`):** Temporarily `true` in `LiveDisplayManager.swift` (with QA banner in `LiveDisplaySettingsTabView.swift`). **MUST be removed before App Store release.**
  - App Store Connect Subscriptions & Offer Codes not yet configured in the Apple portal.
  - **Phase 2 Android Port:** Deferred until after iOS device QA.

---

## 3. Summary of Key Fixes & Locked Specs
1. **Blender 3D Holdout Seating (`blender_render_sprites.py`):** 6 seating `.glb`s (`--furniture`, `400 px/m @3x` -> `@1x/@2x/@3x`), X-mirrored Holdout seating, depth-aware `#4A3528` outline masking, `FRAME_H_WALK = 528` for `walk` (`ortho_scale = 1.98`, pivot `(200, 434)`), `z_target = 0.64`, `z = 0.340m` spa water, `-18°` waiting pitch, `-36°`/`+22°` gaze tilts.
2. **Locked Station Draw Orders & Exact `@2x` Offsets (Halve for `@1x` Logical Points):**
   - **Nail Desk (5-Layer):** `nail_tech_stool` (`SW`, `tech + (+26, -2)`) -> `nail_desk_unit` (`SW`, `desk`) -> `tech` (`SW`, `desk + (+75, -49)`) -> `nail_client_chair` (`NE`, `client + (-15, +28)`) -> `client` (`NE`, `seated_nail`, `desk + (-87, +23)`).
   - **Pedicure (5-Layer):** `pedicure_platform_module` (`SW`, `pedi + (0, +25)`) -> `pedicure_chair_basin` (`SW`, `pedi`) -> `client` (`SW`, `seated_pedi`, `pedi + (-6, -4)`) -> `pedicure_tech_stool` (`SW`, `pedi_tech + (-23, +11)`) -> `tech` (`NE`, `pedi + (-189, +94)`).
   - **Waiting Chairs (2-Layer):** `waiting_massage_chair` (`SW`, `wchair`) -> `client` (`SW`, `seated_waiting`, `wchair + (-11, +1)`).
3. **Freshwater Aquarium (`AquariumSimulation.swift`, `SalonFloorView.swift`):** 6-layer interleave at `1.2×`, 5 starter koi (`0.26x`), **7 feedings/hour** cap, growth (`+0.07x`/pellet) to `0.70x`, baby koi (`0.18x`) up to 20 max.
4. **Clothing-Only Uniform Tint (`UniformTintProcessor.swift`):** `33%..95%` band (techs only), preserving hair, skin, outlines, and neutral sneakers.
5. **Reception Desk Salon Name (`SalonFloorView.swift`):** Centered inside `reception_desk` flat cream panel (`(73.0, 128.5)` `@1x` relative to `(143, 157)`, `1.5×` scale, `~23.85°` shear).

---

## 4. Python Pipeline & iOS Codebase Map
- **Python Pipeline & QA:** `generate_char_concepts.py`, `build_assets.py` (`--target validate`), `process_sprites.py`, `blender_render_sprites.py`, `pack_character_sheets.py`, `shared/test_vectors/crypto/generate_vectors.py`, `_test_client_stations.py`, `station_anim_preview.html`, `aquarium_preview.html`, `salon_stations_animated.gif`.
- **iOS (`ios/FairQApp/`):** `App/FairQApp.swift`, `UI/Theme/FairQTheme.swift` (`FairQModalScaffold`, `FairQInlineMenuPickerRow`, `StationPhotoSegmentedControl`, `FairQModalLayout`), `FloorEngine/` (`SalonFloorLayout.swift`, `SalonFloorView.swift`, `UniformTintProcessor.swift`, `AquariumSimulation.swift`, `CharacterSpriteSheetCache.swift`, `FurnitureSpriteStore.swift`), `UI/LiveQueue/` + `UI/Modals/` (`AdaptiveAuthModal.swift`, `QueueActionModals.swift`, `LiveDisplayQRModalView.swift`), `Core/LiveDisplay/`, `Core/Persistence/` (`DatabaseManager.swift`, `SalonDatabaseStore.swift`), `UI/Onboarding/`, `UI/OwnerHub/` (`OwnerHubView.swift`, `OwnerHubViewModel.swift`, `Tab6BackupAndResetView.swift`, `LiveDisplaySettingsTabView.swift`), `UI/TechnicianPortal/`, `Core/Monetization/`, `Core/Backup/`, `shared/Localization/en.json` & `vi.json`.
- **Landing Page (`web/`):** `web/index.html`, `web/styles.css`, `web/demo.js`, `web/flip3d.js` + `web/assets/`.

---

## 5. Exact Next Steps to Resume in a New Chat
1. **Verify CI & Sideload Fresh `.ipa` (`4e62540`):** Confirm **iOS Build & XCTest** + **Build Unsigned .ipa** pass on `4e62540` and QA: `.fitFullRoom` Salon Floor Preview (both altar & fountain visible in small-screen portrait), `"X"` Technicians Delete button, History clocked-in tech `pts` under Shift Revenue, `1/10` idle tech reactions, swapped north/mid-wall potted plants, and the 4 new water fountain styles (`Japanese Shishi-Odoshi`, `Japanese Slate & Bonsai`, `Chinese Bamboo Wheel`, `Jade Spinning Ball`).
2. **Milestone T12 — Real Banner Ads Integration (Google AdMob):** Follow the 5-step guide in `fairq_app.md` Milestone T12 (AdMob account & units -> `google-mobile-ads` SPM in `ios/project.yml` -> `GADApplicationIdentifier` & `SKAdNetworkItems` in `Info.plist` -> `AdMobBannerAdProvider` -> non-personalized `npa = "1"` ads + App Privacy disclosures).
3. **Batch-Commit Local Doc Sync:** Upon user confirmation, commit `shared/nail_salon_fairq_spec.txt`, `fairq_app.md`, and `.agents/rules/handover.md` (keeping `IMG_*` untracked).
4. **Header Logo Redesign (Deferred):** When ready, revisit replacing `DefaultSalonLogoView` in `FairQTheme.swift` using the minimalist fine-line Nano Banana 3 prompt/concepts.
5. **⚠️ Remove Pre-Release QA Bypass & Deploy `web/` Before App Store Release:** Delete `LiveDisplayManager.qaUnlockBypassEnabled` and all `TODO(PRE-RELEASE REMOVE)` blocks in `LiveDisplayManager.swift`, `LiveDisplaySettingsTabView.swift`, and `LiveDisplayTests.swift`; swap `#app-store-soon` in `web/index.html` for the live App Store URL when published.

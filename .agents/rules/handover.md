---
trigger: always_on
---

# Nail Salon FairQ — Asset Pipeline & iOS Implementation Handoff Note

> **Last Updated:** 2026-12-20 11:50 EST
> **Sync Method:** Google Drive for Desktop (**Mirror files** mode) + GitHub (`main` branch at `b2cd5ef`, CI running on `b2cd5ef` after prior green CI on `e78ad85`; local `/handover` doc sync edits in `fairq_app.md`, `shared/nail_salon_fairq_spec.txt`, and `.agents/rules/handover.md` pending next batch commit; untracked `2026_12_19_19_10_33_IMG_8204.PNG`, `IMG_8206.PNG`, `IMG_8208.JPG` kept out of git)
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
- **[DONE]** Concept Art, Furniture (`41/35`, incl. 3 SW Ông Địa altars), Koi (`3/3`), Neutral Clients (`4/4`), Technicians (`12/12`, `262` sprite sheets + 2D busts), iOS App Icon (`1024×1024`), Localization (`en.json`/`vi.json` **`385/385` keys matched**, `337/337` static Swift keys verified), Bundled Font (`shared/Fonts/NotoSans-Regular.ttf`).
- **Walk Sprite Shoe Fix (`7ab4a3d`):** 32 `walk_*@2x.png` sheets at `400×528` (`FRAME_H_WALK = 528`, pivot `(200, 434)`).
- **Clean Chair Outlines (`7ab4a3d`):** `pedicure_chair_basin` & `waiting_massage_chair` use original Blender renders (`2.25px @3x` `#4A3528`) — **no manual thick outline post-processing**.

### iOS Implementation & QA Polish (`802e10a` -> `b2cd5ef`, CI running on `b2cd5ef`)
- **[DONE] Core Milestones T0–T11 + HIG Audit:** Persistence, Crypto/Auth, Queue/LateRule/MidnightReset, StoreKit2/Entitlements, 2.5D Floor Engine, Live Queue & Modals, Onboarding/Sandbox, Salon Settings & PDF Export, Backup/Restore/Factory Reset, Tech Portal, Local Wi-Fi Live Queue Display.
- **[DONE & PUSHED `7ab4a3d` -> `2a9a945`]:** Floor/wall styles, `SalonDatabaseStore.swift` (`v2`), `SalonSettingsSectionCard`, `UniformTintProcessor.swift` (`33%–95%`), reception desk salon name (`~23.85°`), Remote Viewing 2-col preview, Create My Salon (`92%×92%` compact / `75%×85%` tablet, `Pin6UITextField`), Demo/empty-roster guards, hidden Assign when no tech clocked in, `1.5×`/`1.1×` tab pills.
- **[DONE & PUSHED `b2cd5ef`] Factory Reset → Restore Fix, Settings/Modals Polish & Queue PIN Gates:**
  - **Same-Session Reset → Restore Fix (`DatabaseManager.swift`, `FactoryResetManager.swift`, `SalonDatabaseStore.swift`, `BackupPayloadModels.swift`, `FairQApp.swift`):** `closeForFactoryReset()` closes `dbQueue` before deleting SQLite/WAL/SHM files and `ensureOpen()` reopens/migrates cleanly on Restore or Quick Setup (eliminating `SQLite error 10: disk I/O error`); `.fairqbackup` now preserves `pinHashesByTechId`.
  - **Salon Settings Tabs & Copy (`OwnerHubView.swift`, `Tab6BackupAndResetView.swift`, `en.json`, `vi.json`):** `FairQInlineMenuPickerRow` single-line truncation (Timezone, Interface Theme, Salon Designs); Floor Preview placed between `"Salon Designs"` & `Wall Slats` on compact screens; removed Salon Designs & Uniform mode tips; `"Salon's location"` placeholder; Tech PIN above Gender w/ glow + hidden Technicians card when empty; Services `$1–$500` slider, `StationPhotoSegmentedControl` photos, icon+name+price-only Catalog rows; History `DatePicker` + `"Today"` (`loadHistoricalShift`), breakdown hidden when no events logged, `"Export PDF Report"`; Live Display `"Streaming Status"` / `"Viewer(s)"` / `"Enable Streaming Server"`; Tab 6 inline Backup Password under buttons (hidden until valid `.fairqbackup` picked via Restore Salon, or Download tapped) + enabled `"Erase Everything"` button opening `FactoryResetSalonNameModal` then Owner PIN.
  - **Technician Portal, Queue PIN Gates & Unified Modals (`TechnicianPortalView.swift`, `QueueActionModals.swift`, `LiveQueueScreen.swift`, `FairQTheme.swift`):** Smooth `24 Hz` `Canvas` character preview; full-width `"Change My Pin"` 2-step numeric keypad modal; Clock-In, Return, and Finish require tech's 4-digit PIN; Void Service requires Owner's 6-digit PIN; Transfer requires receiving tech's 4-digit PIN; unified `FairQModalScaffold` design across all 10+ modals/sheets.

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
1. **Verify CI & Sideload Fresh `.ipa` (`b2cd5ef`):** Confirm **iOS Build & XCTest** + **Build Unsigned .ipa** pass on `b2cd5ef`, download `FairQApp-unsigned-ipa`, sideload onto iPhone & iPad, and QA: same-session Factory Reset → Restore + config save, inline Salon Designs layout & truncation, Technicians PIN-above-gender + hidden empty list, Services `$500` slider & station photos, History `DatePicker`, Tab 6 inline backup password & `"Erase Everything"` modal, smooth Tech Portal character animation & `"Change My Pin"` modal, and Clock-In / Return / Finish / Void / Transfer PIN prompts.
2. **Batch-Commit Local `/handover` Doc Sync:** Upon user confirmation, commit the synced `shared/nail_salon_fairq_spec.txt`, `fairq_app.md`, and `.agents/rules/handover.md` (keeping `2026_12_19_19_10_33_IMG_8204.PNG`, `IMG_8206.PNG`, `IMG_8208.JPG` untracked).
3. **⚠️ Remove Pre-Release QA Bypass Before App Store Release:** Delete `LiveDisplayManager.qaUnlockBypassEnabled` and all `TODO(PRE-RELEASE REMOVE)` blocks in `LiveDisplayManager.swift`, `LiveDisplaySettingsTabView.swift`, and `LiveDisplayTests.swift`.
4. **Deploy `web/` Landing Page:** Swap `#app-store-soon` in `web/index.html` for the live App Store URL when published, and deploy `web/` to Cloudflare Pages / Netlify / GitHub Pages.
5. **Session Close Sync:** Stop any running HTTP dev server, close Antigravity, and wait until Google Drive for Desktop displays **"Everything is up to date"** before shutting down or switching PCs.

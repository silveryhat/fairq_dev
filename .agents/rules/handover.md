---
trigger: always_on
---
# Nail Salon FairQ — Asset Pipeline & iOS Implementation Handoff Note

> **Last Updated:** 2026-12-19 20:55 EST
> **Sync Method:** Google Drive for Desktop (**Mirror files** mode) + GitHub (`main` branch at `2a9a945`, CI running on `2a9a945` after prior green CI on `e78ad85`; local doc sync edits in `fairq_app.md`, `shared/nail_salon_fairq_spec.txt`, and `.agents/rules/handover.md` pending next batch commit; untracked `2026_12_19_19_10_33_IMG_8204.PNG` kept out of git)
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
- **[DONE]** Concept Art, Furniture (`41/35`, incl. 3 SW Ông Địa altars), Koi (`3/3`), Neutral Clients (`4/4`), Technicians (`12/12`, `262` sprite sheets + 2D busts), iOS App Icon (`1024×1024`), Localization (`en.json`/`vi.json` **`374/374` keys matched**, `325/325` static Swift keys verified), Bundled Font (`shared/Fonts/NotoSans-Regular.ttf`).
- **Walk Sprite Shoe Fix (`7ab4a3d`):** 32 `walk_*@2x.png` sheets at `400×528` (`FRAME_H_WALK = 528`, pivot `(200, 434)`).
- **Clean Chair Outlines (`7ab4a3d`):** `pedicure_chair_basin` & `waiting_massage_chair` use original Blender renders (`2.25px @3x` `#4A3528`) — **no manual thick outline post-processing**.

### iOS Implementation & QA Polish (`802e10a` -> `2a9a945`, CI Verified Green through `e78ad85`, `2a9a945` running)
- **[DONE] Core Milestones T0–T11 + HIG Audit:** Persistence, Crypto/Auth, Queue/LateRule/MidnightReset, StoreKit2/Entitlements, 2.5D Floor Engine, Live Queue & Modals, Onboarding/Sandbox, Salon Settings & PDF Export, Backup/Restore/Factory Reset, Tech Portal, Local Wi-Fi Live Queue Display.
- **[DONE & PUSHED `7ab4a3d` -> `b1d77f3`] Floor, Persistence, Themes & Settings Polish:** 6 tiles, 4 wall slats + 3D cutaway faces, 1.2× SE altar, 3 animated fountains, 7.0× zoom, free-roam; `SalonDatabaseStore.swift` (`v2`) runtime persistence + Midnight Auto-Resets; `SalonSettingsSectionCard` (`19pt` serif + active glow), `FairQSegmentedControl`, `"Done"` buttons, full EN/VI localization.
- **[DONE & PUSHED `bd67b8f` -> `a868305`] Uniform Tint Fix, Live Display & HUD:** Clients untinted; tech `33%–95%` scrub-matched tinting (clean shoulders, hair, full pant legs, sneakers); reception desk salon name (`~23.85°`); `1.2×` header title; `Full/Normal/Compact` bottom-right pill (`8pt` radius); `75% × 85%` portals; `NumericKeypadButtonStyle` feedback; **Remote Viewing Settings** (bullets above toggle, glowing awake notice, 2-col **Viewer Screen Layout** w/ live preview + **Privacy & Security** underneath, hidden when OFF); close-up `BustAvatarView` in Add Tech; `$1–$1,000` slider & `"Station Location"`.
- **[DONE & PUSHED `6d1faaa` -> `ca61ce6`] Onboarding, Demo Mode, Empty-Roster & Tab 3/5/6 Polish:**
  - **Create My Salon & Restore (`QuickSetupWizardView.swift`, `QuickStartAndSandboxViews.swift`, `FairQApp.swift`):** Blurred Salon Settings style; `Initial Defaults` under `Salon Name`; merged **Salon Credentials** (`Pin6UITextField` strict 6-digit cap + `10%`-width `Regenerate`, highlighted **PIN Recovery Passkey**, single photo-confirmation checkbox, auto-dismissing keyboard, `"Complete"` -> opens Salon Settings **Technicians** tab).
  - **Demo Mode & Empty-Roster Guards (`LiveQueueScreen.swift`, `OwnerHubView.swift`, `TechnicianPortalView.swift`):** Taller `"Exit Demo"` top-bar CTA; hid Salon Settings & Tech Portal buttons in Demo mode; hid Tech Portal button when `activeTechnicianCount == 0`; hid `"Select Your Avatar"` / `"Choose your profile..."` when empty; glowing empty-roster notice above Add Technician.
  - **Tab 3/5/6 & Modals (`OwnerHubView.swift`, `Tab6BackupAndResetView.swift`, `FactoryResetManager.swift`, `AdaptiveAuthModal.swift`, `QueueActionModals.swift`):** **Add Service** above **Catalog**; **Standard** highlighted + `"Best Value"` badge (Pro unhighlighted) + `.subheadline` bullets; **Download Salon Backup** / **Download** / **Restore Salon** / **Erase Everything Now** (salon name + desc + numeric `AdaptiveAuthModalView` PIN verification via `executeImmediateResetVerified`); Salon Settings look & feel on `AdaptiveAuthModalView` & `EventLogModalView`.
- **[DONE & PUSHED `2a9a945`] Compact Phone Modals, Action Bar, Tab Pills & `vi.json`:**
  - **Responsive Modal Sizing & Overflow Fix (`FairQTheme.swift`, `QuickSetupWizardView.swift`, `QuickStartAndSandboxViews.swift`, `FairQApp.swift`, `Tab6BackupAndResetView.swift`):** Added `FairQModalLayout.overlaySize` (`92% × 92%` on compact/small screens, `75% × 85%` on tablets) across Create My Salon, Restore Salon, Salon Settings, and Technician Portal; fixed `Pin6UITextField` horizontal compression + `ScrollView` width clamping (`modalWidth`) so both sides never clip; added compact button scaling in Tab 6.
  - **Pinned Action Bar (`LiveQueueScreen.swift`):** Hides **Assign** and expands **Clock-In** to full width when no assignable tech is clocked in (`snap.idle.isEmpty && snap.busy.isEmpty`).
  - **Tab Strip Pills (`OwnerHubView.swift`, `TechnicianPortalView.swift`):** Enlarged tab buttons (`1.5×` height `minHeight: 52`, `1.1×` width `padding(.horizontal, 17)`).
  - **`vi.json` Validation:** `374/374` keys matched; user intentionally edited `vi.json` (flagged `live_display.awake.footer` empty `""`, `floor.aquarium.fed`/`full` omitted `{left}`/`{max}`, `common.done` set to `"X"`).

### Standalone HTML5 Landing Page (`web/` — Built, Browser-Verified & Pushed `1cc5595`)
- **[DONE]** Static, zero-build-step site (`web/index.html`, `web/styles.css`, `web/demo.js`, `web/flip3d.js`; `24.30 MB`) with EN/VI switcher, 5s carousel, dark espresso 2.5D demo, Three.js 3D flip card, 10-question FAQ, and Privacy modal. Browser-verified (`http://localhost:8765`, 0 errors).

### Hard Guardrails & Known Stubs / Pending External Setup
- **Hard Guardrails ("Do Not Undo"):** Deployment target is **iOS 15.0** (`ios/project.yml`) — wrap iOS 16+/17+ APIs (`offerCodeRedemption`, `contentMargins`) in `#available(...)` and avoid `GeometryReader` inside `Form` rows (use `@Environment(\.horizontalSizeClass)`); never pass `CODE_SIGNING_ALLOWED=NO` to `xcodebuild test` (Keychain `-34018`); keep `UIUserInterfaceStyle: Light`; never thicken 3D chair outlines manually.
- **Known Stubs / Pending External Setup:**
  - **⚠️ PRE-RELEASE SECURITY REMOVAL (`LiveDisplayManager.qaUnlockBypassEnabled`):** Temporarily `true` in `LiveDisplayManager.swift` (with QA banner in `LiveDisplaySettingsTabView.swift`). **MUST be removed before App Store release** to enforce Standard (2) / Pro (5) / Free lock.
  - App Store Connect Subscriptions & **Offer Codes** not yet configured in the Apple portal.
  - **Phase 2 Android Port:** Deferred until after iOS device QA.

---

## 3. Summary of Key Fixes & Locked Specs
1. **Blender 3D Holdout Seating (`blender_render_sprites.py`):** 6 seating `.glb`s (`--furniture`, `400 px/m @3x` -> `@1x/@2x/@3x`), X-mirrored Holdout seating, depth-aware `#4A3528` outline masking, `FRAME_H_WALK = 528` for `walk` (`ortho_scale = 1.98`, pivot locked at `(200, 434)`), `z_target = 0.64` (`seated_pedi`/`seated_waiting`), `z = 0.340m` spa water, `-18°` waiting pitch, `-36°`/`+22°` gaze tilts.
2. **Locked Station Draw Orders & Exact `@2x` Offsets (Halve for `@1x` Logical Points):**
   - **Nail Desk (5-Layer):** `nail_tech_stool` (`SW`, `tech + (+26, -2)`) -> `nail_desk_unit` (`SW`, `desk`) -> `tech` (`SW`, `desk + (+75, -49)`) -> `nail_client_chair` (`NE`, `client + (-15, +28)`) -> `client` (`NE`, `seated_nail`, `desk + (-87, +23)`).
   - **Pedicure (5-Layer):** `pedicure_platform_module` (`SW`, `pedi + (0, +25)`) -> `pedicure_chair_basin` (`SW`, `pedi`) -> `client` (`SW`, `seated_pedi`, `pedi + (-6, -4)`) -> `pedicure_tech_stool` (`SW`, `pedi_tech + (-23, +11)`) -> `tech` (`NE`, `pedi + (-189, +94)`).
   - **Waiting Chairs (2-Layer):** `waiting_massage_chair` (`SW`, `wchair`) -> `client` (`SW`, `seated_waiting`, `wchair + (-11, +1)`).
3. **Freshwater Aquarium (`AquariumSimulation.swift`, `SalonFloorView.swift`):** 6-layer interleave at `1.2×`, 5 starter koi (`0.26x`), **7 feedings/hour** cap, growth (`+0.07x`/pellet) to `0.70x`, baby koi (`0.18x`) up to 20 max.
4. **Clothing-Only Uniform Tint (`UniformTintProcessor.swift`):** Vertical bounding-box clothing band `33%..95%` (technicians only, never clients), sampling mid-torso scrub reference (`54%..76%`) to preserve hair (`33%..48%`) and neutral sneakers (`80%..95%`), skipping transparent (`a < 20`), dark outlines (`lum < 0.22`), and HSV warm skin tones (`hue 8°..48°`, `sat 0.14..0.68`, `val > 0.36`, `r > g >= 0.92b`, `r - g >= 0.095`).
5. **Reception Desk Salon Name (`SalonFloorView.swift`):** Centered inside the `reception_desk` flat cream panel (`(73.0, 128.5)` `@1x` relative to pivot `(143, 157)`, `1.5×` scale), auto-fitted without truncation and sheared (`a: cos θ, b: sin θ, c: 0, d: 1`, `θ = atan(0.442) ≈ 23.85°`).

---

## 4. Python Pipeline & iOS Codebase Map

### Active Python Pipeline & Visual QA Files
- `generate_char_concepts.py`, `build_assets.py` (`--target validate`), `process_sprites.py`, `blender_render_sprites.py`, `pack_character_sheets.py`, `shared/test_vectors/crypto/generate_vectors.py`.
- Visual QA previews: `_test_client_stations.py`, `station_anim_preview.html`, `aquarium_preview.html`, `salon_stations_animated.gif`.

### Compact iOS Codebase Map (`ios/FairQApp/`)
- **Entry & Theme:** `App/FairQApp.swift` (root routing, 75%×85% blurred modals, light mode, restore callback), `UI/Theme/FairQTheme.swift` (colors, `BustAvatarView`, lotus logo).
- **2.5D Floor Engine:** `FloorEngine/SalonFloorLayout.swift` (`FloorTileStyle`, `WallSlatStyle`, `OngDiaAltarStyle`, `OccupiedSeat`, isometric anchors/waypoints), `FloorEngine/SalonFloorView.swift` (Canvas renderer, tiles, sconces, desk salon name, tap handler, zoom/pan), `FloorEngine/UniformTintProcessor.swift` (clothing-only RGBA8 uniform tint + cache), `FloorEngine/AquariumSimulation.swift`, `FloorEngine/CharacterSpriteSheetCache.swift`, `FloorEngine/FurnitureSpriteStore.swift`.
- **Queue & Modals:** `UI/LiveQueue/LiveQueueScreen.swift`, `UI/LiveQueue/LiveQueueViewModel.swift`, `UI/Modals/QueueActionModals.swift`, `UI/Modals/AdaptiveAuthModal.swift`, `UI/Modals/LiveDisplayQRModalView.swift`, `Core/Queue/FairTurnQueueEngine.swift` & `QueueMath.swift`.
- **Live Queue Display (Wi-Fi):** `Core/LiveDisplay/LiveDisplayManager.swift` (QA bypass flag), `LiveDisplayHTTPServer.swift`, `LiveDisplayHTMLTemplate.swift`, `LiveDisplayModels.swift`, `LiveDisplayViewerRegistry.swift`, `UI/OwnerHub/LiveDisplaySettingsTabView.swift`.
- **Persistence:** `Core/Persistence/DatabaseManager.swift` (`v1` + `v2`), `DatabaseModels.swift`, `SalonDatabaseStore.swift`, `PersistenceBootstrap.swift`, `KeychainStore.swift`.
- **Onboarding & Portals:** `UI/Onboarding/QuickStartAndSandboxViews.swift`, `UI/Onboarding/OnboardingCoordinator.swift`, `UI/OwnerHub/OwnerHubView.swift` & `OwnerHubViewModel.swift` (Salon Settings: 50/50 Salon Design + Floor Preview, Technicians w/ Avatar Picker, Services, History, Live Display, 2-Column Membership, wired Backup & Reset), `UI/OwnerHub/Tab6BackupAndResetView.swift`, `UI/TechnicianPortal/TechnicianPortalView.swift`.
- **Monetization, Backup & Localization:** `Core/Monetization/StoreAdapter.swift` & `EntitlementStateMachine.swift`, `Core/Backup/SafeRestoreCoordinator.swift` & `BackupPayloadModels.swift`, `shared/Localization/en.json` & `vi.json`.

### Landing Page (`web/`)
- `web/index.html`, `web/styles.css`, `web/demo.js`, `web/flip3d.js` + `web/assets/` (preview via `python -m http.server 8765 --directory web`; deploy `web/` directly to Cloudflare Pages / Netlify / GitHub Pages).

---

## 5. Exact Next Steps to Resume in a New Chat
1. **Verify CI & Sideload Fresh `.ipa` (`2a9a945`):** Confirm **iOS Build & XCTest** + **Build Unsigned .ipa** pass on `2a9a945`, download `FairQApp-unsigned-ipa`, sideload onto iPhone & iPad, and QA Create My Salon (`92% × 92%` on iPhone without horizontal clipping), hidden **Assign** + full-width **Clock-In** when no tech is clocked in, `1.5×` taller / `1.1×` wider tab pills, and `vi.json` copy (deciding whether to fill `live_display.awake.footer` or adjust `common.done` / aquarium strings).
2. **Batch-Commit Local Doc Sync:** On your next commit batch (upon confirmation), include the updated `fairq_app.md`, `shared/nail_salon_fairq_spec.txt`, and `.agents/rules/handover.md` (keeping `2026_12_19_19_10_33_IMG_8204.PNG` untracked).
3. **⚠️ Remove Pre-Release QA Bypass Before App Store Release:** Delete `LiveDisplayManager.qaUnlockBypassEnabled` and all `TODO(PRE-RELEASE REMOVE)` blocks in `LiveDisplayManager.swift`, `LiveDisplaySettingsTabView.swift`, and `LiveDisplayTests.swift`.
4. **Deploy `web/` Landing Page:** Swap `#app-store-soon` in `web/index.html` for the live App Store URL when published, and deploy `web/` to Cloudflare Pages / Netlify / GitHub Pages.
5. **Session Close Sync:** Stop any running HTTP dev server, close Antigravity, and wait until Google Drive for Desktop displays **"Everything is up to date"** before shutting down or switching PCs.

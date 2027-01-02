---
trigger: always_on
---

# Nail Salon FairQ — Asset Pipeline & iOS Implementation Handoff Note

> **Last Updated:** 2027-01-01 20:35 EST
> **Sync Method:** Google Drive for Desktop (**Mirror files** mode) + GitHub (`main` branch at `400fa48` pushed, `macos-26` Node 24 CI run in progress/pending verification; local `.agents/rules/handover.md` update pending next commit, no untracked `IMG_*` captures)
> **Project Root:** Mirrored `fairq_dev` folder inside Google Drive (local OS path varies between Work PC and Home PC — always run commands from the `fairq_dev` root)
> **Source-of-Truth Docs (Synced):** `fairq_app.md`, `shared/nail_salon_fairq_spec.txt`, `shared/concept_salon.png`, `DESIGN.md`
> **Workspace Rules:** `.agents/rules/handover.md`, `.agents/rules/git_workflow.md` (always confirm before `git commit` / `git push`; never stage local `IMG_*` QA captures), `.agents/rules/code_quality.md` (`always_on`: no premature abstraction, strict separation of concerns, explicit types & validation, clean error handling, scope discipline)

---

## 0. Cross-PC Workflow & Sync Rules (Google Drive Mirror Mode)
- **Active Automation:** This file lives at `.agents/rules/handover.md` (`trigger: always_on`) and is paired with `.agents/skills/handover/SKILL.md` (`/handover`).
- **Before Closing on Any PC:** Run `/handover`, stop dev servers, close Antigravity so no files remain locked, and wait until Google Drive for Desktop shows **"Everything is up to date"**.
- **Before Starting on the Other PC:** Wait for Google Drive for Desktop to finish syncing (**"Everything is up to date"**), then open the mirrored `fairq_dev` folder in Antigravity and start a new chat.
- **Large Asset Batch Caution:** Rendering/packing (`raw_3d/`, `raw_renders/`, `shared/Assets/`) modifies many PNG/WebP/GLB files—allow extra sync time after batch runs before switching PCs.

---

## 1. Environment & Stack
- **Work PC (Verified):** Windows PowerShell (`blender` and `git` on PATH), **Blender 5.3.1** (`C:\Program Files\Blender Foundation\Blender 5.3\blender.exe`), **Python 3.15.3** (`google-genai`, `pillow`, `numpy`), `$env:GEMINI_API_KEY`.
- **Home PC (Verified):** **Blender 5.3.1** (`& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe"`), Python (`pillow`, `numpy`, `cryptography 51.0.1`), Git via PowerShell / GitHub Desktop.
- **UI/UX Tooling:** **Impeccable (`v4.13.16`)** skill in `.agents/skills/impeccable/` + locked design tokens in `DESIGN.md` (7 themes + `<900pt`/`>=900pt` tablet rules).
- **Asset Pipeline (`tools/assets/`):** Nano Banana 3 -> Meshy (`.glb`) -> Blender Headless (`tools/assets/blender_render_sprites.py`, `ShaderNodeHoldout`) -> `tools/assets/pack_character_sheets.py` (`@2x` WebP `q=90` sheets + `characters_manifest.json`, non-destructive merge). Furniture: 36 non-seating 2D assets (`tools/assets/process_sprites.py`, `@1x/@2x`) + 6 3D Meshy seating `.glb`s (`--furniture` -> direct `@3x` downsampling to `@1x/@2x`). Dependencies pinned in `tools/assets/requirements.txt`.

---

## 2. Current Progress Snapshot

### Completed & Validated Assets (`python tools/assets/build_assets.py --target validate` exits `0`, `0` warnings)
- **[DONE]** Concept Art, Furniture (`42/42` active `@1x+@2x`, incl. 3 SW Ông Địa altars & 7 SW water fountains; stripped 49 `@3x` PNGs + 3 dead procedural architecture sets), Koi (`3/3`), Neutral Clients (`4/4`, stripped 16 unused `stand_idle`/`walk` sheets), Technicians (`12/12`, `246` active WebP `q=90` sprite sheets + 2D busts), iOS App Icon (`1024×1024`), Localization (`en.json`/`vi.json` **`416/416` keys matched**), Bundled Font (`shared/Fonts/NotoSans-Regular.ttf`).
- **Bundle Footprint:** `shared/Assets/` trimmed from `~183.6 MB` -> **`35.24 MB`** (~80.8% reduction; RGB MAE `1.41–1.65/255`, lossless alpha MAE `0.00/255`).
- **Walk Sprite Shoe Fix (`7ab4a3d`):** 32 `walk_*@2x.webp` sheets at `400×528` (`FRAME_H_WALK = 528`, pivot `(200, 434)`).
- **Clean Chair Outlines (`7ab4a3d`):** `pedicure_chair_basin` & `waiting_massage_chair` use original Blender renders (`2.25px @3x` `#4A3528`) — **no manual thick outline post-processing**.

### iOS Implementation & Waves 1–4 Optimization (`802e10a` -> `400fa48`)
- **[DONE & PUSHED `802e10a` -> `758d5e6`]:** Core Milestones T0–T11 + HIG Audit, 7 themes (4 light + 3 dark), floor/wall/altar/fountain customization, uniform tint (`33%–95%`), reception desk salon name (`~23.85°`), tablet `<900pt`/`>=900pt` responsive defaults, dark closed-shop overlay + `1.65s` sconce flicker, `right_art_polish` sconce, single-job CI on `macos-26` (`97/97` XCTests green).
- **[DONE & PUSHED `ff72080` -> `400fa48` — iOS UX Polish + CI Node 24]:**
  - Bumped `.github/workflows/ios-ci.yml` to Node 24-native actions (`checkout@v6`, `cache@v5`, `upload-artifact@v6`).
  - Hidden Live/Static floor pill when no technician is clocked in; removed iOS 26 `step: 1` tick-mark underline from Add/Edit Service price sliders; made Services tab responsive 2-column (Add Service left, Catalog right) below full-width sponsor banner.
  - Eliminated Clock-In modal flash after PIN entry by routing auth through `LiveQueueScreen`'s `viewModel.activeAuthRequest`.
  - Standardized `FairQModalScaffold` two-button headers (`Cancel` immediately left of confirm/save/transfer on the right); changed Technician Portal sign-in modal button from `Done` to `Close`; updated Break Time modal (`"Break Time"`, inline `"Take a Break"` + `"Done for the Day"`, top-right mini bust avatar).
  - Replaced Assign & Transfer technician dropdowns with shared `FairQTechnicianCardGridView` (Available/Busy headers, up to 5 cards/row, bust avatar + radio checkbox + name + pts + Up Next gold glow/badge, unselected by default, tapping an already-selected card unchecks it and hides Service Selection / Revenue Splitting).
  - Bottom Tip Bar labels updated to `"Events"` (`queue.tip.event_log`) and `"Live Stream"` (`queue.tip.live_display`).
  - Added Salon Settings `"Keep Screen Awake"` toggle (default ON, `UserDefaults`) unified with `LiveDisplayManager.updateIdleTimerPolicy()` (keeps awake when ≥1 tech clocked in or Live Display streaming).
  - Updated Live Display **Viewer Screen Layout** to place the glowing screen-awake reminder directly under the title (removed layout footer text), 60%/40% columns (60% left: mode options + live preview with mode-specific caption `"View of the animated Salon Floor and Turn list."` / `"View of the Turn list and Wait list."`; 40% right: QR code + local URL + `"Refresh QR Code"` destructive button, removing separate Privacy & Security block), and fixed view-only web viewer responsive phone canvas (`minmax(0, 1fr)`, `4:3`, `ResizeObserver`) + active `InterfaceTheme` inheritance.
- **[DONE & PUSHED `a6bb8c1` — Waves 1–4]:**
  - *Wave 1 (Security/Data/StoreKit/Live Display):* `kern.bootsessionuuid` + `mach_continuous_time()` lockouts; PBKDF2 zeroization/`Data` slice rebasing; fail-closed Keychain + recovery PIN reset; atomic `transferServices` & `modifyAdd`; SQLite `v3_decor_settings_and_indexes` + `.fairqbackup` `extra_settings_json`; StoreKit 2 `Transaction.updates` + Category (C) cache; Live Display HTTP header buffer, SSE EOF, HTML escaping, IP rate limit, lifecycle pause/resume.
  - *Wave 2 (iOS Perf/RAM/WebP/iOS 15):* `project.yml` cleanup; room shell baking, paused `TimelineView` + 30-min Auto-Idle, `@StateObject FloorClockBox`, pre-sliced `CGImage`, bounded LRU + memory-warning eviction, memoized `SalonFloorLayout` + Pro 25 fixes, thread-safe `AquariumSimulation`, seasonal Z-split; iOS 15 SF Symbol fallbacks, Display-P3 `toHexString()`, single `.sheet`/`.alert`, async PBKDF2/PDF, debounced saves, SQLite `COLLATE NOCASE`.
  - *Wave 3 (Architecture/L10n/Tests):* Split 4 huge views into 14 files + `FairQSharedComponents.swift` + `LiveDisplayThemeColors`; `411/411` EN/VI keys (preserving custom `vi.json`); pruned dead code (kept `BannerAdSlotView`, `CloudSyncOrchestrator`, `qaUnlockBypassEnabled`); consolidated `TestMocks.swift`.
  - *Wave 4 (Web/Pipeline/CI):* `web/` `24.30 MB` -> `4.40 MB`, 24fps/0fps pause, Slide-1 LCP + lazy `#demo`, decor `<select>`, 7 fountains, modal Escape/focus trap, `flip3d.js` VI `"điểm"`; relocated pipeline scripts to `tools/assets/`; CI SwiftPM/XcodeGen cache + `concurrency`.

### Hard Guardrails & Known Stubs / Pending External Setup
- **Hard Guardrails ("Do Not Undo"):** Deployment target is **iOS 15.0** (`ios/project.yml`) — wrap iOS 16+/17+ APIs (`offerCodeRedemption`, `contentMargins`, `scrollDismissesKeyboard`, `chair.lounge.fill`, `doc.badge.*`) in `#available(...)`, avoid `GeometryReader` inside `Form` rows, keep single `.sheet`/`.alert` per view node; never pass `CODE_SIGNING_ALLOWED=NO` to `xcodebuild test`; keep `UIUserInterfaceStyle: Light`; never thicken 3D chair outlines manually; preserve user's custom `vi.json` edits (`common.done: "X"`, `floor.aquarium.*`); keep `BannerAdSlotView` (for T12) & `CloudSyncOrchestrator`.
- **Known Stubs / Pending External Setup:**
  - **⚠️ PRE-RELEASE SECURITY REMOVAL (`LiveDisplayManager.qaUnlockBypassEnabled`):** Intentionally kept `true` in `LiveDisplayManager.swift` for user device QA. **MUST be removed before App Store release.**
  - App Store Connect Subscriptions & Offer Codes not yet configured in the Apple portal.
  - **Phase 2 Android Port:** Deferred until after iOS device QA.

---

## 3. Summary of Key Fixes & Locked Specs
1. **Blender 3D Holdout Seating (`tools/assets/blender_render_sprites.py`):** 6 seating `.glb`s (`--furniture`, `400 px/m @3x` -> direct downsampled `@1x/@2x`), X-mirrored Holdout seating, depth-aware `#4A3528` outline masking, `FRAME_H_WALK = 528` (`ortho_scale = 1.98`, pivot `(200, 434)`), `z_target = 0.64`, `z = 0.340m` spa water, `-18°` waiting pitch, `-36°`/`+22°` gaze tilts, uniform `np.linspace` frame sampling.
2. **Locked Station Draw Orders & Exact `@2x` Offsets (Halve for `@1x` Logical Points):**
   - **Nail Desk (5-Layer):** `nail_tech_stool` (`SW`, `tech + (+26, -2)`) -> `nail_desk_unit` (`SW`, `desk`) -> `tech` (`SW`, `desk + (+75, -49)`) -> `nail_client_chair` (`NE`, `client + (-15, +28)`) -> `client` (`NE`, `seated_nail`, `desk + (-87, +23)`).
   - **Pedicure (5-Layer):** `pedicure_platform_module` (`SW`, `pedi + (0, +25)`) -> `pedicure_chair_basin` (`SW`, `pedi`) -> `client` (`SW`, `seated_pedi`, `pedi + (-6, -4)`) -> `pedicure_tech_stool` (`SW`, `pedi_tech + (-23, +11)`) -> `tech` (`NE`, `pedi + (-189, +94)`).
   - **Waiting Chairs (2-Layer):** `waiting_massage_chair` (`SW`, `wchair`) -> `client` (`SW`, `seated_waiting`, `wchair + (-11, +1)`).
3. **Freshwater Aquarium (`AquariumSimulation.swift`, `SalonFloorView.swift`):** 6-layer interleave at `1.2×`, 5 starter koi (`0.26x`), **7 feedings/hour** cap, growth (`+0.07x`/pellet) to `0.70x`, baby koi (`0.18x`) up to 20 max.
4. **Clothing-Only Uniform Tint (`UniformTintProcessor.swift`):** `33%..95%` band (techs only), canonical hex-scoped LRU cache.
5. **Reception Desk Salon Name (`FloorStationAndDecorRenderer.swift`):** Centered inside `reception_desk` flat cream panel (`(73.0, 128.5)` `@1x` relative to `(143, 157)`, `1.5×` scale, `~23.85°` shear).

---

## 4. Python Pipeline & iOS Codebase Map
- **Python Pipeline & QA (`tools/assets/`):** `build_assets.py` (`--target validate`), `process_sprites.py`, `blender_render_sprites.py`, `pack_character_sheets.py`, `generate_char_concepts.py`, `_test_client_stations.py`, `aquarium_preview.html`, `station_anim_preview.html`, `requirements.txt`; plus `shared/test_vectors/crypto/generate_vectors.py`.
- **iOS (`ios/FairQApp/`):** `App/FairQApp.swift`, `UI/Theme/` (`FairQTheme.swift`, `FairQSharedComponents.swift`), `FloorEngine/` (`SalonFloorLayout.swift`, `SalonFloorView.swift`, `FloorRoomArchitectureRenderer.swift`, `FloorLightingRenderer.swift`, `FloorStationAndDecorRenderer.swift`, `FloorRoamingAndReactions.swift`, `UniformTintProcessor.swift`, `AquariumSimulation.swift`, `CharacterSpriteSheetCache.swift`, `FurnitureSpriteStore.swift`), `UI/LiveQueue/` (`LiveQueueViewModel.swift`, `LiveQueueScreen.swift`, `LiveQueueRosterCards.swift`), `UI/Modals/` (`AdaptiveAuthModal.swift`, `QueueActionModals.swift`, `QueueServiceManagementModals.swift`, `LiveDisplayQRModalView.swift`), `Core/LiveDisplay/`, `Core/Persistence/` (`DatabaseManager.swift`, `SalonDatabaseStore.swift`, `KeychainStore.swift`), `UI/Onboarding/`, `UI/OwnerHub/` (`OwnerHubView.swift`, `OwnerHubSalonAndTechTabs.swift`, `OwnerHubServicesAndHistoryTabs.swift`, `OwnerHubMembershipTab.swift`, `OwnerHubEditSheets.swift`, `OwnerHubViewModel.swift`, `Tab6BackupAndResetView.swift`, `LiveDisplaySettingsTabView.swift`), `UI/TechnicianPortal/`, `Core/Monetization/`, `Core/Backup/`, `shared/Localization/en.json` & `vi.json`, `ios/FairQTests/TestSupport/TestMocks.swift`.
- **Landing Page (`web/`):** `web/index.html`, `web/styles.css`, `web/demo.js`, `web/flip3d.js` + `web/assets/` (`4.40 MB`, WebP sprites).

---

## 5. Exact Next Steps to Resume in a New Chat
1. **Verify `400fa48` macOS CI & Sideload Fresh `.ipa`:** Confirm `macos-26` CI passes warning-free on `400fa48` (`97/97` XCTests), download `FairQApp-unsigned-ipa`, and QA all new UX updates on-device (Assign/Transfer deselectable card grids, `"Events"` / `"Live Stream"` bottom-bar buttons, Break Time modal, Services 2-column & clean slider, Keep Screen Awake, Live Display 60/40 layout with glowing awake banner + mode-specific preview captions + `"Refresh QR Code"` under QR URL & phone web theme/canvas). Batch-commit local `.agents/rules/handover.md` with your next code edit.
2. **Browser-Verify `web/` Landing Page (Optional Quick Pass):** Serve `web/` locally and confirm Hero Carousel Slide 1 instant paint, live decor `<select>` controls, Static 0fps / Live 24fps toggle, 4-station assignment, modal Escape/focus trap, and 3D flip card VI `"điểm"` rendering.
3. **Milestone T12 — Real Banner Ads Integration (Google AdMob):** Follow the 5-step guide in `fairq_app.md` Milestone T12 (AdMob account & units -> `google-mobile-ads` SPM in `ios/project.yml` -> `GADApplicationIdentifier` & `SKAdNetworkItems` -> `AdMobBannerAdProvider` -> non-personalized `npa = "1"` ads + App Privacy disclosures).
4. **Header Logo Redesign (Deferred):** When ready, revisit replacing `DefaultSalonLogoView` in `FairQTheme.swift`.
5. **⚠️ Remove Pre-Release QA Bypass & Deploy `web/` Before App Store Release:** Delete `LiveDisplayManager.qaUnlockBypassEnabled` and all `TODO(PRE-RELEASE REMOVE)` blocks in `LiveDisplayManager.swift`, `LiveDisplaySettingsTabView.swift`, and `LiveDisplayTests.swift`; swap `#app-store-soon` in `web/index.html` for the live App Store URL when published.

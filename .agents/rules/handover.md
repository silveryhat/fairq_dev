---
trigger: always_on
---
# Nail Salon FairQ — Asset Pipeline & iOS Implementation Handoff Note

> **Last Updated:** 2026-12-17 14:15 EST
> **Sync Method:** Google Drive for Desktop (**Mirror files** mode) + GitHub (`main` branch; Milestones T0–T10 CI green, latest floor/UI polish pushed at `801354b`)
> **Project Root:** Mirrored `fairq_dev` folder inside Google Drive (local OS path varies between Work PC and Home PC — always run commands from the `fairq_dev` root)
> **Source-of-Truth Docs (Synced):** `fairq_app.md`, `shared/nail_salon_fairq_spec.txt`, `shared/concept_salon.png`, `DESIGN.md`

---

## 0. Cross-PC Workflow & Sync Rules (Google Drive Mirror Mode)
- **Active Automation:** This file lives at `.agents/rules/handover.md` (`trigger: always_on`) and is paired with `.agents/skills/handover/SKILL.md` (`/handover`).
- **Before Closing on Any PC:** Run `/handover`, stop dev servers, close Antigravity so no files remain locked, and wait until Google Drive for Desktop shows **"Everything is up to date"**.
- **Before Starting on the Other PC:** Wait for Google Drive for Desktop to finish syncing (**"Everything is up to date"**), then open the mirrored `fairq_dev` folder in Antigravity and start a new chat.
- **Large Asset Batch Caution:** Rendering/packing (`raw_3d/`, `raw_renders/`, `shared/Assets/`) modifies many PNG/GLB files—allow extra sync time after batch runs before switching PCs.

---

## 1. Environment & Stack
- **Work PC (Verified):**
  - **OS & Shell:** Windows PowerShell (`blender` and `git` on Windows PATH).
  - **Blender:** **Blender 5.3.1** installed at `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe` (`blender_render_sprites.py` supports both Blender 4.2–4.5 `BLENDER_EEVEE_NEXT` and Blender 5.x `BLENDER_EEVEE`).
  - **Python:** **Python 3.15.3** with `google-genai`, `pillow`, `numpy` installed; `$env:GEMINI_API_KEY` set.
- **Home PC (Verified for Blender + Python Packing/Crypto Vectors):**
  - **Blender:** **Blender 5.3.1** verified at `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe` (not on Windows PATH — invoke via `& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe"`).
  - **Python:** `pillow`, `numpy`, and `cryptography` (`51.0.1`) verified for packing/validation and golden crypto vector generation.
  - **Git:** Commits/pushes handled via GitHub Desktop or PowerShell once Git is on PATH.
- **UI/UX Tooling:** **Impeccable (`v4.13.16`)** skill installed in `.agents/skills/impeccable/` + project design tokens locked in `DESIGN.md`.
- **Asset Pipeline:**
  - **Characters & Fish:** Nano Banana 3 (`gemini-nano-banana-3`) -> Meshy (Image-to-3D + Auto-Rig + multi-animation `.glb`) -> Blender Headless (`blender_render_sprites.py` with `ShaderNodeHoldout` for seated poses) -> `pack_character_sheets.py` -> `@2x` PNG sprite sheets + `characters_manifest.json`.
  - **Furniture:** 29 non-seating Nano Banana 3 assets (`build_assets.py` + `process_sprites.py`) + **6 interlocking seating 3D Meshy 7 `.glb`s** in `raw_3d/furniture/` rendered in Blender (`blender_render_sprites.py --furniture`) to `@1x/@2x/@3x` PNGs + `furniture_manifest.json`.

---

## 2. Current Progress Snapshot

### Completed & Validated Assets (`python build_assets.py --target validate` exits `0`)
- **[DONE] Concept Art (`raw_concepts/`), Furniture (`35/35`), Koi (`3/3`), Neutral Clients (`4/4`), Technicians (`12/12`, 262 sprite sheets + 2D busts), Localization (`en.json`/`vi.json` 104/104 keys matched), & Bundled Font (`shared/Fonts/NotoSans-Regular.ttf`):**
  - All 6 interlocking seating items rendered via Blender 3D `ShaderNodeHoldout` (`source_3d: true`); `pedicure_chair_basin` includes 3D cel-shaded turquoise spa water at `z = 0.340m`.
  - Bundled OFL `shared/Fonts/NotoSans-Regular.ttf` verified for Vietnamese diacritics and bundled into `FairQApp` & `FairQTests`.

### iOS Implementation Milestones (CI Verified on `macos-15-intel` GitHub Actions)
- **[DONE & CI GREEN] Milestones T0–T8:** Project/Localization (`802e10a`), Persistence (`4068793`), Crypto/Auth (`2b4432c`), Queue/LateRule/MidnightReset (`1457b30`), StoreKit2/Entitlements (`679bac2`), 2.5D Floor Engine, Live Queue & Modals, Onboarding/Sandbox, Owner Hub & Bundled-Font PDF Export.
- **[DONE & CI GREEN] Milestone T9 (`764999a`):** `BackupPayloadModels`, `CloudSyncOrchestrator`, `SafeRestoreCoordinator`, `FactoryResetManager`, `Tab6BackupAndResetView`, and `BackupAndResetTests`.
- **[DONE & CI GREEN] Milestone T10 (`cfcef5d` -> `2ef4432`):** `TechnicianPortalViewModel`, `TechnicianPortalView` (2D Avatar Picker excluding `deleted`, My Profile, 12-preset 2.5D Curated Character Preset Picker with live cache refresh & Uniform Mode notice, My Records 30/60/90 days), `FairQApp` portal routing, and `TechnicianPortalTests`.
- **[DONE & CI GREEN] iOS HIG Audit & Polish (`61bfff6` -> `de1baa6`):** `DESIGN.md`, 44pt targets on controls, Dynamic Type + `.monospacedDigit()`, Reduce Motion support, `.navigationViewStyle(.stack)` across all iPad sheets, `Form` `.borderless` row buttons, and strict `AdVisibilityPolicy` suppression on Tab 5/6.
- **[PUSHED `801354b` — READY FOR DEVICE QA] 2.5D Salon Floor, Aquarium & iPhone Portrait QA Pass:**
  - Rebuilt true 2:1 dimetric room in `SalonFloorView` + `SalonFloorLayout` (`330pt` airy walls, full-span right wood slats, oak plank floor + 3D slab edge, `1.3x` Zen art, `1.2x` polish rack, `1.0x` plants, `1.5x` reception desk + rug shifted east, spacious `2.30`-tile pedicure slabs + roomy aisle + `1.85`-tile massage chairs, Demo lineup `tech_f_03`/`tech_f_04`/`tech_m_01`/`tech_m_06` + `client_f_02`).
  - Ported `aquarium_preview.html` physics + `Layer 6` bezel clipping (`fish_tank_cabinet_base` bezels redrawn on top so fish & plants stay inside tank), `5.5 fps` / `72 pt/sec` constant-speed isometric-axis technician walking, UIKit finger-anchored pinch-to-zoom (`FloorPinchPanOverlay`), idle tech tap reactions + tank tap-to-feed with toast, `en/vi` modal localization (104 keys), and iPhone Portrait non-sticky header + sticky `Assign/Clock-In` + collapsible `"Salon Floor"`.
- **[BACKBURNER] Phase 2 Android Port:** Deferred for later after iOS device QA.

---

## 3. Summary of Key Fixes & Locked Specs

1. **Blender 3D `ShaderNodeHoldout` Seating + Depth-Aware Outline Masking (`blender_render_sprites.py`):**
   - Renders the 6 static seating `.glb`s (`--furniture`) at `400 px/m @3x` -> `@1x/@2x/@3x`, spawns X-mirrored Holdout seating for seated animations, applies depth-aware `#4A3528` outline masking, `z_target = 0.64` for `seated_pedi`/`seated_waiting`, 3D spa water plane (`z = 0.340m`) + matching holdout box, `-18°` waiting-chair pitch, and `-36°`/`+22°` `seated_work`/`seated_happy` gaze tilts.
2. **Locked 3D Holdout Station Draw Orders & Exact `@2x` Offsets (Halve for `@1x` Logical Points):**
   - **Nail Desk (5-Layer, relative to `desk_pos`):** `nail_tech_stool` (`SW`, `tech_pos + (+26, -2)`) -> `nail_desk_unit` (`SW`, `desk_pos`) -> `tech` (`SW`, `desk_pos + (+75, -49)`) -> `nail_client_chair` (`NE`, `client_pos + (-15, +28)`) -> `client` (`NE`, `seated_nail`, `desk_pos + (-87, +23)`).
   - **Pedicure (5-Layer, relative to `pedi_pos`):** `pedicure_platform_module` (`SW`, `pedi_pos + (0, +25)`) -> `pedicure_chair_basin` (`SW`, `pedi_pos`) -> `client` (`SW`, `seated_pedi`, `pedi_pos + (-6, -4)`) -> `pedicure_tech_stool` (`SW`, `pedi_tech_pos + (-23, +11)`) -> `tech` (`NE`, `pedi_pos + (-189, +94)`).
   - **Waiting Massage Chairs (2-Layer, relative to `wchair_pos`):** `waiting_massage_chair` (`SW`, `wchair_pos`) -> `client` (`SW`, `seated_waiting`, `wchair_pos + (-11, +1)`).
3. **Locked Freshwater Aquarium 6-Layer Interleave & Progression (`aquarium_preview.html`, `AquariumSimulation.swift`, `SalonFloorView.swift`):**
   - `fish_tank_cabinet_base` (SE) -> inner-glass clip (`back-lane koi & bubbles` -> `aquarium_plant_cluster` -> `front-lane koi, pellets & bubbles`) -> `Layer 5` front-glass tint & diagonal sheen -> `Layer 6` clipped `baseSprite` front bezels (vertical corner posts, top rims, bottom rim). `AquariumSimulation.step(at:)` avoids `@State` churn; `facingAngle` scales `(du, dv)` by `tankLen=3.6` / `tankDepth=1.05`. 5 starter koi (`0.26x`), 3 feedings/hour cap, growth (`+0.07x`/pellet) to `0.70x`, baby koi (`0.18x`) up to 20 fish max.
4. **iOS GitHub Actions CI & XcodeGen (`ios/project.yml`, `.github/workflows/ios-ci.yml`):**
   - `runs-on: macos-15-intel` with prebuilt `xcodegen.zip`; do **NOT** pass `CODE_SIGNING_ALLOWED=NO` to Simulator `xcodebuild test` (keep ad-hoc simulator signing so Keychain `SecItemAdd` doesn't fail with `-34018`; retain `CODE_SIGNING_ALLOWED=NO` only on `build-unsigned-ipa`).
   - `FairQApp.swift` checks `XCTestConfigurationFilePath` and renders `Color.clear` during `XCTest` host runs so a background `24 fps` blurred `SalonFloorView` does not starve `.main` test timers on Intel simulators.
   - Shared folders (`Assets`, `Fonts`, `Sounds`, `Localization`, `test_vectors`) are declared under `sources:` with `type: folder` and `buildPhase: resources`.

---

## 4. Python Script & Helper File Inventory (Inside Mirrored `fairq_dev/`)

### Active Production Pipeline & Vector Scripts (6 — KEEP)
- `generate_char_concepts.py`: Generates anchor-locked 2D A-pose character concepts (12 techs, 4 clients) and side-profile koi concepts via Nano Banana 3 into `raw_concepts/`.
- `build_assets.py`: Unified asset builder & validator (`python build_assets.py --target validate`).
- `process_sprites.py`: Post-processes 29 non-seating `raw_sprites/` assets into `@1x/@2x/@3x` PNGs in `shared/Assets/furniture/`, preserving the 6 `source_3d: true` Blender seating items.
- `blender_render_sprites.py`: Headless Blender 4.2–5.3+ isometric cel-shader renderer (`--furniture`, Holdout seated poses, depth-aware outlines, 2D busts, koi swim).
- `pack_character_sheets.py`: Packs `raw_renders/` frame sequences into `@2x` PNG sprite sheets and copies 2D busts, writing `characters_manifest.json`.
- `shared/test_vectors/crypto/generate_vectors.py`: Generates deterministic cross-platform Golden Crypto Vectors (`backup_password_v1.fairqbackup`, `backup_recovery_key_v1.fairqbackup`, `expected_payload.json`, `crypto_vectors.json`) verified byte-for-byte by `CryptoEngineTests` and future Phase 2 Android JUnit tests.

### Active Visual QA & Preview Files (4 — KEEP)
- `_test_client_stations.py`: Composites `client_stations_test.png` from packed `@2x` sprite sheets using locked 3D Holdout draw orders/offsets.
- `station_anim_preview.html`: Interactive HTML5 Canvas station preview (all 12 techs, clients, `seated_work`/`seated_happy`).
- `aquarium_preview.html`: Interactive HTML5 Canvas 6-layer aquarium preview.
- `salon_stations_animated.gif`: Looping 12 fps animated preview of all 3 stations.

*(Note: local untracked device QA captures `2026_12_17_11_57_53_IMG_8162.JPG`, `IMG_8163.MP4`, `IMG_8164.PNG` may exist in root — keep untracked or delete once QA is done.)*

---

## 5. Exact Next Steps to Resume in a New Chat

1. **Verify `801354b` CI & Build Fresh Sideloadly `.ipa`:**
   - Confirm **XcodeGen & XCTest** turns green for commit `801354b` on GitHub Actions.
   - Open **Actions → iOS Build & XCTest → Run workflow** on `main` with **`build_unsigned_ipa = true`**, download `FairQApp-unsigned.ipa`, and sideload onto iPad/iPhone via Sideloadly.
2. **On-Device QA of `801354b`:**
   - Verify Demo floor proportions (full-span wood slats, `1.5x` reception desk centered on rug away from floor edge, `1.0x` aquarium with fish/plants clipped cleanly behind front bezels, `5.5 fps` natural tech walking, idle tech tap reactions, tank tap-to-feed pellets + toast, finger-anchored pinch-to-zoom, Vietnamese modal copy, and iPhone Portrait scroll + collapsible `"Salon Floor"`).
   - Optionally refine Vietnamese strings in `shared/Localization/vi.json` (`104` keys).
3. **Commit `handover.md` (if desired) & Clean Up Temp Media:**
   ```powershell
   git add .agents/rules/handover.md
   git commit -m "Update handover note through Milestone T10 and 2.5D floor QA polish"
   git push origin main
   ```
4. **Session Close Sync:** Run `/handover`, close Antigravity, and wait until Google Drive Mirror Mode shows **"Everything is up to date"**.

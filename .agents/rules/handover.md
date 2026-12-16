---
trigger: always_on
---
# Nail Salon FairQ — Asset Pipeline Handoff Note

> **Last Updated:** 2026-12-16 14:10 EST
> **Sync Method:** Google Drive for Desktop (**Mirror files** mode; no GitHub repo yet)
> **Project Root:** Mirrored `fairq_dev` folder inside Google Drive (local OS path varies between Work PC and Home PC — always run commands from the `fairq_dev` root)
> **Source-of-Truth Docs (Synced):** `fairq_app.md`, `shared/nail_salon_fairq_spec.txt`, `shared/concept_salon.png`

---

## 0. Cross-PC Workflow & Sync Rules (Google Drive Mirror Mode)
- **Active Automation:** This file lives at `.agents/rules/handover.md` (`trigger: always_on`) and is paired with `.agents/skills/handover/SKILL.md` (`/handover`).
- **Before Closing on Any PC:** Run `/handover`, stop dev servers, close Antigravity so no files remain locked, and wait until Google Drive for Desktop shows **"Everything is up to date"**.
- **Before Starting on the Other PC:** Wait for Google Drive for Desktop to finish syncing (**"Everything is up to date"**), then open the mirrored `fairq_dev` folder in Antigravity and start a new chat.
- **Large Asset Batch Caution:** Rendering/packing (`raw_3d/`, `raw_renders/`, `shared/Assets/`) modifies many PNG/GLB files—allow extra sync time after batch runs before switching PCs.

---

## 1. Environment & Stack
- **Work PC (Verified):**
  - **OS & Shell:** Windows PowerShell (`blender` is on Windows PATH).
  - **Blender:** **Blender 5.3.1** installed at `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe` (`blender_render_sprites.py` supports both Blender 4.2–4.5 `BLENDER_EEVEE_NEXT` and Blender 5.x `BLENDER_EEVEE`).
  - **Python:** **Python 3.15.3** with `google-genai`, `pillow`, `numpy` installed; `$env:GEMINI_API_KEY` set.
- **Home PC (Verified for Blender + Python Packing/Validation):**
  - **Blender:** **Blender 5.3.1** verified at `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe` (not on Windows PATH — invoke via `& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe"`).
  - **Python:** `pillow` and `numpy` verified for packing/validation (`pack_character_sheets.py`, `build_assets.py --target validate`); verify `google-genai` and `$env:GEMINI_API_KEY` if running Nano Banana generation from home.
  - Visual QA via `station_anim_preview.html` and `aquarium_preview.html` works immediately in any browser with no local Python/Blender dependencies.
- **Asset Pipeline:**
  - **Characters & Fish:** Nano Banana 3 (`gemini-nano-banana-3`) -> Meshy (Image-to-3D + Auto-Rig + multi-animation `.glb`) -> Blender Headless (`blender_render_sprites.py` with `ShaderNodeHoldout` for seated poses) -> `pack_character_sheets.py` -> `@2x` PNG sprite sheets + `characters_manifest.json`.
  - **Furniture:** 29 non-seating Nano Banana 3 assets (`build_assets.py` + `process_sprites.py`) + **6 interlocking seating 3D Meshy 7 `.glb`s** in `raw_3d/furniture/` rendered in Blender (`blender_render_sprites.py --furniture`) to `@1x/@2x/@3x` PNGs + `furniture_manifest.json`.

---

## 2. Current Progress Snapshot

### Completed & Validated (`python build_assets.py --target validate` exits `0`)
- **[DONE] Concept Art (`raw_concepts/`):**
  - All 12 Technicians (`raw_concepts/techs/tech_f_01..06.png`, `tech_m_01..06.png`), 4 Clients (`client_f_01..02`, `client_m_01..02`), 3 Koi Fish (`fish_gold`, `fish_yellow`, `fish_blue`), and locked anchors (`raw_concepts/anchors/`).
- **[DONE] Furniture, World & Seasonal (`shared/Assets/furniture/` — 35/35 validated):**
  - 29 non-seating items processed via `process_sprites.py`.
  - **6 interlocking seating items** converted to static Meshy 7 `.glb` models in `raw_3d/furniture/` (`nail_desk_unit.glb`, `nail_client_chair.glb`, `nail_tech_stool.glb`, `pedicure_chair_basin.glb`, `pedicure_tech_stool.glb`, `waiting_massage_chair.glb`) and rendered in Blender (`--furniture`) with `source_3d: true` in `furniture_manifest.json` (`pedicure_chair_basin` includes a 3D cel-shaded turquoise spa water plane at `z = 0.340m`).
  - Retired the 3 legacy 2D overlay splits (`nail_client_chair_backrest`, `pedicure_chair_basin_front`, `pedicure_tech_stool_front`) from `process_sprites.py` and `furniture_manifest.json`; `process_sprites.py` preserves `source_3d: true` entries if re-run.
- **[DONE] Koi Fish 3D & Sprite Sheets (`3/3`):**
  - `fish_{gold,yellow,blue}` packed at `256x192 @2x` (`fish_pivot_px: {128, 96}`) into `shared/Assets/characters/aquarium/`.
- **[DONE] Neutral Clients 3D & Holdout Sprite Sheets (`4/4`):**
  - All 4 clients (`client_f_01`, `client_f_02`, `client_m_01`, `client_m_02`) re-rendered across all 12 frames with Blender 3D `ShaderNodeHoldout` cutouts, depth-aware outline masking, submerged pedicure feet, and `-18°` waiting-chair recline pitch.
- **[DONE] Technicians (`12/12` — `tech_f_01..06`, `tech_m_01..06`):**
  - All 12 technicians (9 animations each + 2D bust portraits) rendered with calibrated 3D Holdout cutouts (`seated_work` `-36°` upward gaze lift, `seated_happy` `+22°` eye-contact tilt) and packed.
  - **262** sprite sheets total validated across 12 techs, 4 clients, and 3 fish in `shared/Assets/characters/characters_manifest.json`.
- **[DONE] Station Alignment, Cleanup & Visual QA:**
  - Verified all 3 stations (`client_stations_test.png`, `station_anim_preview.html` with selector for all 12 techs) and synced `fairq_app.md` and `shared/nail_salon_fairq_spec.txt`.
  - Removed unused legacy scripts (`generate_svg_characters.py`, `_diag_bounds.py`, `_test_scale_composite.py`) and `svg_output/`.

### Ready for App Milestone T0
- **[READY] Asset Pipeline Complete:** All 35/35 furniture items and 262/262 character/fish sprite sheets are validated (`python build_assets.py --target validate` exits `0`).
- **[NOTE] Windows Authoring vs. macOS Build Gate:** Milestone T0 (`ios/project.yml`, `TextNormalizer`, `LocalizationManager`, tests) can be authored on Windows, while the T0 exit gate (`xcodegen generate` + `XCTest`) and iPad/iPhone deployment require macOS/Xcode (local Mac, Mac mini/MacBook, or Cloud Mac / GitHub Actions `macos-*` runner).

---

## 3. Summary of Key Fixes & Locked Specs

1. **Blender 3D `ShaderNodeHoldout` Seating + Depth-Aware Outline Masking (`blender_render_sprites.py`):**
   - Renders the 6 static seating `.glb`s (`--furniture`) at exact character pixel density (`400 px/m @3x` -> `@1x/@2x/@3x`) with world-origin `pivot_px`.
   - When rendering seated animations, spawns X-mirrored `ShaderNodeHoldout` seating furniture (`use_backface_culling = False`) so runtime horizontal mirroring (`SE -> SW`, `NW -> NE`) aligns pixel-for-pixel.
   - `apply_thin_uniform_outlines()` compares character depth vs. static Holdout furniture depth (`_holdout_depth_tmp.exr`) so `#4A3528` outer outlines never bleed onto furniture behind the character while hands on top of the nail desk keep crisp outlines.
2. **Calibrated Seated Poses, Water Submersion & Automatic Gaze Tilts (`blender_render_sprites.py`):**
   - `z_target = 0.64` for `seated_pedi` and `seated_waiting` keeps stretched legs unclipped in `400x480`.
   - `pedicure_chair_basin` adds a 3D turquoise spa water surface (`z = 0.340m`, `0.50x0.36m`) paired with a matching `holdout_box` in `seated_pedi` so both shoes submerge 100% underwater and pants cuffs dip cleanly into the water.
   - `ANIM_CHAR_PITCH_DEG = {"seated_waiting": -18.0}` reclines waiting clients squarely into the massage chair seat pocket with legs/shoes resting cleanly on top of the footrest.
   - `ANIM_HEAD_TILT_DEG = {"seated_work": -36.0, "seated_happy": 22.0}` applies post-animation `COPY_ROTATION` (`WORLD -> LOCAL`, `AFTER`) across `Spine2` (25%) / `Neck` (35%) / `Head` (40%) so every technician looks warmly at the client's hands (`seated_work`) and face (`seated_happy`) without Meshy rework.
3. **Locked 3D Holdout Station Draw Orders & Exact `@2x` Offsets (Halve for `@1x` Logical Points):**
   - **Nail Desk Station (5-Layer, relative to `desk_pos`):**
     1. `nail_tech_stool` (`SW`) at `tech_pos + (+26, -2)` (`tech_pos = desk_pos + (+75, -49)`)
     2. `nail_desk_unit` (`SW`) at `desk_pos`
     3. `tech` (`SW`, Holdout-cut) at `desk_pos + (+75, -49)`
     4. `nail_client_chair` (`NE`) at `client_pos + (-15, +28)` (`client_pos = desk_pos + (-87, +23)`)
     5. `client` (`NE`, `seated_nail`, Holdout-cut) at `desk_pos + (-87, +23)`
   - **Pedicure Station (5-Layer, relative to `pedi_pos`):**
     1. `pedicure_platform_module` (`SW`) at `pedi_pos + (0, +25)`
     2. `pedicure_chair_basin` (`SW`, with 3D spa water) at `pedi_pos`
     3. `client` (`SW`, `seated_pedi`, Holdout-cut) at `pedi_pos + (-6, -4)`
     4. `pedicure_tech_stool` (`SW`) at `pedi_tech_pos + (-23, +11)` (`pedi_tech_pos = pedi_pos + (-189, +94)`)
     5. `tech` (`NE`, Holdout-cut) at `pedi_pos + (-189, +94)`
   - **Waiting Massage Chairs (2-Layer, relative to `wchair_pos`):**
     1. `waiting_massage_chair` (`SW`) at `wchair_pos`
     2. `client` (`SW`, `seated_waiting`, Holdout-cut) at `wchair_pos + (-11, +1)`
4. **Locked Freshwater Aquarium 6-Layer Interleave & Progression (`aquarium_preview.html`):**
   - `fish_tank_cabinet_base` (SE) -> inner-glass clip (`back-lane koi & bubbles` -> `aquarium_plant_cluster` -> `front-lane koi, pellets & bubbles`) -> `15%` front-glass tint & sheen -> front tank bezels on top. 5 starter koi (`0.26x`), 3 feedings/hour cap, growth (`+0.07x`/pellet) to `0.70x` (1/4 tank length), spawning baby koi (`0.18x`) up to 20 fish max.

---

## 4. Python Script & Helper File Inventory (Inside Mirrored `fairq_dev/`)

### Active Production Pipeline Scripts (5 — KEEP)
- `generate_char_concepts.py`: Generates anchor-locked 2D A-pose character concepts (12 techs, 4 clients) and side-profile koi concepts via Nano Banana 3 into `raw_concepts/`. All 19 concepts are already generated; keep for rerolls (`python generate_char_concepts.py --only tech_m_01 --overwrite`).
- `build_assets.py`: Unified asset builder & validator (v5.2). Generates raw furniture PNGs into `raw_sprites/` via Nano Banana 3, triggers `process_sprites.py` / `pack_character_sheets.py`, and validates all manifests & files (`python build_assets.py --target validate`).
- `process_sprites.py`: Post-processes the 29 non-seating `raw_sprites/` assets into calibrated `@1x/@2x/@3x` PNGs in `shared/Assets/furniture/`, preserves the 6 `source_3d: true` Blender seating items, mirrors `SE -> SW` shared fixtures, and writes `furniture_manifest.json` (`python process_sprites.py`).
- `blender_render_sprites.py`: Headless Blender 4.2–5.3+ isometric cel-shader renderer. Supports `--furniture` (renders `raw_3d/furniture/*.glb` to `@1x/@2x/@3x` PNGs + updates `furniture_manifest.json`, including the 3D spa water plane inside `pedicure_chair_basin`), multi-animation Meshy `.glb` bundles (`raw_3d/<cat>/<id>/<id>.glb`), `ShaderNodeHoldout` seated cutouts with depth-aware outline masking, `ANIM_CHAR_PITCH_DEG` / `ANIM_HEAD_TILT_DEG`, `--anims`, `--single-frame`, `--print-offsets`, `240x240` tech bust portraits, and 4-frame procedural koi swim bends.
- `pack_character_sheets.py`: Packs `raw_renders/` frame sequences into horizontal `@2x` PNG sprite sheets (`shared/Assets/characters/`) and copies 2D bust portraits (`shared/Assets/avatars_2d/`), writing `characters_manifest.json` (`python pack_character_sheets.py`).

### Active Visual QA & Preview Files (4 — KEEP)
- `_test_client_stations.py`: Composites `client_stations_test.png` from packed `@2x` sprite sheets using the exact locked 3D Holdout draw orders and offsets (`python _test_client_stations.py`).
- `station_anim_preview.html`: Interactive HTML5 Canvas preview (double-click in File Explorer—no server needed). Loads real 3D Holdout sprite sheets from `shared/Assets/`, lets you switch any of the 12 techs (`tech_f_01..06`, `tech_m_01..06`), switch clients, toggle `seated_work`/`seated_happy`, pause/play, and adjust FPS.
- `aquarium_preview.html`: Interactive HTML5 Canvas aquarium preview (double-click in File Explorer—no server needed). Demonstrates the 6-layer aquarium draw order, `256x192 @2x` koi curved 3D swim simulation, `15%` glass tint, rising bubbles, tap-to-feed (3/hour cap + Test Mode toggle), growth to 1/4 tank length, and baby spawning up to 20 fish.
- `salon_stations_animated.gif`: Looping 12 fps animated preview of all 3 stations (predates 3D Holdout; optional to regenerate if needed).

---

## 5. Exact Next Steps to Resume in a New Chat

1. **Optional Spot-Check:** Open `station_anim_preview.html` in a browser and cycle through all 12 techs (`tech_f_01..06`, `tech_m_01..06`) in `seated_work` / `seated_happy`.
2. **Start Milestone T0 (`fairq_app.md`):**
   - Author `ios/project.yml` (XcodeGen), `TextNormalizer`, `LocalizationManager` (`en.json` / `vi.json`), `BannerAdProvider` protocol, and `XCTest` unit tests in `ios/FairQApp/`.
   - Verify assets anytime with `python build_assets.py --target validate`.
3. **Plan macOS Build/Test Path:** Since Windows cannot compile Swift/iOS or run `xcodegen` / `XCTest` / deploy to an iPad, use a Mac, cloud Mac (e.g., MacinCloud/AWS EC2 Mac), or GitHub Actions `macos` runner when ready to run T0's exit gate and TestFlight/device testing.
4. **Session Close Sync:** Run `/handover`, close Antigravity, and wait for Google Drive Mirror mode to show **"Everything is up to date"**.

---
trigger: always_on
---
# Nail Salon FairQ — Asset Pipeline & iOS Implementation Handoff Note

> **Last Updated:** 2026-12-17 20:47 EST
> **Sync Method:** Google Drive for Desktop (**Mirror files** mode) + GitHub (`main` branch; Milestones T0–T10 CI green, latest iOS QA polish pushed at `328386b` — CI pending)
> **Project Root:** Mirrored `fairq_dev` folder inside Google Drive (local OS path varies between Work PC and Home PC — always run commands from the `fairq_dev` root)
> **Source-of-Truth Docs (Synced):** `fairq_app.md`, `shared/nail_salon_fairq_spec.txt`, `shared/concept_salon.png`, `DESIGN.md`
> **Workspace Rules:** `.agents/rules/handover.md`, `.agents/rules/git_workflow.md` (always confirm before `git commit` / `git push`)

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
  - **Blender:** **Blender 5.3.1** at `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe` (`blender_render_sprites.py` supports both Blender 4.2–4.5 `BLENDER_EEVEE_NEXT` and Blender 5.x `BLENDER_EEVEE`).
  - **Python:** **Python 3.15.3** with `google-genai`, `pillow`, `numpy` installed; `$env:GEMINI_API_KEY` set.
- **Home PC (Verified for Blender + Python Packing/Crypto Vectors):**
  - **Blender:** **Blender 5.3.1** at `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe` (invoke via `& "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe"` if not on PATH).
  - **Python:** `pillow`, `numpy`, `cryptography` (`51.0.1`).
  - **Git:** Commits/pushes via PowerShell or GitHub Desktop.
- **UI/UX Tooling:** **Impeccable (`v4.13.16`)** skill in `.agents/skills/impeccable/` + locked design tokens in `DESIGN.md`.
- **Asset Pipeline:**
  - **Characters & Fish:** Nano Banana 3 -> Meshy (Image-to-3D + Auto-Rig + `.glb`) -> Blender Headless (`blender_render_sprites.py` with `ShaderNodeHoldout`) -> `pack_character_sheets.py` -> `@2x` PNG sprite sheets + `characters_manifest.json`.
  - **Furniture:** 29 non-seating Nano Banana 3 assets (`build_assets.py` + `process_sprites.py`) + **6 interlocking seating 3D Meshy 7 `.glb`s** in `raw_3d/furniture/` rendered in Blender (`--furniture`) to `@1x/@2x/@3x` PNGs + `furniture_manifest.json`.

---

## 2. Current Progress Snapshot

### Completed & Validated Assets (`python build_assets.py --target validate` exits `0`)
- **[DONE] Concept Art (`raw_concepts/`), Furniture (`38/35`, including 3 SW Ông Địa altars), Koi (`3/3`), Neutral Clients (`4/4`), Technicians (`12/12`, 262 sprite sheets + 2D busts), iOS App Icon (`1024×1024` RGB), Localization (`en.json`/`vi.json` `139/139` keys matched), & Bundled Font (`shared/Fonts/NotoSans-Regular.ttf`):**
  - All 6 interlocking seating items use Blender 3D `ShaderNodeHoldout` (`source_3d: true`); `pedicure_chair_basin` (`z = 0.340m` spa water), `waiting_massage_chair`, and `pedicure_tech_stool` have crisped `#4A3528` outer/crease/cushion-rim outlines across `@1x/@2x/@3x`.
  - `altar_ong_dia_honey_oak` aligned to exact 2:1 isometric grid (`s = 0.17` vertical shear) across `@1x/@2x/@3x`; all 3 Ông Địa altars have base-footprint-centered `pivot_px` (`105`/`100`/`97`) in `furniture_manifest.json`.

### iOS Implementation Milestones (CI Verified on `macos-15-intel` GitHub Actions)
- **[DONE & CI GREEN] Milestones T0–T10 + iOS HIG Audit (`802e10a` -> `de1baa6`):** Persistence, Crypto/Auth, Queue/LateRule/MidnightReset, StoreKit2/Entitlements, 2.5D Floor Engine, Live Queue & Modals, Onboarding/Sandbox, Owner Hub & Bundled-Font PDF Export, Backup/Restore/Factory Reset (T9), Technician Portal (T10), and HIG polish.
- **[DONE & PUSHED `a41be8c` -> `328386b` — READY FOR DEVICE QA] Floor Customization, Lighting, App Icon & On-Device QA Polish:**
  - **Header, Buttons & Roster UX (`95396b0`, `328386b`):** Serif salon title + vector `DefaultSalonLogoView` (`Lotus Nail & Spa (Demo)` in Demo mode); taller `48pt+` `Assign Service` / `+ Clock In` buttons; rectangular (`cornerRadius: 8`, NOT pill) animated sage-teal `"Create My Salon ›"` / `"Tạo tiệm của tôi ›"` bottom CTA button; `Live | Static` floating bottom-left canvas pill (`padding(.bottom, 34)`); clipped `RoundedRectangle.fill` on `Break`/`Return`/`Finish`/`Modify`/`Transfer`/`Clock In` buttons (no white corner bleed); **Tablet Full Mode** shows up to **3 technician cards side-by-side per row** (`rosterSectionRows` non-lazy grid).
  - **Break/Return Fix & Light-Mode Modals (`328386b`):** Fixed SwiftUI `LazyVStack` cell-recycling bug in `rosterCardsStack` (now non-lazy `VStack` with state-scoped `.id("\(tech.id)_\(state.rawValue)")`) so `Break`↔`Return` cards never recycle stale views across sections; forced `UIUserInterfaceStyle: Light` (`ios/project.yml`) + `.preferredColorScheme(.light)` (`FairQApp.swift`) so all modals match `Set Up My Salon` even in iOS Dark Mode; `Assign` & `Transfer` dropdowns append localized `• Busy` / `• Đang làm` for busy technicians.
  - **2.5D Salon Floor, Altar, Tap Reactions & Aquarium (`95396b0`, `328386b`):** Static mode (`0 fps`) freezes techs & fish; idle technicians **stand still in one spot** while performing tap reactions (`FloorClockBox` per-tech roam freeze) and spawn vector cel-shaded **rising balloon** (floats past ceiling over `3.2s`) and **air-kiss hearts** (`1.9s`); **1.2× Freshwater Aquarium** capped at **7 feedings/hour**; **1.2× SE-facing Ông Địa altar** (`Hidden` / `Rosewood` / `Honey Oak` default / `Cream & Walnut`) with grounded 2:1 isometric diamond contact shadow beside the SW end of the aquarium; reception desk + `1.42×` circular rug pulled inward and 1 tile closer to waiting chairs (`waitingRugTy = max(4.65, roomTilesH - 4.65)`); marble floor, tintable wood slats, seasonal themes, window sunbeams, wall sconce glows, and occupied-only nail desk lamp glows.
- **[BACKBURNER] Phase 2 Android Port:** Deferred until after iOS device QA.

---

## 3. Summary of Key Fixes & Locked Specs

1. **Blender 3D `ShaderNodeHoldout` Seating (`blender_render_sprites.py`):** 6 seating `.glb`s (`--furniture`, `400 px/m @3x` -> `@1x/@2x/@3x`), X-mirrored Holdout seating, depth-aware `#4A3528` outline masking, `z_target = 0.64` (`seated_pedi`/`seated_waiting`), `z = 0.340m` spa water + holdout box, `-18°` waiting-chair pitch, `-36°`/`+22°` gaze tilts.
2. **Locked 3D Holdout Station Draw Orders & Exact `@2x` Offsets (Halve for `@1x` Logical Points):**
   - **Nail Desk (5-Layer, relative to `desk_pos`):** `nail_tech_stool` (`SW`, `tech_pos + (+26, -2)`) -> `nail_desk_unit` (`SW`, `desk_pos`) -> `tech` (`SW`, `desk_pos + (+75, -49)`) -> `nail_client_chair` (`NE`, `client_pos + (-15, +28)`) -> `client` (`NE`, `seated_nail`, `desk_pos + (-87, +23)`).
   - **Pedicure (5-Layer, relative to `pedi_pos`):** `pedicure_platform_module` (`SW`, `pedi_pos + (0, +25)`) -> `pedicure_chair_basin` (`SW`, `pedi_pos`) -> `client` (`SW`, `seated_pedi`, `pedi_pos + (-6, -4)`) -> `pedicure_tech_stool` (`SW`, `pedi_tech_pos + (-23, +11)`) -> `tech` (`NE`, `pedi_pos + (-189, +94)`).
   - **Waiting Massage Chairs (2-Layer, relative to `wchair_pos`):** `waiting_massage_chair` (`SW`, `wchair_pos`) -> `client` (`SW`, `seated_waiting`, `wchair_pos + (-11, +1)`).
3. **Locked Freshwater Aquarium 6-Layer Interleave & Progression (`AquariumSimulation.swift`, `SalonFloorView.swift`):**
   - `fish_tank_cabinet_base` (SE, `1.2×`) -> inner-glass clip (`back koi/bubbles` -> `aquarium_plant_cluster` -> `front koi/pellets/bubbles`) -> `Layer 5` tint/sheen -> `Layer 6` clipped front bezels. 5 starter koi (`0.26x`), **7 feedings/hour** cap, growth (`+0.07x`/pellet) to `0.70x`, baby koi (`0.18x`) up to 20 fish max.
4. **iOS GitHub Actions CI & XcodeGen (`ios/project.yml`, `.github/workflows/ios-ci.yml`):**
   - `runs-on: macos-15-intel` with prebuilt `xcodegen.zip`; keep ad-hoc simulator signing on `xcodebuild test` (never pass `CODE_SIGNING_ALLOWED=NO` to tests — Keychain `-34018`); retain `CODE_SIGNING_ALLOWED=NO` only on `build-unsigned-ipa`. `FairQApp.swift` renders `Color.clear` under `XCTestConfigurationFilePath`.

---

## 4. Python Script & Helper File Inventory (Inside Mirrored `fairq_dev/`)

### Active Production Pipeline & Vector Scripts (6 — KEEP)
- `generate_char_concepts.py`: Anchor-locked 2D A-pose character & side-profile koi concepts via Nano Banana 3 into `raw_concepts/`.
- `build_assets.py`: Unified asset builder & validator (`python build_assets.py --target validate`).
- `process_sprites.py`: Post-processes 29 non-seating `raw_sprites/` assets into `@1x/@2x/@3x` PNGs in `shared/Assets/furniture/`, preserving the 6 `source_3d: true` Blender seating items.
- `blender_render_sprites.py`: Headless Blender 4.2–5.3+ isometric cel-shader renderer (`--furniture`, Holdout seated poses, depth-aware outlines, 2D busts, koi swim).
- `pack_character_sheets.py`: Packs `raw_renders/` frame sequences into `@2x` PNG sprite sheets and copies 2D busts, writing `characters_manifest.json`.
- `shared/test_vectors/crypto/generate_vectors.py`: Generates deterministic cross-platform Golden Crypto Vectors verified by `CryptoEngineTests` and future Phase 2 Android JUnit tests.

### Active Visual QA & Preview Files (4 — KEEP)
- `_test_client_stations.py`, `station_anim_preview.html`, `aquarium_preview.html`, `salon_stations_animated.gif`.

*(Note: local untracked QA captures `IMG_8171.JPG`, `IMG_8173.PNG`, `IMG_2111.PNG`, `2026_12_17_19_44_23_IMG_2110.PNG`, `2026_12_17_19_58_33_IMG_2112.PNG` remain untracked in root per `.agents/rules/git_workflow.md` — delete whenever QA is done.)*

---

## 5. Exact Next Steps to Resume in a New Chat

1. **Verify `328386b` CI & Sideload Fresh `.ipa`:**
   - Confirm **iOS Build & XCTest** turns green for commit `328386b` on GitHub Actions.
   - Trigger **Actions → iOS Build & XCTest → Run workflow** on `main` with **`build_unsigned_ipa = true`**, download `FairQApp-unsigned.ipa`, and sideload onto iPad/iPhone via Sideloadly.
2. **On-Device QA of `328386b`:**
   - Verify **Break ↔ Return** transitions cleanly (no stuck card or stale button), **3-column cards** in Tablet Full Mode, **rectangular** `Create My Salon ›` button, **taller** `Assign Service` / `+ Clock In` buttons, clean rounded button corners (no white bleed), **light-mode modals** in iOS Dark Mode + `• Busy` / `• Đang làm` in Assign/Transfer dropdowns, **standing-still tap reactions** with rising balloon & floating air-kiss hearts, **7/hour** aquarium feeding cap, **grounded 1.2× aligned Ông Địa altar**, **crisped outlines** on waiting chair / pedicure chair / pedicure stool, and **desk + rug moved 1 tile toward waiting chairs**.
3. **Batch-Commit Local Doc Sync When Ready (Wait for Explicit User Confirmation):**
   - Uncommitted local doc updates: `fairq_app.md`, `shared/nail_salon_fairq_spec.txt`, `.agents/rules/handover.md` (batch with next code commit after user confirmation; keep local QA screenshots untracked).
4. **Session Close Sync:** Run `/handover`, close Antigravity, and wait until Google Drive Mirror Mode shows **"Everything is up to date"**.

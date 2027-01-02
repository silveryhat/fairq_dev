# Nail Salon FairQ — Engineering Architecture & Step-by-Step Build Blueprint (iOS First / Android-Proof)

Role & Engineering Standards:
Act as a senior software engineer with many years of production mobile experience. Write production-quality, maintainable, and readable Swift code throughout every milestone:
- Production-quality: Use descriptive, unambiguous variable and function names; add concise comments explaining WHY (not just what) for non-obvious invariants (integer tenths rounding, Late Rule blocker reversion, StoreKit anchor clamping, VRAM LRU cache eviction, atomic DB transactions).
- Maintainable: Design clean SOLID protocol boundaries and dependency injection so domain engines, repositories, and state machines are trivial to extend and unit test without UI coupling.
- Readable & Idiomatic: Use idiomatic Swift 5.9+ (value types, enums with associated values, async/await, @MainActor isolation, established patterns such as Repository, Adapter/Strategy, Coordinator, and explicit State Machines). Avoid monolithic views, silent error swallowing, or magic numbers.

Target Agents: Google Antigravity / OpenAI Codex (architecture/state/crypto/queue/StoreKit, SwiftUI views, localization strings, and CRUD tabs)
Source of Truth: shared/nail_salon_fairq_spec.txt (all business rules, edge cases, and UI behaviors in that spec are mandatory, EXCEPT where superseded below for the Pre-Rendered 2D Isometric Sprite Sheet & Curated Character Preset asset pipeline)
Visual Reference Benchmark: shared/concept_salon.png (Agents MUST visually inspect this image before implementing the 2.5D salon floor layout and SwiftUI Live Queue UI in T5 and T6)
Phase 1 Platform: Native iOS (iOS 15.0+, Swift 5.9+, SwiftUI + Metal/CoreGraphics) supporting iPad (>= 768pt shortest side) and iPhone (< 768pt shortest side).
Phase 2 Portability Requirement: All SQLite schemas, .fairqbackup binary/crypto formats, integer-tenth queue formulas, localization keys (en/vi), sprite manifests, and golden test vectors live in shared/ and MUST remain 100% platform-neutral for future Android parity (Kotlin + Jetpack Compose + Room + Skia + Google Play Billing + Google Drive AppData).


1. MONOREPO & BUILD ARCHITECTURE (ANDROID-PROOF, WINDOWS-AUTHORED, XCODEGEN-COMPILED)
--------------------------------------------------------------------------------
Because initial iOS development and asset generation occur on Windows before compiling on macOS/Cloud Xcode—and Phase 2 will add native Android alongside iOS—DO NOT bury assets inside an iOS-only root and DO NOT hand-edit .xcodeproj/project.pbxproj files. Define the iOS project declaratively in ios/project.yml (XcodeGen) referencing ../shared/ resources.

    FairQ/
    ├── fairq_app.md                        # This blueprint (or fairq_app.txt)
    ├── tools/assets/                       # Hybrid asset pipeline & HTML previews
    │   ├── build_assets.py                 # Unified hybrid asset builder & validator (Nano Banana 3 + Sprite Sheets)
    │   ├── process_sprites.py              # Furniture @1x/@2x scaler (calibrated TARGET_1X_WIDTH) & manifest writer
    │   ├── generate_char_concepts.py       # Generates A-pose techs/clients & side-profile koi concepts (Nano Banana 3)
    │   ├── blender_render_sprites.py       # Headless Blender 4.2-5.x cel-shader (#4A3528 outline) + 2:1 iso renderer
    │   ├── pack_character_sheets.py        # Packs Blender PNG frames into @2x WebP sprite sheets + characters_manifest.json
    │   └── requirements.txt                # Pinned Python dependencies (pillow, numpy, google-genai, cryptography)
    ├── shared/
    │   ├── concept_salon.png               # Visual concept benchmark (used for asset generation & T5/T6 inspection)
    │   ├── nail_salon_fairq_spec.txt       # Full product specification (single source of truth for app logic)
    │   ├── Assets/
    │   │   ├── furniture/                  # Canonical high-DPI RGBA PNGs (@1x/@2x) + furniture_manifest.json
    │   │   ├── characters/                 # Pre-rendered cel-shaded @2x WebP sprite sheets (techs, clients, koi fish) + characters_manifest.json
    │   │   └── avatars_2d/                 # Front-facing 2D bust PNG portraits (240x240 @2x) rendered from Blender models
    │   ├── Fonts/                          # Bundled UTF-8 NotoSans (.ttf) for VN diacritics + PDF
    │   ├── Localization/                   # en.json, vi.json (complete key parity, zero missing keys)
    │   └── test_vectors/                   # Cross-platform golden fixtures emitted by iOS T2/T3 for Android QA
    │       ├── crypto/                     # Golden .fairqbackup files (password + recovery_key) + JSON metadata
    │       └── queue/                      # Golden JSON test vectors (tenths, Late Rule, Midnight Auto-Reset)
    ├── ios/
    │   ├── project.yml                     # XcodeGen spec (iOS 15+, UTType .fairqbackup, ../shared/ resources)
    │   ├── FairQApp/
    │   │   ├── App/                        # Entry point, Lifecycle, Orphan Purge, Midnight Timer
    │   │   ├── Core/
    │   │   │   ├── Normalization/          # NFC text, Backup password, Recovery Key canonicalization
    │   │   │   ├── Crypto/                 # PBKDF2-HMAC-SHA256, AES-256-GCM, .fairqbackup codec
    │   │   │   ├── Storage/                # GRDB SQLite DB, Migrations, NSURLIsExcludedFromBackupKey
    │   │   │   └── Keychain/               # Category A/B/C Keychain partitioning (ThisDeviceOnly)
    │   │   ├── Domain/
    │   │   │   ├── QueueEngine/            # Integer tenths, Deterministic Sort, Split Ledger, Late Rule
    │   │   │   ├── MidnightReset/          # Auto-reset + Backward Clock Tampering Guard
    │   │   │   ├── Security/               # PIN/Passcode, Biometrics, 15s Timeout, Monotonic Lockout
    │   │   │   ├── Monetization/           # Platform-neutral EntitlementStateMachine + StoreKit2Adapter
    │   │   │   └── Backup/                 # Platform-neutral CloudSyncOrchestrator + CloudKitProvider + Share Sheet
    │   │   ├── Rendering/
    │   │   │   ├── Assets/                 # FurniturePNGLoader + SpriteSheetLoader + CharactersManifest
    │   │   │   ├── Cache/                  # CharacterSpriteSheetCache (SE/NW Atlas Textures + GPU Mirror + LRU)
    │   │   │   └── FloorEngine/            # 2:1 Dimetric Isometric Canvas, 5-layer/3-layer Draw, Aquarium, Roaming
    │   │   └── Presentation/
    │   │       ├── Onboarding/             # Quick Start Modal, Interactive Sandbox, Quick Setup Wizard
    │   │       ├── LiveQueue/              # Responsive Split, Top/Stats/Tip Bars, Roster, Action Modals
    │   │       ├── LockAndGates/           # Daily Interactive Lock, Post-Restore Gate, Auth Prompts
    │   │       ├── OwnerHub/               # Dashboard, Tabs 1-6, Embedded Static Preview, UTF-8 PDF Export
    │   │       └── TechnicianPortal/       # Avatar Picker, My Profile, Curated Preset Picker, My Records
    │   └── FairQTests/                     # XCTest suite (runnable via xcodebuild test on macOS/CI)
    └── android/                            # Phase 2 target (Gradle, Kotlin, Compose, Room, Skia, Play Billing)


2. ASSET PIPELINE & RENDERING INTEGRATION ARCHITECTURE
--------------------------------------------------------------------------------
### 2.1 Hybrid Asset Formats & Locked Canonical Orientations
1. Static World & Furniture (shared/Assets/furniture/): Prerendered High-DPI RGBA PNGs
   - Produced via a hybrid pipeline (42 canonical furniture entries total in `furniture_manifest.json`):
     - 36 non-seating world/wall/aquarium/foliage/decor/seasonal items (including 3 Ông Địa altars & 7 water fountains): `tools/assets/build_assets.py` (Nano Banana 3 native RGBA transparency) + `tools/assets/process_sprites.py` (calibrated `TARGET_1X_WIDTH` scaling to 256x128 tile proportions and `@1x/@2x` PNG output).
     - 6 interlocking seating items (`nail_desk_unit`, `nail_client_chair`, `nail_tech_stool`, `pedicure_chair_basin`, `pedicure_tech_stool`, `waiting_massage_chair`, marked `source_3d: true`): static Meshy 7 `.glb` models in `raw_3d/furniture/` rendered in Blender (`tools/assets/blender_render_sprites.py --furniture`) at exact character pixel density (`@1x/@2x` downsampled directly from `@3x`, matching 2-step cel shader & `#4A3528` outline, plus a 3D turquoise spa water plane inside `pedicure_chair_basin`). Seated character sprite sheets are rendered with `ShaderNodeHoldout` against these exact 3D seating models (with depth-aware outline masking), eliminating all 2D chair-backrest/basin/stool overlay splits.
   - Canonical Locked Orientations & Calibrated @1x Widths (No 360-degree Room Rotation):
     - Nail Station: nail_desk_unit (SW diagonal \, 185px @1x), nail_client_chair (NE facing desk, 88px @1x), nail_tech_stool (SW, 78px @1x).
     - Pedicure & Waiting: pedicure_chair_basin (194px @1x), pedicure_tech_stool (76px @1x), pedicure_side_caddy (66px @1x), pedicure_platform_module (256px @1x), waiting_massage_chair (197px @1x), reception_desk (225px @1x), reception_pos_tablet (52px @1x) (all SW); waiting_rug_circular (360px @1x), reception_flower_vase (60px @1x) (SE).
     - Aquarium Enclosure: fish_tank_cabinet_base, fish_tank_glass_front (265px @1x), aquarium_plant_cluster (58px @1x) (SE).
     - Back-Walls & Foliage: Left wall fixtures (SE), Right wall fixtures & seasonal art (SW), shared sconces/lanterns/slab trims (SE mirrored to SW), Corner plants (SE, 100–105px @1x).
   - Driven by furniture_manifest.json (tile_size_px: {256, 128}, footprint_tiles, pivot_px, sockets, layer_role).

2. Dynamic Characters, Koi Fish & 2D Avatars (shared/Assets/characters/ & avatars_2d/):
   Pre-Rendered Cel-Shaded 2D Isometric WebP Sprite Sheets (Curated Presets)
   - Produced via the Windows-compatible AI + Blender pipeline:
     Nano Banana 3 (tools/assets/generate_char_concepts.py) -> Meshy (Image-to-3D + Auto-Rig + multi-animation .glb; static .glb for koi) -> Blender Headless (tools/assets/blender_render_sprites.py: 2-step Toon Shader + post-render View-Z depth-step inner lines & thin 1.5px anti-aliased #4A3528 outer silhouette + 60-deg pitch / -45/+135-deg yaw 2:1 dimetric ortho camera + z_target=0.64 for reclined seated_pedi/seated_waiting so stretched feet never clip at y=480 + procedural fish tail bend) -> tools/assets/pack_character_sheets.py -> @2x WebP sprite sheets (`q=90`) + characters_manifest.json.
   - Curated Preset Catalog (Supersedes Modular SVG Builder):
     - Technicians (12 Presets: tech_f_01..06, tech_m_01..06): Each preset wears cozy spa scrubs matching concept_salon.png and exports 9 animations (idle, walk, seated_work, seated_happy, wave, air_kiss, balloon, tickled, dodge) in canonical SE & NW (400x480 @2x per frame, up to 12 frames at 12 fps, pivot_px: {200, 434}, normalized standing height ~381px @2x / ~191px @1x).
     - Neutral Clients (4 Presets: client_f_01..02, client_m_01..02): Each exports stand_idle, walk, seated_nail, seated_pedi, seated_waiting in canonical SE & NW (reclined seated_pedi & seated_waiting rendered at z_target=0.64 to keep extended shoes unclipped).
     - Aquarium Koi Fish (3 Presets: fish_gold, fish_yellow, fish_blue): 4-frame procedural swim cycle in SE & NW (256x192 @2x per frame, `fish_pivot_px: {128, 96}`).
     - FX & Bubbles: Lightweight native CoreGraphics/Skia vector draws or static PNGs (fx_heart, fx_balloon, client emote bubbles, rising tank micro-bubbles) — ZERO runtime SVG XML parsing required.
     - 2D Roster Bust Portraits (shared/Assets/avatars_2d/<tech_id>@2x.png): 240x240 @2x front-facing bust PNGs rendered directly from the same Blender character models for 100% visual parity between Roster rows and the 2.5D Salon Floor.
   - Locked Station Character Facings:
     - Nail Station: Seated Client always faces NE (GPU-mirrored NW); Seated Technician always faces SW (GPU-mirrored SE).
     - Pedicure Station: Seated Client always faces SW (GPU-mirrored SE); Technician on front stool always faces NE (GPU-mirrored NW).
     - Waiting Area Massage Chairs: Seated Clients always face SW (GPU-mirrored SE).

### 2.2 Mandatory Runtime Caching & Memory Rules (CharacterSpriteSheetCache)
- ZERO SVG XML Parsing at Runtime: All characters, clients, and koi fish are decoded directly from @2x PNG sprite sheets via native platform decoders (CoreGraphics/Metal on iOS; Skia/Bitmap on Android).
- Texture Atlas & Frame-Slicing Cache (CharacterSpriteSheetCache):
  1. Pre-Sliced Sheet Textures: When loading an animation sheet (e.g., tech_f_01/walk_SE@2x.png), slice or bind UV frame rects (frame_w, frame_h, frame_count, fps) into GPU MTLTexture / CGImage (or Android ImageBitmap) once—never decode PNG files inside the <= 24 fps render loop.
  2. 2-Angle Caching + GPU Mirroring (Pro 25-Tech Safe): Store ONLY canonical SE and NW sprite sheets on disk and in VRAM. Render SW and NE by applying a scale(x: -1, y: 1) GPU transform on SE and NW—cutting disk size and VRAM by 50%.
  3. State-Scoped + Lazy LRU Eviction: Preload idle/walk sheets on Clock-In and seated_* sheets when Busy; load tap-reaction sheets (wave, air_kiss, balloon, tickled, dodge) lazily on first tap and evict via LRU; evict floor character textures on Break/Done/Midnight Auto-Reset to keep peak memory well under ~90 MB at 25 active technicians.
  4. Pooled Neutral Clients & Aquarium Koi Fish: Share the 4 preloaded client preset texture pools across all seated/waiting clients and preload the 3 koi species (SE/NW, GPU-mirrored SW/NE) once at startup.
  5. Cached 2D Roster Bust Portraits: Load each technician's avatars_2d/<tech_id>@2x.png once into an offscreen @2x thumbnail cache (updating on Tab 2 add or Technician Portal preset switch). Apply GPU desaturation (saturation = 0) + reduced opacity dynamically for "On Break" rows.
  6. Optional Tab 1 Uniform Mode Tint: When Tab 1 Uniform Mode is enabled with a custom Salon Uniform Color, optionally apply a subtle GPU tint/badge indicator or retain preset-native spa scrubs (since all 12 curated presets already wear cohesive spa scrubs).
- Ground Shadow & Visual Cohesion:
  - Draw a soft dynamic shadow ellipse (#3D2B1F at 15% opacity) at every floor character's pivot_px so crisp cel-shaded sprites feel grounded on raster oak floor tiles.
  - Ensure Blender's 1.5px anti-aliased #4A3528 outer silhouette & subtle depth-step inner lines match furniture PNG outline weight at @1x logical scale.

### 2.3 Exact Draw Order, Station Interleaving & Aquarium Simulation (2:1 Dimetric Projection)
- Projection: screen_x = (world_x - world_y) * (tile_w / 2), screen_y = (world_x + world_y) * (tile_h / 2) - world_z, with tile_w = 256, tile_h = 128.
- Nail Desk Station (5-Layer Blender 3D Holdout Interleave — zero 2D overlay splits or hand masks; verified @2x offsets relative to `desk_pos`, halve for @1x logical points):
  1. `nail_tech_stool` (SW) at `tech_pos + (+26, -2)` (where `tech_pos = desk_pos + (+75, -49)`)
  2. `nail_desk_unit` (SW) at `desk_pos`
  3. `technician` (SW, `seated_work`/`seated_happy`, pre-cut with 3D Holdout against `nail_desk_unit + nail_tech_stool`) at `desk_pos + (+75, -49)` — LED lamp arches cleanly in front of head while both hands overlap tabletop with crisp outlines
  4. `nail_client_chair` (NE) at `client_pos + (-15, +28)` (where `client_pos = desk_pos + (-87, +23)`)
  5. `client` (NE, `seated_nail`, pre-cut with 3D Holdout against `nail_client_chair + nail_desk_unit`) at `desk_pos + (-87, +23)` — back/shoes tuck cleanly behind chair backrest and caster pole
- Pedicure Station (5-Layer Blender 3D Holdout Interleave; verified @2x offsets relative to `pedi_pos`, halve for @1x logical points):
  1. `pedicure_platform_module` (SW) at `pedi_pos + (0, +25)`
  2. `pedicure_chair_basin` (SW, includes 3D turquoise spa water surface inside bowl) at `pedi_pos`
  3. `client` (SW, `seated_pedi`, pre-cut with 3D Holdout against `pedicure_chair_basin` + submerged water volume) at `pedi_pos + (-6, -4)` — thighs sit cleanly on cushion, shoes fully submerged underwater with pants cuffs dipping directly into turquoise water
  4. `pedicure_tech_stool` (SW) at `pedi_tech_pos + (-23, +11)` (where `pedi_tech_pos = pedi_pos + (-189, +94)`)
  5. `technician` (NE, `seated_work`/`seated_happy`, pre-cut with 3D Holdout against `pedicure_tech_stool + pedicure_chair_basin`) at `pedi_pos + (-189, +94)`
- Waiting Area Massage Chairs (2-Layer Blender 3D Holdout; verified @2x offset relative to `wchair_pos`):
  1. `waiting_massage_chair` (SW) at `wchair_pos`
  2. `client` (SW, `seated_waiting`, `-18°` recline pitch + 3D Holdout against `waiting_massage_chair`) at `wchair_pos + (-11, +1)`
- Freshwater Aquarium (6-Layer Interleave + Swim Simulation):
  - Draw order: `fish_tank_cabinet_base` (SE) -> inner-glass clip (`back-lane koi & rising micro-bubbles` -> `aquarium_plant_cluster` (SE) -> `front-lane koi, sinking food pellets & rising micro-bubbles`) -> translucent front-glass water tint (`15%` opacity) & diagonal glass sheen -> front tank bezels (front-top rim, vertical corner posts, bottom-front rim) redrawn on top so fish and plants remain strictly contained behind the frame.
  - Swim Simulation: Each koi maintains local 3D tank coordinates (`u` along SW<->NE axis, `v` back-to-front depth, `z` water height) clamped well inside the inner-glass water volume (`u: 0.10..0.90`, `v: 0.15..0.85`, `z: 0.16..0.72`); swims continuously at `<= 24 fps` with a calm `0.6x` default swim pace, smooth 4-frame tail-swish cycles scaled to speed, curved soft-wall avoidance (no side-to-side ping-pong), soft fish-to-fish separation, and smooth turning between `SE / SW / NW / NE` headings; freezes on current frame in Static, Full Roster, Lock/Gate, and 30m Auto-Idle states.
  - Interactive Tap-to-Feed, Growth, Cooldown & Spawning: Moving micro-bubbles rise continuously from the sand floor; tapping anywhere on the fish tank in Live mode drops sinking fish-food pellets that nearby koi curve toward and eat. Feeding is capped at **7 feedings per hour** (rolling `3600s` window, persisted) to prevent spam. The tank starts with **5 small koi** (`0.26x` of `256x192`); each pellet eaten grows the koi smoothly (`+0.07x`) up to a maximum of **1/4th of the tank length** (`0.70x` of `256x192`, `~104px @2x`). When a koi reaches max length, it spawns **1 tiny baby koi** (`0.18x` of `256x192`, same species) up to a maximum tank capacity of **20 fishes**.
- Idle Floor Behavior: Roaming technicians avoid furniture/other-tech collision bounds inside the Work Area, pause at 0 fps in Static mode, Full Roster mode, Lock/Gate overlays, and after 30m inactivity (Auto-Idle Power Saver).

### 2.4 Implementation Gotchas & Engineering Guardrails (Learned from Phase 1 QA)
Future agents rebuilding iOS or porting Phase 2 Android MUST follow these verified rules to avoid regressions:
1. **Use Exact Manifest Sprite IDs & Single-Tank Bezel Clipping (`furniture_manifest.json`):**
   - Never guess asset IDs; verify exact keys (`waiting_rug_circular`, `reception_desk`, `wall_sconce_classic`, `wall_mirror_oval`, `wall_frame_botanical_small` mirrored `.sw` on the left wall, `plant_potted_monstera`/`tall_leafy`/`broadleaf`).
   - Do **NOT** draw `fish_tank_glass_front` separately (its `pivot_px` differs from `fish_tank_cabinet_base`, causing a duplicated offset tank). Draw `fish_tank_cabinet_base` once, clip water/fish/plants to the exact inner glass polygon, and draw Layer 6 front bezels by clipping `fish_tank_cabinet_base` itself (matching `aquarium_preview.html`).
2. **Calibrated Room Proportions & Aisle Clearances:**
   - Render a true 2:1 dimetric room (`wallHeightPt >= 330pt` so `277pt` sunlit windows fit comfortably and sconces mount high at `liftY: 165–190` clear of chairs/plants), full-span right wood-slat wall, oak plank tiling (`128x73` per `1x1` tile), and 3D floor slab edge.
   - Space Pedicure Chairs `>= 2.30` tiles apart (`~294pt > 256pt` riser slab width) so wooden platforms never overlap; keep a roomy central aisle between Pedicure and Nail Desks; space Waiting Massage Chairs `>= 1.85` tiles apart; scale Reception Desk (`1.5x`, with `1.28x` rug shifted east away from the floor edge and vase/tablet seated on the brown counter), Zen Art (`1.3x`), and Polish Rack (`1.2x`).
3. **Zero `@State` Frame Churn, Natural Walk & Swim Cadence:**
   - Never mutate SwiftUI `@State` (`lastFrameDate`) inside a `24 fps` `TimelineView` / `.onChange` loop; track elapsed time inside `AquariumSimulation.step(at:)` instead.
   - Scale aquarium `(du, dv)` velocity by `tankLen = 3.6` and `tankDepth = 1.05` before computing 4-way isometric `facingAngle`, and drive per-fish tail-swish `animTime` + `depthScale` + nose pitch `tilt`.
   - `walk_SE@2x.png` contains 3 walk cycles (6 steps) per 12 frames: play `"walk"` at **`5.5 fps`** paired with **`72 pt/sec`** constant linear movement along strictly isometric-axis open walkway segments (avoiding `smoothstep` easing or furniture overlap) to prevent foot-sliding.
4. **Finger-Anchored Pinch-to-Zoom & Tap Hit-Testing:**
   - SwiftUI `MagnificationGesture` on iOS 15+ scales around `(0,0)` instead of the fingers. Use a `UIViewRepresentable` (`UIPinchGestureRecognizer` + `UIPanGestureRecognizer` + single/double tap) reading `gesture.location(in: view)` for true finger-anchored zoom, and convert single-tap coordinates to world space to hit-test idle technicians (playing reactions at `currentPos` without teleporting) or the aquarium tank specifically (drawing visible `3.2pt` outlined pellets + toast feedback).
5. **SwiftUI, iPadOS, Localization & CI Guardrails:**
   - **iPad Sheets & `Form` Buttons:** Always attach `.navigationViewStyle(.stack)` to modal `NavigationView`s (prevents collapsed split-view sidebars on iPadOS) and `.buttonStyle(.borderless)` to inline buttons inside `Form`/`List` rows (prevents one tap firing every button in the row).
   - **iPhone Portrait Ergonomics:** Put the top header/stats inside the vertical `ScrollView` (non-sticky), pin `Assign / Clock-In` via `LazyVStack(pinnedViews: [.sectionHeaders])`, provide a collapsible `"Salon Floor"` toggle, and keep the bottom tip bar minimal in height.
   - **CI Signing & XCTest Host:** Do **NOT** pass `CODE_SIGNING_ALLOWED=NO` to Simulator `xcodebuild test` (breaks Keychain `SecItemAdd` `-34018`; retain it only for `build-unsigned-ipa`). Check `XCTestConfigurationFilePath` in `FairQApp.swift` to render `Color.clear` during unit tests so live `24 fps` canvas timers do not starve `.main` test expectations.
   - **100% Localization Parity:** Route all modal titles, buttons, status labels, and tip bar labels—not just event log entries—through `LocalizationManager` (`en.json` / `vi.json`).


3. STEP-BY-STEP BUILD MILESTONES (EXECUTE SEQUENTIALLY IN ANTIGRAVITY / CODEX)
--------------------------------------------------------------------------------
Execution Rule for Agent: Complete one milestone at a time. Write clean, modular, senior-level Swift with concise why-comments and comprehensive XCTest coverage before advancing. Never invent shortcuts around security, lockout timing, integer tenths, or downgrade state rules in shared/nail_salon_fairq_spec.txt. Keep all domain state machines decoupled from iOS-specific SDKs via clean Swift protocols so Phase 2 Android maps 1-to-1.

### Milestone T0 — Project Scaffold, Build Config & Core Utilities
- Tasks:
  1. Create ios/project.yml (XcodeGen) targeting iOS 15.0+, Universal (iPhone + iPad), referencing ../shared/Assets, ../shared/Fonts, ../shared/Sounds, ../shared/Localization, declaring custom UTType com.fairq.backup (.fairqbackup conforming to public.data), Face ID usage string, and UISupportedInterfaceOrientations.
  2. Configure SPM dependencies (GRDB.swift; wrap AdMob behind a BannerAdProvider protocol so builds succeed cleanly before/after adding Google Mobile Ads SDK).
  3. Implement TextNormalizer (single-line NFC + trim + newline-to-space, backup password NFC-only preserve spaces, Recovery Key canonicalizer stripping - and spaces + ASCII uppercase).
  4. Implement LocalizationManager (en.json, vi.json, real-time @Published switching, structured event rendering engine).
  5. Verify asset pipeline validation via `python tools/assets/build_assets.py --target validate` (verifying canonical furniture PNGs, @2x WebP character/client/koi sprite sheets, 2D bust portraits, and manifest completeness in shared/Assets/).
- Exit Gate: xcodegen generate succeeds inside ios/; XCTest verifies all normalization rules and en/vi key parity.

### Milestone T1 — Persistence, OS Backup Exclusion & State Partitioning
- Tasks:
  1. Implement DatabaseManager using GRDB inside a dedicated Application Support directory with NSURLIsExcludedFromBackupKey = true on directory + SQLite/WAL/SHM files.
  2. Design normalized SQLite schema (Salon config, Hours Mon-Sun, Technicians with deterministic starter `preset_id` [tech_f_01..06 / tech_m_01..06] & active_status, Categories & Services with protected "Add-ons / Custom", Shift Sessions, Services/Split Ledger, Structured Events, Early Blocker tracking) with identical table/column semantics for Phase 2 Android Room parity.
  3. Implement KeychainStore strictly partitioned into Category (A) (portable hashes/Recovery Key), (B) (device-local lockouts, last_unlocked_date, biometrics flag, cloud link state, factory_reset_execute_at), and (C) (device-local StoreKit entitlement cache & anchors) using kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly.
  4. Implement Clean Install Orphan Purge on launch when SQLite DB is absent (wipes (B) + orphaned (A), retains (C)).
- Exit Gate: Unit tests verify DB migrations, protected category auto-repair, and orphan purge preserving Category (C).

### Milestone T2 — Cryptography, Authentication, Lockout & Golden Crypto Vectors
- Tasks:
  1. Implement CryptoEngine: PBKDF2-HMAC-SHA256 (CommonCrypto, locked fixed cross-platform iteration count 600,000, 256-bit key, UTF-8 NFC encoding) + AES-256-GCM (CryptoKit, 12-byte CSPRNG nonce, 16-byte tag) with explicit versioned header in GCM AAD for .fairqbackup and CloudKit payloads.
  2. Implement AuthService: Owner 6-digit PIN / 6-64 alphanumeric Passcode toggle, LAContext (biometryCurrentSet) fallback, Tech 4-digit PIN, CSPRNG Local Recovery Key flows (Standard Recovery vs. Restore Overwrite Bypass), 15s inactivity timer (pausing during OS biometric sheets), monotonic + wall-clock clamped lockout escalation (Tech: 5 fails -> 30s; Owner: 5 fails -> 1m -> 5m -> 15m -> 30m).
  3. Implement Daily Interactive Lock (today_local_date != last_unlocked_date).
  4. Export Golden Crypto Vectors into shared/test_vectors/crypto/ (sample .fairqbackup archives for password and recovery_key modes + expected decrypted JSON + PIN hash test vectors) so Phase 2 Android JUnit tests prove byte-for-byte cross-platform decryption.
- Exit Gate: Unit tests verify encryption round-trip, AAD tamper rejection, lockout escalation/clamping, Recovery Key canonicalization, and golden vector generation.

### Milestone T3 — Fair Turn Queue Engine, Late Rule, Midnight Reset & Golden Queue Vectors
- Tasks:
  1. Implement exact integer-tenth math: base_tenths = (price_cents + 50) // 100, final_tenths = (base_tenths * (100 - reduction_pct) + 50) // 100.
  2. Implement deterministic roster sorting (Idle, Busy, On Break), queue_order, client_group_id / root_client_group_id, Split Ledger (merging by tech_id), and 0-pt service preservation.
  3. Implement Late Rule state machine (open day + cutoff open + grace, Early Blocker snapshotting/satisfaction, Break preservation, Void/Replace/0-pt Transfer reversion, Finish permanence, mid-day toggle).
  4. Implement Midnight Auto-Reset Engine + Backward Clock Tampering Guard + Timezone Change Guard.
  5. Export Golden Queue Vectors into shared/test_vectors/queue/ (inputs + expected integer tenths, roster sorting, Late Rule transitions, and Midnight Auto-Reset outputs) for Phase 2 Android parity verification.
- Exit Gate: Exhaustive XCTest suite passes and golden queue test vectors validate cleanly.

### Milestone T4 — Monetization (StoreKit 2 Adapter + Neutral State Machine)
- Tasks:
  1. Create FairQ.storekit local configuration file (Standard $12, Pro $18, Subscription Group, Intro Offers).
  2. Strictly separate StoreAdapter protocol (implemented by StoreKit2Adapter on iOS; PlayBillingAdapter in Phase 2 Android) from the platform-neutral EntitlementStateMachine (Clear All Anchors, Exhaust Grace, Record Store Expiration, Clock Rollback Guard, 72h retry, 7-day offline grace).
  3. Implement Shared Downgrade Execution Rule (pending_downgrade immediate vs. deferred, paused_downgrade oldest-N retention + auto-unlock only on strict cap increase) and Ad Banner visibility policy.
- Exit Gate: Unit tests simulate every anchor state transition, clock rollback clamping, and deferred downgrade completion at Midnight Auto-Reset using mock StoreAdapters.

### Milestone T5 — Hybrid Sprite Loader, Sheet Cache & 2.5D Isometric Salon Floor Engine
- Visual Inspection Requirement: Before writing rendering/layout code, inspect shared/concept_salon.png to match the exact spatial zoning (Left Work Area with Nail Desks [Client NE, Tech SW] + raised Pedicure platform [Chair/Client SW, Tech NE], Center Aquarium divider, Right Waiting Area with circular white rug + curved Reception Desk + flower vase + POS tablet + 4 Zero-Gravity Massage Chairs [SW], Left Back-Wall windows/oval mirror/2 sconces, Right Back-Wall vertical wood slats/3 sconces/Zen art/20-color polish rack, 3 Corner Plants), warm spa lighting, and character proportions/line weights.
- Tasks:
  1. Implement FurnitureSpriteStore (loading @1x/@2x/@3x canonical PNGs + furniture_manifest.json) and CharacterSpriteSheetCache (loading @2x sprite sheets + characters_manifest.json, frame-rect UV slicing, SE/NW caching, GPU SW/NE mirror, state-scoped + LRU tap-reaction eviction, client preset pooling, koi swim sheet cache, 2D bust PNG cache).
  2. Build SalonFloorView (hardware-accelerated CALayer/Metal/CoreGraphics canvas: 60 fps pan/pinch zoom, Smart Default Camera, Live <= 24 fps / Static / 30m Auto-Idle Power Saver, 0 fps pause when obscured).
  3. Implement procedural room expansion (1-25 Nail Desks, ceil(2/3 * N) capped at 10 Pedicure Chairs, Station Compaction & Pedicure Overflow), 4-chair Waiting Area Invariant, Aquarium 4-layer koi/bubble swim simulation, Idle roaming + tap reactions, Busy client bubbles (2-5 min), and Seasonal swaps.
- Exit Gate: Floor renders cleanly in Simulator with 25 active technicians without exceeding memory budget; 5-layer Nail Desk, 5-layer Pedicure, 2-layer Waiting Chair (Blender 3D Holdout), and 6-layer Aquarium interleaving visually match shared/concept_salon.png and the verified station composite offsets in Section 2.3.

### Milestone T6 — Live Queue Screen, Responsive Layouts & Queue Action Modals
- Visual Inspection Requirement: Before building the SwiftUI screens, inspect shared/concept_salon.png to match the exact UI theme, color palette (warm ivory #FAF3E8 background, muted sage/teal #6F998E primary buttons/active toggles, soft beige cards, espresso #4A3528 typography, UP NEXT warm coral pill, Late badge, 2D circular bust avatars), Top Quick Control Bar (1.2× larger salon title + taller `"Exit Demo"` top-bar CTA in Demo mode), Stats Bar, Pinned Assign/Clock-In action bar (hiding **Assign** and expanding **Clock-In** to full width whenever no assignable technician is clocked in), Idle/Busy/On-Break roster cards, and Bottom Tip Bar (Salon Portal & Technician Portal hidden in Demo mode; Technician Portal also hidden when roster is empty; Event Log, Live Display when enabled, and Tablet `Full / Normal / Compact` segmented toggle with `8pt` corner radius matching Event Log). Also render the salon name centered and parallel to the top/bottom bezels (`~23.85°` isometric shear) on the reception desk's flat front panel.
- Tasks:
  1. Build responsive Live Queue Screen (iPad: Left Canvas + Compact/Normal/Full Roster; iPhone Portrait: Top Roster + Bottom Canvas >= 240dp; iPhone Landscape: Left Roster + Right Canvas).
  2. Build Top Quick Control Bar, Stats Bar (UP NEXT status messages, Bell Chime), Bottom Tip Bar, Roster (Idle/Busy/On Break, 3s highlight glow + auto-scroll), and Event Log.
  3. Build Queue Action Modals (`ClockInModalView` [requiring tech 4-digit PIN on avatar tap], `AssignServiceModalView` [w/ photo station toggle], `FinishServiceModalView` [requiring tech 4-digit PIN on confirm], `ModifyServiceModalView` [requiring Owner 6-digit PIN to Void Service], `TransferServiceModalView` [w/ Split Sliders & requiring receiving tech's 4-digit PIN], `BreakPromptModalView`, `Return` button PIN gate on `LiveQueueScreen`, and `EventLogModalView`), all styled with `FairQModalScaffold` + `SalonSettingsSectionCard` matching Salon Settings, plus `AdaptiveAuthModalView` (15s timeout and tactile numeric keypad press feedback).
- Exit Gate: UI tests / manual simulator run through complete client lifecycle (Assign -> Waiting -> Pedi -> Transfer -> Finish -> Station Promotion) visually matching shared/concept_salon.png.

### Milestone T7 — Welcome Quick Start, Interactive Sandbox & Quick Setup Wizard
- Tasks:
  1. Build blurred Interactive Sandbox + Quick Start modal (EN | VI, Create my salon, Have a salon backup? opening Restore Salon Backup modal, Try the demo!).
  2. Build 100% ephemeral in-memory Demo Salon (`"Lotus Nail & Spa"` header without `"(Demo)"` suffix, `"Exit Demo"` top-bar CTA + Demo Settings in bottom bar; Salon Settings & Technician Portal buttons hidden).
  3. Build standalone First-Launch Quick Setup Wizard (`FairQModalLayout`: `75% × 85%` on larger tablets `>= 900pt` width, `92% × 92%` on compact/small screens `< 600pt` and small tablets `< 900pt` width; blurred Salon Settings-styled modal with Salon Name/Language/Timezone + descriptions, Initial Defaults underneath, merged **Salon Credentials** w/ strict 6-digit `Pin6UITextField`, `10%`-width `Regenerate` button, highlighted **PIN Recovery Passkey**, single photo-confirmation checkbox, automatic keyboard dismissal on tap, and large `"Complete"` button opening Salon Settings -> **Technicians** tab).
- Exit Gate: Verify Sandbox state never leaks to SQLite and Quick Setup initializes both last_reset_date and last_unlocked_date.

### Milestone T8 — Salon Settings (Tabs & Bundled-Font PDF Export)
- Tasks:
  1. Build responsive blurred modal presentation (`FairQModalLayout` + `FairQModalScaffold` in `FairQTheme.swift` / `FairQApp.swift`: `75% × 85%` on larger tablets `>= 900pt` width, `92% × 92%` on compact/small screens `< 600pt` and small tablets `< 900pt` width, bottom-right border shadows on Salon Settings / Technician Portal / Event Log, global `.fairQAutoDismissKeyboard()` on outside taps; `preferredColorScheme` `.dark`/`.light` synced to `InterfaceTheme.isDark` across 4 light + 3 dark themes: `Midnight Champagne`, `Noir & Dusty Rose`, `Midnight Sapphire`), persistent header (`"Done"`), `SalonSettingsSectionCard` (`19pt` serif headers + active glow, `1.5×` taller / `1.1×` wider tab strip pills; 15%-shorter `44pt` pills on compact screens), `FairQSegmentedControl`, `FairQInlineMenuPickerRow` (single-line truncated inline pickers for Timezone [America & Canada via `FairQTimeZones`], Interface Theme & Salon Designs), default **Salon** tab (address placeholder `"Salon's location"`, **Salon Designs** 50/50 split on regular widths / `.fitFullRoom` Floor Preview placed between title & `Wall Slats` on compact screens, altar & 7-style water fountain hidden `.none` by default, **Uniform Settings** w/ `ColorPicker` + `UniformTintProcessor.swift` [`33%–95%` scrub-matched band], **Additional Queue Rules**), `"X"` Delete buttons in Technicians & Catalog cards, and **History** tab (date selector `DatePicker` + `"Today"` reset via `SalonDatabaseStore.loadHistoricalShift`, live clocked-in technician `pts` listed under Shift Revenue, Per-Technician Breakdown hidden when no events logged for the day, `"Export PDF Report"`).
  2. Build **Technicians** tab (glowing empty-roster notice above Add Technician when empty; `Technicians` list card hidden when empty; 2-column Add Technician—50/50 on tablet portrait, 65/35 with 30% narrower `Character` column on tablet landscape—with titled `Display Name`, center-aligned highlighted/glowing `4-Digit PIN` above `Gender`, filled Add Technician button on left, `BustAvatarView` carousel on right; delete confirmation alert; `"Done!"` warm-glow checkmark toast on creation; `FairQModalScaffold` `EditTechnicianSheet`), **Services** tab (**Add Service** card & button [`"Add Service"` / `"Thêm dịch vụ"`] above alphabetically sorted **Catalog** with `$1–$250` price slider, `StationPhotoSegmentedControl` furniture photos for Station Location, Catalog rows showing station icon photo + name + dollar price only, delete confirmation alert, `"Done!"` warm-glow checkmark toast on creation, `FairQModalScaffold` `EditServiceSheet`), and **Membership** tab (**Current Membership** showing `Total Technicians` + `Salon Live Stream` green/red status icon, 2-column Standard `$8/mo` [`"Best Value"` + border highlight] vs. Pro `$15/mo` comparison cards with live static previews, `.subheadline` bullets incl. `"No Ads"`, Pro advantages callout, StoreKit 2 + Offer Codes). Also support Closed-Shop Floor Mode in `SalonFloorView` / `AquariumSimulation` (`isShopClosed: !hasClockedInTechnician`: wall sconce lights off, window sunlights removed, koi resting at plant bases, dark midnight radial overlay `0.50`–`0.70`, staggered `1.65s` wall-light warm-up flicker + overlay fade-out on first clock-in, respecting `accessibilityReduceMotion` / `.staticMode`), extra right-wall sconce `"right_art_polish"` centered between art frame (`0.34`) and polish rack (`0.74`), `FairQKeypadFeedback` haptics/iPad key-click audio (`1104`) on numeric keypad + `buttonTap()` on Add Technician / Add Service / Clock In / Assign, and 95%×95% `FairQNumericKeypad` modals with swift glow press feedback.
  3. Build **History** offline UTF-8 PDF export: MUST render exclusively using the bundled NotoSans / DejaVuSans .ttf font from shared/Fonts/ (NEVER iOS SF Pro / systemFont) so Vietnamese diacritics, layout, and pagination match Phase 2 Android PdfDocument output, supporting "Omit Dollar Values" + native Share Sheet.
  4. Wire full runtime SQLite persistence (`DatabaseManager.closeForFactoryReset` / `ensureOpen`, `SalonDatabaseStore.swift`, `v2_runtime_persistence_columns` migration) for cold-launch hydration, queue mutations, technicians/services CRUD, historical shift lookups, midnight resets, and same-session Factory Reset → Restore without SQLite I/O errors, plus Tab 6 inline Backup Password export/restore (`ActivityShareSheet` -> `SafeRestoreCoordinator`, preserving `pinHashesByTechId`).
- Exit Gate: Exported Vietnamese & English PDFs render all diacritics cleanly with bundled .ttf font; Tab 1 static preview updates immediately on edits.

### Milestone T9 — Tab 6 Backup/Restore, CloudSyncOrchestrator, .fairqbackup & Factory Reset
- Tasks:
  1. Implement .fairqbackup local export (temp excluded cache dir, UIActivityViewController Share Sheet with custom UTType + password reminder) and import (UIDocumentPickerViewController + "Open In" routing).
  2. Strictly separate CloudBackupProvider protocol (CloudKitProvider on iOS; GoogleDriveAppDataProvider on Phase 2 Android) from the platform-neutral CloudSyncOrchestrator (State Matrix 1 -> 2 -> 3 -> 4, Post-Restore Unlinked State).
  3. Implement Safe Restore Sequence (Pre-Restore Gate -> Sealing -> Phase 1 Date Check -> Phase 2 Target Entitlement -> Phase 3 Quota/Reconciliation -> Post-Restore Auth Gate).
  4. Implement Immediate Factory Reset (`"Erase Everything"` enabled by default -> `FactoryResetSalonNameModal` exact Salon Name confirmation -> Owner PIN `AdaptiveAuthModalView`, closing `DatabaseManager.closeForFactoryReset()` before deleting SQLite/WAL/SHM files + Category (A) + Category (B) while retaining Category (C)).
- Exit Gate: Test same-platform online/offline restore, simulated cross-platform .fairqbackup restore, same-session Factory Reset -> immediate Restore + config save, and Factory Reset expiration across app relaunch.

### Milestone T10 — Technician Portal & Final Spec Audit
- Tasks:
  1. Build Technician Portal (2D Avatar Picker excluding deleted—hiding `"Select Your Avatar"` / `"Choose your profile..."` when empty—`"Done"` header button, merged **Profile Editor** tab combining Display Name + `"Change My Pin"` 2-step numeric keypad modal + 2.5D Curated Character Preset Picker among the 12 Female/Male presets with smooth 24 Hz `Canvas` 2.5D preview—no animation pills or `tech_f_xx` IDs—and 2D bust preview, live floor/roster cache refresh + uniform tinting, plus **My Records** 30/60/90 days).
  2. Run full regression pass against every requirement in shared/nail_salon_fairq_spec.txt (and asset preset spec overrides documented above).
- Exit Gate: Full XCTest suite green + Simulator verification on iPad & iPhone in both en and vi.

### Milestone T11 — Local Wi-Fi Live Queue Display (Read-Only HTTP/SSE Viewer)
- Tasks:
  1. Declare `NSLocalNetworkUsageDescription` and `NSBonjourServices` (`_http._tcp`) in `ios/project.yml` so iOS 15+ permits local LAN `NWListener` sockets on the salon Wi-Fi.
  2. Implement `Core/LiveDisplay/` (decoupled from SwiftUI views for clean Phase 2 Android parity):
     - `LiveDisplayModels.swift` & `LiveDisplayPrivacy`: Defines `LiveDisplayMode` (`floor_and_roster`, `roster_only`), `LiveDisplayStatus` (`disabled`, `waitingForWifi`, `running(url, port)`, `failed`), `LiveDisplayThemeColors` (mapping all 7 `InterfaceTheme` presets: 4 light + 3 dark), `LiveDisplayFloorSnapshot` (single-source-of-truth coordinates serialized from `SalonFloorLayout`), `LiveDisplayStateSnapshot` (`schemaVersion: 1`), and `LiveDisplayPrivacy.buildSnapshot(...)` (strictly omitting TURN pts, prices, phone numbers, PINs, and emptying roster/floor when Daily Lock `isLocked == true`; plus `abbreviateClientName` `"First L."`).
     - `LiveDisplayViewerRegistry.swift`: Thread-safe `NSLock` slot manager with CSPRNG 8-char unambiguous token (`23456789ABCDEFGHJKMNPQRSTUVWXYZ`), constant-time token validation, persistent `deviceId` slot replacement on browser refresh, paid-tier caps (`Free`: 0, `Standard`: 2, `Pro`: 5), `updateLimit(_:)` excess eviction, and `rotateTokenAndDisconnectAll()`.
     - `LiveDisplayHTTPServer.swift`: Pure-Swift `NWListener` HTTP/1.1 + SSE server on preferred TCP port `8484` (ephemeral fallback if busy) + POSIX `getifaddrs` Wi-Fi IPv4 discovery (`en0` preferred, skipping `127.x` and `169.254.x.x`). Strictly rejects non-`GET`/`HEAD` (`405`), validates `?k=<token>` (`403` / SSE `event: unauthorized`), serves `/`, `/index.html`, `/state`, `/events?k=<token>&d=<deviceId>` (with 15s `: keepalive` heartbeats, `event: state`, `event: limit`, `event: unauthorized`), `/font/NotoSans-Regular.ttf`, and `/assets/<path>` guarded by `safeAssetURL` path-traversal checks (`.png`/`.json` only inside bundled `Assets/`).
     - `LiveDisplayHTMLTemplate.swift`: Passive zero-interaction HTML5/CSS/JS viewer (`pointer-events: none; user-select: none`, CSP headers, `NotoSans-Regular.ttf` `@font-face`, `localStorage` `deviceId`, `EventSource` bootstrap, inherits active `InterfaceTheme` in initial `:root` + `<meta name="theme-color">` and live SSE updates with gold UP NEXT styling, responsive `minmax(0, 1fr)` / `4:3` mobile 2.5D `<canvas>` with `ResizeObserver` using `SalonFloorLayout` coordinates & bundled sprite sheets, `roster_only` cards + waiting list, Daily Lock `"Salon Closed"` overlay, and `limit` 10s auto-retry overlay).
     - `LiveDisplayManager.swift`: `@MainActor` coordinator observing `LiveQueueViewModel` (`100ms` debounced push + `$shiftState`/`$keepScreenAwakeWhenClockedIn`), `OwnerHubViewModel` tier changes, `LocalizationManager`, `FairQThemeManager`, `UIApplication` foreground/background lifecycle (pausing without rotating token), `NWPathMonitor`, unified `UIApplication.shared.isIdleTimerDisabled` screen-awake policy (active when Live Display is streaming OR when Salon Settings `"Keep Screen Awake"` [default ON] is enabled with ≥1 technician clocked in), and `CIQRCodeGenerator` (`240pt`, level `M`) QR image generation. *(Pre-release guardrail: `qaUnlockBypassEnabled` MUST be removed before App Store release.)*
  3. Build Front-Desk UI:
     - `UI/OwnerHub/LiveDisplaySettingsTabView.swift`: Dedicated `Live Display` tab in `OwnerHubView` (Free preview + upgrade CTA/toggle routing to Membership; Paid **Salon Live Stream** card with `"Streaming Status"`, `"Viewer(s)"`, and `"Enable Streaming Server"` toggle, plus—when switched on—**Viewer Screen Layout** with glowing screen-awake notice directly under the title, responsive 60%/40% split [60% left: mode options + live preview card with mode-specific caption; 40% right: QR code + local URL + `"Refresh QR Code"` button]).
     - `UI/Modals/LiveDisplayQRModalView.swift` & `LiveQueueScreen.swift` bottom Tip Bar `"Live Stream"` button (shown next to `"Events"` only when unlocked and enabled; displays live status, `active/limit` pill, Pro upgrade banner when Standard hits `2/2`, QR code + copyable URL, 4-step instructions, and `"Refresh QR Code"` alert).
- Exit Gate: `LiveDisplayTests` verify token validation, viewer cap replacement/eviction, path-traversal rejection, `405`/`403` HTTP enforcement, privacy filtering & Daily Lock redaction, and `isIdleTimerDisabled` / tier-downgrade lifecycle.

### Milestone T12 — Real Banner Ads Integration (Google AdMob + Non-Personalized Sponsors)
- Current State: `SponsorsAdCardView` (`Core/Monetization/BannerAdProvider.swift`) renders a clean non-sticky banner card holder (no `"Sponsors"` / `"AD"` header row) at the top of each scrollable tab in Salon Settings & Technician Portal and compact above the bottom tip bar on tablet `LiveQueueScreen` only (omitted on small screens), collapsing automatically on paid plans (`Standard`/`Pro`) or offline. `OwnerHubViewModel` and `TechnicianPortalViewModel` currently default to `NoOpBannerAdProvider`.
- 5-Step Integration Instructions (When Ready to Enable Live Ads):
  1. **Create Google AdMob Account & Ad Units:** Register FairQ in AdMob and create Banner Ad Units for `fairq-owner-hub-banner`, `fairq-tech-portal-banner`, and `fairq-full-mode-banner`.
  2. **Add Google Mobile Ads SDK (`ios/project.yml`):** Add Swift Package dependency `https://github.com/googleads/swift-package-manager-google-mobile-ads` and link `GoogleMobileAds` to the `FairQApp` target.
  3. **Configure `Info.plist`:** Add `GADApplicationIdentifier` (your AdMob App ID) and `SKAdNetworkItems` (Google's SKAdNetwork IDs) in `ios/project.yml`.
  4. **Implement `AdMobBannerAdProvider`:** Create `AdMobBannerAdProvider: BannerAdProvider` wrapping `GADBannerView` inside a `UIViewRepresentable`, and inject it into `OwnerHubViewModel`, `TechnicianPortalViewModel`, and `LiveQueueScreen` in `App/FairQApp.swift`.
  5. **Privacy & App Store Compliance:** Use **non-personalized (contextual) ads** (`GADRequest` with `npa = "1"`) so the front-desk iPad does not need an App Tracking Transparency (ATT) popup, and update App Store Connect **App Privacy** disclosures before release.
- Exit Gate: Live/test AdMob banners render inside `SponsorsAdCardView` on Free tier when online and collapse cleanly to zero height on Standard/Pro or offline.


4. PHASE 2 ANDROID PORT ROADMAP (WHEN READY AFTER iOS)
--------------------------------------------------------------------------------
- Reuse directly from shared/: PNG furniture + manifests, @2x PNG character/client/koi sprite sheets + characters_manifest.json, 2D bust PNGs, bundled NotoSans/DejaVuSans .ttf fonts, sounds, en.json/vi.json, SQLite schema, and golden test vectors in shared/test_vectors/.
- Platform Swap Mapping (1-to-1 with iOS Protocols):
  - GRDB -> Room/SQLite + android:allowBackup="false" + fullBackupContent + dataExtractionRules
  - Keychain (ThisDeviceOnly) -> AndroidKeyStore + EncryptedSharedPreferences
  - StoreKit2Adapter -> PlayBillingAdapter (RSA Purchase verification, estimated period end, InAppMessageCategoryId.TRANSACTIONAL)
  - CloudKitProvider -> GoogleDriveAppDataProvider (OAuth + Drive appDataFolder)
  - CoreGraphics/Metal Sprite Sheet Cache -> Skia / Compose ImageBitmap `CharacterSpriteSheetCache` (frame slicing + GPU `scale(-1f, 1f)` mirroring + LRU eviction)
  - UIGraphicsPDFRenderer -> android.graphics.pdf.PdfDocument + StaticLayout using bundled .ttf font
  - UIActivityViewController / UIDocumentPickerViewController -> FileProvider content:// (application/octet-stream) + Intent.ACTION_SEND / SAF ACTION_CREATE_DOCUMENT / ACTION_OPEN_DOCUMENT
  - LiveDisplayHTTPServer (`NWListener`) + `NWPathMonitor` + `isIdleTimerDisabled` + `CIQRCodeGenerator` -> Embedded Ktor CIO / local `ServerSocket` HTTP+SSE server on port `8484` + `ConnectivityManager.NetworkCallback` (Wi-Fi IPv4) + `WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON` + ZXing QR bitmap (reusing the exact `LiveDisplayStateSnapshot` JSON schema and HTML5/JS viewer template)
- Verification Gate: Android JUnit suite MUST decrypt all iOS-generated golden .fairqbackup files in shared/test_vectors/crypto/ and pass all shared/test_vectors/queue/ assertions before UI QA.
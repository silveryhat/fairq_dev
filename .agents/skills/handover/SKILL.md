---
name: handover
description: Syncs source-of-truth docs if needed and updates .agents/rules/handover.md (Sections 0–5) for Google Drive Mirror Mode cross-PC continuation.
---

# Session Handover (`/handover`)

Follow these steps in order before ending a work session:

## 1. Inspect Session State
- Run `git status --short` and `git log -n 5 --oneline` to capture the exact latest pushed commit SHA on `main`, any **uncommitted local edits** pending to batch, and any untracked local QA captures (`IMG_*`).
- Never auto-commit or auto-push during `/handover` (strictly follow `.agents/rules/git_workflow.md`).
- If sprites or localization files were touched in this session, confirm `python build_assets.py --target validate` exits `0` and record the verified `en.json` / `vi.json` key parity count.
- Note any environment checks or changes on the current machine (Work PC vs. Home PC).

## 2. Audit & Update Source-of-Truth Docs (`shared/nail_salon_fairq_spec.txt` & `fairq_app.md`)
Do NOT only check the last few turns—cross-check **this session's work, recent `git log` commits, and `.agents/rules/handover.md`** against `shared/nail_salon_fairq_spec.txt` and `fairq_app.md` to catch any feature or milestone not yet documented in the source-of-truth docs. Specifically check for:
- **New or changed product features & UX flows:** New screens, tabs, modals, settings, themes, tier/entitlement rules, privacy/security/networking behaviors, or Info.plist/manifest permissions (e.g., Live Queue Display, new Owner Hub / Technician Portal capabilities, Offer Codes, new floor decor/interactions).
- **New architecture modules, milestones & Phase 2 Android parity:** New `Core/` or `UI/` subsystems, new milestones (`T11+`), XCTest exit gates, pre-release guardrails, and updated 1-to-1 platform swap mappings in `fairq_app.md` Section 4.
- **Asset & pipeline changes:** New or recalibrated sprite sizes, `@1x/@2x/@3x` offsets, `pivot_px`, occlusion overlays, station draw orders, asset manifests (`characters_manifest.json`, `furniture_manifest.json`), folder layout, or newly added/deleted production scripts.

**Rules for doc updates:**
- **Reproducible detail (never terse one-liners for new features):** When a new feature or major milestone is added, document it in enough detail across `shared/nail_salon_fairq_spec.txt` (business rules, tier caps, security/privacy invariants, edge cases, UI controls) and `fairq_app.md` (milestone tasks, file/module responsibilities, platform APIs, exit gates, Phase 2 Android mapping) that a new agent reading only those two files can build the exact same feature without missing any function.
- **Targeted edits:** Make targeted additions/updates only to the affected sections—never rewrite unrelated sections.
- If a thorough check confirms both files are already completely up to date with all implemented features and recent commits, leave both untouched and confirm that in Step 4.

## 3. Update `.agents/rules/handover.md`
Keep the YAML frontmatter (`trigger: always_on`) intact at the very top, preserve the **Sections 0–5** structure, and keep the file compact (**≤ 14 KB / ~120 lines**, well under the 24 KB rule truncation cap) by condensing older completed QA passes into concise one-line summaries. Update each section as follows:

- **Header Metadata:**
  - Update `Last Updated` to today's date/time.
  - Ensure `Sync Method` reflects **Google Drive for Desktop (Mirror files mode) + GitHub (`main` branch)** with the latest pushed commit SHA and CI status (verified green vs. pending), and list active workspace rules (e.g., `.agents/rules/git_workflow.md`).
- **Section 0 — Cross-PC Workflow & Sync Rules:**
  - Keep the Google Drive Mirror Mode rules intact; update only if sync tooling or rules change.
- **Section 1 — Environment & Stack:**
  - Preserve Work PC / Home PC verification notes. Update only if new tools/packages were installed, versions changed, or Home PC setup was verified.
- **Section 2 — Current Progress Snapshot:**
  - Move newly finished items into `Completed & Validated` (update counts such as furniture/tech totals, sprite sheet totals, localization key parity, and latest validation exit status).
  - Record deliberate **user UX/visual decisions, product choices & hard guardrails** ("do not undo" choices such as iOS 15.0 deployment target `#available` guards, clean Blender chair outlines, Apple Offer Codes vs. custom server, layout placements, or default options) so the next agent preserves them.
  - Maintain a brief **`Known Stubs & External Setup Pending`** bullet listing any unwired UI callbacks, placeholder flows, or external portal steps (e.g., App Store Connect) so a new agent never mistakes a completed milestone for 100% end-to-end wiring.
  - Update `Remaining` with any open bugs, failed checks, or pending items before the active milestone.
- **Section 3 — Summary of Key Fixes & Locked Specs (Preserve + Append/Refine):**
  - **Do NOT wipe out existing locked specs** (such as calibrated `z_target`, occlusion overlays, and the locked station draw orders/offsets) unless they were explicitly superseded.
  - Add or update any *new* verified fixes or calibrations from this session.
  - Condense older fixes once they are permanently baked into code/assets and documented in `fairq_app.md` / `shared/nail_salon_fairq_spec.txt`.
- **Section 4 — Python Pipeline & iOS Codebase Map (Preserve + Reconcile):**
  - **Do NOT wipe out existing inventory entries.** Reconcile Section 4 against actual files in the project folder:
    - Keep unchanged active/QA Python scripts intact, add newly created scripts, and remove deleted ones.
    - Keep a compact **iOS Codebase Map** (6–10 lines) pointing to the primary Swift entry points (App, FloorEngine, LiveQueue, Modals, Onboarding, OwnerHub, Monetization, Backup, Theme, Localization) so a new agent can jump straight to the right file on Turn 1.
- **Section 5 — Exact Next Steps to Resume in a New Chat:**
  - Rewrite with the exact, ordered next 1–5 steps needed to resume seamlessly on either PC, including CI / Sideloadly `.ipa` verification and any **uncommitted local files** waiting to be batch-committed upon user confirmation.
  - Always use relative paths or `<path-to-google-drive-mirror>\fairq_dev`—never hardcode a single PC's user directory.

## 4. Final Confirmation & Sync Reminder
After saving, reply to the user with:
1. A brief summary of what was updated in `.agents/rules/handover.md`.
2. Whether `fairq_app.md` and/or `shared/nail_salon_fairq_spec.txt` were updated (and why, or confirming no spec updates were needed).
3. A reminder to stop any running dev servers/scripts, close Antigravity so no files remain locked, and wait until Google Drive for Desktop displays **"Everything is up to date"** before shutting down or switching PCs.
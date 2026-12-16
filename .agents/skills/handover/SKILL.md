---
name: handover
description: Syncs source-of-truth docs if needed and updates .agents/rules/handover.md (Sections 0–5) for Google Drive Mirror Mode cross-PC continuation.
---

# Session Handover (`/handover`)

Follow these steps in order before ending a work session:

## 1. Inspect Session State
- Review our current conversation, files created/modified/deleted, and the latest command/validation outputs (e.g., `python build_assets.py --target validate`).
- Note any environment checks or changes on the current machine (Work PC vs. Home PC).

## 2. Update Source-of-Truth Docs (`fairq_app.md` & `shared/nail_salon_fairq_spec.txt`) as Needed
Check whether anything completed or discovered in this session makes `fairq_app.md` or `shared/nail_salon_fairq_spec.txt` out of date—specifically:
- New or recalibrated sprite sizes, `@1x/@2x/@3x` offsets, `pivot_px`, occlusion overlays, or 7-layer station draw orders.
- Changes to asset manifests (`characters_manifest.json`, `furniture_manifest.json`), folder layout, or pipeline commands.
- Completed milestones (e.g., Milestone T0 asset completion), architectural decisions, or newly added/deleted production scripts.

**Rules for doc updates:**
- If updates are needed, make **targeted, minimal edits** only to the affected sections in `fairq_app.md` and/or `shared/nail_salon_fairq_spec.txt`—never rewrite unrelated sections.
- If nothing spec-relevant changed during this session, leave both files untouched.

## 3. Update `.agents/rules/handover.md`
Keep the YAML frontmatter (`trigger: always_on`) intact at the very top and preserve the **Sections 0–5** structure. Update each section as follows:

- **Header Metadata:**
  - Update `Last Updated` to today's date/time.
  - Ensure `Sync Method` (`Google Drive for Desktop (Mirror files mode; no GitHub repo yet)`), `Project Root` (relative/mirrored `fairq_dev` path), and `Source-of-Truth Docs (Synced)` reflect the current state.
- **Section 0 — Cross-PC Workflow & Sync Rules:**
  - Keep the Google Drive Mirror Mode rules intact; update only if sync tooling or rules change.
- **Section 1 — Environment & Stack:**
  - Preserve Work PC / Home PC verification notes. Update only if new tools/packages were installed, versions changed, or Home PC setup was verified.
- **Section 2 — Current Progress Snapshot:**
  - Move newly finished items into `Completed & Validated` (update counts such as `X/12` technicians, sprite sheet totals, and latest validation exit status).
  - Update `Remaining` with any open bugs, failed checks, or pending items before the active milestone.
- **Section 3 — Summary of Key Fixes & Locked Specs (Preserve + Append/Refine):**
  - **Do NOT wipe out existing locked specs** (such as calibrated `z_target`, occlusion overlays, and the locked 7-layer station draw orders/offsets) unless they were explicitly superseded.
  - Add or update any *new* verified fixes or calibrations from this session.
  - Keep descriptions concise to stay well within Antigravity's rule token budget. Once older fixes are fully baked into code/assets and permanently documented in `fairq_app.md` and `shared/nail_salon_fairq_spec.txt`, condense them rather than repeating verbose history.
- **Section 4 — Python Script & Helper File Inventory (Preserve + Reconcile):**
  - **Do NOT wipe out existing inventory entries.** Reconcile Section 4 against actual files in the project folder:
    - Keep unchanged active/QA scripts intact.
    - Add any newly created scripts or helper files with their purpose and typical command.
    - Update descriptions/statuses if a script's behavior changed or became superseded/unused.
    - **Remove** entries for files that were deleted during this session (e.g., if legacy scripts were cleaned up).
- **Section 5 — Exact Next Steps to Resume in a New Chat:**
  - Rewrite with the exact, ordered next 1–5 steps and copy-pasteable PowerShell commands needed to resume seamlessly on the other PC.
  - Always use relative paths or `<path-to-google-drive-mirror>\fairq_dev`—never hardcode a single PC's user directory.

## 4. Final Confirmation & Sync Reminder
After saving, reply to the user with:
1. A brief summary of what was updated in `.agents/rules/handover.md`.
2. Whether `fairq_app.md` and/or `shared/nail_salon_fairq_spec.txt` were updated (and why, or confirming no spec updates were needed).
3. A reminder to stop any running dev servers/scripts, close Antigravity so no files remain locked, and wait until Google Drive for Desktop displays **"Everything is up to date"** before shutting down or switching PCs.
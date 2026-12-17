---
trigger: always_on
---
# Git Commit & Push Guardrails

- **Always Confirm Before Committing or Pushing:** Never run `git commit` or `git push` automatically after completing edits—including small follow-up tweaks or fixes. Always summarize the local changes first and wait for the user's explicit confirmation before committing or pushing to GitHub, so multiple edits can be batched into a single macOS GitHub Actions CI run.
- **Keep Local QA Media & Secrets Untracked:** Never stage local device QA captures (`IMG_*.JPG`, `IMG_*.PNG`, `IMG_*.MP4`) unless explicitly asked, and never write API keys or credentials into tracked repository files.

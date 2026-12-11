---
paths:
  - "skills/update-dependencies/**"
  - "evals/update-dependencies/**"
---
# `update-dependencies`: full notes

The full `CLAUDE.md` entry for the `update-dependencies` skill: what it does, the decisions behind it, its history and its eval results. Claude Code loads this file when it reads or edits a file that matches the `paths` list in this file's frontmatter. The short entry is in the root `CLAUDE.md` under **Current skills**; keep the two in agreement.

**`update-dependencies`** (`skills/update-dependencies/`) — Research-first dependency updater for any JS/TS project. Supports npm, pnpm, yarn Classic, yarn Berry, and bun; auto-detects single-package or monorepo layout. **Manual-only** (`disable-model-invocation: true`; invoke with `/update-dependencies [package-names...]`). Operates on a branch with the Jira key when there is one (since 2026-12-01, the user's decision, so the commit hooks and the Jira LOC Sync app find the key): the current branch when its name already has a key after one letters-only prefix (a `start-ticket` branch), else `feature/<KEY>-update-dependencies` from the default branch when an upper-case key such as `STF-1234` is passed as an argument (npm package names are lower case), else a dedicated `agent/update-dependencies/<ts>-<rand>` branch created from the auto-detected default branch; the nothing-to-update stop deletes the work branch only when the run created it; **never commits or pushes**. Ships `references/` docs: per-PM command table (`package-managers.md`) and lockstep-ecosystem families (`lockstep-ecosystems.md`). **`Next:` line (added 2026-12-01):** The report ends with a `Next:` line: review and commit the changes on the work branch, then `/verify-implementation`, push, open the pull request and run `/pr-review`; or the update failure to fix first. No `Next:` line when it runs as a subagent.

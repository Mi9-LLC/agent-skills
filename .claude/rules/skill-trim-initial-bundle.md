---
paths:
  - "skills/trim-initial-bundle/**"
  - "evals/trim-initial-bundle/**"
---
# `trim-initial-bundle`: full notes

The full `CLAUDE.md` entry for the `trim-initial-bundle` skill: what it does, the decisions behind it, its history and its eval results. Claude Code loads this file when it reads or edits a file that matches the `paths` list in this file's frontmatter. The short entry is in the root `CLAUDE.md` under **Current skills**; keep the two in agreement.

**`trim-initial-bundle`** (`skills/trim-initial-bundle/`) — Gets heavy vendor libraries **off a React + Vite app's initial JavaScript load** when they're only needed behind a lazy route/component (shrinks first-load size, LCP, TTI). Decides everything from the **built `dist`** via a bundled zero-dependency Node analyzer (`scripts/analyze-initial-load.mjs` — computes the entry's static-import closure, ranks initial-load chunks, flags vendor-looking deferral candidates), then diagnoses the leak (eager import / un-tree-shaken barrel re-export / `manualChunks` hoist), applies the matching fix **on approval**, and verifies against rebuilt artifacts. **Vite/Rollup/Rolldown only** (not Next.js/Webpack). `allowed-tools: Bash, Read, Edit, Write, Grep, Glob, WebFetch`. Ships `references/` (`diagnosis-and-fixes.md`, `verification.md`). **`Next:` line (added 2026-12-01):** The report ends with a `Next:` line: once every Phase 5 check passes, commit the changes, then `/verify-implementation`, push, open the pull request and run `/pr-review`; or the failed check to fix first. No `Next:` line when it runs as a subagent.

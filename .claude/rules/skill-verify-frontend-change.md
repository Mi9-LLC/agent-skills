---
paths:
  - "skills/verify-frontend-change/**"
  - "evals/verify-frontend-change/**"
---
# `verify-frontend-change`: full notes

The full `CLAUDE.md` entry for the `verify-frontend-change` skill: what it does, the decisions behind it, its history and its eval results. Claude Code loads this file when it reads or edits a file that matches the `paths` list in this file's frontmatter. The short entry is in the root `CLAUDE.md` under **Current skills**; keep the two in agreement.

**`verify-frontend-change`** (`skills/verify-frontend-change/`) — Browser-verification loop that forbids calling a frontend/UI change done from a successful edit, green build, or HMR reload alone. Five steps driven through the **Chrome DevTools MCP server** (required; if absent the skill stops and reports the change *unverified*): start/reuse the dev server (background task; URL taken from the server's own output, never assumed) → open the affected route → interact with the changed behavior itself → console gate (zero new errors; unattributable errors count as new, pre-existing ones reported, never silent) → performance trace (fails on change-attributable regressions; dev-mode-numbers caveat). **Any failure → fix → rerun from Step 1**, never resume mid-loop; after 3 failed fix cycles on the same step, stop and question the approach (points to `fix-bug`). Exactly two end states: Verified-with-evidence or Blocked/unverified — no "probably fine". Stops only dev servers it started. Declares no `allowed-tools`/`disallowed-tools` (unrestricted — the browser tools it needs are the user's own `chrome-devtools` MCP registration). Ships `references/` (`chrome-devtools-mcp.md` tool cheatsheet, `dev-server-playbook.md`).

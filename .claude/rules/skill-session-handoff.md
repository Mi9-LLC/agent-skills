---
paths:
  - "skills/session-handoff/**"
  - "evals/session-handoff/**"
---
# `session-handoff`: full notes

The full `CLAUDE.md` entry for the `session-handoff` skill: what it does, the decisions behind it, its history and its eval results. Claude Code loads this file when it reads or edits a file that matches the `paths` list in this file's frontmatter. The short entry is in the root `CLAUDE.md` under **Current skills**; keep the two in agreement.

**`session-handoff`** (`skills/session-handoff/`) — Creates and resumes handoff documents for transferring work between AI agent sessions, so a fresh agent can continue with zero ambiguity. CREATE mode scaffolds a handoff via `scripts/create_handoff.py` (pre-fills timestamp, git branch, recent commits, modified files; supports `--continues-from` to chain handoffs), then validates it with `scripts/validate_handoff.py` (blocks finalizing if secrets are detected — API keys, passwords, tokens, private keys, connection strings — or the quality score is below 70). RESUME mode lists handoffs (`scripts/list_handoffs.py`) and grades staleness FRESH → SLIGHTLY_STALE → STALE → VERY_STALE from time elapsed, commits, and file/branch drift (`scripts/check_staleness.py`) before loading. Bundled scripts are Python, stdlib only (Python 3.9+, nothing to `pip install`). **Writes only under `.claude/handoffs/`** (`YYYY-MM-DD-HHMMSS-<slug>.md`). Declares no `allowed-tools`/`disallowed-tools` (unrestricted). Ships `references/` (`handoff-template.md`, `resume-checklist.md`) and its own `README.md`.

---
paths:
  - "skills/live-app-security-audit/**"
  - "evals/live-app-security-audit/**"
---
# `live-app-security-audit`: full notes

The full `CLAUDE.md` entry for the `live-app-security-audit` skill: what it does, the decisions behind it, its history and its eval results. Claude Code loads this file when it reads or edits a file that matches the `paths` list in this file's frontmatter. The short entry is in the root `CLAUDE.md` under **Current skills**; keep the two in agreement.

**`live-app-security-audit`** (`skills/live-app-security-audit/`) — Runtime audit of a deployed live URL. Seven checks: security headers, TLS, frontend-bundle secret search, localStorage tokens, unauthenticated endpoints, login rate-limit, username enumeration. **Read-only on the user's source tree**; writes only `audit/<YYYY-MM-DD>/live-audit.md` (mirrors `security-vulnerability-scan`'s path, so both reports live side-by-side). Declares `disallowed-tools: Edit, NotebookEdit` (drops those tools while active; a per-turn guard that clears on the next message). Active probes (rate-limit, enumeration) require explicit target-authorization at Step 0; uses RFC-reserved `@example.invalid` emails for probes. Designed as the runtime counterpart to `security-vulnerability-scan`.

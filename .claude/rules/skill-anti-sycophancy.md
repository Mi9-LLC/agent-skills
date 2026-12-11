---
paths:
  - "skills/anti-sycophancy/**"
  - "evals/anti-sycophancy/**"
---
# `anti-sycophancy`: full notes

The full `CLAUDE.md` entry for the `anti-sycophancy` skill: what it does, the decisions behind it, its history and its eval results. Claude Code loads this file when it reads or edits a file that matches the `paths` list in this file's frontmatter. The short entry is in the root `CLAUDE.md` under **Current skills**; keep the two in agreement.

**`anti-sycophancy`** (`skills/anti-sycophancy/`) — Behavioral skill that swaps Claude into critical-thinking-partner mode for review/feedback/decision asks. Argues the strongest opposing case first, names untested assumptions, surfaces weaknesses before strengths, ends with a sit-with question. **Produces no files or reports; behavioral only** — changes only how Claude argues. Trigger description carved by `skill-creator`'s description-optimization loop against an Opus 4.7 eval set. A do-NOT carve-out for structured pre-implementation plan review (routes to `plan-eng-review`) was appended to the description post-eval; re-running the description eval is an optional follow-up, not done.

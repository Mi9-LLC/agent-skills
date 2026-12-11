---
paths:
  - "skills/coding-standards/**"
  - "evals/coding-standards/**"
---
# `coding-standards`: full notes

The full `CLAUDE.md` entry for the `coding-standards` skill: what it does, the decisions behind it, its history and its eval results. Claude Code loads this file when it reads or edits a file that matches the `paths` list in this file's frontmatter. The short entry is in the root `CLAUDE.md` under **Current skills**; keep the two in agreement.

**`coding-standards`** (`skills/coding-standards/`) — Behavioral reuse-before-build discipline for new TypeScript/Node and C#/.NET code: a strict 4-rung ladder (built-in/standard-library API → C#-only first-party `Microsoft.Extensions.*` → widely-adopted library the project already uses → custom implementation last) with one consistency exception (where the project already uses one library consistently for the exact task, matching that convention outranks introducing a rung-1 built-in alongside it; a genuine conflict is named to the user rather than decided silently), plus precise types (no `any`, no `object`/`dynamic`), specific error classes over bare `Error`/`Exception`, C# async with `CancellationToken` and no sync-over-async, and short doc comments on non-obvious members. **Always asks before adding a dependency (AskUserQuestion); produces no files — changes only the code Claude writes.** Description carved to the two decision moments (writing a new utility/helper/service; adding/choosing a dependency); do-NOT covers code review, debugging existing behavior, trivial edits, and other languages. Canonical copy of the `## Coding standards` block checked into Mi9 repo `CLAUDE.md` files (their `<!-- source -->` comments point here) and the bootstrap for future repos. Declares no `allowed-tools`/`disallowed-tools` (guides code-writing; must not restrict tools). No `references/` (body is small).

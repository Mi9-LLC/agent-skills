---
name: architecture-implementer
description: >-
  Break an approved architecture proposal (proposal-approved.md) into a phased,
  dependency-ordered, test-verified implementation checklist
  (implementation-plan.md) and execute phases incrementally with automated lint,
  typecheck, and test gates. Use when docs/architecture/proposal-approved.md
  exists (or the user asks to implement an approved architecture proposal) and
  wants phased task generation plus test-gated execution. Do NOT use on an
  unapproved draft proposal, to decompose a general plan into standalone feature
  spec files without implementing code (convert-plan-to-feature), or to run an
  OpenSpec change pipeline (execute-change).
allowed-tools: Read, Grep, Glob, Bash, Edit, Write, AskUserQuestion
---

# Architecture Implementer Skill

Convert `docs/architecture/proposal-approved.md` into phased, test-verified web development tasks and execute them safely.

## Workflow

1. **Pre-Flight Approval Gate**
   - Verify `docs/architecture/proposal-approved.md` exists. If it does not exist, **stop** and ask the user to confirm approval of the latest proposal rather than implementing an unapproved draft.
   - Check `docs/architecture/decision-log.md` for any unresolved `NEEDS EVIDENCE` or pending human sign-off items; surface them before writing code.

2. **Generate Persistent Checklist (`docs/architecture/implementation-plan.md`)**
   Break the work into small, dependency-ordered phases (for example: Phase 1 Schema/Types & Contracts -> Phase 2 Backend/Domain Logic -> Phase 3 API/Server Actions -> Phase 4 Frontend UI & State -> Phase 5 Observability, E2E & Rollout Flags).
   For each phase specify:
   - `[ ]` Task checkboxes with exact file paths to create or modify.
   - Automated unit/integration/E2E tests to add or update.
   - Exact CLI verification gate commands (discovered from `package.json` or repo config, e.g., typecheck, linter, test runner).
   - Rollback / feature-flag guardrails.

3. **Test-Verified Phase Execution Loop**
   - Execute **one phase at a time** (unless the user explicitly asks for full uninterrupted execution).
   - Write or update tests alongside the implementation for that phase.
   - Run the repository's typecheck, lint, and relevant test commands at the end of each phase.
   - Fix any regressions before marking checkboxes `[x]` in `docs/architecture/implementation-plan.md`.
   - If an implementation obstacle forces a deviation from `proposal-approved.md`, pause, document the discrepancy, and get user confirmation rather than silently drifting from the approved design.

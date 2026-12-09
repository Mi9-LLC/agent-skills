---
name: architecture-proposer
description: >-
  Draft an initial web development architecture proposal (proposal-v1.md) from a
  design brief (design-brief.md) by inspecting the repository, verifying facts
  vs. assumptions, evaluating alternatives, and defining contracts, security,
  failure handling, and migration plans. Use when a design brief exists (such as
  docs/architecture/design-brief.md) and the user asks to draft, propose, or
  generate an initial architecture proposal or proposal-v1.md. Do NOT use for an
  interactive Q&A design interview with no brief yet (new-feature), for
  reviewing an existing proposal or plan (architecture-reviewer /
  plan-eng-review), for reconciling review findings (architecture-reconciler),
  or for implementing code (architecture-implementer).
allowed-tools: Read, Grep, Glob, Bash, Write
disallowed-tools: Edit, NotebookEdit
---

# Architecture Proposer Skill

Generate a rigorous, implementation-ready initial architecture proposal (`docs/architecture/proposal-v1.md`) grounded in `docs/architecture/design-brief.md` and the actual repository codebase.

## Workflow

1. **Read & Validate Inputs**
   - Read `docs/architecture/design-brief.md`.
   - Inspect all repository paths, APIs, schemas, and components referenced in the brief.
   - If critical constraints or requirements are missing, list them explicitly under **Open Questions & Assumptions** rather than silently guessing.

2. **Distinguish Facts from Assumptions**
   - Cite exact repository paths and line/interface references for verified facts.
   - Label any unverified external dependency, traffic estimate, or business rule as an explicit `[ASSUMPTION]`.

3. **Draft `docs/architecture/proposal-v1.md`**
   Include the following sections:
   - **1. Summary & Revision Context:** Target commit/branch, brief reference, high-level approach.
   - **2. Verified Facts vs. Assumptions:** Explicit separation with codebase citations.
   - **3. Proposed Architecture & Boundaries:** Component responsibilities, Mermaid data/control-flow diagrams, state ownership.
   - **4. Contracts & Data Model:** API/RPC endpoints, request/response schemas, database migrations, event payloads.
   - **5. Alternatives Considered & Trade-offs:** At least 2 viable alternatives and concrete reasons for choosing the proposed design against the brief's constraints.
   - **6. Failure Modes, Retries & Idempotency:** Timeouts, partial failures, rollback behavior, consistency guarantees.
   - **7. Security, Privacy & AuthZ:** Authentication, authorization checks, input validation, data exposure risks.
   - **8. Performance, Observability & Rollout:** Metrics, logs, traces, feature flags, backward-compatible migration & rollback plan.
   - **9. Open Questions:** Specific items needing human confirmation or independent review focus.

4. **Freeze Input for Review**
   - Do not modify application source code during proposal generation.
   - Remind the user to commit `design-brief.md` and `proposal-v1.md` before running the independent Antigravity review.

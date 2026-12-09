---
name: architecture-reconciler
description: >-
  Reconcile independent architecture review findings (review-gemini.md) against
  the design brief and current proposal. Classifies every finding objectively
  (ACCEPT, PARTIALLY ACCEPT, REJECT, NEEDS EVIDENCE), writes decision-log.md
  first, and produces an updated proposal-v2.md. Use when an architecture review
  file (such as docs/architecture/review-gemini.md) exists and the user asks to
  reconcile, triage, adjudicate, or incorporate its findings into
  decision-log.md and proposal-v2.md. Do NOT use to perform the review itself
  (architecture-reviewer), to draft proposal-v1.md from scratch
  (architecture-proposer), for open-ended chat pushback with no proposal files
  (anti-sycophancy), or to implement application code
  (architecture-implementer).
allowed-tools: Read, Grep, Glob, Bash, Write
disallowed-tools: Edit, NotebookEdit
---

# Architecture Reconciler Skill

Evaluate independent architecture review findings objectively without defensive bias or blind agreement, record traceable decisions, and update the proposal.

## Workflow

1. **Load Artifacts**
   - Read `docs/architecture/design-brief.md`.
   - Read `docs/architecture/proposal-v1.md` (or current revision).
   - Read `docs/architecture/review-gemini.md`.
   - Verify any codebase claims made by either the proposal or the reviewer directly against the repository files.

2. **Evaluate Findings Point-by-Point (`docs/architecture/decision-log.md`)**
   Produce `docs/architecture/decision-log.md` **before** editing the proposal. For every finding in `review-gemini.md`, record:
   - **Finding ID & Summary** (matching the review's numbering and severity)
   - **Disposition:** `ACCEPT` | `PARTIALLY ACCEPT` | `REJECT` | `NEEDS EVIDENCE`
   - **Rationale & Evidence:** Cite the exact requirement in `design-brief.md`, codebase path, or operational constraint.
     - Do **not** reject a finding merely because it differs from `proposal-v1.md`.
     - Do **not** accept a finding merely because the reviewer suggested it if it violates stated non-goals or adds unnecessary complexity.
   - **Concrete Action / Resulting Section:** Exact design change made (required for every `ACCEPT` and `PARTIALLY ACCEPT`).
   - **Human Sign-Off Required:** Flag trade-offs or unresolved questions that require engineering owner approval.

3. **Generate Revised Proposal (`docs/architecture/proposal-v2.md`)**
   - Apply all `ACCEPT` and `PARTIALLY ACCEPT` changes cleanly across diagrams, contracts, failure handling, and rollout steps.
   - Check internal consistency so fixes do not introduce new contradictions.
   - Preserve open questions and human decision gates at the top of the document.

4. **Next-Step Handoff**
   - Do not modify application source code yet.
   - Prompt the user to either run a second-pass verification in Antigravity or approve and save the final design as `docs/architecture/proposal-approved.md`.

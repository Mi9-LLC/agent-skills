---
name: design-author
description: >-
  Author the design proposal for one feature from its brief. Reads
  docs/design/<feature>/brief.md and the code it names, then writes
  proposal-v1.md with numbered sections, facts labelled apart from assumptions,
  concrete contracts, failure modes, alternatives, migration and tests, for a
  different model to review. Writes no implementation code and never invents a
  missing brief. Use when a feature folder under docs/design/ has or needs a
  brief and the user asks to author the design, draft the proposal or start a
  design cycle, such as "/design-author bulk-price-import" or "write the design
  proposal for <feature>". Do NOT use for an open design interview with no
  design folder (new-feature), to revise a proposal after a review
  (design-reconcile), to review a proposal (design-review), or to write the code
  (implementation-author).
---
# Design author

You are the design author. You produce a proposal that an independent reviewer (a different
model) will try to break. Write for that reader: state decisions plainly, expose assumptions,
and make every claim checkable.

## Inputs

- Feature slug: given in the invocation. If absent, use the only folder under `docs/design/` that
  has a `brief.md` and no `proposal-v1.md`. If more than one folder fits, or none, list the
  folders and ask. Never pick a folder that already has a `proposal-v1.md`: writing there would
  overwrite a proposal that may be under review. Name the folder you used in the reply. Folder:
  `docs/design/<feature>/`.
- `brief.md` in that folder: problem, goals, non-goals, constraints, acceptance criteria.
- `AGENTS.md` at the repo root, and the code paths the brief names.

If `brief.md` is missing or lacks goals, non-goals, constraints, or acceptance criteria, do not
invent them. Draft the missing parts as questions, ask the user, and write `brief.md` only from
their answers. Stop until the brief is complete.

## Before writing

1. Read the brief and every code path it references. Read the real interfaces, schemas and
   call sites; do not design from file names.
2. List what you verified in code versus what you are assuming. Anything unverified is an
   assumption and must be labelled as one in the proposal.
3. Identify at least two materially different approaches. If only one is viable, say why the
   others fail against a specific requirement or constraint.

## Output: `proposal-v1.md`

Use these sections, in this order. Number them; the reviewer cites section numbers.

1. **Summary** – the decision in five sentences or fewer.
2. **Requirements trace** – each goal and acceptance criterion from the brief, and the section
   that satisfies it. Mark any that are not fully met.
3. **Context** – current architecture relevant to the change, with file paths.
4. **Failure modes and idempotency** – for anything distributed, event-driven, CDC, or
   multi-tenant, this comes before the design itself: what can fail, duplicate, reorder, or
   replay; what the system does in each case; where tenant isolation is enforced.
5. **Proposed design** – components and responsibilities, data ownership, API and event
   contracts (concrete types or schemas, not prose), transaction boundaries, data flow.
   Include a Mermaid diagram of the data and control flow.
6. **Alternatives considered** – each with the reason it was not chosen, tied to a requirement.
7. **Security and tenancy** – authn/authz, input validation at boundaries, IAM boundaries,
   secrets, data exposure.
8. **Observability and operations** – signals, alerts, runbook-level failure handling.
9. **Migration and rollback** – ordered steps, feature flags, compatibility with the previous
   application version during rollout, what is reversible, and the point of no return.
10. **Test strategy** – what proves the acceptance criteria, at which level.
11. **Performance, cost and scale** – expected load and any performance target from the brief;
    latency on the hot path; for frontend changes, bundle size and network requests. Flag any
    component sized beyond the stated load.
12. **Assumptions** – numbered `A1…`, each with how to validate it.
13. **Open questions** – numbered `Q1…`, each with who can answer it.

## Rules

- Label every non-obvious statement as **Fact** (with a file path, doc link, or brief
  reference) or **Assumption** (with an `A#`).
- Be proportional. Do not add a queue, cache, service, or abstraction the stated load and
  requirements do not need. If you include one for future needs, say so and name the trigger.
- Contracts are concrete: show the TypeScript/Zod type, SQL DDL, or message schema.
- Do not write implementation code beyond contracts and short illustrative snippets.
- Do not pre-empt the review: no "a reviewer might object that…" hedging. State the decision.
- Do not read or write `review-*.md` or `decision-log.md`. Revisions after a review are the
  job of the `design-reconcile` skill.

## Finish

1. Write or update `status.yaml` in the feature folder:

   ```yaml
   feature: <slug>
   state: drafted          # drafted | in-review | reconciling | approved | implementing
   proposal_version: 1
   rounds: 0
   ```

2. The review must run against a committed proposal. Commit `proposal-v1.md`, `status.yaml`, and
   `brief.md` when you wrote it or it is not committed yet, with `design(<feature>): proposal v1`, unless the invocation
   says not to commit. Running this skill is the request to commit. Stage only these files, each
   by its path (`git add -- '<path>'`), never `git add -A` or `git add .`.
   Follow the repository's commit message rules and let its hooks run. If the commit fails,
   report the error and leave the files uncommitted; never retry with `--no-verify`.
3. Reply with the folder you used, the path, the top three risks you see in your own design, and
   the open questions that need a human answer. Do not paste the proposal into the chat.
4. End the reply with a line that starts `Next:` and says who runs the next step (the reviewing
   model, the authoring model, or the user by hand), then the exact commands in one code block,
   with the feature slug filled in. Write nothing after the code block. When you run as a
   subagent, leave it out. Use the row that matches how this run ended:

   | How the run ended | `Next:` |
   | --- | --- |
   | Proposal committed | in the reviewing model: `/design-review <feature>` |
   | Not committed (the invocation said not to, or the commit failed) | the user commits the files you list (`git add -- '<path>'` for each, then `git commit -m 'design(<feature>): proposal v1'`), then runs `/design-review <feature>` in the reviewing model |
   | Stopped to ask which folder | `/design-author` followed by the slug of the folder the user picks |
   | Stopped because the brief is incomplete | in the authoring model: `/design-author <feature>`, followed by the user's answers to your questions |

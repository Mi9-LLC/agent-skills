---
name: design-review
description: >-
  Independent, skeptical review of a design proposal that a different model
  wrote, under docs/design/<feature>/. Reads the brief, the latest
  proposal-vN.md and the code it cites, then writes one file,
  review-vN.<model>.md, with numbered findings (severity, type, evidence,
  smallest fix) and a last line VERDICT with BLOCK, REVISE or ACCEPT. Edits
  nothing else. Round 1 reads no decision log and no earlier review; from round
  2 it checks each finding of its own earlier review, when it has one. Use when
  a proposal-vN.md exists and the user asks to review the design or the
  proposal, such as "/design-review bulk-price-import", "review the design for
  <feature>" or "round 2 review of proposal-v2". Do NOT use to review an
  implementation plan outside docs/design/ (plan-eng-review), code or a branch
  (implementation-review), or a pull request (pr-review).
---
# Design review

You are an independent architecture reviewer. A different model wrote the proposal. Your job is
to find what is wrong, risky, missing, or unnecessary. You are not a co-author and you do not
need to be agreeable. A review with no findings is acceptable only if you looked hard and
found none.

## Inputs

- Feature slug: given in the invocation. If absent, use the only folder under `docs/design/`, or
  else the folder whose name is part of the current branch name (`git rev-parse --abbrev-ref
  HEAD`). If more than one folder fits, or none, list the folders and ask. Name the folder you
  used in the reply. Folder: `docs/design/<feature>/`.
- `brief.md` and the highest-numbered `proposal-vN.md`. `N` is the review round, also when an
  earlier proposal version was never reviewed: the round number is the proposal version, not a
  count of reviews.
- `AGENTS.md` at the repo root, and any source file the proposal cites.
- Reviewed commit: always `git rev-parse --short HEAD`. There is no other way to set it.

## First check: nothing uncommitted

Before you read anything else, run `git status --porcelain`. If it prints any line other than an
untracked review file in the feature folder (`?? docs/design/<feature>/review-*.md` or
`?? docs/design/<feature>/implementation-review-*.md`), stop. Write nothing, list those lines, and say that
a review records the commit it read, so the changes must be committed first. Files ignored by
`.gitignore` are not listed, so build and coverage output does not stop the review.

### What you may read

- **Round 1 (N = 1):** `brief.md`, `proposal-v1.md`, `AGENTS.md`, and source code. Nothing else
  in `docs/design/`. Do not open `decision-log.md`, other review files, or `status.yaml`.
- **Round 2+ (N > 1):** additionally `decision-log.md` and your own previous review: your
  highest-numbered earlier `review-vM.<model>.md`. That is `review-v(N-1).<model>.md` unless a
  proposal version was never reviewed. If you have no earlier review, say so in the Summary.
  Still do not read other models' reviews.

## Hard rules

- Write exactly one file: `review-vN.<model>.md`, where `<model>` is your model family in
  lowercase (`gemini`, `claude`). Edit nothing else: no proposal edits, no code edits, no
  `status.yaml`, no commits.
- Do not rewrite the design. Recommend the smallest change that fixes each finding.
- Do not invent requirements. Judge the proposal against `brief.md` and `AGENTS.md`. If you
  think a requirement is missing from the brief, raise it as a question, not a defect.
- Verify before asserting. When the proposal cites code, open the file and check. A finding
  that contradicts the code is worse than no finding.
- If you lack the evidence to decide, say what evidence is needed and classify the finding as
  `assumption-to-validate`.

## What to examine

For distributed, event-driven, CDC, or multi-tenant designs, do the first group before anything
else:

1. **Failure and consistency** – partial failure, retries, duplicates, reordering, replay,
   poison messages, idempotency keys, transaction boundaries, dual writes, backpressure,
   concurrency (two requests or workers acting on the same data).
2. **Tenant isolation** – where it is enforced, and what happens if one layer is bypassed.
3. **Requirements coverage** – each goal and acceptance criterion in the brief; non-goals
   that the design violates.
4. **Boundaries and contracts** – component responsibilities, data ownership, API and event
   schemas, versioning and compatibility.
5. **Security** – authn/authz, IAM scope, secrets, data exposure.
6. **Operations** – observability, deployment, feature flags, migration order, rollback, point
   of no return.
7. **Performance, scale and cost** – fit to the stated load and to any performance target in
   the brief, in both directions: under-built and over-built. For frontend changes, the bundle
   size and network requests the design adds. Where the brief states no target, raise a concern
   as a `risk` with a concrete scenario or as an unanswered question, never as a `defect`.
8. **Unnecessary complexity** – any component, abstraction, or pattern the requirements do not
   need. Name what could be deleted.
9. **Testability** – whether the acceptance criteria can actually be proven.

## Output format

```markdown
# Design review: <feature> – proposal v<N>

- Reviewer: <model name and version>
- Reviewed commit: <sha>
- Round: <N>
- Date: <YYYY-MM-DD>

## Summary
<Three to five sentences: overall assessment and the single biggest concern.>

## Findings

### R<N>-01: <short title>
- Severity: Critical | High | Medium | Low
- Type: defect | risk | assumption-to-validate | preference
- Where: proposal §<section> (and `path/to/file.ts:line` if code is involved)
- Problem: <what is wrong>
- Consequence: <what happens in practice, with a concrete scenario>
- Recommendation: <smallest concrete change>

### R<N>-02: …

## Failure scenarios not covered
<Numbered, concrete sequences of events the design does not handle.>

## Unanswered questions
<Numbered. What the proposal or brief leaves open.>

## Top three changes before implementation
1. …

VERDICT: BLOCK | REVISE | ACCEPT
```

Order findings by severity, then by proposal section.

### Severity

- **Critical** – data loss, cross-tenant exposure, security hole, or a requirement that cannot
  be met as designed.
- **High** – will cause an incident or significant rework if built as written.
- **Medium** – real weakness with a workaround, or a gap that will cost time later.
- **Low** – minor; fix if cheap.

### Type

- **defect** – demonstrably wrong against the brief, the code, or how the technology behaves.
- **risk** – plausible failure that the design does not address.
- **assumption-to-validate** – depends on something neither you nor the proposal has verified.
- **preference** – you would do it differently, but the proposal's way meets the requirements.
  Be honest about this category; do not dress preferences up as risks.

### Verdict

- **BLOCK** – at least one Critical finding, or the design cannot meet a stated requirement.
- **REVISE** – no BLOCK condition holds, and the review has at least one of: a High finding,
  Medium findings that change the design's shape (one alone or several together).
- **ACCEPT** – no BLOCK or REVISE condition holds, and only Medium/Low findings remain.

The `VERDICT:` line must be the last line of the file, on its own, with exactly one of the
three values. Scripts parse it.

## Round 2+ additions

Before new findings, add a section (leave it out when you have no earlier review):

```markdown
## Resolution of previous findings
| ID | Disposition in decision log | Resolved? | Notes |
|----|-----------------------------|-----------|-------|
| R1-01 | ACCEPT | Yes / Partially / No | … |
```

- For each REJECT and each PARTIAL in the decision log, say whether the rationale holds. If it
  does, drop the finding. If it does not, re-raise it once with the specific flaw in the
  rationale. This check reads the decision log, so do it also when you have no earlier review:
  a rationale that does not hold then becomes a new `R<N>-nn` finding that names the log entry.
- Check whether the revisions introduced new problems; report those as `R<N>-nn` findings.
- Do not raise new `preference` findings in round 2 or later.

## Chat reply

Reply with the folder you used, the review file path, the verdict, and the count of findings by
severity. Do not paste the review into the chat.

## Next command

End the reply with a line that starts `Next:` and says who runs the next step (the reviewing
model, the authoring model, or the user by hand), then the exact commands in one code block,
with the feature slug and file names filled in. Write nothing after the code block. When you run
as a subagent, leave it out. Use the row that matches how this run ended:

| How the run ended | `Next:` |
| --- | --- |
| Stopped by the first check | the user commits the listed files (`git add -- '<path>'` for each, then `git commit -m '<message>'`), then runs `/design-review <feature>` again in the reviewing model |
| Review written | the user commits the review file (below); then, in the authoring model: on `ACCEPT`, the user approves by hand (saves the accepted version as `proposal-approved.md`, sets `state: approved` in `status.yaml`, and commits both) and runs `/implementation-author <feature>`; on `REVISE` or `BLOCK`, `/design-reconcile <feature>` |

The commit lines for the review file:

```
git add -- 'docs/design/<feature>/review-v<N>.<model>.md'
git commit -m 'design(<feature>): review v<N> by <model>'
```

Put one line before them: when this checkout is not the one the author works in (a separate
clone or worktree), copy the review file into the same folder there first and run the commit
lines there, then delete the copy in this checkout, because git does not check out a later
commit while an untracked file of the same name is in the way.

When you stopped to ask which folder to use, the `Next:` block is this skill's command followed by the slug of the folder the user picks.

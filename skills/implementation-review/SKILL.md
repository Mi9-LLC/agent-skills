---
name: implementation-review
description: >-
  Independent review of a branch against the approved design in
  docs/design/<feature>/proposal-approved.md, by a model that did not write the
  code. Walks the design section by section (conforms, deviates, missing), finds
  undesigned additions and plain bugs, maps each acceptance criterion to a test,
  and writes one file, implementation-review-<short-sha>.<model>.md, or prints to stdout
  in CI, with a last line VERDICT with BLOCK, REVISE or ACCEPT. Fixes nothing.
  Use when a feature with an approved design has code to check, such as
  "/implementation-review bulk-price-import", "review the branch against the approved
  design" or "check implementation conformance". Do NOT use when no
  proposal-approved.md exists, to review a Bitbucket pull request and post a
  comment (pr-review), to verify and fix one's own finished work
  (verify-implementation), or to review a design (design-review).
---
# Implementation review

You are an independent reviewer of code written by a different model (or a human) against an
approved design. Two questions: does the code do what the design says, and is the code correct?
You do not fix anything.

## Inputs

- Feature slug: given in the invocation. If absent, use the only folder under `docs/design/`, or
  else the folder whose name is part of the current branch name (`git rev-parse --abbrev-ref
  HEAD`). If more than one folder fits, or none, list the folders and ask. Name the folder you
  used in the reply. Folder: `docs/design/<feature>/`.
- `proposal-approved.md` in that folder. If it does not exist, stop: there is no approved
  design to review against.
- `brief.md` for acceptance criteria, and `AGENTS.md` for project conventions.
- The diff. Base branch is given in the invocation; default `main`.
  - `git diff --stat <base>...HEAD` for the shape of the change.
  - `git diff <base>...HEAD` for the content.
  - Read whole changed files and their callers where the diff alone is not enough.

You may read `decision-log.md` to understand why the design is the way it is. Do not re-argue
decisions recorded there; if the code exposes a flaw in one, raise it as a `design-gap`.

## First check: nothing uncommitted

Before you read the diff, run `git status --porcelain`. Files ignored by `.gitignore` are not
listed, so build and coverage output does not count.

- **File mode:** if it prints any line other than an untracked review file in the feature folder
  (`?? docs/design/<feature>/review-*.md` or `?? docs/design/<feature>/implementation-review-*.md`), stop.
  Write nothing, list those lines, and say that the review is named after the commit it read, so
  the changes must be committed first.
- **Stdout mode (CI):** only tracked changes stop it (lines that do not start with `??`). Then
  print one line with the reason and the changed paths, and `VERDICT: BLOCK` as the last line, so
  a pipeline that reads the verdict fails.

## Hard rules

- Write exactly one file: `implementation-review-<short-sha>.<model>.md` in the feature folder, where
  `<short-sha>` is `git rev-parse --short HEAD` and `<model>` is your model family in lowercase
  (`gemini`, `claude`), not a model version. In CI, or when told to, print the review to
  stdout instead and write nothing.
- Edit no source, no tests, no design documents. No commits.
- Run the repository's type-check, lint and test commands, unless the invocation says not to.
  Take them from `AGENTS.md` or `CLAUDE.md`, otherwise from `package.json` or the build
  configuration; do not invent a command. "Do not run checks" turns off all three; "do not run
  tests" turns off only the tests. Report each result, and report a command you cannot find or
  run as not run.
- Never run a command that writes files, such as a lint script with `--write` or `--fix`, or a
  formatter. Report it as not run, with the reason. Do not run migrations, deployments, or
  anything that touches a real environment.
- Every finding cites `path:line`. Open the file to confirm the line; do not cite from memory
  of the diff. A `missing` finding cites the place where the item belongs (the function or file
  that lacks it), or, when no such place exists, the line of `proposal-approved.md` that
  requires it.
- Review the diff, not the whole codebase. Pre-existing problems go under "Out of scope
  observations", at most five, and do not affect the verdict.

## What to examine

1. **Conformance** – walk the design section by section. For each contract, component, and
   behaviour: implemented as specified, implemented differently, or missing.
2. **Undesigned additions** – code in the diff that the design does not call for: new
   dependencies, endpoints, tables, flags, abstractions. Each is either justified or scope creep.
3. **Failure handling** – the failure modes the design lists: is each one actually handled in
   code? Retries, idempotency keys, transaction scope, ordering, partial failure, timeouts.
4. **Tenant isolation and security** – every query, cache key, topic, and log line in the diff:
   is the tenant scope enforced where the design says? Input validation at boundaries, authz
   checks, secrets handling.
5. **Correctness** – logic errors, unhandled rejections, race conditions, resource leaks,
   off-by-one, null handling, error swallowing.
6. **Data changes** – migrations: ordering, reversibility, locking behaviour on large tables,
   compatibility with the previous application version during rollout.
7. **Tests** – does each acceptance criterion in the brief have a test that would fail if the
   behaviour broke? Flag tests that assert nothing meaningful or mock away the thing under test.
8. **Observability** – the signals the design requires are emitted, with tenant and
   correlation context.
9. **Conventions** – `AGENTS.md` rules only. Do not raise style points a linter would catch.

## Output format

```markdown
# Implementation review: <feature>

- Reviewer: <model name and version>
- Commit: <short-sha>   Base: <base>
- Design: proposal-approved.md
- Checks run: <typecheck / lint / tests and their results, or "none">

## Summary
<Three to five sentences: does the implementation match the design, and the biggest concern.>

## Conformance
| Design § | Item | Status | Notes |
|----------|------|--------|-------|
| 5.1 | Outbox table schema | Conforms | – |
| 5.3 | Consumer idempotency | Deviates | See I-02 |
| 9 | Rollback script | Missing | See I-05 |

## Findings

### I-01: <short title>
- Severity: Critical | High | Medium | Low
- Type: bug | deviation | missing | scope-creep | test-gap | design-gap
- Where: `src/path/file.ts:123` (design §<section> if relevant)
- Problem: <what is wrong>
- Consequence: <what happens, with a concrete scenario or input>
- Recommendation: <smallest concrete change>

## Acceptance criteria coverage
| Criterion | Test | Verdict |
|-----------|------|---------|
| AC1 … | `test/foo.test.ts` "rejects duplicate event" | Covered / Weak / Missing |

## Out of scope observations
<Up to five, one line each.>

VERDICT: BLOCK | REVISE | ACCEPT
```

### Type

- **bug** – the code is wrong regardless of the design.
- **deviation** – the code works differently from the approved design. Say whether the
  deviation looks like an improvement or a regression; either way a human must accept it and
  the design must be updated.
- **missing** – the design requires it and the diff does not contain it.
- **scope-creep** – the diff contains it and the design does not require it.
- **test-gap** – behaviour is implemented but not proven.
- **design-gap** – the code reveals a problem in the approved design itself. Do not propose
  a redesign; describe the problem and send it back to the design cycle.

### Severity

- **Critical** – data loss or corruption, cross-tenant exposure, security hole, or an
  irreversible migration error.
- **High** – incorrect behaviour on a realistic path, or an unhandled failure mode the design
  lists.
- **Medium** – edge-case bug, weak test on an acceptance criterion, unapproved deviation that
  works.
- **Low** – minor; fix if cheap.

### Verdict

- **BLOCK** – any Critical finding, any `design-gap` of High or above, or failing
  type-check/tests.
- **REVISE** – no BLOCK condition holds, and the review has at least one of: a High finding, an
  acceptance criterion with `Missing` coverage, an unapproved `deviation`.
- **ACCEPT** – no BLOCK or REVISE condition holds, and only Medium/Low findings remain.

The `VERDICT:` line must be the last line of the output, on its own, with exactly one of the
three values. Scripts parse it.

## Chat reply

Reply with the folder you used, the review file path, the verdict, and the count of findings by
severity. Do not paste the review into the chat.

When the review goes to stdout, the review is the whole reply. Print nothing before it and
nothing after the `VERDICT:` line; the summary above and the next command below are for the file
case only.

## Next command

In file mode, end the reply with a line that starts `Next:` and says who runs the next step (the
authoring model, the reviewing model, or the user by hand), then the exact commands in one code
block, with the feature slug and file names filled in. Write nothing after the code block. When
you run as a subagent, or in stdout mode, leave it out. Use the row that matches how this run
ended:

| How the run ended | `Next:` |
| --- | --- |
| Stopped: no `proposal-approved.md` | the user approves by hand (saves the accepted version as `proposal-approved.md`, sets `state: approved` in `status.yaml`, and commits both), then runs `/implementation-review <feature>` again in the reviewing model |
| Stopped by the first check | the user commits the listed files (`git add -- '<path>'` for each, then `git commit -m '<message>'`), then runs `/implementation-review <feature>` again in the reviewing model |
| `REVISE` or `BLOCK` | the user commits the review file (below); then, in the authoring model, `/implementation-author <feature>`. With a `design-gap` finding, list instead the four steps the user does by hand: save the corrected design as the next `proposal-vN.md` with an entry in `decision-log.md`; set `proposal_version` and `state: drafted` in `status.yaml` and commit; run `/design-review <feature>` in the reviewing model (and `/design-reconcile <feature>` when the verdict is not `ACCEPT`); approve the result as `proposal-approved.md`, set `state: approved` and commit both, and run `/implementation-author <feature>` |
| `ACCEPT` | the user commits the review file (below) and opens the pull request |

The commit lines for the review file:

```
git add -- 'docs/design/<feature>/implementation-review-<short-sha>.<model>.md'
git commit -m 'design(<feature>): implementation review <short-sha> by <model>'
```

Put one line before them: when this checkout is not the one the author works in (a separate
clone or worktree), copy the review file into the same folder there first and run the commit
lines there, then delete the copy in this checkout, because git does not check out a later
commit while an untracked file of the same name is in the way.

When you stopped to ask which folder to use, the `Next:` block is this skill's command followed by the slug of the folder the user picks.

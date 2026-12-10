# Cross-model design and review skills: prompt guide

Dec 9, 2026 · @Yuri Mospan

## Overview

Five skills run a feature from design to reviewed code using two model families, one as author and the other as reviewer. In the examples here, Claude Code authors, reconciles and implements, Gemini in Antigravity reviews, and a person approves. The roles can switch from one feature to the next. The two tools never talk to each other; they hand off through files in `docs/design/<feature>/` in the git repository.

This guide gives a copy-ready prompt for each skill. Every example uses the made-up feature slug `bulk-price-import`; replace it with your own.

| Skill | Run by | Reads | Writes |
| --- | --- | --- | --- |
| `design-author` | Author | `brief.md`, `AGENTS.md`, cited code | `proposal-v1.md`, `status.yaml`, and `brief.md` when it completed the brief from your answers |
| `design-review` | Reviewer | brief, latest proposal, cited code | `review-vN.<model>.md` |
| `design-reconcile` | Author | brief, proposal, reviews | `decision-log.md`, `proposal-v(N+1).md`, `status.yaml` |
| `impl-author` | Author | `proposal-approved.md`, `brief.md`, `decision-log.md`, the latest implementation review | `implementation-plan.md`, the code, `status.yaml` |
| `impl-review` | Reviewer | `proposal-approved.md`, the branch diff | `impl-review-<short-sha>.<model>.md` |

The cycle for one feature:

1. Write `brief.md`: problem, goals, non-goals, constraints, acceptance criteria.
2. Run `design-author` and commit the proposal.
3. Run `design-review` (round 1) against that commit, then commit the review file.
4. Run `design-reconcile` and commit the decision log and the revised proposal. If it stops for your decision or for evidence, run it again with your answers.
5. Run `design-review` again (round 2) on the revised proposal, then commit the review file. If its verdict is not `ACCEPT`, run `design-reconcile` once more and commit: it answers the round 2 findings in the decision log, writes the next proposal version, sets the state to `reconciling` and leaves the remaining items to you. No third review round runs. If its verdict is `ACCEPT`, go to step 6 without another `design-reconcile` run: that run would set the state to `in-review`, which calls for a third review.
6. A person decides the open items, saves the accepted version as `proposal-approved.md`, and sets `state: approved` in `status.yaml`.
7. Run `impl-author` on a branch, with one model as the only writer.
8. Run `impl-review` on the branch before merging, then commit the review file.
9. Run `impl-author` again to fix the review findings, then repeat step 8 on the new commit.

For a small change, the files stay the same and one review round is enough: when round 1 ends with `ACCEPT`, skip steps 4 and 5 and go to step 6. Keep the full cycle for CDC, tenancy and contract changes.

## Switching roles

Either model can author while the other reviews; the skills are the same files in both tools. Pick the roles per feature and keep them fixed until that feature is merged.

| Setup | Authors, reconciles, implements | Reviews design and code | Review file suffix |
| --- | --- | --- | --- |
| Used in the examples | Claude Code | Gemini in Antigravity | `.gemini.md` |
| Reversed | Gemini in Antigravity | Claude Code | `.claude.md` |

Three rules hold in either setup:

- The reviewer is never the model that wrote the proposal or the code.
- The model that authored the proposal also runs `design-reconcile`.
- The review file carries the reviewer's name, so the decision log shows who raised each finding.

The prompts stay the same when reversed; only the tool you paste them into and the review file name change. A reversed round 1 review, run in Claude Code:

```
/design-review bulk-price-import

Reviewed commit: a1b2c3d. This is round 1: read only brief.md, proposal-v1.md, AGENTS.md and
the source files the proposal cites. Write review-v1.claude.md and change nothing else.
```

## Before you start

Each feature needs its own folder, `docs/design/<feature>/`, and both tools must have the skills. Install the five skills once per machine, at the user level, for both tools. Run the command once for each skill name:

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill <skill-name> --global -a claude-code -a antigravity
```

The installer puts one copy in `~/.agents/skills/<skill-name>` and links it into `~/.claude/skills/` for Claude Code and `~/.gemini/config/skills/` for Antigravity. On Windows the links are directory junctions, which need no Developer Mode or administrator rights. Nothing is installed into the product repository.

A user-level install has two limits. Antigravity remote agents do not see skills that are installed only on your machine; they load skills committed under `.agents/skills/` in the repository or uploaded under Customizations > Skills. A CI runner has no user-level skills either, so a pipeline step must install `impl-review` before it uses it.

- **Feature slug.** Put it right after the skill name. If you leave it out, the skill asks for it.
- **Invocation.** `/skill-name` works in both tools. A plain sentence such as "review the design for bulk-price-import" triggers the same skill from its description.
- **Commit before every review.** A review is tied to a commit. Give the reviewer the short SHA so the review file records what it saw.
- **Commits by the model.** `design-author`, `design-reconcile` and `impl-author` commit only if you say so in the prompt. Otherwise they remind you to commit.
- **Reviewers are read-only.** A review skill writes one review file and nothing else. Run it on a clean checkout or a separate worktree.
- **Reviewers do not commit.** Commit the review file yourself before the next step. If the review ran in a separate checkout or worktree, copy the file into your working tree first.
- **Approval is manual.** No skill creates `proposal-approved.md` or sets the state to approved. You do both.

`status.yaml` in the feature folder tracks the state.

| State | Meaning | Set by |
| --- | --- | --- |
| `drafted` | A proposal version is written and not reviewed yet | `design-author`; you, for a version written after a `design-gap` |
| `in-review` | The revised proposal waits for the next review round | `design-reconcile` |
| `reconciling` | Open items wait for your decision or for evidence, or the round is 2 or later and its verdict was not `ACCEPT` | `design-reconcile` |
| `approved` | `proposal-approved.md` exists and you signed it off | You |
| `implementing` | The first implementation phase has started | `impl-author` |

## design-author

`design-author` turns a brief into `proposal-v1.md` with numbered sections that the reviewer can cite. It labels each statement as fact or assumption, covers failure modes and idempotency before the design for distributed work, and does not write implementation code. It will not invent a missing brief.

Run it with the authoring model: Claude Code in these examples.

**With a brief in place**

```
/design-author bulk-price-import

The brief is at docs/design/bulk-price-import/brief.md. Relevant code: apps/api/src/pricing/
and packages/db/src/schema/price.ts. Expected load is in the brief; flag anything you size
beyond it. Commit the proposal when done.
```

**Without a brief yet**

```
/design-author bulk-price-import

There is no brief.md yet. Problem: head-office users need to upload a CSV of up to 50k price
changes per tenant and have them applied atomically at a scheduled time. Ask me whatever you
need to complete goals, non-goals, constraints and acceptance criteria before designing.
```

What to put in the prompt:

- The code paths the design touches. The skill reads real interfaces and schemas, so point it at them.
- Hard constraints that are not in the brief yet, such as a fixed deadline or a service you may not change.
- Whether it may commit.

The reply gives the proposal path, the author's own top three risks, and the questions that need a person.

## design-review

`design-review` is the independent, skeptical review by the second model. It writes one file, `review-vN.<model>.md`, with numbered findings (`R1-01`, `R1-02`, …) and a final `VERDICT:` line. It does not edit the proposal or any code.

Run it with the reviewing model, which must not be the author: Gemini in Antigravity in these examples. The proposal version number is the round number, also when an earlier version was never reviewed (the version `design-reconcile` writes after round 2 gets no review). The reviewer's previous review is then its own highest-numbered earlier review file.

**Round 1**

```
/design-review bulk-price-import

Reviewed commit: a1b2c3d. This is round 1: read only brief.md, proposal-v1.md, AGENTS.md and
the source files the proposal cites. Write review-v1.gemini.md and change nothing else.
```

**Round 2, after reconciliation**

```
/design-review bulk-price-import

Reviewed commit: d4e5f6a. This is round 2 on proposal-v2.md. Read decision-log.md and your own
review-v1.gemini.md, check whether each earlier finding is resolved, and report any new
problems the revisions introduced. Write review-v2.gemini.md.
```

What differs between rounds:

|  | Round 1 | Round 2 and later |
| --- | --- | --- |
| May read | brief, proposal, `AGENTS.md`, source code | the same, plus `decision-log.md` and its own previous review |
| Must not read | decision log, any earlier review, `status.yaml` | other models' reviews, `status.yaml` |
| Extra output | none | a table saying whether each earlier finding is resolved (left out when the reviewer has no earlier review) |
| Preference findings | allowed | not allowed |

Keep your own opinion of the design out of the reviewer prompt. A line such as "I think the queue is overkill" biases the independent pass.

## design-reconcile

`design-reconcile` has the author answer every finding with a disposition and a reason, then revise the proposal. It appends to `decision-log.md` first and only then writes `proposal-v(N+1).md` with a "Changes since vN" list. It changes nothing that an accepted finding does not require.

Run it with the model that authored the proposal: Claude Code in these examples.

**Standard run**

```
/design-reconcile bulk-price-import

Reconcile review-v1.gemini.md against proposal-v1.md. Verify each finding against the code
before assigning a disposition. Append to decision-log.md first, then write proposal-v2.md.
Stop and list anything that needs my decision or more evidence. Commit when done.
```

**Overriding a default**

```
/design-reconcile bulk-price-import

Same as usual, but treat R1-07 as accepted even though it is a preference; I want the
staging-table approach it recommends.
```

**After you have decided the open items**

```
/design-reconcile bulk-price-import

Answers to the open items of round 1. R1-04: the platform team timed the 50k-row apply at 14
seconds in one transaction, so the single transaction stays. Item 1 under "Needs human
decision": use the staging table. Record them in decision-log.md and update proposal-v2.md.
```

Defaults built into the skill:

- Preference findings below High severity are rejected and listed under "Deferred preferences" so you can override them.
- A Critical finding that is rejected or only partly accepted goes under "Needs human decision".
- Two findings that conflict with each other go to you as a trade-off.

The skill stops and waits for a person when any item needs a decision or evidence, or when the round it answers is round 2 or later and the verdict was not `ACCEPT`. In both cases it sets the state to `reconciling`. The round number is the proposal version, so the second case also holds for the first review of a version written after a `design-gap`, even when round 1 ended with `ACCEPT`.

When you run it again with your answers, it appends them to the same round in `decision-log.md` and applies what they require to the proposal version it already wrote. It does not invent an answer for an item you left out. Once no item is open it sets the state to `in-review`, and the next review round runs. After a verdict other than `ACCEPT` in round 2 or later the state stays `reconciling`: no further review runs, and you go to approval.

## impl-author

`impl-author` builds the approved design as the only writer of the feature's code. It first writes `implementation-plan.md` in the feature folder: small phases in dependency order, each with its files, its tests and the acceptance criterion each test proves, and the gate commands. It then builds one phase at a time and ticks a task only after the type-check, the linter and the tests pass.

It refuses to run if `proposal-approved.md` does not exist, and it never treats a `proposal-vN.md` as approved. Run it with the authoring model: Claude Code in these examples.

**First run**

```
/impl-author bulk-price-import

The design is approved. Work on the branch feature/bulk-price-import. Write
implementation-plan.md, then build phase 1 and stop. Gates: pnpm typecheck, pnpm lint, pnpm test.
Commit each finished phase.
```

**Next phase**

```
/impl-author bulk-price-import

Continue with the next unfinished phase in implementation-plan.md and stop after it.
```

**After an implementation review**

```
/impl-author bulk-price-import

Work through impl-review-d4e5f6a.gemini.md. Fix the bug, missing and test-gap findings. Ask me
about each deviation and each scope-creep finding before you change anything for it.
```

What to put in the prompt:

- The branch. The skill asks before it changes code on the base branch.
- The gate commands, if `AGENTS.md` and `package.json` do not name them.
- Whether to stop after each phase or run all phases.
- Whether it may commit.

When the code cannot follow the design, the skill stops and asks. It does not record an approval. If you accept a different approach, change `proposal-approved.md` yourself; the code then follows the approved design and `impl-review` finds no deviation. A `design-gap` finding is not fixed in code; it goes back through the design cycle by hand, in the four steps listed under `impl-review` below.

## impl-review

`impl-review` checks a branch against the approved design and for plain correctness. It walks the design section by section, lists anything missing, different or added without being designed, and maps each acceptance criterion to a test. Findings are numbered `I-01`, `I-02`, … and the file ends with a `VERDICT:` line.

It refuses to run if `proposal-approved.md` does not exist. Run it with the model that did not write the code, or in CI: Gemini in Antigravity in these examples.

**Interactive**

```
/impl-review bulk-price-import

Base branch: main. Review the current branch against proposal-approved.md. Run the type-check
and the Vitest suite and report the results. Write the review file and change nothing else.
```

**In CI, output to stdout for a PR comment**

```
Use the impl-review skill on bulk-price-import. Base branch: origin/main. Print the review to
stdout and write no files. Do not run tests; the pipeline has already run them and they passed.
```

What to put in the prompt:

- The base branch, if it is not `main`.
- Which checks it may run. It never runs migrations or deployments.
- Where the output goes: a file in the feature folder, or stdout.

If the code exposes a flaw in the approved design, the skill reports a `design-gap` finding. It is not fixed in the code review, and no skill takes it back through the design cycle for you. Do it by hand:

1. Write the corrected design, or have the authoring model write it, as the next `proposal-vN.md`. Start from `proposal-approved.md` and name the `I-nn` finding in its "Changes since" list. Add a short entry to `decision-log.md` that names the finding and the change, because the reviewer reads the decision log from round 2 on.
2. Set `proposal_version` and `state: drafted` in `status.yaml`, and commit.
3. Run `design-review` on the new version. If the verdict is not `ACCEPT`, run `design-reconcile`. The new version is version 2 or higher, so it writes its answers and the next version and then hands the remaining items to you, with no further review round.
4. Approve the result: replace `proposal-approved.md` and set `state: approved`. Then run `impl-author` again; it adds the tasks the changed design needs.

## Reading the output

Both review skills end with one of three verdicts on the last line, so a script can read it.

| Verdict | Design review | Implementation review |
| --- | --- | --- |
| `BLOCK` | A Critical finding, or a requirement the design cannot meet | A Critical finding, a High design gap, or failing type-check or tests |
| `REVISE` | No `BLOCK` condition holds, and the review has at least one of: a High finding, Medium findings that change the design's shape (alone or together) | No `BLOCK` condition holds, and the review has at least one of: a High finding, an untested acceptance criterion, an unapproved deviation |
| `ACCEPT` | No `BLOCK` or `REVISE` condition holds, and only Medium and Low findings remain | No `BLOCK` or `REVISE` condition holds, and only Medium and Low findings remain |

Both reviews use the same four severity levels. Each skill defines them for what it reviews.

| Severity | Design review | Implementation review |
| --- | --- | --- |
| Critical | Data loss, cross-tenant exposure, a security hole, or a requirement that cannot be met | Data loss or corruption, cross-tenant exposure, a security hole, or an irreversible migration error |
| High | Will cause an incident or significant rework if built as written | Incorrect behaviour on a realistic path, or an unhandled failure mode the design lists |
| Medium | A real weakness with a workaround, or a gap that costs time later | An edge-case bug, a weak test on an acceptance criterion, or an unapproved deviation that works |
| Low | Minor; fix if cheap | Minor; fix if cheap |

Finding types tell you how much weight a finding carries.

| Review | Type | Meaning |
| --- | --- | --- |
| Design | defect | Demonstrably wrong against the brief, the code, or the technology |
| Design | risk | A plausible failure the design does not address |
| Design | assumption-to-validate | Depends on something nobody has verified |
| Design | preference | The reviewer would do it differently, but the design meets the requirements |
| Implementation | bug | The code is wrong regardless of the design |
| Implementation | deviation | The code works differently from the approved design |
| Implementation | missing | The design requires it and the diff lacks it |
| Implementation | scope-creep | The diff contains it and the design does not require it |
| Implementation | test-gap | Implemented but not proven by a test |
| Implementation | design-gap | The code reveals a problem in the approved design |

The decision log records one disposition per finding.

| Disposition | Meaning |
| --- | --- |
| `ACCEPT` | The finding is right; the log names the exact design change |
| `PARTIAL` | The problem is real, but the recommended fix is not taken as written |
| `REJECT` | Wrong, already handled, or outside the brief, with a reference that shows it |
| `NEEDS-EVIDENCE` | Cannot be settled without a measurement, a spike, or a person's answer |

## Prompting habits

The prompts work best when they give facts and scope and leave judgement to the skill.

- **Give the reviewer the commit SHA.** Without it, a review can silently apply to a proposal that has since changed.
- **Do not share your opinion with the reviewer.** Tell it what to read and where to write, nothing about what you expect it to find.
- **Do not show the round 1 reviewer the decision log or earlier reviews.** It becomes biased toward agreeing. In round 2, give it the decision log on purpose.
- **Give both models the same brief and the same proposal version.** Otherwise their differences come from unequal context.
- **One writer during implementation.** Do not split a feature's code between the two models. To have Gemini implement, swap the roles for the whole feature.
- **Stop after two review rounds.** If the verdict is still not `ACCEPT`, run `design-reconcile` once more so the round 2 findings get their answers in the decision log; a person then decides the remaining items. A version written after a `design-gap` gets one review of its own.
- **Treat unsupported findings as hypotheses.** A finding without a section or `file:line` reference needs checking before anyone acts on it.

Common mistakes:

| Mistake | What happens | Fix |
| --- | --- | --- |
| Reviewing an uncommitted proposal | The review cannot be tied to a version | Commit first, pass the SHA |
| Running the reviewer in your working tree | It may touch files you are editing | Use a clean checkout or a worktree |
| Asking the reviewer to "improve" the proposal | It rewrites instead of reviewing | Ask for findings only |
| Running `impl-author` or `impl-review` before approval | The skill stops | Create `proposal-approved.md` yourself after sign-off and set `state: approved` |

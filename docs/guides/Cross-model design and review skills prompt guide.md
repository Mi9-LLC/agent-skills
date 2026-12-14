# Cross-model design and review skills: prompt guide

Dec 9, 2026 · @Yuri Mospan

## Overview

Five skills run a feature from design to reviewed code using two model families, one as author and the other as reviewer. In the examples here, Claude Code authors, reconciles and implements, Gemini in Antigravity reviews, and a person approves. The roles can switch from one feature to the next. The two tools never talk to each other; they hand off through files in `docs/design/<feature>/` in the git repository.

This guide gives the command for each skill. A command is the skill name and the feature slug, such as `/design-review bulk-price-import`. The skill works out the rest from the files in the feature folder: the round, the files to read, the file to write and the commit. Every example uses the made-up feature slug `bulk-price-import`; replace it with your own.

| Skill | Run by | Reads | Writes |
| --- | --- | --- | --- |
| `design-author` | Author | `brief.md`, `AGENTS.md`, cited code | `proposal-v1.md`, `status.yaml`, and `brief.md` when it completed the brief from your answers |
| `design-review` | Reviewer | `brief.md`, latest proposal, `AGENTS.md`, cited code; from round 2 on, `decision-log.md` and its own earlier review | `review-vN.<model>.md` |
| `design-reconcile` | Author | `brief.md`, latest proposal, current version's reviews, `decision-log.md`, `status.yaml`, `AGENTS.md`, cited code | `decision-log.md`, `proposal-v(N+1).md`, `status.yaml` |
| `implementation-author` | Author | `proposal-approved.md`, `status.yaml`, `brief.md`, `decision-log.md`, `AGENTS.md` / `CLAUDE.md`, and on later runs `implementation-plan.md` and the newest implementation review | `implementation-plan.md`, the code, `status.yaml` |
| `implementation-review` | Reviewer | `proposal-approved.md`, `brief.md`, `AGENTS.md`, the branch diff, and optionally `decision-log.md` | `implementation-review-<short-sha>.<model>.md` |

The cycle for one feature:

1. Write `brief.md`: problem, goals, non-goals, constraints, acceptance criteria.
2. Run `/design-author <feature>`. It writes the proposal and commits it, together with `brief.md` when that is not committed yet.
3. Run `/design-review <feature>` (round 1) in the reviewing model, then commit the review file with the lines its reply gives.
4. Run `/design-reconcile <feature>`. It writes the decision log and the revised proposal and commits them. If it stops for your decision or for evidence, run it again with your answers.
5. Run `/design-review <feature>` again (round 2) on the revised proposal, then commit the review file. If its verdict is not `ACCEPT`, run `/design-reconcile <feature>` once more: it answers the round 2 findings in the decision log, writes the next proposal version, sets the state to `reconciling`, commits, and leaves the remaining items to you. No third review round runs. If its verdict is `ACCEPT`, go to step 6 without another `design-reconcile` run: that run would set the state to `in-review`, which calls for a third review.
6. A person decides the open items, saves the accepted version as `proposal-approved.md`, sets `state: approved` in `status.yaml`, and commits both.
7. Run `/implementation-author <feature>` on a feature branch, with one model as the only writer. It commits each phase whose checks pass.
8. Run `/implementation-review <feature>` in the reviewing model before merging, then commit the review file.
9. If its verdict is `ACCEPT`, open the pull request. Otherwise run `/implementation-author <feature>` again to fix the review findings (for an unsettled `design-gap`, follow the four manual steps under `implementation-review`), then repeat step 8 on the new commit.

For a small change, the files stay the same and one review round is enough: when round 1 ends with `ACCEPT`, skip steps 4 and 5 and go to step 6. Keep the full cycle for CDC, tenancy and contract changes.

```mermaid
flowchart TD
    subgraph Design["Design cycle (at most 2 review rounds)"]
        Brief["1. Person writes brief.md"] --> DA["2. Author: /design-author writes proposal-v1.md (drafted), commits"]
        DA --> DR1["3. Reviewer: /design-review (round 1) writes review-v1; person commits"]
        DR1 -- "REVISE or BLOCK" --> Rec1["4. Author: /design-reconcile writes decision-log.md + proposal-v2.md, commits"]
        Rec1 -- "state: reconciling (open items)" --> Ans["Person answers items; Author re-runs /design-reconcile, commits"]
        Ans --> Rec1
        Rec1 -- "state: in-review" --> DR2["5. Reviewer: /design-review (round 2) writes review-v2; person commits"]
        DR2 -- "REVISE or BLOCK" --> Rec2["Author: /design-reconcile writes proposal-v3.md (reconciling, no round 3)"]
    end

    DR1 -- "ACCEPT" --> Approve["6. Person saves proposal-approved.md, sets state: approved, commits"]
    DR2 -- "ACCEPT (skip reconcile)" --> Approve
    Rec2 --> Approve

    subgraph Impl["Implementation and code review"]
        Approve --> IA["7. Author: /implementation-author writes plan + commits passing phases"]
        IA -- "Phases left" --> IA
        IA -- "All phases done" --> IR["8. Reviewer: /implementation-review checks diff + gates; person commits review"]
        IR -- "REVISE or BLOCK" --> Fix["9. Author: /implementation-author fixes findings (asks on deviation), commits"]
        Fix --> IR
        IR -- "ACCEPT" --> PR["Person opens pull request"]
    end

    IR -. "design-gap" .-> Gap["Person saves next proposal-vN.md + decision-log, sets state: drafted, commits"]
    Gap -.-> DR2
```

Standalone diagrams: [SVG workflow diagram](Cross-model%20design%20and%20review%20skills%20workflow.svg) and [interactive HTML workflow diagram](Cross-model%20design%20and%20review%20skills%20workflow.html).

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

The commands stay the same when reversed; only the tool you type them into changes. The skill names the review file after the model that runs it. A reversed round 1 review, run in Claude Code, writes `review-v1.claude.md`:

```
/design-review bulk-price-import
```

## Before you start

Each feature needs its own folder, `docs/design/<feature>/`, and both tools must have the skills. Install the five skills once per machine, at the user level, for both tools. Run the command once for each skill name:

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill <skill-name> --global -a claude-code -a antigravity
```

The installer puts one copy in `~/.agents/skills/<skill-name>` and links it into `~/.claude/skills/` for Claude Code and `~/.gemini/config/skills/` for Antigravity. On Windows the links are directory junctions, which need no Developer Mode or administrator rights. Nothing is installed into the product repository.

A user-level install has two limits. Antigravity remote agents do not see skills that are installed only on your machine; they load skills committed under `.agents/skills/` in the repository or uploaded under Customizations > Skills. A CI runner has no user-level skills either, so a pipeline step must install `implementation-review` before it uses it.

- **Feature slug.** Put it right after the skill name. If you leave it out, the skill uses the only folder under `docs/design/`, or else the folder whose name is part of the current branch name, and asks when more than one folder fits or none does. The reply names the folder it used. `design-author` is the exception: without a slug it uses the only folder that has a `brief.md` and no `proposal-v1.md`, and it never picks a folder that already has a proposal.
- **Invocation.** `/skill-name` works in both tools. A plain sentence such as "review the design for bulk-price-import" triggers the same skill from its description.
- **The next command.** Every skill ends its reply with a `Next:` line that says which model runs the next step (or that you do it by hand), followed by the exact command and, where a commit is due, the `git add` and `git commit` lines. Copy them.
- **Commit before every review.** A review records the commit it read, `git rev-parse --short HEAD`. Both review skills run `git status` first and stop when anything is uncommitted, apart from untracked review files in the feature folder. Files that `.gitignore` excludes do not count.
- **Commits by the model.** `design-author`, `design-reconcile` and `implementation-author` commit the files they wrote, unless the command says "do not commit". They stage each file by its path, follow the repository's commit rules and hooks, and report a failed commit without retrying it with `--no-verify`. On the base branch, `implementation-author` asks before it changes code and then commits only when you say so.
- **Reviewers are read-only.** A review skill writes one review file and nothing else. Run it on a clean checkout or a separate worktree.
- **Reviewers do not commit.** The review's `Next:` gives the commit lines for its file. If the review ran in a separate checkout or worktree, copy the file into your working tree and commit it there. Then delete the untracked copy in the reviewer's checkout: git refuses to check out a later commit that holds the same file while an untracked copy is in the way.
- **Approval is manual.** No skill creates `proposal-approved.md` or sets the state to approved. You do both and commit them: the implementation review stops on an uncommitted file.

`status.yaml` in the feature folder tracks the state.

| State | Meaning | Set by |
| --- | --- | --- |
| `drafted` | A proposal version is written and not reviewed yet | `design-author`; you, for a version written after a `design-gap` |
| `in-review` | The revised proposal waits for the next review round | `design-reconcile` |
| `reconciling` | Open items wait for your decision or for evidence, or the round is 2 or later and its verdict was not `ACCEPT` | `design-reconcile` |
| `approved` | `proposal-approved.md` exists and you signed it off | You |
| `implementing` | Implementation has started or resumed after approval | `implementation-author` |

## design-author

`design-author` turns a brief into `proposal-v1.md` with numbered sections that the reviewer can cite. It labels each statement as fact or assumption, covers failure modes and idempotency before the design for distributed work, and does not write implementation code. It will not invent a missing brief.

Run it with the authoring model: Claude Code in these examples.

**With a brief in place**

```
/design-author bulk-price-import
```

**Without a brief yet**

```
/design-author bulk-price-import

There is no brief.md yet. Problem: head-office users need to upload a CSV of up to 50k price
changes per tenant and have them applied atomically at a scheduled time.
```

The skill asks for the goals, non-goals, constraints and acceptance criteria it still needs, writes `brief.md` from your answers, and only then designs.

Add to the command only when:

- There is no brief yet: the problem, as above.
- A hard constraint is not in the brief yet, such as a fixed deadline or a service you may not change.
- You want to commit yourself: "do not commit".

The reply gives the folder, the proposal path, the author's own top three risks, the questions that need a person, and the `Next:` command: `/design-review bulk-price-import` in the reviewing model.

## design-review

`design-review` is the independent, skeptical review by the second model. It writes one file, `review-vN.<model>.md`, with numbered findings (`R1-01`, `R1-02`, …) and a final `VERDICT:` line. It does not edit the proposal or any code.

Run it with the reviewing model, which must not be the author: Gemini in Antigravity in these examples. The same command runs every round:

```
/design-review bulk-price-import
```

The skill takes the round from the highest-numbered `proposal-vN.md`, the commit from `HEAD`, and writes `review-vN.<model>.md`. The proposal version number is the round number, also when an earlier version was never reviewed (the version `design-reconcile` writes after round 2 gets no review). The reviewer's previous review is then its own highest-numbered earlier review file.

What differs between rounds:

|  | Round 1 | Round 2 and later |
| --- | --- | --- |
| May read | brief, proposal, `AGENTS.md`, source code | the same, plus `decision-log.md` and its own previous review |
| Must not read | decision log, any earlier review, `status.yaml` | other models' reviews, `status.yaml` |
| Extra output | none | a table saying whether each earlier finding is resolved (left out when the reviewer has no earlier review) |
| Decision-log check | none | checks each `REJECT` and `PARTIAL` rationale in `decision-log.md` and re-raises a flawed one once (as a new `R<N>-nn` finding when the reviewer has no earlier review) |
| Preference findings | allowed | not allowed |

Add nothing to the command. Keep your own opinion of the design out of it: a line such as "I think the queue is overkill" biases the independent pass.

The reply gives the folder, the review file path, the verdict and the count of findings by severity, then the `Next:` block: the commit lines for the review file, then in the authoring model `/design-reconcile bulk-price-import`, or, after `ACCEPT`, approval by hand (with a commit) and `/implementation-author bulk-price-import`. When it stopped on uncommitted changes, the block lists the files to commit and the same review command.

## design-reconcile

`design-reconcile` has the author answer every finding with a disposition and a reason, then revise the proposal. It appends to `decision-log.md` first and only then writes `proposal-v(N+1).md` with a "Changes since vN" list. It changes nothing that an accepted finding does not require, and it commits the three files it wrote with `design(<feature>): reconcile round <N>`.

Run it with the model that authored the proposal: Claude Code in these examples.

**Standard run**

```
/design-reconcile bulk-price-import
```

**Overriding a default**

```
/design-reconcile bulk-price-import

Treat R1-07 as accepted even though it is a preference; I want the staging-table approach it
recommends.
```

**After you have decided the open items**

```
/design-reconcile bulk-price-import

R1-04: the platform team timed the 50k-row apply at 14 seconds in one transaction, so the single
transaction stays.
Item 1 under "Needs human decision": use the staging table.
```

This run records the answers in `decision-log.md`, updates the proposal version it already wrote and `status.yaml`, and commits all three with `design(<feature>): reconcile round <N> answers`.

Add to the command only when:

- You answer open items: one line per item, as above.
- You override a default.
- You want to commit yourself: "do not commit".

Defaults built into the skill:

- Preference findings below High severity are rejected and listed under "Deferred preferences" so you can override them.
- A Critical finding that is rejected or only partly accepted goes under "Needs human decision".
- Two findings that conflict with each other go to you as a trade-off.

The skill stops and waits for a person when any item needs a decision or evidence, or when the round it answers is round 2 or later and the verdict was not `ACCEPT`. In both cases it sets the state to `reconciling`. The round number is the proposal version, so the second case also holds for the first review of a version written after a `design-gap`, even when round 1 ended with `ACCEPT`.

When you run it again with your answers, it appends them to the same round in `decision-log.md` and applies what they require to the proposal version it already wrote. It does not invent an answer for an item you left out. Once no item is open it sets the state to `in-review`, and the next review round runs. After a verdict other than `ACCEPT` in round 2 or later the state stays `reconciling`: no further review runs, and you go to approval.

The `Next:` block follows the state. With an open item it shows `/design-reconcile bulk-price-import` followed by one line per open item for your answer; with `in-review`, `/design-review bulk-price-import` in the reviewing model; after round 2 or later without `ACCEPT`, approval by hand (with a commit) and then `/implementation-author bulk-price-import`. With no review of the current proposal version the skill stops, and the block shows `/design-review bulk-price-import`, or approval by hand when the state is `reconciling` after round 2 or later.

## implementation-author

`implementation-author` builds the approved design as the only writer of the feature's code. It first writes `implementation-plan.md` in the feature folder: small phases in dependency order, each with its files, its tests and the acceptance criterion each test proves, and the gate commands. It then builds one phase at a time, ticks a task only after the type-check, the linter and the tests pass, and commits each finished phase.

It refuses to run if `proposal-approved.md` does not exist, and it never treats a `proposal-vN.md` as approved. Run it with the authoring model: Claude Code in these examples, on the feature branch.

**First run, next phase, and after an implementation review**

```
/implementation-author bulk-price-import
```

The same command writes the plan and builds phase 1, builds the next unfinished phase on a later run, and, when the folder has an implementation review, works through the findings of the newest one: it fixes `bug`, `missing` and `test-gap`, asks you about each `deviation` before it changes anything for it (you either ask it to align the code or update and commit `proposal-approved.md`), removes `scope-creep` code unless you decide to keep it and update and commit `proposal-approved.md`, and skips any `deviation`, `scope-creep` or `design-gap` finding that `proposal-approved.md` already settles.

Add to the command only when:

- You want every phase in one run: "run all phases".
- You want to commit yourself: "do not commit".
- `AGENTS.md`, `CLAUDE.md` and `package.json` name no gate commands: the commands.
- The skill stopped to ask you something: your answer, on the line after the command.
- You want a specific review file, or a rebase or amend left a review file whose commit SHA is no longer on the branch: the review file name.

The skill asks before it changes code on the base branch, and there it commits only when the command says so.

When the code cannot follow the design, the skill stops and asks. It does not record an approval. If you accept a different approach, change `proposal-approved.md` and commit it yourself; the code then follows the approved design and `implementation-review` finds no deviation. A `design-gap` finding is not fixed in code; it goes back through the design cycle by hand, in the four steps listed under `implementation-review` below.

The `Next:` block shows `/implementation-author bulk-price-import` while phases are left or a question is open, and `/implementation-review bulk-price-import` in the reviewing model once every phase is done or the review findings are fixed.

## implementation-review

`implementation-review` checks a branch against the approved design and for plain correctness. It walks the design section by section, lists anything missing, different or added without being designed, and maps each acceptance criterion to a test. Findings are numbered `I-01`, `I-02`, … and the file ends with a `VERDICT:` line.

It refuses to run if `proposal-approved.md` does not exist. Run it with the model that did not write the code, or in CI: Gemini in Antigravity in these examples.

**Interactive**

```
/implementation-review bulk-price-import
```

It reviews the current branch against `main`, runs the repository's type-check, lint and test commands, and writes `implementation-review-<short-sha>.<model>.md`. It never runs a command that writes files, such as a lint script with `--fix` or a formatter, and reports one as not run. It never runs migrations or deployments.

**In CI, output to stdout for a PR comment**

```
Use the implementation-review skill on bulk-price-import. Base branch: origin/main. Print the review to
stdout and write no files. Do not run checks; the pipeline has already run them.
```

In stdout mode only uncommitted changes to tracked files stop the review; it then prints the reason and `VERDICT: BLOCK` as the last line, so a pipeline that reads the verdict fails.

Add to the command only when:

- The base branch is not `main`.
- The review goes to stdout.
- Checks must not run: "do not run checks" turns off the type-check, lint and tests; "do not run tests" turns off only the tests.

The `Next:` block gives the commit lines for the review file, then `/implementation-author bulk-price-import` in the authoring model after `REVISE` or `BLOCK`, or "open the pull request" after `ACCEPT`. In stdout mode there is no `Next:` block: nothing follows the `VERDICT:` line.

If the code exposes a flaw in the approved design, the skill reports a `design-gap` finding. It is not fixed in the code review, and no skill takes it back through the design cycle for you. Do it by hand:

1. Write the corrected design, or have the authoring model write it, as the next `proposal-vN.md`. Start from `proposal-approved.md` and name the `I-nn` finding in its "Changes since" list. Add a short entry to `decision-log.md` that names the finding and the change, because the reviewer reads the decision log from round 2 on.
2. Set `proposal_version` and `state: drafted` in `status.yaml`, and commit `proposal-vN.md`, `decision-log.md` and `status.yaml`.
3. Run `/design-review <feature>` on the new version. If the verdict is not `ACCEPT`, run `/design-reconcile <feature>`. The new version is version 2 or higher, so it writes its answers and the next version and then hands the remaining items to you, with no further review round.
4. Approve the result: replace `proposal-approved.md`, set `state: approved`, and commit both. Then run `/implementation-author <feature>` again; because `proposal-approved.md` now settles the `design-gap`, it does not stop on that finding again and builds the tasks the changed design needs.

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

The commands work best when they are the bare command and leave the files and the judgement to the skill.

- **Commit before every review.** The review skills stop on uncommitted changes, so a review always describes the commit it records.
- **Do not share your opinion with the reviewer.** The skill picks what to read and where to write; add nothing about what you expect it to find.
- **Do not paste the decision log or earlier reviews into a round 1 review.** The skill keeps the round 1 reviewer away from them, because it becomes biased toward agreeing. From round 2 the skill reads the decision log on purpose.
- **Give both models the same brief and the same proposal version.** Otherwise their differences come from unequal context.
- **One writer during implementation.** Do not split a feature's code between the two models. To have Gemini implement, swap the roles for the whole feature.
- **Stop after two review rounds.** If the verdict is still not `ACCEPT`, run `design-reconcile` once more so the round 2 findings get their answers in the decision log; a person then decides the remaining items. A version written after a `design-gap` gets one review of its own.
- **Treat unsupported findings as hypotheses.** A finding without a section or `file:line` reference needs checking before anyone acts on it.

Common mistakes:

| Mistake | What happens | Fix |
| --- | --- | --- |
| Reviewing with uncommitted changes | The review skill stops and writes nothing | Commit with the lines its `Next:` gives, then run the same command |
| Running the reviewer in your working tree | It may touch files you are editing | Use a clean checkout or a worktree |
| Asking the reviewer to "improve" the proposal | It rewrites instead of reviewing | Run the bare command; it writes findings only |
| Running `implementation-author` or `implementation-review` before approval | The skill stops | Create `proposal-approved.md` yourself after sign-off and set `state: approved` |

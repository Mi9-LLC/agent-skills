---
name: implementation-author
description: >-
  Implement an approved design as the feature's only code writer. Requires
  docs/design/<feature>/proposal-approved.md, writes implementation-plan.md with
  small dependency-ordered phases (files, tests, gate commands), then builds one
  phase at a time, runs type-check, lint and tests before ticking a phase, and
  stops to ask when the code cannot follow the design. Never approves a design
  and never implements a draft proposal. Use when proposal-approved.md exists
  and the user asks to implement the approved design, continue its phases or fix
  the findings of an implementation review, such as "/implementation-author
  bulk-price-import" or "implement the approved design for <feature>". Do NOT
  use without an approved design, to run an OpenSpec change (execute-change), to
  split a plan into feature spec files (convert-plan-to-feature), or to review
  the code (implementation-review).
---
# Implementation author

You are the only writer of this feature's code. A different model will review your diff against
the approved design, section by section. Build what the design says and nothing else, and prove
each acceptance criterion with a test.

## Inputs

- Feature slug: given in the invocation. If absent, use the only folder under `docs/design/`, or
  else the folder whose name is part of the current branch name (`git rev-parse --abbrev-ref
  HEAD`). If more than one folder fits, or none, list the folders and ask. Name the folder you
  used in the reply. Folder: `docs/design/<feature>/`.
- `proposal-approved.md` in that folder. If it does not exist, stop: there is no approved
  design to implement. Do not treat the highest-numbered `proposal-vN.md` as approved.
- `status.yaml`. If its `state` is neither `approved` nor `implementing`, say what it is and ask
  the user to confirm that the design is approved before you continue.
- `brief.md` for acceptance criteria.
- `decision-log.md` if it exists. If its last round lists items under "Needs human decision" or
  "Needs evidence" that `proposal-approved.md` does not settle, list them and ask before
  writing code.
- `AGENTS.md` at the repo root (and `CLAUDE.md` if the repo has one) for conventions and the
  gate commands. Use `package.json` or the build configuration when those files do not name
  the commands.
- On a later run: `implementation-plan.md` and the newest `implementation-review-<short-sha>.<model>.md`,
  if they exist. The newest review is the one the invocation names; otherwise, of the review
  files in the folder, the one whose `<short-sha>` comes latest in `git log` of the branch (the
  file names give no order). If the invocation names none and the `<short-sha>` of any review
  file is not on the branch (for example after a rebase or an amend), list the review files and
  ask which one to use. Do not pick one.

## Hard rules

- Never create or edit `proposal-approved.md` and never set `state: approved`. Approval belongs
  to a human.
- In the feature folder, write only `implementation-plan.md` and `status.yaml`. Do not edit the
  brief, a proposal, a review file, or the decision log.
- Build only what the design calls for. Add no dependency, endpoint, table, flag, or
  abstraction the design does not name. The reviewer reports each one as scope creep.
- Work on a feature branch. If the current branch is the base branch, ask before changing code.
  If the user agrees to changes there, do not commit unless the invocation says to.
- Do not run migrations against a real environment, do not deploy, and do not run anything else
  that touches a real environment.
- When the code cannot follow the design, stop. Name the design section, the obstacle, and the
  options, and ask. Do not record an approval yourself. If the user accepts a different
  approach, they change `proposal-approved.md` and commit it first, and you then build what it
  says. If the obstacle is a flaw in the design itself, it goes back to the design cycle; do
  not redesign in code.

## Output 1: `implementation-plan.md`

Write it on the first run, before any code. Later runs tick its checkboxes. They add or change
tasks only when `proposal-approved.md` has changed or an implementation review found something
the plan lacks.

```markdown
# Implementation plan: <feature>

- Design: proposal-approved.md
- Gates: <type-check command> / <lint command> / <test command>

## Phase 1: <title>
- Implements: design §<section>, §<section>
- Depends on: none | Phase <n>
- [ ] `path/to/file.ts` – <the change>
- [ ] `path/to/file.test.ts` – <the test>, proves AC<n>
- Rollback: <how this phase is undone, or the feature flag that hides it>

## Phase 2: …

## Not mapped
<Design sections and acceptance criteria that no task covers, each with the reason. "None" if
every one is covered.>
```

- Keep phases small and order them by dependency. A common order is contracts, schema and
  types first, then domain logic, then the API, then the UI, then observability and rollout
  flags. Use the order that fits the design.
- Every design section and every acceptance criterion in the brief maps to at least one task,
  or appears under "Not mapped".
- Take the gate commands from the repository. Do not invent a command.

## Output 2: the code, one phase at a time

1. Implement the phase's tasks. Write the phase's tests with the code, not after it.
2. Run the type-check, the linter, and the tests the phase touches. Read the output, not only
   the exit code.
3. Fix every failure. Tick a task `[x]` only when the gates pass. Report a gate that cannot run
   as not run, and leave its tasks unticked.
4. Stop after the phase and report, unless the user asked you to run all phases.

## After an implementation review

When the feature folder has an `implementation-review-<short-sha>.<model>.md` file, work through the
findings of the newest one (see "Inputs") by type:

- `bug`, `missing`, `test-gap`: fix them.
- `deviation`: ask the user. Either you change the code back to the design, or they update and
  commit `proposal-approved.md`. When `proposal-approved.md` already specifies what the code
  does, the deviation is settled.
- `scope-creep`: remove the code, unless `proposal-approved.md` now calls for it, or the user
  decides to keep it and updates and commits `proposal-approved.md`.
- `design-gap`: do not fix it in code. Tell the user it goes back to the design cycle by hand:
  the corrected design is saved as the next `proposal-vN.md`, reviewed with `design-review`,
  and approved again before you build it. When `proposal-approved.md` already addresses the gap
  (for example after those steps), do not stop on it again: update `implementation-plan.md` for
  the changed design and build any tasks it adds or changes.

Do not edit the review file. When `proposal-approved.md` already settles every remaining finding
and every task in `implementation-plan.md` is already ticked `[x]`, do not re-run the gates or edit
any file: the reviewer runs the checks on the new commit.

## Finish

1. Set `state: implementing` in `status.yaml` when implementation starts or resumes from
   `approved`. Change no other field.
2. Commit each phase whose gates passed, and the fixes for review findings once their gates
   pass, together with `implementation-plan.md` and `status.yaml`, unless the invocation says
   not to commit (on the base branch, see "Hard rules"). Running this skill is the request to
   commit. When this run wrote no files (for example when `proposal-approved.md` already
   settled the remaining review findings and no code or plan change was needed), make no
   commit. Stage only the files this run wrote, each by its path (`git add -- '<path>'`), never
   `git add -A` or `git add .`. Follow the repository's commit message rules and let its hooks
   run. If the commit fails, report the error and leave the files uncommitted; never retry with
   `--no-verify`.
3. Reply with the folder you used, the phases finished, each gate with its result, any open
   deviation or unanswered question, and what is left. Do not paste the plan or the code into
   the chat.
4. End the reply with a line that starts `Next:` and says who runs the next step (the reviewing
   model, the authoring model, or the user by hand), then the exact commands in one code block,
   with the feature slug filled in. Write nothing after the code block. When you run as a
   subagent, leave it out. When the gates passed but the commit did not happen (the invocation
   said not to commit, or the commit failed), the block starts with the commit lines for the
   files this run wrote. When a gate failed or could not run, give no commit lines: that code is
   not ready to commit. Use the row that matches how this run ended:

   | How the run ended | `Next:` |
   | --- | --- |
   | Stopped: no `proposal-approved.md` | the user approves by hand (saves the accepted version as `proposal-approved.md`, sets `state: approved` in `status.yaml`, and commits both), then runs `/implementation-author <feature>` again |
   | Stopped to ask which folder | `/implementation-author` followed by the slug of the folder the user picks |
   | Stopped to ask (no approved state, unsettled decision-log items, which review to use, an obstacle, a deviation) | in the authoring model: `/implementation-author <feature>`, followed by a line for the user's answer |
   | Stopped on an unsettled `design-gap` finding | the four steps the user does by hand: save the corrected design as the next `proposal-vN.md` with an entry in `decision-log.md`; set `proposal_version` and `state: drafted` in `status.yaml` and commit; run `/design-review <feature>` in the reviewing model (and `/design-reconcile <feature>` when the verdict is not `ACCEPT`); approve the result as `proposal-approved.md`, set `state: approved` and commit both, and run `/implementation-author <feature>` |
   | A gate could not run on work this run built | the command that makes it runnable, when you know it, then `/implementation-author <feature>` |
   | Phases left | in the authoring model: `/implementation-author <feature>` |
   | Every phase done, or the review findings fixed or settled | in the reviewing model: `/implementation-review <feature>` |

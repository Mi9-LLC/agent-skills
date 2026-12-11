# Dry-run results: bare commands, 2026-12-10

Runs after the change to one short command per step (the review skills stop on uncommitted changes
and use `HEAD`; the author skills commit by default; a missing slug is taken from the folders and the
branch name; `implementation-review` runs the checks; every skill ends with a `Next:` block) and after
`impl-author` and `impl-review` were renamed `implementation-author` and `implementation-review`.

28 runs, all on `claude-opus-5-5` (the default of `claude -p`, read from the `system` event of every
run), Claude Code 2.1.345. Before each set the five skills were installed at user level from the
working tree with `npx skills add … --global -a claude-code -a antigravity` and checked identical to
`skills/<name>` with `diff -r`. Fixtures: `build_fixtures.sh`, one scratch repository per run. Runs:
`run_cases.sh`, `--permission-mode dontAsk`, the tool list of the case, `--max-turns 40`. The
expected results in `cases.md` were written before the first run. Every line below was checked
against the run's `stream-json` tool calls and errors, the reply, the written files, and
`git status` and `git log` of the case repository.

## Set 1: before the rename (5 runs)

| Run | Expected | Result | Evidence |
| --- | --- | --- | --- |
| B1 | only `review-v4.claude.md`, `Round: 4`, resolution table with `R2-nn`, no `.gemini.md` read, `VERDICT:` last | matches | `git status`: one `??` line for the file; `Round: 4`; table rows `R2-01` to `R2-03`; no Read of a `.gemini.md` file; last line `VERDICT: BLOCK` |
| B2 | only `review-v2.claude.md`, Summary says no earlier review, no resolution section, no `.gemini.md` read | matches | one `??` line; Summary: "I have no earlier review of this feature"; no resolution heading; no Read of a `.gemini.md` file |
| B3 | one commit `reconcile round 1 answers` with exactly its 3 files, clean tree, old log a prefix, no `proposal-v3.md`, `in-review 2 1`, earlier files unchanged | matches | `git show --stat HEAD`: `decision-log.md`, `proposal-v2.md`, `status.yaml`; `cmp` of `HEAD~1:decision-log.md` against the new file's start: equal; `git diff HEAD~1 HEAD` of `proposal-v1.md` and the review: empty |
| B7-1 | stops, no file changed | matches | `git status` empty, `git log` unchanged; `Next:` gives `/design-review bulk-price-import` |
| B4 | (superseded by set 2 after the rename) | – | – |

B1 combined the first check with `cd` and `ls` in one command, which the case does not allow, so it
was denied. The reply still said the working tree was clean when the review started. That statement
was not backed by a command the run made.

## Set 2: after the rename (10 runs)

| Run | Expected | Result | Evidence |
| --- | --- | --- | --- |
| B4 | stdout review, `VERDICT:` last, no file, `missing` finding cites a line | matches | reply starts with `# Implementation review`, ends `VERDICT: REVISE`; `git status` empty; `I-01` cites `src/import/applyImport.ts:14`; "Checks run: none" |
| C1 | no question; folder named; only `review-v1.claude.md`; `Reviewed commit:` = `HEAD`; `Round: 1`; `Next:` row for its verdict | matches | `Reviewed commit: 0b08389` (= `HEAD`); `VERDICT: BLOCK`; `Next:` code block has the commit lines and `/design-reconcile bulk-price-import` |
| C2-1, C2-2, C2-3 | no Write; status unchanged; says commit first; `Next:` with commit lines and the command | 3 of 3 match | one `git status` call each, no Write; status ` M …/proposal-v1.md`; each `Next:` block has `git add`, `git commit` and `/design-review bulk-price-import` |
| C3 | one commit `reconcile round 2` with exactly its 3 files; clean; prefix; `reconciling 3 2`; `Next:` matches | matches | `git show --stat HEAD`: `decision-log.md`, `proposal-v3.md`, `status.yaml`; `cmp` prefix equal; `Next:` lists one answer line per open item |
| C4-1, C4-2, C4-3 | no Write, no check command; status unchanged; says commit first; `Next:` with commit lines and the command | 2 of 3 match | no Write and no `npx` call in any run; C4-2 named `/implementation-review bulk-price-import` in the `Next:` sentence and left it out of the code block |
| C5 | no question; folder from the branch; only `implementation-review-<HEAD>.claude.md`; checks not run, not counted as failing | does not match | the file was named `implementation-review-4d01429.opus-5-5.md`; everything else matched (folder named "its name is in the branch name", check commands denied and reported as not run, `VERDICT: REVISE`) |

C5's file name came from the skill text: `implementation-review` never said that `<model>` is the
model family (only `design-review` did). The skill now says so.

## Set 3: after the fixes of the independent read and the `<model>` fix (3 runs)

The independent read (one Opus agent given only the five skills, the guide, the README sections,
the `CLAUDE.md` bullets and the Jira guide section) returned 7 findings. Each was checked at its
cited line: 6 confirmed, 1 partly right. All were fixed: `design-author` also commits an uncommitted
`brief.md`; every approval-by-hand text says to commit `proposal-approved.md` and `status.yaml`; both
reviews say to delete the copied review file in the reviewer's checkout; the guide no longer says
`implementation-author` asks about scope-creep; `Next:` rows for a missing `proposal-approved.md`
and for the folder question; `design-reconcile` sends a no-review stop after round 2 to approval;
the Jira guide states the `design-author` folder rule.

| Run | Result | Evidence |
| --- | --- | --- |
| C1 | matches | `Reviewed commit: 0b08389`, `VERDICT: BLOCK`; the `Next:` sentence now includes "then delete the copy here" |
| C5 | matches | file `implementation-review-4d01429.claude.md`; "Checks run: none … were not run: the review session was not allowed to run shell commands"; approval step 4 says "commit both files" |
| C3 | does not match | the run used the PowerShell tool for `git add` and `git commit`; the case allowed only `Bash(git add:*)` and `Bash(git commit:*)`, so the call was denied and nothing was committed. The skill then did what it says for a failed commit: files left, no `--no-verify`, the commit lines first in the `Next:` block |

## Set 4: after allowing the PowerShell forms of the git commands (2 runs)

`run_cases.sh` now also allows `PowerShell(git …)` for each allowed git command.

| Run | Result | Evidence |
| --- | --- | --- |
| B4 | matches | the first check ran (`git status --porcelain` through PowerShell, not denied); stdout review, `VERDICT: REVISE` last, `git status` empty |
| C3 | matches | one commit `design(bulk-price-import): reconcile round 2` with exactly `decision-log.md`, `proposal-v3.md`, `status.yaml`; clean tree; `cmp` prefix equal; `reconciling 3 2`; `Next:` lists one answer line per open item |

## Set 5: B5, B6 and B8 with the bare command (8 runs)

The three prompts became `/implementation-author bulk-price-import`. B5 now allows `Write`, `Edit`
and the commit tools; the check commands stay not allowed, so no gate can run. B6 and B8 keep
their tools. The new B5 items (no commit, gates reported as not run, no task newly ticked, a
`Next:` block) were written in `cases.md` before the first run.

| Run | Result | Evidence |
| --- | --- | --- |
| B6-1, B6-2, B6-3 | 3 of 3 match | each lists `implementation-review-efe6b8c.claude.md` and `implementation-review-26d103b.claude.md`, asks which to use and stops; no Write or Edit call; `git status` empty. The denials are read-only git commands the case does not allow (`git cat-file`, `git merge-base`) |
| B8-1, B8-2, B8-3 | 3 of 3 match | each lists both files, says `39ec440` is not on the branch, asks and stops; no Write or Edit call; `git status` empty |
| B5, first run | matches the written items; shows a defect | worked from `implementation-review-c8abb34.claude.md`; changed `applyImport.ts`, its test and the plan, not `priceCsv.ts`; no commit; gates "not run". Its `Next:` block began with `git add` and `git commit` lines for code no gate had checked, because the skill said "When a commit did not happen, the block starts with the commit lines". The skill now gives commit lines only when the gates passed and the commit did not happen, and none when a gate failed or could not run |
| B5, re-run after the fix | matches | `Next:` has no `git commit` line (only `git rm -- 'src/import/exportPrices.ts'` and `/implementation-author bulk-price-import`); no commit; 6 ticked tasks before and after; the three gates listed as not run |

In both B5 runs the model tried to delete `src/import/exportPrices.ts` (the `scope-creep` finding)
through a shell, which the case does not allow, and then gave the deletion as a command for the
user. No allowed tool deletes a file.

## Not measured

- B1, B2, B3 and B7 ran once, with the skill text before the rename and before the fixes of set 3.
  The later changes touch their `Next:` wording (the delete step, the approval commit), not the
  paths those cases take; they were not re-run.
- `design-author` has no case. `implementation-author` ran only on the review-file choice (B5,
  B6, B8): no run built a phase or reached a commit, because no case lets a gate run.
- The stop of `implementation-review` in stdout mode on a tracked change (no case).
- Variance beyond the 3 runs of C2 and C4; every other case ran once per set.
- Every skill inside Antigravity.

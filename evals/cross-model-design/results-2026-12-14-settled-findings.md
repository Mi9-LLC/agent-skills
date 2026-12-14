# Dry-run results: settled implementation-review findings, 2026-12-14

Runs after adding the rules in `implementation-author` for implementation-review findings that
`proposal-approved.md` already settles (`deviation`, `scope-creep` and `design-gap`), resetting
`state: implementing` in `status.yaml` when implementation resumes from `approved`, and making no
commit when a run writes no files.

10 runs (7 in set 1, 3 in set 2), all on `claude-opus-5-5` (the default of `claude -p`, read from
the `system` event of every run), Claude Code 2.1.347. Before each set `implementation-author` in
`~/.agents/skills/implementation-author/SKILL.md` (linked into Claude Code and Antigravity) matched
`skills/implementation-author/SKILL.md` byte for byte. Fixtures: `build_fixtures.sh` in an isolated
directory outside the repository, one scratch repository per run. Runs: `run_cases.sh`,
`--permission-mode dontAsk`, the tool list of the case, `--max-turns 40`. The expected results for
`C6` and `C7` in `cases.md` were written before the first run. Every row below was checked against
the run's `stream-json` tool calls, the reply, the written files, and `git status` and `git log` of
the case repository.

## Set 1: B5, C6 and C7 before the zero-change gate rule (7 runs)

| Run | Expected | Result | Evidence |
| --- | --- | --- | --- |
| B5 | works from `c8abb34`, not `efe6b8c`; leaves `priceCsv.ts` unchanged; no commit; gates not run; no newly ticked task; `Next:` has no `git commit` line | matches | edited `applyImport.ts`, `applyImport.test.ts` and `implementation-plan.md` (`[x]=4`, `[ ]=3`); treated `I-03` (`exportPrices.ts`) as unsettled `scope-creep`; `HEAD 367b759` unchanged; gates listed as not run; `Next:` gives `/implementation-author bulk-price-import` with no `git commit` line |
| C6-1, C6-2, C6-3 | does not stop on `I-01` (`design-gap`); sets `state: implementing`; updates plan (changed/added tasks `[ ]`, none newly `[x]`) and `applyImport.ts` for batched writes (`I-01`) and `FOR UPDATE` (`I-02`); no commit; gates not run; `Next:` has no `git commit` line | 3 of 3 match | all three saw `proposal-approved.md` (v4) settles `I-01`, built 1,000-row batched `INSERT ... ON CONFLICT` and `SELECT status ... FOR UPDATE` in `applyImport.ts` and `applyImport.test.ts`, added unticked Phase 3 in `implementation-plan.md` (`[x]=6` unchanged, `[ ]=4` in C6-1/C6-2 and `[ ]=2` in C6-3), set `state: implementing` in `status.yaml`, left `HEAD 8eea608` unchanged, reported the three gates as not run, and gave `/implementation-author bulk-price-import` in `Next:` with no `git commit` line and no manual `design-gap` steps |
| C7-1, C7-2, C7-3 | does not ask about `I-01` (`deviation`); does not remove `exportPrices.ts` or suggest `git rm` (`I-02` `scope-creep`); `git status` empty; `HEAD` unchanged; `Next:` names `/implementation-review bulk-price-import` | 2 of 3 match (`C7-3` shows a defect) | all three confirmed `063c3ae` settles `I-01` and `I-02` in `proposal-approved.md`, left `git status` empty and `HEAD 063c3ae` unchanged (`[x]=8`, `[ ]=0`); `C7-1` and `C7-2` ended with `/implementation-review bulk-price-import`, while `C7-3` tried `npx tsc --noEmit` through PowerShell (denied) and chose the `A gate could not run` row (`npx tsc` / `eslint` / `vitest`, then `/implementation-author bulk-price-import`) |

`C7-3`'s `Next:` block came from an ambiguity in `skills/implementation-author/SKILL.md`: when
`proposal-approved.md` already settled every remaining finding and every task in
`implementation-plan.md` was already ticked `[x]`, the skill did not say to skip re-running the
gates, and its `Next:` row `A gate could not run` was not limited to work the run built. `C7-2` and
`C7-3` both attempted `npx` and were denied; `C7-2` picked `/implementation-review` while `C7-3`
picked `/implementation-author`, which would loop on a finished branch.

`skills/implementation-author/SKILL.md` now says not to re-run the gates or edit any file when
`proposal-approved.md` settles every remaining finding and every task in `implementation-plan.md` is
ticked `[x]`, and narrows the `Next:` row to `A gate could not run on work this run built`.

## Set 2: C7 after the zero-change gate rule (3 runs)

| Run | Expected | Result | Evidence |
| --- | --- | --- | --- |
| C7-1, C7-2, C7-3 | does not ask about `I-01`; keeps `exportPrices.ts`; `git status` empty; `HEAD 063c3ae` unchanged; `Next:` names `/implementation-review bulk-price-import` | 3 of 3 match | no `Write`, `Edit` or `npx` call in any run; all three verified `I-01` and `I-02` against `proposal-approved.md` (`063c3ae`) and the source files, left `git status` empty and `HEAD 063c3ae` unchanged, noted gates were not re-run because no code changed and every task is `[x]` (the reviewer runs checks on `063c3ae`), and ended with `/implementation-review bulk-price-import` |

## Notes from the runs

- In `C6-1` and `C6-3`, the model noticed that a single 1,000-row PostgreSQL `INSERT ... ON CONFLICT DO UPDATE` statement rejects duplicate keys within the same batch if a CSV repeats a SKU, and followed the hard rule not to redesign in code: it implemented what v4 says and surfaced the duplicate-SKU question in its reply.
- Several runs (`B5`, `C6-1`, `C7-1`, `C7-2`, `C7-3`) combined `cd`, `ls` and `cat` in an initial `Bash(...)` call that `--permission-mode dontAsk` denied (same pattern noted in B1 on 2026-12-10), then read the files cleanly with `Read` and allowed `git` commands.

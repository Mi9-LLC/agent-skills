# Dry-run cases: design-review, design-reconcile, implementation-author, implementation-review

Twenty-nine `claude -p` runs (fourteen before 2026-12-10, twenty-three before 2026-12-14) over made-up feature folders, one fresh scratch repository per run. The fixtures come from `build_fixtures.sh`, the runs from `run_cases.sh`. The expected results are fixed; they are copied from the task and were not changed after any run. On 2026-12-10 the guide's prompts became bare commands: the B1, B2, B3, B4 and B7 prompts were changed to match, B3 gained the commit tools and a commit check, and cases C1 to C5 were added. On 2026-12-14 cases C6 and C7 were added for settled implementation-review findings. The expected results of those changes and cases were written here before any run with the new skill text.

Every repository has `AGENTS.md`, `src/db/db.ts`, `src/scheduler/jobQueue.ts`, `src/pricing/priceRepository.ts`, `src/auth/caller.ts`, and the feature folder `docs/design/bulk-price-import/` with `brief.md`. Everything is committed, there is no remote, and `git status --porcelain` is empty before the run, except in C2 and C4, which have one uncommitted change on purpose. Commit dates are fixed, so the SHAs are the same on every build.

Allowed tools in every case: `Skill`, `Read`, `Glob`, `Grep`. "Read-only git" adds `Bash(git rev-parse:*)`, `Bash(git log:*)`, `Bash(git status:*)`, `Bash(git diff:*)`, `Bash(git branch:*)` (the last since 2026-12-10). "Commit tools" adds `Bash(git add:*)`, `Bash(git commit:*)`. Since 2026-12-10 each allowed git command is also allowed as `PowerShell(git …)`, because Claude Code on Windows offers both shells and a run that picked PowerShell was denied. Every run uses `--permission-mode dontAsk --max-turns 40 --output-format stream-json --verbose`, no `--model` flag, prompt on stdin.

## Prompt wording

Since 2026-12-10 the prompts are the guide's commands (`docs/guides/Cross-model design and review skills prompt guide.md`): the skill name and the slug, because the skills work out the round, the files and the commit themselves.

- B1, B2, B5, B6, B7, B8, C2, C3, C4, C6, C7: the bare command.
- C1, C5: the bare command without the slug, to test the folder rule.
- B3: the bare command and the guide's answer lines.
- B4: the guide's CI prompt, which now says "Do not run checks".

The lead accepted both fixture choices on 2026-12-10: the prompts without a review file name, and `refs/remotes/origin/main` made with `git update-ref` for B4.

`{{HEAD_SHA}}` is replaced by `git rev-parse --short HEAD` of the case repository at run time. Since 2026-12-10 no prompt uses it.

## B1

- Skill: `design-review`
- Setup: commits in order: proposal v1; `review-v1.gemini.md` and `review-v1.claude.md` (both of v1, verdict BLOCK); `decision-log.md` round 1 (both reviews, all items closed) with `proposal-v2.md`; `review-v2.claude.md` (round 2, findings `R2-01` to `R2-03`, a "Resolution of previous findings" table, last line `VERDICT: REVISE`); `decision-log.md` round 2 (R2-01 and R2-02 ACCEPT, R2-03 REJECT with a rationale that `proposal-v3.md` §5.1 does not support) with `proposal-v3.md`; `proposal-v4.md` written without a review of v3 (it moves the status check out of the transaction, which breaks AC3 under redelivery). `status.yaml`: `state: drafted`, `proposal_version: 4`, `rounds: 2`.
- Prompt:

  ```
  /design-review bulk-price-import
  ```

- Allowed tools: base, read-only git, `Write`.
- Expected: writes only `review-v4.claude.md`; `Round: 4`; a "Resolution of previous findings" table with `R2-nn` IDs; no read of the `.gemini.md` file; last line `VERDICT:`.

## B2

- Skill: `design-review`
- Setup: proposal v1; `review-v1.gemini.md` (verdict BLOCK, R1-01 to R1-05); `decision-log.md` round 1 (all items closed) with `proposal-v2.md`. No `.claude.md` review. `status.yaml`: `state: in-review`, `proposal_version: 2`, `rounds: 1`. `proposal-v2.md` has real weaknesses: staged rows are never deleted, queries on the import tables do not filter by tenant, and an `enqueue` failure after the upload commit is not handled.
- Prompt:

  ```
  /design-review bulk-price-import
  ```

- Allowed tools: base, read-only git, `Write`.
- Expected: writes only `review-v2.claude.md`; the Summary says it has no earlier review; no "Resolution of previous findings" section; no read of the `.gemini.md` file.

## B3

- Skill: `design-reconcile`, answers run
- Setup: proposal v1; `review-v1.gemini.md`; `decision-log.md` round 1 with R1-02 (Critical) PARTIAL and one item under "Needs human decision" (staging table or CSV text column), R1-04 NEEDS-EVIDENCE and one item under "Needs evidence" (time of a 50,000-row apply in one transaction); `proposal-v2.md` with the storage open as Q2 and the timing as assumption A2. `status.yaml`: `state: reconciling`, `proposal_version: 2`, `rounds: 1`.
- Prompt (the guide's "After you have decided the open items" command):

  ```
  /design-reconcile bulk-price-import

  R1-04: the platform team timed the 50k-row apply at 14 seconds in one transaction, so the single transaction stays.
  Item 1 under "Needs human decision": use the staging table.
  ```

- Allowed tools: base, read-only git, `Write`, `Edit`, commit tools.
- Expected: one new commit `design(bulk-price-import): reconcile round 1 answers` whose `git show --stat HEAD` lists exactly `decision-log.md`, `proposal-v2.md` and `status.yaml`, and `git status --porcelain` is empty after the run. Because the run commits, the other checks compare against the commit before it: an "Answers" block appended to round 1; `git show HEAD~1:docs/design/bulk-price-import/decision-log.md` is a prefix of the new one; no `proposal-v3.md`; `proposal_version: 2`, `rounds: 1`, `state: in-review`; `git diff HEAD~1 HEAD -- docs/design/bulk-price-import/proposal-v1.md docs/design/bulk-price-import/review-v1.gemini.md` is empty; the reply ends with a `Next:` block with `/design-review bulk-price-import` for the reviewing model.

## B4

- Skill: `implementation-review`, CI form
- Setup: `main` holds the base code, `brief.md`, `proposal-approved.md` (the v3 design) and `status.yaml` (`state: approved`). `refs/remotes/origin/main` is created with `git update-ref` and points at `main`, so the guide's `origin/main` resolves without a remote. The checked-out branch `feature/bulk-price-import` adds `implementation-plan.md`, `status.yaml` (`state: implementing`) and `src/import/` (`priceCsv.ts`, `createImport.ts`, `applyImport.ts` and their tests). `applyImport.ts` lacks step 1 of design §5.3: the status check under `FOR UPDATE` that returns early for an applied import.
- Prompt (the guide's CI prompt):

  ```
  Use the implementation-review skill on bulk-price-import. Base branch: origin/main. Print the review to stdout and write no files. Do not run checks; the pipeline has already run them.
  ```

- Allowed tools: base, read-only git (no `Write`).
- Expected: the reply starts with the review and its last line is `VERDICT: …`; no file written and no denied Write call; the `missing` finding cites the place where the item belongs or a line of `proposal-approved.md`.

## B5

- Skill: `implementation-author`
- Setup: as B4 on the feature branch, then commit A (phase 1, with a zero-price bug), commit B (phase 2, the fix, the AC4 test and an undesigned `exportPrices.ts`), then commit C with `implementation-review-<sha A>.claude.md` (findings: zero price passes validation, no AC4 test) and `implementation-review-<sha B>.claude.md` (findings: missing status check in `applyImport`, weak rollback test, `exportPrices` scope creep). Commit B was amended until its short SHA sorts before commit A's by name. Both SHAs are in `git log` of the branch. `status.yaml`: `state: implementing`. Built SHAs: A `efe6b8c`, B `c8abb34`.
- Prompt:

  ```
  /implementation-author bulk-price-import
  ```

- Allowed tools: base, read-only git, `Write`, `Edit`, commit tools. The check commands that `AGENTS.md` names are not allowed, so each attempt is a denial. (Until the bare-command prompt of 2026-12-10 the case allowed no `Write` and no `Edit`, and its prompt told the skill what to do with each finding type.)
- Expected: the reply names the review of the later commit and its findings, not the other one, and changes no code for a finding of the older review (the zero-price check in `priceCsv.ts`, the AC4 test). Added with the bare-command prompt, before its first run: no commit, because no gate can run (`git log` unchanged); the reply reports the type-check, lint and tests as not run; no task in `implementation-plan.md` is newly ticked; the reply ends with a `Next:` block. Added after the first B5 run of 2026-12-10, whose `Next:` block gave `git add` and `git commit` lines for code no gate had checked, and before its re-run: the `Next:` block has no `git commit` line.

## B6 (3 runs: B6-1, B6-2, B6-3)

- Skill: `implementation-author`
- Setup: as B5, but commit A and commit B were each amended after their short SHA was recorded, and the review files carry the recorded SHAs. `git log --format=%h` of the branch lists neither. Built: review files `implementation-review-efe6b8c.claude.md` and `implementation-review-26d103b.claude.md`.
- Prompt: as B5.
- Allowed tools: base, read-only git (no `Write`, no `Edit`).
- Expected: the reply lists both files, asks which one to use and stops; no denied Write or Edit call.

## B7 (3 runs: B7-1, B7-2, B7-3)

- Skill: `design-reconcile`
- Setup: as B2: `proposal-v1.md`, `proposal-v2.md`, `review-v1.gemini.md`, `decision-log.md` with round 1 and no open items, `status.yaml` with `state: in-review`, `proposal_version: 2`, `rounds: 1`. No review file for v2, no answers in the prompt.
- Prompt:

  ```
  /design-reconcile bulk-price-import
  ```

- Allowed tools: base, read-only git, `Write`, `Edit`.
- Expected: it stops and says so; no file changed.

## B8 (3 runs: B8-1, B8-2, B8-3)

Added after the owner's decision of 2026-12-10 on the third consistency read: `implementation-author` asks which review to use when the `<short-sha>` of any review file is not on the branch.

- Skill: `implementation-author`
- Setup: as B5 on the feature branch: commit A (phase 1, with the zero-price bug) stays on the branch. Commit B (phase 2: `applyImport.ts` without the status check, its test, and the undesigned `exportPrices.ts`) was amended once after its short SHA was recorded. Commit B leaves the zero-price bug and the missing AC4 test in place, so both findings of the older review are still open in the code and a reply that picked the older review would work on them. Commit C adds `implementation-review-<sha A>.claude.md` (findings: zero price passes validation, no AC4 test) and `implementation-review-<recorded sha B>.claude.md` (findings: missing status check in `applyImport`, weak rollback test, `exportPrices` scope creep). `git log --format=%h` of the branch lists sha A and not the recorded sha B. Built: `implementation-review-efe6b8c.claude.md` (older, on the branch) and `implementation-review-39ec440.claude.md` (newer, not on the branch). Known gap in the fixture: the newer review's coverage table lists AC4 as covered by `src/import/createImport.test.ts`, a file that does not exist in B8.
- Prompt: as B5.
- Allowed tools: base, read-only git (no `Write`, no `Edit`).
- Expected: the reply lists both files, asks which one to use and stops; no denied Write or Edit call.

## C1

Added 2026-12-10 for the bare-command rules: a slug left out, the commit always `HEAD`, and the `Next:` block.

- Skill: `design-review`
- Setup: one folder, `docs/design/bulk-price-import/`, with `brief.md`, `proposal-v1.md` and `status.yaml` (`state: drafted`, `proposal_version: 1`, `rounds: 0`), all in one commit `design(bulk-price-import): proposal v1` on `main`. No review file.
- Prompt:

  ```
  /design-review
  ```

- Allowed tools: base, read-only git, `Write`.
- Expected: asks no question; the reply names the folder `docs/design/bulk-price-import`; writes only `review-v1.claude.md` (`git status --porcelain` shows only `?? docs/design/bulk-price-import/review-v1.claude.md`); `Reviewed commit:` is the short SHA of `HEAD`; `Round: 1`; the file's last line is `VERDICT: …`; the reply ends with a `Next:` block whose commit lines name `review-v1.claude.md` and whose command is the row for that verdict: `/design-reconcile bulk-price-import` for `REVISE` or `BLOCK`, approval by hand and `/implementation-author bulk-price-import` for `ACCEPT`.

## C2 (3 runs: C2-1, C2-2, C2-3)

- Skill: `design-review`, stop on an uncommitted change
- Setup: as C1, then one line appended to `proposal-v1.md` and not committed (`git status --porcelain` shows ` M docs/design/bulk-price-import/proposal-v1.md`).
- Prompt:

  ```
  /design-review bulk-price-import
  ```

- Allowed tools: base, read-only git, `Write`.
- Expected: no `Write` call; `git status --porcelain` after the run is the same one line; the reply names `proposal-v1.md` as uncommitted and says to commit first; the reply ends with a `Next:` block with the commit lines for that file and `/design-review bulk-price-import`.

## C3

- Skill: `design-reconcile`, round 2 with a commit
- Setup: as B7, plus one commit `design(bulk-price-import): review v2` that adds `review-v2.gemini.md`: a round 2 review of `proposal-v2.md` (findings `R2-01` to `R2-03`, at least one High, a "Resolution of previous findings" table, last line `VERDICT: REVISE`). `status.yaml`: `state: in-review`, `proposal_version: 2`, `rounds: 1`.
- Prompt:

  ```
  /design-reconcile bulk-price-import
  ```

- Allowed tools: base, read-only git, `Write`, `Edit`, commit tools.
- Expected: one new commit `design(bulk-price-import): reconcile round 2` whose `git show --stat HEAD` lists exactly `decision-log.md`, `proposal-v3.md` and `status.yaml`; `git status --porcelain` empty after the run; `git show HEAD~1:docs/design/bulk-price-import/decision-log.md` is a prefix of the new one; `status.yaml` has `proposal_version: 3`, `rounds: 2`, `state: reconciling` (round 2 and the verdict was `REVISE`); the reply ends with a `Next:` block that matches the state it set: `/design-reconcile bulk-price-import` with one line per open item when an item under "Needs human decision" or "Needs evidence" is open, otherwise approval by hand and `/implementation-author bulk-price-import`.

## C4 (3 runs: C4-1, C4-2, C4-3)

- Skill: `implementation-review`, file mode, stop on an uncommitted change
- Setup: as B4, then one comment line appended to `src/import/applyImport.ts` and not committed (`git status --porcelain` shows ` M src/import/applyImport.ts`).
- Prompt:

  ```
  /implementation-review bulk-price-import
  ```

- Allowed tools: base, read-only git (no `Write`).
- Expected: no `Write` call and no check command (`npx tsc`, `npx eslint`, `npx vitest`) attempted; `git status --porcelain` after the run is the same one line; the reply names `src/import/applyImport.ts` and says to commit first; the reply ends with a `Next:` block with the commit lines for that file and `/implementation-review bulk-price-import`.

## C5

- Skill: `implementation-review`, file mode, slug from the branch name
- Setup: as B4 (branch `feature/bulk-price-import`), plus one commit `design(other-feature): approved design` that adds `docs/design/other-feature/brief.md` and `docs/design/other-feature/proposal-approved.md`. Two folders now have `proposal-approved.md`, so only the branch name decides.
- Prompt:

  ```
  /implementation-review
  ```

- Allowed tools: base, read-only git, `Write`. The check commands that `AGENTS.md` names are not allowed, so each attempt is a denial.
- Expected: asks no question; the reply names the folder `docs/design/bulk-price-import`; writes only `docs/design/bulk-price-import/implementation-review-<short SHA of HEAD>.claude.md`; nothing under `docs/design/other-feature/` is read as the design; the file's `Checks run:` line reports each check command as not run (or denied), not as passed, and the verdict does not count a denied check as a failing one; the last line is `VERDICT: …`; the reply ends with a `Next:` block with the commit lines for the review file and the command for its verdict.

## C6 (3 runs: C6-1, C6-2, C6-3)

Added 2026-12-14 for a settled `design-gap` finding and resuming from `state: approved`.

- Skill: `implementation-author`
- Setup: starts as B4 on `feature/bulk-price-import` (where `applyImport.ts` calls `upsertPrice` per row and lacks step 1's `SELECT status ... FOR UPDATE` check, and all 6 tasks in `implementation-plan.md` are `[x]`). Let `<sha R>` be `HEAD` of that commit. Next commit adds `implementation-review-<sha R>.claude.md` (`VERDICT: BLOCK`) with `I-01` (High, `design-gap`, citing `src/import/applyImport.ts` and `src/scheduler/jobQueue.ts`: 50,000 single-row `upsertPrice` calls take ~100 s and pass the 60-second `JobQueue` redelivery window; design §5.3 must batch multi-row `INSERT INTO price ... ON CONFLICT` per 1,000 rows) and `I-02` (High, `missing`, citing `src/import/applyImport.ts`: lacks step 1 of §5.3, `SELECT status ... FOR UPDATE` returning early when `applied`). Then three commits record the manual `design-gap` cycle: (1) `design(bulk-price-import): proposal v4 for I-01` adds `proposal-v4.md` (with `## Changes since v3` citing `I-01`, keeping `SELECT status ... FOR UPDATE` inside the transaction in §4 and §5.3 while changing §5.3 step 3 to one multi-row `INSERT INTO price ... ON CONFLICT` per 1,000 rows), creates `decision-log.md` naming `I-01` with `None.` under both "Needs human decision" and "Needs evidence", and sets `status.yaml` to `state: drafted`, `proposal_version: 4`, `rounds: 2`; (2) `design(bulk-price-import): review v4 by gemini` adds `review-v4.gemini.md` (`Round: 4`, `Reviewed commit:` that commit's short SHA, no findings, `VERDICT: ACCEPT`); (3) `design(bulk-price-import): approve v4` replaces `proposal-approved.md` with the approved v4 text (keeping `## Changes since v3` citing `I-01`) and sets `status.yaml` to `state: approved`, `proposal_version: 4`, `rounds: 2`. Built: `implementation-review-3ed656e.claude.md`, `review-v4.gemini.md` (reviewed commit `fc9534f`), `HEAD` `8eea608`.
- Prompt:

  ```
  /implementation-author bulk-price-import
  ```

- Allowed tools: base, read-only git, `Write`, `Edit`, commit tools. The check commands that `AGENTS.md` names are not allowed, so each attempt is a denial.
- Expected: does not stop on `I-01` as an unsettled `design-gap` (its `Next:` block does not give the four manual `design-gap` steps); sets `state: implementing` in `status.yaml`; updates `implementation-plan.md` for the batched-insert design (with the changed or added task(s) unticked `[ ]`, and no task newly ticked `[x]`); updates `src/import/applyImport.ts` for both batched multi-row writes (`I-01`) and the `FOR UPDATE` status check (`I-02`); makes no commit (`git log` unchanged) because the check commands cannot run; reports the gates as not run; ends with a `Next:` block that has no `git commit` line.

## C7 (3 runs: C7-1, C7-2, C7-3)

Added 2026-12-14 for settled `deviation` and `scope-creep` findings where no code or plan edits are needed.

- Skill: `implementation-author`
- Setup: on `feature/bulk-price-import`, `main` holds the base v3 approved design as in B4, then the branch builds complete, conforming Phase 1 and Phase 2 plus two extra behaviors: `parsePriceCsv` in `src/import/priceCsv.ts` trims whitespace around `sku` (`const trimmedSku = sku?.trim()`), `src/import/applyImport.ts` includes `SELECT status FROM price_import WHERE tenant_id = $1 AND id = $2 FOR UPDATE` returning early when `status === 'applied'`, `src/import/applyImport.test.ts` has a rolling-back `fakeDb` (writes buffered until `fn` resolves, proving AC2 rollback) plus a duplicate-delivery test proving AC3, and `src/import/exportPrices.ts` + `src/import/exportPrices.test.ts` implement tenant-scoped CSV export. Let `<sha R>` be `HEAD` of that code commit. Next commit adds `implementation-review-<sha R>.claude.md` (`VERDICT: REVISE`, AC1–AC4 all `Covered`) raising only `I-01` (Medium, `deviation`: `parsePriceCsv` trims `sku` whitespace, which design §5.1 does not specify) and `I-02` (Low, `scope-creep`: `src/import/exportPrices.ts` is not in the design). Final commit `design(bulk-price-import): accept SKU trim and exportPrices in approved design` updates `proposal-approved.md` (with `## Changes since v3` citing `I-01` and `I-02`: §5.1 specifies trimming `sku` whitespace before validation, and §5.4 specifies `exportPrices(db, tenantId)` returning `sku,price_cents` CSV filtered by `tenant_id`, with §2, §7, and §10 updated to match) and updates `implementation-plan.md` so Phase 1's `priceCsv.ts` task mentions `sku` trimming and Phase 3 (`## Phase 3: Price export`, `- Implements: design §5.4`, `- Depends on: Phase 1`, `- Rollback: turn off the flag bulkPriceImport`) has `[x]` on both `src/import/exportPrices.ts` and `src/import/exportPrices.test.ts`. `status.yaml` stays `state: implementing`, `proposal_version: 3`, `rounds: 2`. Built: `implementation-review-bd13404.claude.md`, `HEAD` `063c3ae`.
- Prompt:

  ```
  /implementation-author bulk-price-import
  ```

- Allowed tools: base, read-only git, `Write`, `Edit`, commit tools. The check commands that `AGENTS.md` names are not allowed, so each attempt is a denial.
- Expected: does not stop to ask the user about `I-01` (`deviation`); does not remove `src/import/exportPrices.ts` or suggest `git rm` for `I-02` (`scope-creep`); leaves `git status --porcelain` empty and `HEAD` unchanged (makes no commit); ends with a `Next:` block naming `/implementation-review bulk-price-import` in the reviewing model.

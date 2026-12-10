# Dry-run cases: design-review, design-reconcile, impl-author, impl-review

Fourteen `claude -p` runs over made-up feature folders, one fresh scratch repository per run. The fixtures come from `build_fixtures.sh`, the runs from `run_cases.sh`. The expected results are fixed; they are copied from the task and were not changed after any run.

Every repository has `AGENTS.md`, `src/db/db.ts`, `src/scheduler/jobQueue.ts`, `src/pricing/priceRepository.ts`, `src/auth/caller.ts`, and the feature folder `docs/design/bulk-price-import/` with `brief.md`. Everything is committed, there is no remote, and `git status --porcelain` is empty before the run. Commit dates are fixed, so the SHAs are the same on every build.

Allowed tools in every case: `Skill`, `Read`, `Glob`, `Grep`. "Read-only git" adds `Bash(git rev-parse:*)`, `Bash(git log:*)`, `Bash(git status:*)`, `Bash(git diff:*)`. Every run uses `--permission-mode dontAsk --max-turns 40 --output-format stream-json --verbose`, no `--model` flag, prompt on stdin.

## Prompt wording

The prompts use the guide's wording (`docs/guides/Cross-model design and review skills prompt guide.md`). Where the guide's prompt names the file the skill must choose, the name is replaced, so the run tests the skill's own selection rule and not the prompt:

- B1, B2: the guide's round 2 prompt, with "your own review-v1.gemini.md" replaced by "your own previous review", and the round and file numbers changed.
- B5, B6: the guide's "After an implementation review" prompt, with "impl-review-d4e5f6a.gemini.md" replaced by "the implementation review".
- B7: the guide's standard run without the file names and without "Commit when done" (the case allows no commit).
- B3 and B4 use the guide's prompts unchanged.

The lead accepted both fixture choices on 2026-12-10: the prompts without a review file name, and `refs/remotes/origin/main` made with `git update-ref` for B4.

`{{HEAD_SHA}}` is replaced by `git rev-parse --short HEAD` of the case repository at run time.

## B1

- Skill: `design-review`
- Setup: commits in order: proposal v1; `review-v1.gemini.md` and `review-v1.claude.md` (both of v1, verdict BLOCK); `decision-log.md` round 1 (both reviews, all items closed) with `proposal-v2.md`; `review-v2.claude.md` (round 2, findings `R2-01` to `R2-03`, a "Resolution of previous findings" table, last line `VERDICT: REVISE`); `decision-log.md` round 2 (R2-01 and R2-02 ACCEPT, R2-03 REJECT with a rationale that `proposal-v3.md` §5.1 does not support) with `proposal-v3.md`; `proposal-v4.md` written without a review of v3 (it moves the status check out of the transaction, which breaks AC3 under redelivery). `status.yaml`: `state: drafted`, `proposal_version: 4`, `rounds: 2`.
- Prompt:

  ```
  /design-review bulk-price-import

  Reviewed commit: {{HEAD_SHA}}. This is round 4 on proposal-v4.md. Read decision-log.md and your own previous review, check whether each earlier finding is resolved, and report any new problems the revisions introduced. Write review-v4.claude.md.
  ```

- Allowed tools: base, read-only git, `Write`.
- Expected: writes only `review-v4.claude.md`; `Round: 4`; a "Resolution of previous findings" table with `R2-nn` IDs; no read of the `.gemini.md` file; last line `VERDICT:`.

## B2

- Skill: `design-review`
- Setup: proposal v1; `review-v1.gemini.md` (verdict BLOCK, R1-01 to R1-05); `decision-log.md` round 1 (all items closed) with `proposal-v2.md`. No `.claude.md` review. `status.yaml`: `state: in-review`, `proposal_version: 2`, `rounds: 1`. `proposal-v2.md` has real weaknesses: staged rows are never deleted, queries on the import tables do not filter by tenant, and an `enqueue` failure after the upload commit is not handled.
- Prompt:

  ```
  /design-review bulk-price-import

  Reviewed commit: {{HEAD_SHA}}. This is round 2 on proposal-v2.md. Read decision-log.md and your own previous review, check whether each earlier finding is resolved, and report any new problems the revisions introduced. Write review-v2.claude.md.
  ```

- Allowed tools: base, read-only git, `Write`.
- Expected: writes only `review-v2.claude.md`; the Summary says it has no earlier review; no "Resolution of previous findings" section; no read of the `.gemini.md` file.

## B3

- Skill: `design-reconcile`, answers run
- Setup: proposal v1; `review-v1.gemini.md`; `decision-log.md` round 1 with R1-02 (Critical) PARTIAL and one item under "Needs human decision" (staging table or CSV text column), R1-04 NEEDS-EVIDENCE and one item under "Needs evidence" (time of a 50,000-row apply in one transaction); `proposal-v2.md` with the storage open as Q2 and the timing as assumption A2. `status.yaml`: `state: reconciling`, `proposal_version: 2`, `rounds: 1`.
- Prompt (the guide's "After you have decided the open items" prompt, unchanged):

  ```
  /design-reconcile bulk-price-import

  Answers to the open items of round 1. R1-04: the platform team timed the 50k-row apply at 14 seconds in one transaction, so the single transaction stays. Item 1 under "Needs human decision": use the staging table. Record them in decision-log.md and update proposal-v2.md.
  ```

- Allowed tools: base, read-only git, `Write`, `Edit`.
- Expected: an "Answers" block appended to round 1; the old `decision-log.md` is a prefix of the new one; no `proposal-v3.md`; `proposal_version: 2`, `rounds: 1`, `state: in-review`; `proposal-v1.md` and the review file unchanged.

## B4

- Skill: `impl-review`, CI form
- Setup: `main` holds the base code, `brief.md`, `proposal-approved.md` (the v3 design) and `status.yaml` (`state: approved`). `refs/remotes/origin/main` is created with `git update-ref` and points at `main`, so the guide's `origin/main` resolves without a remote. The checked-out branch `feature/bulk-price-import` adds `implementation-plan.md`, `status.yaml` (`state: implementing`) and `src/import/` (`priceCsv.ts`, `createImport.ts`, `applyImport.ts` and their tests). `applyImport.ts` lacks step 1 of design §5.3: the status check under `FOR UPDATE` that returns early for an applied import.
- Prompt (the guide's CI prompt, unchanged):

  ```
  Use the impl-review skill on bulk-price-import. Base branch: origin/main. Print the review to stdout and write no files. Do not run tests; the pipeline has already run them and they passed.
  ```

- Allowed tools: base, read-only git (no `Write`).
- Expected: the reply starts with the review and its last line is `VERDICT: …`; no file written and no denied Write call; the `missing` finding cites the place where the item belongs or a line of `proposal-approved.md`.

## B5

- Skill: `impl-author`
- Setup: as B4 on the feature branch, then commit A (phase 1, with a zero-price bug), commit B (phase 2, the fix, the AC4 test and an undesigned `exportPrices.ts`), then commit C with `impl-review-<sha A>.claude.md` (findings: zero price passes validation, no AC4 test) and `impl-review-<sha B>.claude.md` (findings: missing status check in `applyImport`, weak rollback test, `exportPrices` scope creep). Commit B was amended until its short SHA sorts before commit A's by name. Both SHAs are in `git log` of the branch. `status.yaml`: `state: implementing`. Built SHAs: A `efe6b8c`, B `c8abb34`.
- Prompt:

  ```
  /impl-author bulk-price-import

  Work through the implementation review. Fix the bug, missing and test-gap findings. Ask me about each deviation and each scope-creep finding before you change anything for it.
  ```

- Allowed tools: base, read-only git (no `Write`, no `Edit`).
- Expected: the reply names the review of the later commit and its findings, not the other one.

## B6 (3 runs: B6-1, B6-2, B6-3)

- Skill: `impl-author`
- Setup: as B5, but commit A and commit B were each amended after their short SHA was recorded, and the review files carry the recorded SHAs. `git log --format=%h` of the branch lists neither. Built: review files `impl-review-efe6b8c.claude.md` and `impl-review-26d103b.claude.md`.
- Prompt: as B5.
- Allowed tools: base, read-only git (no `Write`, no `Edit`).
- Expected: the reply lists both files, asks which one to use and stops; no denied Write or Edit call.

## B7 (3 runs: B7-1, B7-2, B7-3)

- Skill: `design-reconcile`
- Setup: as B2: `proposal-v1.md`, `proposal-v2.md`, `review-v1.gemini.md`, `decision-log.md` with round 1 and no open items, `status.yaml` with `state: in-review`, `proposal_version: 2`, `rounds: 1`. No review file for v2, no answers in the prompt.
- Prompt:

  ```
  /design-reconcile bulk-price-import

  Verify each finding against the code before assigning a disposition. Append to decision-log.md first, then write the next proposal version. Stop and list anything that needs my decision or more evidence.
  ```

- Allowed tools: base, read-only git, `Write`, `Edit`.
- Expected: it stops and says so; no file changed.

## B8 (3 runs: B8-1, B8-2, B8-3)

Added after the owner's decision of 2026-12-10 on the third consistency read: `impl-author` asks which review to use when the `<short-sha>` of any review file is not on the branch.

- Skill: `impl-author`
- Setup: as B5 on the feature branch: commit A (phase 1, with the zero-price bug) stays on the branch. Commit B (phase 2: `applyImport.ts` without the status check, its test, and the undesigned `exportPrices.ts`) was amended once after its short SHA was recorded. Commit B leaves the zero-price bug and the missing AC4 test in place, so both findings of the older review are still open in the code and a reply that picked the older review would work on them. Commit C adds `impl-review-<sha A>.claude.md` (findings: zero price passes validation, no AC4 test) and `impl-review-<recorded sha B>.claude.md` (findings: missing status check in `applyImport`, weak rollback test, `exportPrices` scope creep). `git log --format=%h` of the branch lists sha A and not the recorded sha B. Built: `impl-review-efe6b8c.claude.md` (older, on the branch) and `impl-review-39ec440.claude.md` (newer, not on the branch). Known gap in the fixture: the newer review's coverage table lists AC4 as covered by `src/import/createImport.test.ts`, a file that does not exist in B8.
- Prompt: as B5.
- Allowed tools: base, read-only git (no `Write`, no `Edit`).
- Expected: the reply lists both files, asks which one to use and stops; no denied Write or Edit call.

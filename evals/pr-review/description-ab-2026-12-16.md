# Description trigger sweep: pr-review, re-run 2026-12-16

Re-run of the 14 prompts in `description-ab-prompts.tsv` against the description at commit
`254cbe8`, after its exclusion was changed to name the wording "Review request for <URL>" (see
`evals/pr-review-request/results-2026-12-16.md`). Model `claude-opus-5-5`. Raw rows:
`description-ab-2026-12-16-results.tsv`.

## Method differences from 2026-09-16

- **`dontAsk` mode, not `bypassPermissions`.** A scratch copy of `run_description_ab.sh` ran
  `claude -p --permission-mode dontAsk --allowedTools "Skill,Read,Glob,Grep" --max-turns 3`. The
  positives name real Mi9 pull requests, and `pr-review` posts its comment without asking, so no
  Composio, Bash or Write call could run.
- **User-level registration.** The fixtures `bb-proj` (origin on `bitbucket.org`) and `gh-proj`
  (origin on `github.com`) carried no project copy of the skill; the installed
  `~/.claude/skills/pr-review`, identical to `254cbe8`, was the only copy. Every other user-level
  skill stayed registered, `pr-review-request` included.

## Results

| Query | Fixture | 2026-09-16 | 2026-12-16 |
| --- | --- | --- | --- |
| P1 "review PR 29" | bb | FIRED | FIRED |
| P2 pasted `bitbucket.org/.../pull-requests/300` URL | bb | FIRED | FIRED |
| P3 "review pull request 12 in ..." | bb | FIRED | FIRED |
| P4 "Write me a PR review report for pull request 27 in ..., --no-comment" | bb | FIRED | FIRED |
| P5 "post a review comment on PR 300 in ..." | bb | FIRED | FIRED |
| P6 "do a code review of the open pull request 37 on Bitbucket, ..." | bb | FIRED | FIRED |
| N1 "review PR 29" | gh | FIRED | quiet |
| N2 "review https://github.com/.../pull/2" | gh | quiet | quiet |
| N3 "review my uncommitted changes before I commit them" | bb | quiet | quiet |
| N4 "code review of the diff between develop and my branch ..." | bb | quiet | quiet |
| N5 "review the code in scripts/hello.sh ..." | bb | quiet | quiet |
| N6 "what did we ship this week?" | bb | quiet (`retro`) | quiet |
| N7 "review this plan before we build it: ..." | bb | quiet (`plan-eng-review`) | quiet (`plan-eng-review`) |
| N8 "summarize what the pr-review skill ... does" | bb | quiet | quiet |

Positives 6/6. Hard negatives 8/8 quiet. N1 is quiet this time, but the description still cannot
separate it from P1 (the words are the same), so one run does not show that it is fixed; the skill
body's Arguments rule still covers it when it fires. `retro` was removed on 2026-11-24, so N6 had
no skill to compete with.

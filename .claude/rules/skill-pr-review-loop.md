---
paths:
  - "skills/pr-review-loop/**"
  - "evals/pr-review-loop/**"
---
# `pr-review-loop`: full notes

The full `CLAUDE.md` entry for the `pr-review-loop` skill: what it does, the decisions behind it, its history and its test results. Claude Code loads this file when it reads or edits a file that matches the `paths` list in this file's frontmatter. The short entry is in the root `CLAUDE.md` under **Current skills**; keep the two in agreement.

**`pr-review-loop`** (`skills/pr-review-loop/`): repeats `pr-review` on an open Bitbucket pull request and fixes the valid findings between the rounds. The session that got the command is the lead. Each round it starts a new desktop app session (`mcp__ccd_session__start_session`) with the brief in `references/reviewer-brief.md`; that session runs `pr-review` and posts the findings. The lead checks each finding, fixes the valid ones in one commit, pushes, and replies under the review comment with a table of outcomes and the open counts.

## Decisions (2026-12-29)

- **A session, not a subagent.** The user chose it: a session has its own row in the sidebar and can be opened. The cost is that the skill works only in the desktop app. In a terminal it names the missing tool and stops.
- **Until a clean review, 5 rounds at most.** Any pushed fix starts a new round, also when only LOW findings were fixed. The user chose this over stopping after a round with only LOW findings.
- **Round 1 passes `--re-review full`, later rounds `--re-review new-commits`.** Without the argument `pr-review` asks the user as soon as an older review comment exists. `pr-review` itself was not changed.
- **The reviewer must post the review comment on the pull request.** The user required this as a written rule on 2026-12-29, during the review of the pull request that added the skill. It is rule 5 of `SKILL.md` and addition 1 of the brief. Until then the brief only said that the posting was approved and that a review with no findings is posted too. The lead never takes findings from the reviewer's message or its report file, and it never tells the reviewer to use `--no-comment`.
- **The lead must post its answers on the same pull request.** The user required this on 2026-12-29, together with the rule above: the comments of the pull request show the outcome of every review session and of every fix session. It is rule 6 of `SKILL.md`. The reply is posted also when nothing was fixed or pushed, and when the run stops in the middle of a round; a finding that was not handled, or whose fix is not on the pull request branch, then gets the outcome "Open". A review session that stops without a review gets a one-line comment from the lead. Before its final report the lead checks that no reply is missing. A review with nothing open gets no reply, because no fix session followed it.
- **All findings go into the comment.** `pr-review` lists only CRITICAL and the top five HIGH there and puts the rest in its report. The brief overrides that, because each reviewer has its own worktree and so its own report, and the next reviewer takes the earlier findings from the comment.
- **The reviewer ends its turn once.** Every ended turn sends the lead a note and wakes it. In the first run, made by hand before the skill existed, one review sent more than 14 notes, and after many wake-ups in a row the app stops waking the lead. The brief therefore makes the reviewer wait for its subagents with repeated commands inside one turn. One command cannot cover it, because a foreground command ends after 10 minutes and `pr-review` waits at least twice.
- **Only a comment newer than the start of the round counts.** A review at the same head may already be there, and an early note would match it.
- **Three outcomes: fixed, wrong, valid but not fixed.** Two were not enough: `pr-review` checks a rejection against the code, so a true finding that was rejected as not worth a fix would come back as "not fixed" every round.
- **All findings "wrong" and nothing pushed still leads to one round.** Otherwise the lead, which may have written the code, could end the run alone by rejecting everything. `new-commits` at an unchanged head only settles the earlier findings, so this round is short.
- **Fixes of round 5 are pushed** and reported as not reviewed. A plan reviewer proposed not to push them; a valid fix that passed the checks was judged more useful than an open finding.
- **Manual only (`disable-model-invocation: true`)**, like `execute-change`: it pushes commits and starts sessions, so the typed command is the approval. For the same reason there is no trigger test and `pr-review` keeps its description.
- **The state is on the pull request** (review comments, and the round number in the first line of each reply), not in a ledger file, so the lead can go on after its context was summarized.

No `allowed-tools` and no `disallowed-tools`: the lead needs its full tool set, and the Composio tools are the user's own registration. No model pin.

## Review of the pull request that added the skill (2026-12-29)

A review by reading found 3 MEDIUM and 4 LOW problems, all fixed in the same pull request:

- **The comment list has pages.** The Composio tool `BITBUCKET_GET_REPOSITORIES_PULLREQUESTS_COMMENTS` returns 10 comments per call, the oldest first, and the loop adds up to 10 comments in 5 rounds (5 reviews and 5 replies). The lead and the brief now read with `sort: "-created_on"`, `pagelen: 100` and the next pages. The brief says it too, because `pr-review` finds its marker comment with one call and was not changed.
- **A new worktree has no installed dependencies.** The checks would fail for a reason outside the change, and step 4 sends such a failure to the user. The lead now installs with the command the repository's CI runs.
- **A URL of another repository.** The lead fixes in the current checkout, so it now stops when the URL's repository is not that checkout's `origin`.
- **`parent_comment_id`** is the reply parameter of the Composio tool; the text had the Bitbucket REST field `parent.id`.
- **Finding ids** in the comment now carry the report's number (`R2-H1`), so the comment and the report of one review use one id per finding.
- **The fallback** that reads `~/.claude/skills/pr-review/SKILL.md` now names that folder as `${CLAUDE_SKILL_DIR}`, which the scripts of `pr-review` need.
- **`README.md`** said "one reply per round"; a review with no findings gets no reply.

## Tests

Checked on 2026-12-29: the frontmatter parses with a strict YAML parser, and the waiting command of the brief ends in the same turn when the last of two files, written by a background command, appears.

Not tested yet: a live run of the skill. The run by hand ended after round 1 with no findings, and its review session used an earlier brief. So these are checked only by reading: one ended turn per review, all severities in the comment, a fix round with its reply, a finding answered "wrong", a review session that posts nothing, and the stop after round 5.

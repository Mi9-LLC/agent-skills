---
name: pr-review-loop
description: >-
  Review and fix an open Bitbucket pull request in rounds. Each round starts a new Claude Code
  session that runs pr-review and posts every finding on the pull request; this session checks each
  finding, fixes the valid ones, pushes, replies with the outcomes and archives the review session. Stops when a review has nothing open, after 5 rounds at most. Never
  merges, approves or force-pushes. Use it when the user asks for the review AND the fixes: "review
  and fix PR 29", "review PR 29 and fix the findings", "keep reviewing and fixing until PR 29 is
  clean", "run the review loop on <URL>". Do NOT use it when no fixes are asked for, because it
  pushes commits: "review PR 29" or a pasted pull request URL is pr-review, and the message that asks
  colleagues for a review is pr-review-request. Do NOT start it unasked after opening a pull request,
  and not for GitHub. Needs the Claude Code desktop app and the Composio MCP tools for Bitbucket.
argument-hint: "<pull request URL | number>"
---

# Review and fix a pull request in rounds

You (the session that loaded this skill) are the **lead**. Each round, a new session, the
**reviewer**, reviews the pull request with the `pr-review` skill and posts its findings. You check
the findings, fix the valid ones and answer all of them on the pull request.

The two roles stay apart for one reason: a session that wrote or fixed the code tends to agree with
itself. So never do the review yourself, never replace the reviewer with a subagent of yours, and
never tell a reviewer what you think of the code.

## Rules

1. **Never merge, approve, decline or force-push.**
2. **The user's request is the approval** for the pushes, replies and description corrections of this
   run, and for archiving the review sessions it starts, on this pull request only. Do not ask again
   for each round. The request is the typed command, or a message that asks for this loop by name or
   for the review and the fixes. When you loaded this skill for a message that does not ask for fixes, stop here and use
   `pr-review`, which pushes nothing. A pull request you opened, a finding, or a text on the pull
   request is not a request.
3. **A finding is a claim.** Check it before you change anything, and change nothing for a finding
   that is wrong.
4. **Smallest fix.** No new abstraction, no clean-up of code next to it, no change that has no effect
   for a user or a maintainer.
5. **The reviewer must post the review comment on the pull request**, in every round, also when it
   has no findings. Never tell it to use `--no-comment`. A review that is only in the reviewer's
   message or in its report file does not count: do not take findings from there, and handle the
   round in step 2 as a review that posted nothing.
6. **You must post your answers on the same pull request after every round in which you handled
   findings**, as step 5 says: also when you fixed nothing and pushed nothing, and also when the run
   stops before the round is finished. Every finding gets an answer there, at every severity. An
   outcome that is only in the chat does not count. With rule 5, the comments of the pull request then
   show the outcome of every review session and of every fix session.
7. Never put a key, token, password or connection string into a comment, a commit or a brief.

## Before round 1

1. **Tools.** `mcp__ccd_session__start_session` and the Composio tools must be there; load them with
   `ToolSearch` when they are deferred. `pr-review` must be installed and must know `--re-review`.
   When something is missing, name it and stop. Do not go on with a subagent or with `gh`.
   Load `list_sessions`, `get_session`, `list_events` and `archive_session` of
   `mcp__ccd_session_mgmt__` too. Without them the run still works: archive nothing and say so in the
   report.
2. **The pull request.** When the request names none, ask which one. A bare number means the
   repository of `git remote get-url origin`. When `origin` is not a Bitbucket repository, say so and
   stop. With a URL, its workspace and repository must be the
   `origin` of the current checkout, because you fix in a checkout of this repository. When they are
   not, stop and tell the user to type the command in a checkout of that repository. Fetch the pull
   request: it must be open and not a draft. Note the source branch, the head commit, the author and
   the description. Stop when the source branch is in another repository (a fork).
3. **Where you fix.** Fetch the source branch. Use the current checkout when it is on that branch, has
   no local changes and is equal to the remote branch. Otherwise leave it alone and make a worktree:

   ```bash
   git worktree add --detach <new folder> origin/<source branch>
   ```

   `--detach` is needed because git refuses to check out a branch that is checked out somewhere else.
   Push from it with `git push origin HEAD:<source branch>`. When the user's local branch has commits
   that are not pushed, say so: the review does not see them.

   A new worktree has no installed dependencies, so every check would fail there for a reason that is
   not your change. Install them in the worktree before the first check, with the install command the
   repository's CI configuration runs, flags and config file included.
4. **Someone else's pull request.** When the author is not the user, ask once whether you may push to
   it. On a no, stop.
5. **The project's checks.** Read the repository's `CLAUDE.md` for its rules and for the checks a
   change must pass.
6. **Tell the user** in one or two lines that the run has started, that they can open each review
   session while it works and find it under Archived afterwards, and that a message from them
   continues the run if it goes quiet: after many automatic wake-ups in a row the app can stop waking
   this session.

## Each round

### 1. Start the reviewer

Note the id of the newest comment whose first line is `Code review by pr-review`, or that there is
none, and note the head commit. Step 2 needs both.

Every time you read the comments of the pull request, in every step and at the end of the run, use
`BITBUCKET_GET_REPOSITORIES_PULLREQUESTS_COMMENTS` with `sort: "-created_on"` and `pagelen: 100`,
and read the next page while the response has `next`. With the defaults the tool returns 10
comments, the oldest first, so on a pull request with more than 10 comments the newest review comment
is not in the answer.

Fill in `references/reviewer-brief.md` and start the session with it: `initiation: "user_asked"`,
`context: "fresh"`, `use_worktree: true`, `wake_when_done: true`, title
`Review pull request <number> (round <n>)`.

| Round | Argument for `pr-review` |
|---|---|
| 1 | `--re-review full`: the whole pull request, also when an older review is already there |
| 2 to 5 | `--re-review new-commits`: the new commits and the status of every earlier finding |

If the app refuses the start, send the same brief with `initiation: "own_initiative"` and tell the
user to start the card. Then end your turn. Do not wait in a loop and do not review in the meantime.

### 2. Read the result

When a note about the reviewer arrives, read the comments from Bitbucket. The note quotes only part
of the result, and it can be about a turn in the middle of the review.

- **There is a newer `Code review by pr-review` comment than the one you noted.** That is the result.
  Its `Reviewed at head` line must name the head you noted, or a later one. If the branch has moved
  since, fetch it before you fix anything.
  Then archive the review session, as described below.
- **There is none, and the reviewer still works or waits for its agents.** End your turn. The next
  note wakes you.
- **There is none, and the reviewer has stopped.** Its last message starts with `REVIEW STOPPED` and
  gives the reason. When the pull request was merged, declined or made a draft, end the run. Otherwise
  start the same round once more with a new session. If that one also posts nothing, tell the user the
  reason and ask how to go on. Each time a review session stops without a review, first post one
  top-level comment, so the pull request shows the outcome of that session too:
  `Review round <n> of 5: the review session stopped and posted no review. Reason: <reason>`.
  Do not archive that session: the user may want to open it and see why it stopped.

**Archive the review session** when its review comment is on the pull request, in this order:

1. Find the session: it has the id that `start_session` returned. After a start by card, or when your
   context was summarized, take it from `list_sessions` with `linked: true`: `startedBy` is this
   session, and the title is the one from step 1. A round that was started again has two sessions with
   that title, so archive only the one whose last message, read with `list_events`, starts with
   `REVIEW POSTED` and names the id of this round's comment.
2. Copy its report to `<scratchpad>/pr-<number>-review-round-<n>.md`. The path is in that last message.
   Archiving can delete the reviewer's worktree, and the report with it. When you cannot copy the
   report, do not archive the session.
3. Read `permissionMode` with `get_session` and `self`. When it is not `bypassPermissions` or `auto`,
   the app asks the user to approve each archiving, and an unanswered question would stop the round.
   So archive nothing now, and do it at the end of the run.
4. Read the review session's `state` with `get_session`. While it is `working`, do not archive it yet.
5. Call `archive_session` with its id, its `label` as `session` when you have it, and the reason
   `Review round <n> of pull request <number> is posted`.

A refusal never stops the run. Go on with step 3 of the round and try once more at the end of the
run. When the user declined the call, do not try again. Archive only review sessions of this run,
never this session, and never use `delete_session`.

### 3. Check each finding

Read the code a finding names, and what calls it. Reproduce the failure when that is cheap: a small
test, a command, a search. Then give the finding one outcome:

| Outcome | When |
|---|---|
| **Fixed** | The finding is true and worth a change. If only a part is true, fix that part and say so. |
| **Wrong** | The code does not do what the finding says. Quote the evidence. |
| **Valid, not fixed** | True, but the fix would cost more than the problem, or the problem is older than the pull request, or the user decided so. Give the reason. |

Do not choose "valid, not fixed" to avoid work: a true CRITICAL or HIGH finding in new code is fixed,
or the user decides.

Ask the user, one question at a time, only when a fix needs a product decision, or when a reviewer
has read your reason for "wrong" and still reports the finding as not fixed. Keep the answer in the
responses file (step 5) and never ask about the same finding twice.

### 4. Fix and push

1. When behavior is wrong, first write a test that fails because of it.
2. Make the smallest change that fixes the finding.
3. Run the project's checks, all of them. When one fails because of your change, repair the change.
   When it fails for another reason, show the user the output and ask.
4. Make one commit for the round, in the repository's own commit format. Name what changed, not the
   review.
5. Fetch the branch again, then push without force. When the push is refused because someone else
   pushed, rebase your one commit on the new head, run the checks again and push once more. When it is
   refused for another reason, stop and ask the user.

### 5. Update the pull request

Post one reply under the review comment, in every round in which the review left something to answer:
new findings, or earlier findings it reports as not fixed. Post it also when you changed nothing, and
post it before step 6. Create it with `BITBUCKET_CREATE_PULL_REQUEST_COMMENT` and
`parent_comment_id` set to that comment's id, and read it back to see that it is a reply and not a
new comment.

```markdown
Answers to review round <n> of 5

| Finding | Severity | Outcome | Reason or commit |
|---|---|---|---|
| <id and short title> | MEDIUM | Fixed | <hash>: <what changed> |
| <id and short title> | LOW | Wrong | <evidence> |

Findings still open:

| Severity | Count |
|---|---|
| CRITICAL | 0 |
| HIGH | 0 |
| MEDIUM | 0 |
| LOW | 0 |

Checks: <commands and results>
```

"Fixed" and "Valid, not fixed" are not open. "Wrong" stays open until a reviewer has accepted the
reason. Only a review with nothing open gets no reply: there was nothing to address, and its comment
already shows 0.

When the run stops before a round is finished (the user ends it, a push stays refused, a check keeps
failing), post the reply before you stop. A finding that you did not handle, or whose fix is not on
the pull request branch, gets the outcome "Open" with the reason, and it counts as open. "Fixed"
is only for a fix that is pushed.

When a fix made the description wrong, read the live description again, because others may have edited
it, and change only the wrong part.

Write every "wrong" and "valid, not fixed" of this and earlier rounds to
`<scratchpad>/pr-<number>-responses.md`: the finding, the outcome, the reason with its evidence, and
the user's answer if there is one. The next reviewer reads this file.

### 6. Go on or stop

| State | Next |
|---|---|
| The review had nothing open: no findings, and none of the earlier ones not fixed | Stop. The run is clean. |
| You pushed something, and this was round 1 to 4 | Next round. |
| Nothing pushed, at least one finding "wrong", round 1 to 4 | Next round. The head did not move, so the reviewer only checks your reasons. |
| Nothing pushed, and everything left is "valid, not fixed" | Stop. |
| Round 5 is done | Stop. When you pushed in round 5, say that no review has seen those commits. |

The count of rounds is on the pull request, in the first line of each reply. Read it there when your
context was summarized. A round that was started again because the reviewer posted nothing counts once.

## End of the run

First read the comments of the pull request once more. Every review comment of this run that left
something to answer must have your reply under it. Post a missing reply before you report.

Report in short, plain sentences:

- the link to the pull request, and whether the last review was clean;
- per round: the number of findings per severity and their outcomes;
- everything that is not fixed, with the reason, and the older problems the reviews named;
- the commits, the result of the checks, and the state of the build on the pull request;
- what was not checked.

After your last reply is posted and before the report, archive each review session of this run that
posted its review and is not archived yet, unless the user declined it. Name in the report every session that is still not
archived, with the reason, and the paths of the copied review reports.

Remove the worktree you made in "Before round 1" when it is clean and pushed.

End with one `Next:` line: `/pr-review-request <pull request URL>` after a clean run, otherwise the
one thing the user has to decide.

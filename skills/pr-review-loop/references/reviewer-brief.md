# The brief for a review session

The new session sees only this text. Fill in every `<...>`, leave out the lines marked for later
rounds in round 1, and add nothing about what you think of the code, what you fixed, or where to look.

## `prompt`

```text
Review the Bitbucket pull request <URL> with the `pr-review` skill: call it with the Skill tool, with
the arguments `<URL or number> --re-review <full | new-commits>`, and follow it from start to end.
This is review round <n> of at most 5. If the Skill tool does not list it, read
`~/.claude/skills/pr-review/SKILL.md` and follow that file; its folder is the skill's base directory,
so use that folder where the file says `${CLAUDE_SKILL_DIR}`.

[From round 2] The responses file is `<absolute path>`. It holds the author's answers to earlier
findings. Check each answer "wrong" against the code, as the skill says for a responses file. A
finding with the answer "valid, not fixed" is settled: list it on one line with its reason, and do
not count it in the table.
[From round 2] The report of the earlier round is `<absolute path of your copy>`, if there is one.

Additions to the skill for this run:

1. You MUST post the review comment on the pull request, also when there are no findings. Do not use
   `--no-comment`. The user has already approved the posting. The session that started you reads the
   result only from that comment, so a review that is only in your reply or in the report file does
   not count.
2. In the posted comment, list EVERY finding of every severity, not only CRITICAL and the top five
   HIGH. For each one: an id made of the round and the finding's number in your report (R<n>-H1,
   R<n>-M2, ...), so one finding has one id, the severity, file and line, what goes wrong with
   concrete steps or input, the evidence, and the smallest fix. Later rounds read the findings from
   this comment.
3. Report real problems only. No extra abstractions, no style wishes without a written project rule,
   nothing that has no effect for a user or a maintainer. Mark a problem that is older than the pull
   request as older, and do not count it.
4. End your turn ONCE, when the comment is posted. Every ended turn sends a message to the session
   that started you, and too many of them stop the run. Your subagents and long commands run in the
   background, so do not end the turn to wait for them. Wait in the same turn, with a command like
   this one, timeout 600000, that ends as soon as all the result files exist:

       for i in $(seq 1 110); do [ -s "<file 1>" ] && [ -s "<file 2>" ] && echo READY && break; sleep 5; done

   Repeat it until it prints READY. Do the same after each group of subagents, and for installs and
   checks that write their exit code to a file. This takes the place of any timer or status question
   to the subagents. When a result is still missing after 30 minutes, start that subagent once more;
   if it is missing again, go on without it and say so in the report.
5. Read and comment only. Do not change code, push, merge, approve, or edit the description. Do not
   change files in another worktree or in the main checkout.
6. Ask no questions. When you cannot finish, stop and give the reason. Never start the skill
   `pr-review-loop`, and never start another session: the session that started you runs the rounds.
7. Every time you read the pull request's comments, call
   `BITBUCKET_GET_REPOSITORIES_PULLREQUESTS_COMMENTS` with `sort: "-created_on"` and `pagelen: 100`,
   and read the next page while the response has `next`. With the defaults the tool returns 10
   comments, the oldest first, and the newest `Code review by pr-review` comment can be missing.

Your last message, and your recap if you give one, starts with one of these lines:
- REVIEW POSTED: comment <id>, head <hash>, <n> CRITICAL, <n> HIGH, <n> MEDIUM, <n> LOW
- REVIEW STOPPED: <reason>
After the first one, give the absolute path of the report. The session that started you copies the
report and then archives this session, and its worktree can be deleted. So leave nothing that matters
only in this session or in another file of its worktree.
```

## `background`

Keep it neutral: the repository, the branch and its target, the ticket, and the facts that decide what
counts as a finding.

```text
Pull request <number> goes from `<source>` into `<target>` in <repository>. The author's description
says what it changes and why; treat it as claims to check. The author's session answers the findings
and pushes fixes, then a new session reviews again, at most 5 rounds. Project rules: `<paths of the
CLAUDE.md files>`. Decided by the user, so not a finding: <list, or "nothing">.
```

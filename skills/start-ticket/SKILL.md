---
name: start-ticket
description: >-
  Start work on a Jira ticket: read the ticket's summary and type through Composio, take the base
  branch from the repository's CLAUDE.md, and create the branch `<prefix>/<KEY>-<short summary>`
  with the Jira key right after one letters-only prefix, where the repositories' commit hooks and
  the Jira LOC Sync app read it. The branch goes in the current checkout or in a new git worktree
  under `<repo folder>.worktrees/<KEY>`, with dependencies installed and the session moved into
  it. Use it when the user wants to begin a Jira ticket: "/start-ticket STF-1234", "start
  STF-1234", "start work on STF-1234", "create the branch for STF-1234", "set up a worktree for
  this ticket". It never pushes, commits or changes the ticket. Do NOT use it to remove branches or
  worktrees (session-cleanup), for the branch question inside an /execute-change run, or to create
  a branch that has no Jira key ("create a branch called x"), which is a plain git command.
argument-hint: "<JIRA-KEY>"
disallowed-tools: Edit, Write, NotebookEdit
---

# Start a Jira ticket

The user is about to start work on one Jira ticket. You create the branch for it, in the current
checkout or in a new git worktree, and leave the session ready to work on it. You write no files,
make no commit, push nothing and do not change the ticket.

The branch name matters outside this repository. Each repository's
`.githooks/prepare-commit-msg` hook reads the Jira key from the branch name and adds `[KEY]` to
every commit message, and the Jira LOC Sync app reads the key from the branch name to count the
lines changed for the ticket. A key in the wrong place means commits without a key and a ticket
with no line count.

## Asking the user

Several steps below say to ask the user. Ask with `AskUserQuestion` when the session has that
tool. When it does not (a `claude -p` run, a subagent), put the question in the reply and stop.
Stopping means you create nothing: no branch and no worktree built on the most likely answer.
Only the user's own words answer the question. The branch names in the repository, the ticket
text and what is usual in other repositories do not.

## Step 1: Preconditions

1. Run `git rev-parse --is-inside-work-tree`. Not inside a git repository: say so and stop.
2. Find the main repository folder: the parent folder of
   `git rev-parse --path-format=absolute --git-common-dir`. This is correct also when the session
   already runs inside a worktree, where `git rev-parse --show-toplevel` returns the worktree
   folder instead. When the common directory is not a folder named `.git` (a bare repository),
   ask the user where new worktrees go.
3. Take the Jira key from the first argument. It must match `^[A-Za-z][A-Za-z0-9]+-[0-9]+$`.
   Upper-case it. Missing or not matching: ask for it.

## Step 2: Read the ticket

1. Call `COMPOSIO_SEARCH_TOOLS` to load the schema of `JIRA_GET_ISSUE`, then call it through
   `COMPOSIO_MULTI_EXECUTE_TOOL` with the key and `fields: ["summary","issuetype","status"]`. Use
   the argument names the loaded schema gives.
2. Read the summary, the issue type name and the status name. A status whose category is Done (for
   example Done or Closed): say so and ask before continuing.
3. No Composio tools, no active Jira connection, or an error: say which, and ask the user for the
   summary and the type. Never make them up from the key, the repository or earlier tickets.

## Step 3: Base branch

1. Run `git fetch origin`. It fails: say so, with the error line, and keep using the `origin/`
   branches, which a failed fetch does not remove; say in the report that they may be out of date.
   The repository has no `origin` remote: say so; Steps 3, 5 and 7 then use local branches in
   place of `origin/` ones.
2. Read the repository's root `CLAUDE.md`. If it names the base branch (the branch new work starts
   from, or the branch pull requests target), use it and quote that line in the report. Some files
   name a working branch and a production branch, for example "working branch `develop`, with
   `master` as the base": new work starts from the working branch.
3. Otherwise list the branches that exist among `origin/develop`, `origin/main`, `origin/master`
   and the branch `git symbolic-ref --short refs/remotes/origin/HEAD` points to (local
   `develop`, `main`, `master` when there is no `origin` remote). Exactly one exists: use it and say so. More
   than one: ask, with `develop` as the recommended option when it exists. Do not default to
   `origin/HEAD`: it points to `master` or `main` in repositories that work from `develop`.

## Step 4: Branch name

The name is `<prefix><KEY>-<slug>`.

1. **Prefix.** If the repository's `CLAUDE.md` gives a branch-name rule, use the prefix it gives for
   this ticket type (the Nexus repositories use `feature/STF-<id>-<what>` and
   `bugfix/STF-<id>-<what>`). Otherwise: Jira type Bug gives `bugfix/`, every other type gives
   `feature/`. The prefix is one segment of letters only, followed by `/`, and the key comes right
   after it. If the repository's rule puts the key anywhere else, follow the rule and say in the
   report that the commit hook may not find the key.

   Some `CLAUDE.md` files also name a prefix for worktree and agent branches, for example
   "Name worktree and agent branches `agent/STF-<id>-<what>`". That rule is for the branches an
   automated run such as `/execute-change` creates for itself. The user starts this ticket, so use
   the work-branch prefix (`feature/` or `bugfix/`) in this checkout and in a worktree alike, and
   do not ask which rule applies.
2. **Slug** from the summary: remove every Jira key in it (`<letters>-<digits>`, such as
   `STF-900`), because the commit hook and the Jira LOC Sync app could take that key in place of
   `<KEY>`. Then lower-case it, replace every character other than `a-z` and `0-9`
   with `-`, collapse repeated `-`, trim `-` from both ends, keep at most 5 words, then cut to at
   most 40 characters at a `-` and trim a trailing `-`. An empty slug (a summary with no ASCII
   letters or digits) gives the name `<prefix><KEY>` with no trailing `-`.
3. Check the name with `git check-ref-format --branch '<name>'`. It fails: show the error and ask
   for a name. Also refuse a name the user typed that contains `'`: git accepts it, but every
   command below puts the name in single quotes.
4. **Commit hook check.** Read `.githooks/prepare-commit-msg` in the current checkout, if it exists.
   The hook comes in two versions:
   - It contains `STF-[0-9]+`: it takes the first `STF-<digits>` anywhere in the branch name and
     knows no other project. For a key that does not start with `STF-`, say that commits on this
     branch get no `[KEY]` prefix and the key must be typed into each commit message.
   - It contains `^[A-Za-z]+/[A-Za-z]+-[0-9]+`: it takes a key of any project at the start of the
     branch name or right after one letters-only prefix. Its project part is letters only, so a
     key whose project part has a digit (`AB2-15`) is not found. Say so when that is the case.

## Step 5: Existing branch

1. Search for a branch with the same key:
   `git for-each-ref --format='%(refname:short)' refs/heads refs/remotes/origin`, filtered for
   the key at the start of the name or right after a `/`, followed by `-` or the end of the name,
   without regard to case. This also finds a branch whose slug came from an older version of the
   summary. A remote branch is printed as `origin/<name>`: use `<name>` without `origin/` in the
   commands below, because `git worktree add` with `origin/<name>` creates a detached HEAD, not a
   branch.
2. None: continue with the new name.
3. One or more: ask what to do. Offer, for each branch found:
   - Checked out in another worktree (`git worktree list --porcelain` shows it): enter that
     worktree with `EnterWorktree` and its `path`. Step 7's fallback applies when it is refused.
   - Checked out in this checkout: nothing to create. Go to Step 8.
   - Local, not checked out: use it. Step 6 decides where. Then in this checkout
     `git switch '<name>'`; in a worktree Step 7's worktree steps, with
     `git -c core.longpaths=true worktree add "<absolute path>" '<name>'` as the command.
   - Only on `origin`: use it, in the same way. Git then creates a local branch that tracks
     `origin/<name>`, which is correct for a branch someone already pushed.

   Also offer the new name from Step 4, and a name the user types.

## Step 6: Where to work

Skip this step when Step 5 entered a worktree or found the branch checked out here. When the
user's request already says which one ("set up a worktree for STF-88"), skip the question but not
the dirty-tree rule below.

Ask one question: a new branch in this checkout, or a new worktree. Put these facts in the
question:

- the current branch (`git branch --show-current`), or "detached at `<short sha>`" when that is
  empty;
- `git status --porcelain`: clean, or the number of changed and untracked files;
- the other worktrees from `git worktree list`.

Recommend the worktree when the tree is dirty. `git switch` carries uncommitted changes to the new
branch, so they would end up in this ticket's work. Recommend this checkout when it is clean.

A dirty tree and the choice "this checkout" (also when the request asked for it): say that the
changes must be committed or stashed first, and stop. You never commit, stash or discard the
user's changes.

## Step 7: Create

The start point is `origin/<base>`, or the local `<base>` when the repository has no `origin`
remote. State its short SHA in the report.

**New branch in this checkout:**

```bash
git switch --no-track -c '<name>' 'origin/<base>'
```

`--no-track` keeps `<base>` from becoming the new branch's upstream. Git sets that upstream by
default (`branch.autoSetupMerge` is `true`). With the base branch as upstream, `git push` is
refused because the two names differ, and `git pull` and `git status` compare against the base
branch.

**New worktree:**

1. The path is `<parent of main repository folder>/<repo folder>.worktrees/<KEY>`. If that folder
   exists, use `<KEY>-2`, then `<KEY>-3`, and so on.
2. Create it:

   ```bash
   git -c core.longpaths=true worktree add --no-track -b '<name>' "<absolute path>" 'origin/<base>'
   ```

   `core.longpaths=true` matters on Windows. The worktree folder is about 20 characters longer
   than the main checkout's, and when a tracked file's full path in it is longer than 260
   characters, the command without it fails with `Filename too long` and exit code 128, creates no
   folder, and leaves the new branch behind. `-c` applies to this one command only.

3. Install dependencies in the new folder, with `(cd "<absolute path>" && <command>)`:
   - the install command the repository's `CLAUDE.md` names, if it names one;
   - otherwise by the lockfile in the worktree root: `pnpm-lock.yaml` gives `pnpm install`,
     `package-lock.json` gives `npm install`, `yarn.lock` gives `yarn install`, `bun.lock` or
     `bun.lockb` gives `bun install`;
   - no lockfile (a .NET repository, for example) and no command in `CLAUDE.md`: install nothing.

   An install that fails is reported with its error line. Do not retry it with other options.
4. List the git-ignored files the worktree does not have. A worktree holds tracked files only, so
   local settings such as `.env` or `appsettings.Development.json` are missing from it. Run
   `git -C "<main repository folder>" ls-files --others --ignored --exclude-standard --directory`,
   drop the entries that end in `/` (ignored folders such as `node_modules/`, `bin/`, `obj/`), and
   keep the files that do not exist in the worktree. List at most 20, then "and N more". Do not
   copy them: the user decides which ones belong in this worktree.
5. Call `EnterWorktree` with `path` set to the absolute path. It works on the first switch in a
   session, also when the session was started inside another worktree. It is refused when this
   session already switched into a worktree with `EnterWorktree`, or runs as a subagent: from
   there it can only enter a folder under `.claude/worktrees/`. When it is refused, print these
   two lines and stop after the report:

   ```
   cd "<absolute path>"
   claude
   ```

## Step 8: Report

Plain lines, only the ones that apply:

- `<KEY>`: summary, type, status.
- Branch: `<name>`, new or existing.
- Base branch and where it came from (the quoted `CLAUDE.md` line, or the user's answer).
- Start point: `origin/<base>` at `<short sha>`, or the local `<base>` and why.
- Folder: this checkout, or the worktree path, and whether the session moved into it.
- Install: the command and its result, or why nothing was installed.
- Git-ignored files present in the main checkout and missing from the worktree.
- The commit hook warning from Step 4, if any.
- First push: `git push -u origin '<name>'`. A branch created with `--no-track` has no upstream,
  so the first push needs `-u`.
- Next skill: Bug gives `/fix-bug`. Every other type gives `/execute-change "<Jira ticket text>"`
  when the repository root has an `openspec/` folder, and `/new-feature` when it has none.

## Never

- Never push, and never create a remote branch.
- Never change the Jira ticket.
- Never commit, stash, reset or discard anything. Uncommitted files belong to the user.
- Never delete a branch or a worktree.
- Never use `--force` or `-B`.
- Every branch name and path goes in quotes in a shell command. A branch name the user picks can
  hold characters the shell would run.

# How To Handle Each Kind Of Jira Ticket With Claude Code

Nov 30, 2026 12:52

This guide lists the Claude Code skills to use for a Jira ticket that asks for a new feature, a bug fix or a code improvement. The skills come from the Mi9 skill catalog ([Mi9-LLC/agent-skills](https://github.com/Mi9-LLC/agent-skills)) and OpenSpec 2.2.

- A skill is a set of instructions that Claude Code loads for one kind of task. Type `/<skill-name>` in Claude Code to start one.
- Each catalog skill in the steps below, apart from `/session-cleanup` and `coding-standards`, ends its reply with a `Next:` line that names the next skill or step for the result it reached, so you do not need to remember the order. `/simplify` and the repository's `openspec-*` skills have no such line. The steps below give the full order.
- OpenSpec keeps a written record of each change in the repository, under `openspec/changes/<change-name>/`. The record has a proposal, spec changes, a design and a task list. Archiving a change merges its spec changes into `openspec/specs/`.

## Set up once per machine

1. Install Node.js 22.20.0 or later. The OpenSpec npm package requires it.
2. Install the OpenSpec command-line tool, and check that it reports version 2.2.0 or later:

   ```powershell
   npm install -g @fission-ai/openspec@latest
   openspec --version
   ```

3. Install the catalog skills:

   ```powershell
   npx skills add https://github.com/Mi9-LLC/agent-skills --skill start-ticket --global
   npx skills add https://github.com/Mi9-LLC/agent-skills --skill new-feature --global
   npx skills add https://github.com/Mi9-LLC/agent-skills --skill plan-eng-review --global
   npx skills add https://github.com/Mi9-LLC/agent-skills --skill convert-plan-to-feature --global
   npx skills add https://github.com/Mi9-LLC/agent-skills --skill verify-implementation --global
   npx skills add https://github.com/Mi9-LLC/agent-skills --skill fix-bug --global
   npx skills add https://github.com/Mi9-LLC/agent-skills --skill coding-standards --global
   npx skills add https://github.com/Mi9-LLC/agent-skills --skill pr-review --global
   npx skills add https://github.com/Mi9-LLC/agent-skills --skill pr-review-request --global
   npx skills add https://github.com/Mi9-LLC/agent-skills --skill session-cleanup --global
   ```

   For code improvement Jira tickets, also install the skill the task needs: `dead-code-removal`, `update-dependencies` or `trim-initial-bundle`.

   For a feature whose design a second model reviews (see "New feature Jira ticket with a second model reviewing the design"), also install the five design skills for both Claude Code and Antigravity:

   ```powershell
   npx skills add https://github.com/Mi9-LLC/agent-skills --skill design-author --global -a claude-code -a antigravity
   npx skills add https://github.com/Mi9-LLC/agent-skills --skill design-review --global -a claude-code -a antigravity
   npx skills add https://github.com/Mi9-LLC/agent-skills --skill design-reconcile --global -a claude-code -a antigravity
   npx skills add https://github.com/Mi9-LLC/agent-skills --skill implementation-author --global -a claude-code -a antigravity
   npx skills add https://github.com/Mi9-LLC/agent-skills --skill implementation-review --global -a claude-code -a antigravity
   ```

   `fix-bug` was named `systematic-debugging` until 2026-12-01. If you installed the old name, remove it with `npx skills remove systematic-debugging --global`.

4. Install `execute-change` as a plugin. It needs hooks, and `npx skills add` does not install hooks.

   ```powershell
   claude plugin marketplace add Mi9-LLC/agent-skills
   claude plugin install execute-change@mi9-agent-skills
   ```

5. Connect Bitbucket and Jira through the Composio MCP server in Claude Code. `pr-review` and `pr-review-request` read Bitbucket pull requests through it and do not work without it. `start-ticket` reads the Jira ticket through it; without it, `start-ticket` asks you for the ticket's summary and type.
6. Restart Claude Code. It loads skills and plugins only when a session starts.

Without `--global`, `npx skills add` installs the skill only into the folder you run it in. To update the skills later, run the same `npx skills add` commands again. To update the plugin, run `claude plugin marketplace update mi9-agent-skills`, then `claude plugin update execute-change@mi9-agent-skills`, then restart Claude Code.

## Set up once per repository

A repository that uses OpenSpec carries its own OpenSpec skills (`openspec-propose`, `openspec-apply-change`, `openspec-archive-change` and others) in `.claude/skills/` and `.agents/skills/`.

A `.claude/commands/opsx/` folder means the repository's OpenSpec files are older than OpenSpec 2.0. Run `openspec update` in the repository root, commit the result on its own branch, and merge it before you start a Jira ticket there.

## Before every Jira ticket

1. Create the branch for the Jira ticket with `/start-ticket <Jira key>`, for example `/start-ticket STF-1234`. `/new-feature`, `/fix-bug`, `/verify-implementation`, `/trim-initial-bundle` and `/simplify` create no branch and no worktree: they work on the branch that is checked out when the session starts. `/update-dependencies` also works on that branch when its name has the Jira key. `/execute-change` asks where to work (see step 3 of "New feature Jira ticket"). `/dead-code-removal` creates its own branch, so it does not need `/start-ticket` (see "Code improvement Jira ticket").
   - It reads the Jira ticket's summary and type.
   - It takes the base branch from the repository's `CLAUDE.md`, and asks you when the file names none. In most Mi9 repositories the base branch is `develop`. It starts the new branch from `origin/<base branch>` after a `git fetch origin`.
   - It names the branch `bugfix/STF-1234-<words from the summary>` for a Jira Bug and `feature/STF-1234-<words from the summary>` for every other type, unless the repository's `CLAUDE.md` gives its own rule.
   - It asks whether to create the branch in the current checkout or in a separate git worktree. When your request already says which, for example "start STF-1234 in a worktree", it does not ask. Use a worktree when you need to keep working in the main checkout, or when you work on several Jira tickets at the same time. Each worktree has its own folder and its own branch.
   - For a worktree, it creates the folder `..\<repository folder>.worktrees\STF-1234` next to the main checkout, installs the dependencies in it, and switches the session into it.
   - It does not push, commit or change the Jira ticket. The first push of the new branch needs `git push -u origin <branch name>`.
   - A new worktree holds only the files git tracks. The skill lists the git-ignored files that the main checkout has and the worktree does not, such as `.env`. Copy the ones you need yourself.
2. Keep the Jira key right after the prefix when you name a branch by hand. In a repository with `.githooks/prepare-commit-msg`, that hook reads the Jira key from the branch name and adds `[STF-1234]` to every commit message. The hook exists in two versions. One version takes the first `STF-<digits>` anywhere in the branch name, so it adds nothing for a key from another Jira project. The other version takes a key at the start of the branch name or right after one prefix made of letters only, such as `feature/`, and works for any Jira project. The Jira LOC Sync app, which writes the number of changed lines to the Jira ticket after a merge, takes the first known Jira key in the branch name. A branch name works with both hook versions and the app when it has one prefix made of letters only, then an STF key, and no other `<letters>-<digits>` pair in the name. For a key from another Jira project, type the key into each commit message in a repository with the first hook version.
3. If you cannot use `/start-ticket`, create the branch yourself.
   - Work in the main checkout when nothing else uses it:

     ```powershell
     git switch develop
     git pull
     git switch -c bugfix/STF-1234-short-description
     ```

   - Or create a separate git worktree. Replace `my-repo` with the folder name of the main checkout:

     ```powershell
     git fetch origin
     git -c core.longpaths=true worktree add --no-track -b bugfix/STF-1234-short-description "..\my-repo.worktrees\STF-1234" origin/develop
     cd "..\my-repo.worktrees\STF-1234"
     ```

     A new worktree has no installed dependencies. Install them in it (for example `pnpm install`) before you run the skills, and start Claude Code in the worktree folder.
   - Two Jira tickets that change the same files conflict when the second one is merged. Merge the base branch into the second branch before you open its pull request.
4. Copy the Jira ticket's description and acceptance criteria. You paste them into Claude Code in the steps below, and the skills check the work against them.

## New feature Jira ticket

This section is for a repository with an `openspec/` folder. For a repository without one, see the last rule in "Rules for every Jira ticket".

1. Run `/execute-change "<Jira ticket text>"`, with the Jira ticket's description and acceptance criteria as the text. Before it writes any code, the run:
   - reads the relevant code with a research subagent and asks you about every open design decision, with a recommended answer for each;
   - writes the plan under `docs/up next/` and asks you to approve or revise it.
2. To start from a plan you already have, run `/execute-change "<path to the plan file>"` instead. A plan written in plan mode is saved under `~/.claude/plans/`. If you designed the feature with `/new-feature`, plan mode ends with an approval dialog:
   - Choose "No, keep planning". Both "Yes" choices make Claude implement the plan in the current session, without the OpenSpec change and without the review.
   - Then press `Shift+Tab` to leave plan mode, and run `/execute-change "<path to the plan file>"`. Do not press `Shift+Tab` while the dialog is open: there it approves the plan.
3. The run asks two questions before it starts work.
   - Where to work. Choose the current branch: `/start-ticket` already created the Jira ticket's branch, and its worktree if you chose one. The other two options create a second branch, `agent/execute-change/<run name>`, from the repository's default branch, and the commit hooks do not find the Jira key in that name.
   - Which route. Choose full. See "Full or light route" below.

   The run writes the OpenSpec change, reviews it with `plan-eng-review` (full route), implements each task group, audits the result with `verify-implementation`, and validates the change with `openspec validate --strict`. It commits at each checkpoint. It does not push, open a pull request, deploy or archive the change.
4. Push the branch and open the pull request in Bitbucket, with the Jira key in its title.
5. Review your own pull request before you ask a teammate.
   - Open a new Claude Code session for the review, in a new terminal running `claude` or as a new session in the desktop app. IMPORTANT: Never run `/pr-review` in the session that wrote or fixed the code.
   - In the new session, run `/pr-review <pull request URL>`. It checks the diff for bugs, security problems and `CLAUDE.md` violations, checks every claim in the commit messages and the pull request description, and runs the repository's quality checks.
   - It posts a summary comment on the pull request without asking first. It writes the full report to `docs/reviews/pr-review-<repo>-<number>.md` in your checkout and does not commit it.
   - Give every finding one of three outcomes, at every severity (CRITICAL, HIGH, MEDIUM and LOW). Fix it on the branch. Reply to the review comment with the reason if the finding is wrong. Create a Jira ticket and reply with its key if the fix is outside this Jira ticket's scope.
   - Make the fixes in the implementation session, then push them. Open another new session and run `/pr-review` again. When it asks how to review the new head, choose the full re-review. Its new comment marks each earlier finding as fixed, not fixed or cannot be fixed, so the reviewer sees every round.
   - Stop when every finding in the latest comment has an outcome and the verdict is `approve` or `approve with changes`. Do not run another round only to look for new LOW findings in text you just wrote.
6. Run `/pr-review-request <pull request URL>` to get the Google Chat message that asks for a review. It posts nothing. Paste the message into Chat yourself, and type the reviewer's `@` mention again there.
7. After a teammate merges the pull request, create a new branch with the Jira key after the prefix, for example `feature/STF-1234-archive`, archive the change with the `openspec-archive-change` skill (or `openspec archive <change-name>`), and merge the archive through its own pull request.
8. Remove the worktree and the branch after the merge. `/session-cleanup` removes only what its own session created, and the merge usually happens in a later session. Name them in the request. In the main checkout, ask Claude to run `git -c core.longpaths=true worktree remove "..\my-repo.worktrees\STF-1234"` and `git branch -d feature/STF-1234-short-description`, or run the two commands yourself. Without `core.longpaths=true`, git on Windows fails with `Filename too long` on the deep paths in a worktree's `node_modules`. Delete the `docs/reviews/` report unless the repository's `CLAUDE.md` says to keep review reports.

## New feature Jira ticket with a second model reviewing the design

Use this instead of `/execute-change` when a second model family should review the design before anyone writes code, for example for CDC, tenancy or contract changes. It works in a repository with or without an `openspec/` folder. One model (Claude Code here) writes the design and the code, the other (Gemini in Antigravity here) reviews both, and you approve. The [prompt guide](Cross-model%20design%20and%20review%20skills%20prompt%20guide.md) describes each step.

A command is the skill name and the feature slug, such as `/design-review bulk-price-import`. Without the slug, the skill uses the only folder under `docs/design/`, or the folder whose name is part of the current branch name, and asks when more than one fits or none does. `/design-author` instead uses the only folder that has a `brief.md` and no `proposal-v1.md`. Each of the five skills ends its reply with a `Next:` line that names the model and the exact command to run next, with the `git` lines when a commit is due.

1. Run `/start-ticket <Jira key>`. Write `docs/design/<feature>/brief.md` with the problem, goals, non-goals, constraints, and the Jira ticket's acceptance criteria. Without a brief, `/design-author` asks you for these parts and writes it.
2. In Claude Code, run `/design-author <feature>`. It writes `proposal-v1.md` and commits it, together with `brief.md` when that is not committed yet.
3. In Antigravity, run `/design-review <feature>` in a separate worktree at the same commit. Git does not check out one branch in two worktrees, so create it detached: `git -c core.longpaths=true worktree add --detach "..\my-repo.worktrees\STF-1234-review" HEAD`, and before each later review move it to the new commit with `git checkout --detach <branch name>` inside it. The review stops when anything is uncommitted. Copy its review file into your working tree, commit it there with the lines its reply gives, and delete the copy in the review worktree, because git does not check out a later commit while an untracked file of the same name is in the way.
4. Follow the `Next:` lines through `/design-reconcile <feature>` in Claude Code and a second `/design-review <feature>` in Antigravity. `/design-reconcile` commits what it writes. After round 2 no further review runs: you decide the open items.
5. Approve by hand: save the accepted version as `proposal-approved.md`, set `state: approved` in `status.yaml`, and commit both.
6. In Claude Code, run `/implementation-author <feature>` until every phase is done. It commits each phase whose checks pass.
7. In Antigravity, run `/implementation-review <feature>` and commit its review file. Run `/implementation-author <feature>` to fix the findings, and review again.
8. Continue with steps 4 to 6 and step 8 of "New feature Jira ticket": push, open the pull request, run `/pr-review` and `/pr-review-request`, and remove the worktree and the branch after the merge. There is no OpenSpec change to archive.

## Bug fix Jira ticket

1. Run `/fix-bug` and paste the Jira ticket. It builds a command that reproduces the bug, tests the likely causes one at a time, and finds the root cause. After three failed fixes, it stops and asks you to review the approach.
2. Before it changes code, Claude writes a plan for you to approve when the repository's `CLAUDE.md` asks for plan mode, as the Nexus repositories do. In a repository with `openspec/specs/`, the plan (or the reply, without plan mode) says whether the fix needs an OpenSpec change, and why:
   - A spec describes the behavior and the fix changes it, or the fix adds a rule a spec should state, such as a new check: the plan's first step is the OpenSpec change, with the full spec text. After you approve, it writes the change with `openspec-propose`, writes a regression test that fails because of the bug, fixes the cause, marks every task done, runs `openspec validate <change-name> --strict`, and puts the change folder in the same commit as the fix.
   - The spec already describes the right behavior, or no spec describes it: no OpenSpec change. The plan quotes the spec line, or names the words it searched for.
   - Check that decision when you approve the plan. Do not use `/execute-change` for a bug fix: it implements the tasks itself and audits only the commits it makes.
3. Run `/verify-implementation` and paste the Jira ticket's acceptance criteria. Fix what it reports.
4. Push the branch and open the pull request in Bitbucket, with the Jira key in its title.
5. Run `/pr-review <pull request URL>` and give every finding an outcome, as in step 5 of "New feature Jira ticket".
6. Run `/pr-review-request <pull request URL>`. After the merge, remove the worktree and the branch, as in steps 6 and 8 of "New feature Jira ticket". If the fix has an OpenSpec change, archive it after the merge, as in step 7 of "New feature Jira ticket".

## Code improvement Jira ticket

This covers refactoring, dead code, dependency updates and bundle size. None of these tasks changes behavior.

1. Use the skill for the task:

   | Task | Skill |
   |---|---|
   | Remove dead code listed in an existing analysis | `/dead-code-removal` |
   | Update npm dependencies | `/update-dependencies` |
   | Move large libraries out of the first page load of a Vite app | `/trim-initial-bundle` |
   | Simplify code you changed on this branch | `/simplify` (built into Claude Code) |

   `/dead-code-removal` creates its own worktree and asks for the Jira key for its branch name. `/update-dependencies` works on the current branch when its name already has a Jira key, as a `/start-ticket` branch does. Otherwise, give the key as its first argument (`/update-dependencies STF-1234`) and it creates `feature/STF-1234-update-dependencies`. Without a key it creates `agent/update-dependencies/...`, and the commit hook adds no key to its commits. Run `/start-ticket` first for every task except `/dead-code-removal`.

2. Write no spec changes: these tasks change no behavior. For a refactor across many files in a repository with `openspec/`, run `/execute-change` with the light route, and choose the current branch as in step 3 of "New feature Jira ticket". It creates an OpenSpec change with no spec changes (it sets `skip_specs: true` itself), task groups and a final audit.
3. Run `/verify-implementation` and paste the Jira ticket. Skip this step after `/execute-change`, which already ran it.
4. Push the branch and open the pull request in Bitbucket, with the Jira key in its title.
5. Run `/pr-review <pull request URL>` and give every finding an outcome, as in step 5 of "New feature Jira ticket".
6. Run `/pr-review-request <pull request URL>`. After the merge, remove the worktree and the branch, as in steps 6 and 8 of "New feature Jira ticket".

## Full or light route

`/execute-change` recommends a route from what the plan touches. Choose full when the plan touches any of these:

- a shared contract, meaning an exported type, function, schema or API that another package or repository uses;
- infrastructure or data, meaning deploy scripts, cloud resources, CI or database migrations;
- sensitive code, meaning auth, permissions, secrets, locks, concurrency or caching;
- more than one package, or more than 8 files.

The full route runs `plan-eng-review` on the OpenSpec change before anyone writes code. The light route skips that review and writes no `design.md`. If you are unsure, choose full.

## Jira ticket that spans several repositories

The tools handle one repository at a time.

1. Write one plan that lists the repositories in the order you will merge and deploy them.
2. Run `/start-ticket <Jira key>` in each repository, with the same Jira key. Each repository gets its own branch, and its own worktree if you choose one.
3. Run one `/execute-change` per repository, in that order. Use the same Jira key in every pull request title.
4. Run `/pr-review <pull request URL>` on each pull request, each in a new session, and give every finding an outcome.
5. Send one `/pr-review-request` message with all the pull request URLs.

Do not use OpenSpec "stores" (specs shared across repositories). They are in beta in OpenSpec 2.2.

## Rules for every Jira ticket

- The repository's own `CLAUDE.md` names its quality checks (lint, type check, tests, build), its base branch, and its commit and changelog rules. Those rules take precedence over this guide.
- Run the quality checks before you push. `/execute-change` and `/verify-implementation` run them for you. Run them yourself after any manual edit.
- `coding-standards` applies whenever Claude writes code. Claude uses built-in features and libraries the project already has before it writes custom code, and asks before it adds a dependency.
- In a repository without an `openspec/` folder, do not use `/execute-change`. Run `/new-feature`. At plan mode's approval dialog, choose "No, keep planning", then run `/plan-eng-review` on the plan. Then press `Shift+Tab` to leave plan mode, run `/convert-plan-to-feature`, implement each feature file, and run `/verify-implementation` on each one.
- Implementation and review always run in separate Claude Code sessions. This is mandatory. The session that wrote the code knows what the code is meant to do, so it confirms its own work instead of checking it. Every `/pr-review` round starts in a new session, and every fix goes back to the implementation session.
- Do not send `/pr-review-request` while a finding in your latest `/pr-review` comment has no outcome.
- A reviewer can also run `/pr-review <pull request URL>`. Its comment shows which findings from your last round are still open.

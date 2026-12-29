# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository purpose

This is the **Mi9 LLC public catalog of Claude Code Agent Skills**, hosted on GitHub at `github.com/Mi9-LLC/agent-skills`. Teammates and external users install individual skills with:

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill <skill-name>
```

It is **not** application code. There is no build, test, or lint pipeline — the entire repo is Markdown skill definitions. Do not invent commands; there are none to run.

## Layout

Flat skills layout, matching the canonical [`anthropics/skills`](https://github.com/anthropics/skills) example:

- `skills/<name>/SKILL.md` — the **skill definition** (YAML frontmatter with `name`, `description`, `allowed-tools` + Markdown body that's loaded into the model when the skill triggers).
- `skills/<name>/references/` — on-demand reference docs the skill reads itself when it needs the detail. Keep these out of `SKILL.md` so the always-loaded body stays small.

`.claude-plugin/marketplace.json` and `hooks/` are the one exception to the flat layout. They exist because `npx skills add` installs skill files only: `clear-and-short` needs a `UserPromptSubmit` hook, and `execute-change` needs three subagent-watching hooks plus a process-sweep script. Read "Distribution mechanism" below before adding a third plugin.

The one other top-level directory is `evals/` — skill eval fixtures (e.g. `evals/session-handoff/`) kept out of the installable skill folders. It is development material only: `npx skills add` installs a single `skills/<name>/` tree and never pulls `evals/`, so nothing here ships to consumers.

## Current skills

One short entry per skill: what it does, what it writes, its never-rules and its frontmatter choices. The full notes for each skill (decisions, history, eval results) are in `.claude/rules/skill-<name>.md`, which Claude Code loads only when it reads or edits a file under `skills/<name>/` or `evals/<name>/`. Read that file before changing a skill. Most workflow skills end their reply with a `Next:` line, and none does when it runs as a subagent.

- **`design-author`** (`skills/design-author/`). The first of five skills that run one feature from design to reviewed code with two model families (one authors, the other reviews, a person approves): `design-author`, `design-review`, `design-reconcile`, `implementation-author`, `implementation-review`. Guide: `docs/guides/Cross-model design and review skills prompt guide.md`. Reads `docs/design/<feature>/brief.md`, `AGENTS.md` and the code the brief names, and writes `proposal-v1.md` (13 numbered sections, every non-obvious statement labelled Fact or Assumption) and `status.yaml` (`state: drafted`). Never invents a missing brief; commits unless the invocation says not to. Shared by all five: frontmatter `name` and `description` only (`>-` block; no `allowed-tools`, `disallowed-tools` or `model:`, because Antigravity documents only those two fields), no `references/`, one short command per step, a `Next:` line at the end, user-level install for Claude Code and Antigravity. The history and eval results of all five are in this skill's rule file.
- **`design-review`** (`skills/design-review/`). Independent review of the highest `proposal-vN.md` by a model that did not write it. Writes only `review-vN.<model>.md`: findings `R<N>-nn` with severity, type, evidence and smallest fix, last line `VERDICT:` with `BLOCK`, `REVISE` or `ACCEPT`. Round 1 reads no decision log and no other review; later rounds also read `decision-log.md` and only its own earlier review. Reviews `HEAD`, stops on uncommitted changes, never edits anything else and never commits.
- **`design-reconcile`** (`skills/design-reconcile/`). The proposal's author answers every finding of the current version's reviews (`ACCEPT`, `PARTIAL`, `REJECT`, `NEEDS-EVIDENCE`), appends the round to `decision-log.md` (never rewrites earlier rounds), writes `proposal-v<N+1>.md` with a "Changes since" list, and updates `status.yaml`. A re-run with a person's answers appends an "Answers" block. Never edits a review or an earlier proposal, never approves, never creates `proposal-approved.md`; commits unless the invocation says not to.
- **`implementation-author`** (`skills/implementation-author/`). Implements `proposal-approved.md` (stops without it) as the feature's only code writer: writes `implementation-plan.md`, builds one phase at a time, ticks a task only when type-check, lint and tests pass, and commits each passing phase unless the invocation says not to. Handles implementation-review findings by type; an unsettled `design-gap` goes back to the design cycle by hand, and findings already settled in `proposal-approved.md` do not stop a later run. Never edits `proposal-approved.md` or sets `state: approved`, and adds nothing the design does not name.
- **`implementation-review`** (`skills/implementation-review/`). Reviews a branch against `proposal-approved.md`, by a model that did not write the code. Writes only `implementation-review-<short-sha>.<model>.md` (or prints to stdout in CI): findings `I-nn`, last line `VERDICT:`. Runs type-check, lint and tests unless told not to, never a command that writes files. Fixes nothing, never commits, stops on uncommitted changes.

- **`security-vulnerability-scan`** (`skills/security-vulnerability-scan/`). OWASP Top 10:2025 static scanner. Read-only on the scanned source tree; writes only `audit/<YYYY-MM-DD>/report.md`. `disallowed-tools: Edit, NotebookEdit` (a per-turn guard). Ships `references/` (one file per category A01 to A10, plus `framework-checks.md`).
- **`live-app-security-audit`** (`skills/live-app-security-audit/`). Runtime audit of a deployed URL: security headers, TLS, secrets in the frontend bundle, tokens in localStorage, unauthenticated endpoints, login rate limit, username enumeration. Writes only `audit/<YYYY-MM-DD>/live-audit.md`; `disallowed-tools: Edit, NotebookEdit`. Active probes need explicit authorization at Step 0 and use `@example.invalid` emails.
- **`anti-sycophancy`** (`skills/anti-sycophancy/`). Behavioral: makes Claude a critical-thinking partner for review, feedback and decision asks (the strongest opposing case first, weaknesses before strengths). Produces no files. Its description sends structured review of a written plan to `plan-eng-review`.
- **`update-dependencies`** (`skills/update-dependencies/`). Research-first dependency updater for JS/TS projects (npm, pnpm, yarn Classic and Berry, bun; single package or monorepo). Manual-only (`disable-model-invocation: true`). Works on a branch with the Jira key when there is one, otherwise `agent/update-dependencies/<ts>-<rand>`; never commits or pushes. Ships `references/`.
- **`convert-plan-to-feature`** (`skills/convert-plan-to-feature/`). Splits an approved plan into `<plan location>/<initiative>/REQUIREMENTS.md` plus one `features/NN - <name>.md` per unit of work (requirements, real file paths, dependencies, acceptance criteria, parallel group, a quality-first model choice, standing implementer instructions). Writes planning documents only; `disallowed-tools: Edit, NotebookEdit`. Not for OpenSpec repos, where the change's `tasks.md` owns the breakdown.
- **`new-feature`** (`skills/new-feature/`). Design-only Q&A: researches the code and current practice, asks categorized questions with `[REC]` defaults until no decision is open, then hands off to plan mode. Writes no code; `disallowed-tools: Edit, Write, NotebookEdit`. Ships `references/examples.md`.
- **`trim-initial-bundle`** (`skills/trim-initial-bundle/`). Finds heavy vendor libraries on a React + Vite app's initial load that only lazy routes need, from the built `dist` with the bundled `scripts/analyze-initial-load.mjs`; applies the fix on approval and verifies against a rebuild. Vite, Rollup and Rolldown only. `allowed-tools: Bash, Read, Edit, Write, Grep, Glob, WebFetch`. Ships `references/`.
- **`fix-bug`** (`skills/fix-bug/`). Root-cause-first debugging (named `systematic-debugging` until 2026-12-01): a reproduction loop first, ranked hypotheses tested one at a time, the fix behind a failing test; after 3 failed fixes it stops and questions the approach. In a repo with `openspec/specs/` it decides whether the fix needs an OpenSpec change. Windows-clean. `allowed-tools: Read, Grep, Glob, Bash, Edit, Write`. Ships `references/`. Adapted from `obra/superpowers` and `mattpocock/skills` (MIT).
- **`session-handoff`** (`skills/session-handoff/`). Creates and resumes handoff documents under `.claude/handoffs/` with stdlib Python scripts: create, validate (blocks on a detected secret or a quality score below 70), list, and check staleness. No tool restrictions. Ships `references/` and its own `README.md`.
- **`verify-frontend-change`** (`skills/verify-frontend-change/`). Verifies a frontend change in a real Chrome through the Chrome DevTools MCP server: open the route, use the changed behavior, console gate, performance trace. Any failure means fix and rerun from Step 1; without the MCP server it reports the change unverified. No tool restrictions. Ships `references/`.
- **`plan-eng-review`** (`skills/plan-eng-review/`). Reviews a written implementation plan before any code: scope, a reuse check, architecture, code quality, tests, performance; verdict `APPROVED`, `APPROVED WITH CHANGES` or `NEEDS REVISION`. Every finding quotes its evidence, and a changed behavior with no covering test always gets a required regression test. Its only write is the plan file's `## ENG REVIEW REPORT` section. `disallowed-tools: Edit, NotebookEdit`. Ships `references/review-dimensions.md`. Adapted from `garrytan/gstack` (MIT).
- **`document-generate`** (`skills/document-generate/`). Writes Diataxis documentation files after reading the code and its tests; writes nothing before the partition plan is approved; every example is executed, traced, or labeled illustrative. Never edits `CLAUDE.md` or `AGENTS.md` and never commits (workflow rules; no `disallowed-tools`). Ships `references/`. Adapted from `garrytan/gstack` (MIT).
- **`coding-standards`** (`skills/coding-standards/`). Behavioral reuse-before-build ladder for new TypeScript/Node and C#/.NET code, plus precise types, specific error classes and C# async rules; asks before adding a dependency. Produces no files. It is the canonical copy of the `## Coding standards` block in Mi9 repo `CLAUDE.md` files. No tool restrictions.
- **`repo-change-summary`** (`skills/repo-change-summary/`). Monthly change totals for a git repo across all branches (lines, files, commits, PRs, authors) from `scripts/summary.sh`, printed as Markdown and written as HTML. `scripts/multi-summary.sh --group` rolls up a group of repos, `--per-author` adds an activity table, `--email` sends a PDF (`--email-dry-run` previews). `allowed-tools: Bash`. Ships `references/emailing.md`.
- **`verify-implementation`** (`skills/verify-implementation/`). Post-implementation gate: checks finished work against its claim of done (acceptance criteria, plan, ticket, PR description or an agent's report), the diff first, mutation proofs on new tests, the project's gates re-run, and fixes what it finds in separate commits. Verdict `CLEAN`, `FIXED` or `NEEDS ATTENTION`. Never pushes or opens a PR. `model: opus`. Ships `references/`.
- **`pr-review`** (`skills/pr-review/`). Reviews a Bitbucket pull request end to end through the Composio MCP tools: a pinned checkout of the head commit, a parallel diff pass with a validation subagent per finding, claim verification, and the repo's own gates. Writes `docs/reviews/pr-review-{repo}-{pr_number}.md` and posts one comment without asking (`--no-comment` skips it; `--re-review full|new-commits` re-reviews with no question, for `claude -p`). Read and comment only, no links in the comment, Bitbucket only. `model: opus`, `disallowed-tools: Edit, NotebookEdit`. Ships `references/` and `scripts/`.
- **`pr-review-loop`** (`skills/pr-review-loop/`). Starts on `/pr-review-loop <pull request URL>` or on a request for the review and the fixes ("review and fix PR 29"), never unasked: repeats `pr-review` on an open Bitbucket pull request, 5 rounds at most, until a review has nothing open. Each round a new desktop app session reviews and posts every finding; the lead session checks each one, fixes the valid ones in one commit, runs the repo's checks, pushes, replies with the outcomes and the open counts, and archives the review session after copying its report. Never reviews its own fixes, never merges, approves or force-pushes. Needs the desktop app and Composio; stops without them. No tool restriction and no model pin. Ships `references/reviewer-brief.md`.
- **`execute-change`** (`skills/execute-change/`). Manual-only (`/execute-change "<plan-brief path | free-text idea>"`) autonomous run of a plan brief in an OpenSpec repo: the OpenSpec change, `plan-eng-review`, one implementer subagent per task group, `verify-implementation`, a simplification pass, `openspec validate --strict`, stop. A full or light route is chosen at Step 0. The lead never edits source and resumes from `<plan path>.ledger.md`. Never deploys, pushes, opens a PR or archives. Also installed as a plugin for its subagent-watching hooks (`hooks/execute-change-watch.py`, `hooks/sweep-worktree-processes.ps1`). Ships `references/` and `scripts/stall-watcher.sh`.
- **`clear-and-short`** (`skills/clear-and-short/`). Behavioral reply style: the fewest words in simple, correct English; it cuts which facts are stated, never the grammar. A voice-only ask turns on the simple-English and no-AI-tells rules without the length rules. Chat replies only. Also installed as a plugin: the `UserPromptSubmit` hook `hooks/clear-and-short-trigger.py` applies the voice rules on the first prompt of each interactive session (`CLEAR_AND_SHORT_NO_DEFAULT` turns that off). Adapted from `juliusbrussee/caveman` (MIT).
- **`unslop`** (`skills/unslop/`). Edits human-facing prose to remove 41 patterns of AI writing, with a what-not-to-flag list and a keep-the-author's-voice rule. Never code, comments, commit messages or chat replies (`clear-and-short` owns replies); never changes facts, numbers or technical terms. Adapted from `cursor/plugins` pstack and `blader/humanizer` (MIT).
- **`delegation-prompt`** (`skills/delegation-prompt/`). Writes one paste-ready prompt that briefs a different session or person on a follow-up job. Checking mode withholds this session's conclusions; extending mode hands them over. Every carried fact traces to a source; never a secret. Not for continuing the same work later (`session-handoff`).
- **`session-cleanup`** (`skills/session-cleanup/`). After work is merged, removes what this session created (branches, plan documents, spec artifacts, scratch files, processes) and reports everything else. The ownership test comes first, then recoverability (a remote check before each delete; a squash merge makes `git branch -d` unreliable). Never deletes a remote branch, never removes a dirty worktree under a batch confirmation, and single-quotes every branch name. No tool restrictions.
- **`dead-code-removal`** (`skills/dead-code-removal/`). Re-checks a dated dead-code analysis with parallel read-only subagents, then deletes what is still statically proven dead, one plan step per commit, in a worktree at a base commit the user picks, with the project's gates after every step. Never fixes a gate failure forward; never commits or pushes without approval. `model: opus`. Ships `references/`.
- **`windows-disk-cleanup`** (`skills/windows-disk-cleanup/`). Measures what fills a Windows disk with the read-only `scripts/Measure-DiskUsage.ps1` and sorts large items into safe to delete, cache, shrink, your call, and do not delete. The agent never deletes: the user runs the given commands or `scripts/Clear-DiskSpace.ps1`. Re-measures afterwards. Ships `references/locations.md`.
- **`pr-review-request`** (`skills/pr-review-request/`). Writes the Google Chat message that asks colleagues to review open pull requests: the fixed team header, then two plain paragraphs (why, and what was done) with no file names, written to read like a person typed them, about 150 words. Reviews nothing and posts nothing. Every claim traces to the PR, its diff, the ticket or the user. Never says an AI tool wrote or reviewed the code. `disallowed-tools: Edit, Write, NotebookEdit`. The worked example is invented; never put a real pull request there.
- **`start-ticket`** (`skills/start-ticket/`). Creates the branch `<prefix><KEY>-<slug>` for a Jira ticket (summary and type from Composio `JIRA_GET_ISSUE`, base branch from the repo's `CLAUDE.md`), in this checkout or in a new worktree under `<repo folder>.worktrees/<KEY>` with dependencies installed and the session moved there. Uses `--no-track` and `core.longpaths=true`. Never pushes, commits, changes the ticket or deletes anything. `disallowed-tools: Edit, Write, NotebookEdit`.

## Removed skills

`scaffold-claude`, `test-driven-development`, `retro` and `health` were removed on 2026-11-24 because they were not used. `sonar-issue-check` and `sonar-issue-fix` were removed on 2026-12-10 because the team no longer uses SonarQube. To restore one, run from the repo root:

```
git restore --source=$(git log --diff-filter=D --format=%h -1 -- skills/<name>/SKILL.md)^ -- skills/<name>
```

Restore its `README.md` table row and section, its bullet in this file, and its `.claude/rules/skill-<name>.md` when it had one, from that same commit (`git show <commit>^:README.md`), then follow the Contributing rules below.

## Contributing

1. Create or edit a directory under `skills/<skill-name>/`. Include a `SKILL.md`; put long-form reference docs under `references/`. **The frontmatter must parse under a strict YAML parser** (`python -c "import yaml,sys; yaml.safe_load(open(sys.argv[1]).read().split('
---')[0].lstrip('-
'))" skills/<name>/SKILL.md`): write the `description` as a `>-` block scalar, never as a plain one-line scalar, because a colon followed by a space anywhere in the text (`...need removing: "clean up"...`) is a nested mapping to YAML. Claude Code's own loader tolerates that and registers the skill, so nothing looks wrong locally, but `npx skills add` rejects the file with `YAML parse error: Nested mappings are not allowed in compact mappings` and reports `No matching skills found`, and the skill is unshipped for everyone else. `session-cleanup` was in that state from 2026-09-04 to 2026-09-16. Skill eval fixtures live under repo-root `evals/<skill-name>/`, never inside the installable skill folder — they are development material `npx skills add` does not install.
2. **When adding (or renaming/removing) a skill, update ALL catalog docs in the same change — this is mandatory, not optional:**
   - `README.md` — add a row to the **Skills at a glance** table *and* a full per-skill section (mirror the existing format: *what it does*, *use it for*, *triggers on*, *what it does not do* / *what it produces*, *install*, *full definition* link). The README is how consumers discover skills — an undocumented skill is effectively unshipped.
   - This `CLAUDE.md` — add a short bullet to the **Current skills** list above: what the skill does, what it writes, its never-rules and its frontmatter choices, in about 3 to 6 lines.
   - `.claude/rules/skill-<name>.md` — the full notes: decisions, history, eval results. Give it `paths:` frontmatter for `skills/<name>/**` and `evals/<name>/**`, so Claude Code loads it only when it reads or edits those files. Copy the format of an existing rule file. Put new history there, never in this file: Claude Code warns when the instruction files loaded at startup add up to more than 150,000 characters, and this file alone was 141,000 characters before the split on 2026-12-11.
   - Keep the table-row count, the `## ` section count, the `skills/` directory count, and the `.claude/rules/skill-*.md` file count in agreement.
3. Open a PR against `main`. Teammates pick up changes on their next `npx skills add … --skill <name>`.

There are no versions to bump and no catalogs to update — `npx skills add` always pulls the current state of the branch it points at.

## Distribution mechanism

Two mechanisms, with a split worth stating plainly.

Almost every skill installs with `npx skills add`, which copies one `skills/<name>/` tree into `~/.agents/skills/<name>` and symlinks that into `~/.claude/skills/<name>`. It installs skill files and nothing else, so an edit here does not reach an installed skill until the command runs again.

A skill that also needs a non-skill component — hooks, agents, MCP servers, LSP — is published as a plugin as well, through `.claude-plugin/marketplace.json`. There are two entries today, both with `"source": "./"`: `clear-and-short`, for its `UserPromptSubmit` hook, and `execute-change`, for the three hooks that watch its subagents. `hooks/README.md` covers what each hook does and how a teammate installs it.

```
claude plugin marketplace add Mi9-LLC/agent-skills
claude plugin install clear-and-short@mi9-agent-skills
claude plugin install execute-change@mi9-agent-skills
```

**Both entries declare their hooks inline**, as a `"hooks"` object mapping hook event names to matcher arrays. There are two reasons, and both matter. First, a marketplace entry rejects a hooks file path — the CLI's own error text starts `hooks: the file-path and array forms are not yet supported in a marketplace entry.` and then names the two supported forms, the plugin's own hooks file or an inline object. Second, a hooks file auto-loads from the *plugin root*, and both entries share the repo root as their plugin root, so one hooks file there would load into **both** plugins — installing `execute-change` alone would have silently registered the `clear-and-short` `UserPromptSubmit` hook as well.

The earlier Bitbucket-hosted `mi9-plugins` marketplace was retired because the Claude Code TUI's `/plugin install` flow hit a "source type not supported" bug that blocked teammates from installing through the UI. The marketplace came back on 2026-08-27 to carry the hooks, this time from GitHub. If that bug returns, move the plugins to a second repo rather than dropping the hooks.

Do not install one skill both ways on the same machine. Two copies register under the same name, and only the plugin carries the hooks.

## Agent skills

### Issue tracker

Issues live as local markdown files under `.scratch/<feature-slug>/` in this repo (gitignored — not published). See `docs/agents/issue-tracker.md`.

### Triage labels

The five canonical roles, each label string equal to its name. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `CONTEXT.md` + `docs/adr/` at the repo root. See `docs/agents/domain.md`.

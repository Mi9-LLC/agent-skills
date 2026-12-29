# Mi9 Skills

Mi9 LLC public catalog of [Claude Code](https://claude.com/claude-code) Agent Skills.

> **⚠️ Trust before you run.** A skill is instructions plus, sometimes, scripts that Claude Code executes and files it reads on your machine. Read a skill before installing it. Each section below states exactly what the skill touches (most are read-only; a few edit code, hit the network, or create a branch).

## How these skills work

**What a skill is.** A folder under `skills/<name>/` containing a `SKILL.md` — YAML metadata (`name`, a `description` that tells Claude *when* to use it, and an optional `allowed-tools` list) plus a Markdown playbook Claude follows. `allowed-tools` only pre-approves those tools (skips permission prompts) — it doesn't restrict what the skill can use. A skill that promises restraint (e.g. read-only, no shell) declares `disallowed-tools` instead, which removes those tools from Claude's pool while the skill is active — the restriction clears on your next message, so it guards the activating turn rather than a whole multi-turn flow (a permanent block needs a permission deny rule). Some skills also ship `references/` docs or a `scripts/` helper.

**Install one** into the current project — it lands in your agent's skills directory (`.claude/skills/<name>/` for Claude Code):

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill <skill-name>
```

Add `-g` (`--global`) to install once at the **user level** instead, available in every project:

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill <skill-name> -g
```

Re-run either command anytime to update — it always pulls the current state of the branch; there are no versions to manage. The installer writes to whichever agent it detects; if a skill doesn't show up, confirm it landed under your Claude Code skills path and not a neutral `.agents/skills/` location.

**Two skills are also published as plugins.** `npx skills add` installs skill files and nothing else, so a skill that needs a hook cannot arrive that way. `clear-and-short` needs a `UserPromptSubmit` hook to switch on reliably, and `execute-change` needs three hooks that watch its subagents — so both are published as plugins as well:

```
claude plugin marketplace add Mi9-LLC/agent-skills
claude plugin install clear-and-short@mi9-agent-skills
claude plugin install execute-change@mi9-agent-skills
```

Install either skill this way **instead of** `npx skills add`, not as well: both register a skill under the same name, and only the plugin carries the hooks. Each plugin declares its own hooks inline in its `.claude-plugin/marketplace.json` entry — a marketplace entry rejects a hooks file path, and a hooks file at the repo root would load into both plugins, because both entries use the repo root as their plugin root. See [`hooks/README.md`](hooks/README.md).

**Two ways to run an installed skill:**
1. **Just talk.** Claude reads every installed skill's description and auto-activates the one that matches what you're doing. The **"Triggers on"** lines below are the phrases that fire each skill.
2. **Call it by name.** Type `/<skill-name>` to invoke it explicitly. A few skills are **manual-only** (they never auto-activate) and run *only* this way — each says so under **"How to run."**

**Check "Requirements" first.** Several skills need something in place before they work — a token, a production build, a deployed URL, the `gh` CLI, a clean git tree. If a skill seems to do nothing, it's almost always a missing requirement.

## Skills at a glance

### Planning and design

| Skill | What it does |
|---|---|
| [`start-ticket`](#start-ticket) | Starts work on a Jira ticket: reads its summary and type through Composio, takes the base branch from the repository's `CLAUDE.md`, and creates `feature/<KEY>-<slug>` or `bugfix/<KEY>-<slug>` from `origin/<base>` with no upstream, in the current checkout or in a new worktree under `<repo folder>.worktrees/<KEY>` with dependencies installed and the session moved into it. The key sits right after one letters-only prefix, where the commit hooks and the Jira LOC Sync app read it. Never pushes, commits or changes the ticket. |
| [`new-feature`](#new-feature) | Investigative Q&A workflow that turns a fuzzy feature request into a fully-specified design *before* any code is written: researches the code + current best practices, then surfaces every ambiguous decision as categorized questions with `[REC]`-marked defaults, one category per message, until zero ambiguity remains. Design-only. |
| [`plan-eng-review`](#plan-eng-review) | Pre-implementation review gate for a *written* implementation plan — scope challenge, what-already-exists reuse check, four review dimensions (architecture / code quality / tests / performance), evidence-gated findings, then a verdict plus a `## ENG REVIEW REPORT` spliced into the plan file (terminal-only when the plan has no file on disk). Never implements the plan. |
| [`convert-plan-to-feature`](#convert-plan-to-feature) | Decompose an approved plan into a folder of independently-trackable per-feature spec files — `REQUIREMENTS.md` index + one `features/NN - <name>.md` per unit of work, each with requirements, steps, interface contract, acceptance criteria, and dependencies. |
| [`execute-change`](#execute-change) | Autonomous end-to-end execution of a plan brief — or a free-text idea, which first gets a design interview (in rounds, until no decision is open; repo facts looked up, not asked; project terms sharpened against `CONTEXT.md`, ADRs offered sparingly) and a user-approved brief — in an OpenSpec-managed repo: one lead session drives author-change → review gate → apply changes → implement → audit → simplify via fresh per-step subagents, takes one of two routes chosen at preflight (the lead proposes from six signals in the brief, you confirm): the full route, or a light route (author the change without a `design.md`, then implement and audit, with no engineering review and no simplification pass) for a brief that carries its own test plan and is either engineering-reviewed or shows none of the four risk signals, pauses with a phone push only when it needs the user (a decision, or a failure it may not resolve alone), commits per checkpoint on the branch and in the run root you pick at a blocking preflight question — the current branch and checkout (recommended), the run's own branch in that checkout, or a dedicated git worktree (only the worktree leaves your main working tree untouched and lets several plans run concurrently on one repo), and stops after the local commits — never deploys, never opens a PR. Installed as a plugin it also gets a heartbeat: three hooks log every subagent start, stop, and notification to `.claude/` in the directory you started the session in, a background watcher reads that log and speaks only when it goes quiet or a subagent asks for permission, and a Windows-only process sweep kills the build and test processes a finished subagent left behind. **Manual-only** (`/execute-change`). |
| [`anti-sycophancy`](#anti-sycophancy) | Behavioral mode for review/feedback/decision asks. Argues the opposing case first, names untested assumptions, refuses reflexive agreement. Produces no files or reports. |

### Cross-model design and review

| Skill | What it does |
|---|---|
| [`design-author`](#design-author) | Writes `proposal-v1.md` for one feature from `docs/design/<feature>/brief.md` and the code the brief names, with numbered sections, facts labelled apart from assumptions, concrete contracts, failure modes, alternatives, migration and tests. Never invents a missing brief and writes no implementation code. |
| [`design-review`](#design-review) | Independent review of the latest `proposal-vN.md` by a model that did not write it. Writes one file, `review-vN.<model>.md`, with numbered findings (`R<N>-nn`) and a last line `VERDICT:` with `BLOCK`, `REVISE` or `ACCEPT`, and edits nothing else. |
| [`design-reconcile`](#design-reconcile) | The proposal's author answers every review finding with `ACCEPT`, `PARTIAL`, `REJECT` or `NEEDS-EVIDENCE` and a reason, appends the round to `decision-log.md` first, then writes the next `proposal-vN.md`. Never approves the design. |
| [`implementation-author`](#implementation-author) | Implements `proposal-approved.md` as the feature's only code writer: writes `implementation-plan.md` with small dependency-ordered phases, then builds one phase at a time and ticks a task only when type-check, lint and tests pass. Stops and asks when the code cannot follow the design. |
| [`implementation-review`](#implementation-review) | Independent review of a branch against `proposal-approved.md` by a model that did not write the code: conformance per design section, undesigned additions, bugs, and a test for each acceptance criterion. Writes one file, `implementation-review-<short-sha>.<model>.md` (or prints to stdout in CI), and fixes nothing. |

### Writing and checking code

| Skill | What it does |
|---|---|
| [`coding-standards`](#coding-standards) | Reuse-before-build ladder for new TypeScript/Node and C#/.NET code — built-in/standard library first, then (C#) first-party `Microsoft.Extensions.*`, then a library the project already uses, custom code last; precise types, specific error classes, doc comments. Asks before adding any dependency. Behavioral only — produces no files. |
| [`fix-bug`](#fix-bug) | Root-cause-first debugging discipline: investigate before fixing, test one hypothesis at a time, fix the cause behind a failing test, and after 3 failed fixes stop and question the architecture. .NET + JS examples. |
| [`verify-implementation`](#verify-implementation) | Post-implementation gate: adversarially verifies finished work against whatever claims it is done — audits the report against the actual diff, re-derives every acceptance criterion, reads every new test body and re-runs mutation proofs to catch tautological guards, re-runs the project's own gates — then **fixes what it finds** on the branch in dedicated commits. Pins `opus` (the latest Opus). |
| [`verify-frontend-change`](#verify-frontend-change) | Never calls a UI change done from a clean edit alone — starts the dev server, opens the affected page in Chrome (via the Chrome DevTools MCP server), interacts with the change, gates on zero new console errors, records a performance trace. Any failure is fixed and the loop rerun from the top. |
| [`dead-code-removal`](#dead-code-removal) | Re-checks a dated dead-code analysis and its removal plan against the code as it stands today with parallel read-only agents, writes fresh VALID / CHANGED / INVALID / GONE verdicts into the plan and a new re-check file, shows the checked plan for approval, then deletes what is still statically proven dead, one plan step per commit, in a dedicated git worktree, with the project's own gates run after every step and no commit without approval. |
| [`trim-initial-bundle`](#trim-initial-bundle) | Find and defer vendor libraries that bloat a React + Vite app's initial JS load but are only needed behind lazy routes — shrinking first-load size, LCP, and TTI. Decides everything from the *built* `dist`, diagnoses the leak, fixes on approval, verifies against artifacts. Vite/Rollup/Rolldown only. |
| [`update-dependencies`](#update-dependencies) | Research-first dependency updates for any JS/TS project (npm/pnpm/yarn/bun, single-package or monorepo). Reads real release notes, migrates code, verifies with quality gates. **Manual-only** (`/update-dependencies`). |

### Security

| Skill | What it does |
|---|---|
| [`security-vulnerability-scan`](#security-vulnerability-scan) | [OWASP Top 10:2025](https://owasp.org/Top10/2025/) static scan of any codebase; writes `audit/<YYYY-MM-DD>/report.md`. Read-only on your source. |
| [`live-app-security-audit`](#live-app-security-audit) | Runtime audit of a deployed live URL — headers, TLS, bundle secrets, localStorage tokens, open endpoints, login rate-limit, account enumeration; writes `audit/<YYYY-MM-DD>/live-audit.md`. Authorization-gated. |

### Pull requests

| Skill | What it does |
|---|---|
| [`pr-review`](#pr-review) | Reviews a Bitbucket pull request end to end through the Composio MCP tools: pins a throwaway checkout of the PR head so line numbers cannot move, runs a parallel diff pass (`CLAUDE.md` compliance + bugs) whose every finding a separate subagent has to confirm, then a verification pass that settles the claims in the commit messages and the description against primary sources. Writes `docs/reviews/pr-review-<repo>-<n>.md` and posts one self-contained summary comment without asking. Read and comment only; Bitbucket only, never GitHub. Pins `opus` (the latest Opus). |
| [`pr-review-loop`](#pr-review-loop) | Repeats `pr-review` on an open Bitbucket pull request and fixes the valid findings between the rounds. Each round a new Claude Code session posts every finding; the session you started checks each one against the code, fixes the valid ones, pushes, and replies with the outcome of each finding. Archives each review session when its review is posted. Stops when a review has nothing open, after 5 rounds at most. Starts only when you ask for the review and the fixes; desktop app only. Never merges, approves or force-pushes. |
| [`pr-review-request`](#pr-review-request) | Writes the Google Chat message that asks colleagues to review one or more open pull requests: the team header (ticket and title line in bold, one mention line, one link line per pull request) followed by two short plain paragraphs, why the change was made and what was done, written to read like a person typed them and with no file names. Every number, limit and reason is read from the pull request, its commits, its diff or the ticket; nothing is guessed. Output is one code block to paste; it posts nothing and writes no file. It does not review the pull request (that is `pr-review`). |

### Documentation and writing

| Skill | What it does |
|---|---|
| [`document-generate`](#document-generate) | Writes Diataxis documentation files (tutorial / how-to / reference / explanation) for a named feature, module, or project — end-to-end codebase archaeology first, a partition plan approved before any file is written, every example executed, traced, or labeled illustrative. Never edits `CLAUDE.md`/`AGENTS.md`, never commits. |
| [`unslop`](#unslop) | Edits human-facing prose (docs, READMEs, posts, emails, PR descriptions) to remove 41 catalogued AI-writing patterns — puffery, AI vocabulary, "not just X, but Y", forced groups of three, em-dash/colon/bold overuse, title-case headings, chatbot phrases, filler, hedging, abstract metaphor nouns, passive voice, feeling-words in place of facts, fake deep truth ("at its core", "the real question is"), fake-candid openings ("Honestly?", "Here's the thing"), objections nobody raised, rejected fake alternatives, and rows of dramatic fragments. A "what not to flag" list keeps it off writing that was never machine-written (one em dash, curly quotes from a word processor, one short sentence for emphasis, a watched phrase inside a quotation). Keeps meaning, facts, numbers, and technical terms. Not for code, comments, commit messages, or chat replies (the length, wording, and AI tells of a reply belong to `clear-and-short`). Produces no files of its own; edits the text it is given. |
| [`clear-and-short`](#clear-and-short) | Behavioral mode that cuts the word count of Claude's replies and keeps them in simple English — drops preamble, tool-call narration, restated questions, repeated facts, option surveys, and closing summaries; prefers the common word, short sentences, and no idioms; keeps full sentences, articles, negations, numbers, and code verbatim; asks questions with numbered options so the user can answer with one number. A second entry point takes the voice-only asks ("humanize your responses", "remove the AI tells", "your replies sound like ChatGPT"): the AI-tells and simple-English rules switch on and the length caps stay off, because that request is for a different voice, not for less content. Steps back to full prose for security warnings, destructive-action confirmations, and hand-followed step lists. Produces no files. |
| [`delegation-prompt`](#delegation-prompt) | Writes a paste-ready prompt that briefs a different session, agent, or teammate to do a follow-up job on work this session just finished (review the PR, test it under load, port the fix to a sibling repo). Picks a mode first: **checking** withholds this session's conclusions so the reviewer verifies instead of agreeing; **extending** hands over everything already settled. Every fact traced to its source or marked unknown; environment traps and ground rules always included; never a secret. Produces no files. |

### Sessions, reports and cleanup

| Skill | What it does |
|---|---|
| [`session-handoff`](#session-handoff) | Create and resume handoff documents for transferring work between AI agent sessions — bundled Python scripts scaffold the document, validate it (secret scan + completeness score), and grade staleness before a resume. Writes under `.claude/handoffs/`. |
| [`session-cleanup`](#session-cleanup) | Deletes the branches, plan documents, spec artifacts, scratch files, and background processes a finished session created, and nothing else. Two questions decide every deletion: is it mine, and is it recoverable. Content beats ancestry after a squash merge (`git branch -d` refuses a branch whose work already shipped); a commit on no remote branch is treated as load-bearing; anything this session did not create is reported, not removed. Behavioral only. |
| [`repo-change-summary`](#repo-change-summary) | Deterministic per-month change totals for a git repo across **all** branches — lines added/deleted, total churn, distinct files, file-touches, commits, PRs merged, authors — as a Markdown table plus a styled HTML report; a companion multi-repo mode rolls up a named group of repos into one combined report. Bundled POSIX-shell scripts; each commit counted once, merges excluded. Optionally emails the report as a PDF attachment, preview-first. |
| [`windows-disk-cleanup`](#windows-disk-cleanup) | Finds what fills a Windows disk with a read-only PowerShell script that reports both the size files claim and the space they really take, sorts every large item into safe to delete / caches / shrink / your call / do not delete, and gives the commands; never deletes anything itself. Checks each claim first (program really uninstalled, Temp named by full path, unreadable folders reported as not checked), and re-measures after you run the commands. |

## Recommended workflow — from idea to verified code

This is one workflow, not a mandate: a way the catalog's planning and verification skills chain end to end for a substantial feature or initiative, shared because it works well in practice. Every step is independently useful — run the whole chain for large work, a single step for a small task, or just the pieces that fit how you already work. Each skill fires implicitly (describe the work and the matching skill launches on its own) or explicitly (start the message with `/<skill-name>`) — see "How these skills work" above. In an OpenSpec-managed repo the whole single-model chain is **one command** — start with the automated path; the manual path serves every other repo and the runs you want to drive stage by stage yourself; and the cross-model path brings in a second model family to review both design and code.

```
OpenSpec repos    /execute-change "<idea or brief>" — design interview → review gate → implement → audit → simplify, unattended
all other repos   new-feature → plan mode → plan-eng-review → convert-plan-to-feature → implement → verify-implementation → /simplify
                    (design)     (the plan)  (pre-code gate)      (decomposition)                    (post-code gate)        (cleanup)
cross-model       design-author → design-review ↔ design-reconcile → approve → implementation-author ↔ implementation-review
  (any repo)        (proposal)     (up to 2 rounds, other model)   (by hand)     (phased + gates)       (conformance, other model)
all three         session-cleanup — delete the branches, worktrees, plan briefs, spec artifacts, scratch files and processes the run created
```

### The automated path — OpenSpec-managed repos (start here)

One command runs the journey end to end. [`/execute-change "add CSV import to the orders page"`](#execute-change) starts from the raw idea: it runs its own design interview (research dossier first, then categorized questions with `[REC]`-marked defaults, asked in rounds until no decision is open — facts from the repo are looked up, not asked), drafts the plan brief with its glossary and ADR sections, and waits for your approval — nothing executes on an unapproved brief. Already have a plan? Hand it the brief instead — `/execute-change "docs/up next/<name>-plan.md"` — written however you like, including via manual steps 1–2 below.

From the approved brief on, everything is agent-driven: it authors the OpenSpec change (the change's `tasks.md` is the decomposition — the OpenSpec counterpart of `convert-plan-to-feature`), runs `plan-eng-review` inside itself against the change artifacts (the gate is not skipped — it moves inside the automation), puts open decisions to you as batched questions (phone push via Remote Control), implements task group by task group, audits with `verify-implementation`, runs a simplification pass, and commits per checkpoint on the branch and in the directory you pick at a blocking preflight question — the current branch and checkout (recommended), the run's own branch there, or a dedicated git worktree. It stops after the local commits — deploy, archive, and PR remain yours, and so does what the run leaves on disk: the ledger, the reports folder, the plan brief, and the run branch or worktree. [`session-cleanup`](#session-cleanup) removes those, and reports anything it finds that the run did not create.

### The manual path — repos without OpenSpec, or when you drive each stage yourself

`execute-change` cannot run its pipeline outside an OpenSpec-managed repo (`openspec/config.yaml` at the root, or a store the CLI resolves); finding one is a blocking preflight question offering to stop and work without the skill (recommended) or to run `openspec init` here first, so everywhere else this is the single-model chain — and every skill in it stays independently useful; the automated path invokes the same gates internally:

1. [`new-feature`](#new-feature) — design before code. Turns a fuzzy request into locked design decisions: it researches the code and current best practices first, then asks categorized questions with a recommended default on each — nothing is assumed.

   ```
   You: I want to add CSV import to the orders page
   Claude: (after reading the auth + orders code) Category A — processing model:
     A1. (a) sync in the request   (b) [REC] async job — files can be large
     A2. Duplicate rows: (a) [REC] reject the file with a row report   (b) skip silently
   Confirm A1–A2 — or say "agreed with all recommended".
   ```

2. **Plan mode** (built into Claude Code) drafts the implementation plan from the locked decisions. Each phase gets a model recommendation — quality first: Opus is the default; a cheaper model only for clearly mechanical work.

3. [`plan-eng-review`](#plan-eng-review) reviews the written plan before any code is written and ends in a verdict.
4. [`convert-plan-to-feature`](#convert-plan-to-feature) decomposes the approved plan into per-feature spec files, each with its own checkbox acceptance criteria, a quality-first suggested model (Opus by default, a cheaper tier only for clearly mechanical work, every assignment re-reviewed in a second pass for underestimation), and a parallel group marking which features can be implemented concurrently.
5. **Implement** — one subagent per feature file (or a developer working by hand from the spec), each on the model its feature file suggests. When agents implement, this is the **last prompt you type** in the chain: steps 6 and 7 are not separate prompts — the prompt below launches them automatically. They keep their own step numbers because each is also a standalone skill, usable outside this chain:

   ```
   Implement every feature in docs/plans/csv-import/ — do not skip any.
   One subagent per feature, each on the model its feature file suggests.
   Proceed parallel group by parallel group, as marked in REQUIREMENTS.md,
   running the features within a group concurrently. As each feature
   completes, launch a background review of it with verify-implementation
   and let it fix what it finds. When every feature is verified, run
   /simplify over the combined changes.
   ```

   (No need to specify a review model — `verify-implementation` pins Opus 5 itself.)
6. [`verify-implementation`](#verify-implementation) adversarially verifies each claim of doneness against the code and fixes what it finds. In the chain, the step-5 prompt launches it per feature; standalone, point it at any claim of doneness — a PR, a ticket marked complete, an agent's report. The feature files from step 4 are its highest-preference input — their acceptance criteria are exactly what it verifies against.
7. **`/simplify`** (built into Claude Code, not part of this catalog) cleans up the verified code — reuse, simplification, efficiency. In the chain, the step-5 prompt runs it at the end; it also works anytime on its own. Re-run your quality gates after it edits.
8. [`session-cleanup`](#session-cleanup) removes what the work left behind — the branch, the plan or feature files if your repository's convention is to delete them once implemented, scratch files, and any process an agent started. It deletes only what the session created; a stale branch or a plan document belonging to someone else is reported instead, and a commit that exists on no remote branch is never deleted. Run it once the code is merged.

The two gates are deliberate counterparts: `plan-eng-review` catches problems while they are still words; `verify-implementation` catches them once they are code — on the manual path you run each yourself; on the automated path `execute-change` runs both for you.

### The cross-model path — when a second model family reviews design and code

Use this path when an independent model family should review both the design and the code before merge, such as CDC, tenancy, or contract changes. It works in any repository, with or without `openspec/`. One model runs [`design-author`](#design-author), [`design-reconcile`](#design-reconcile), and [`implementation-author`](#implementation-author); the other model runs [`design-review`](#design-review) and [`implementation-review`](#implementation-review) in a clean checkout or separate git worktree; and a person approves `proposal-approved.md` before implementation starts. The two tools hand off only through committed files in `docs/design/<feature>/`, which stay in the repository as design history while [`session-cleanup`](#session-cleanup) applies only to branches, worktrees, scratch files, and processes. See the [prompt guide](docs/guides/Cross-model%20design%20and%20review%20skills%20prompt%20guide.md) and the full-size [workflow diagram](docs/guides/Cross-model%20design%20and%20review%20skills%20workflow.svg), or click the diagram below on GitHub to open it at full width.

![Cross-model design and review workflow](docs/guides/Cross-model%20design%20and%20review%20skills%20workflow.svg)

---

## `start-ticket`

**What it does.** Creates the branch for one Jira ticket, so the work starts from the right base branch with the key where the tools that read it look for it. It reads the ticket's summary, type and status through the Composio MCP server (`JIRA_GET_ISSUE`), runs `git fetch origin`, and takes the base branch from the repository's `CLAUDE.md` (the working branch when the file names both a working branch and a production branch); when `CLAUDE.md` names none, it asks, with `develop` recommended when `origin/develop` exists. When the fetch fails, it keeps using the `origin/` branches and says they may be out of date. The branch name is `<prefix><KEY>-<slug>`: the prefix from the repository's branch-name rule, otherwise `bugfix/` for a Bug and `feature/` for every other type, and a slug of at most 5 words and 40 characters from the summary, with any other Jira key in the summary removed. The key comes right after one letters-only prefix because both versions of the repositories' `.githooks/prepare-commit-msg` hook find it there (one takes the first `STF-<digits>` anywhere, the other a key of any project at the start or right after one letters-only prefix), and the Jira LOC Sync app takes the first known key. A `CLAUDE.md` rule for `agent/` branches is for automated runs such as `/execute-change`, so a ticket the user starts gets `feature/` or `bugfix/` in both modes. When the repository's hook reads only STF keys and the key is from another project, it says commits will get no `[KEY]` prefix. It then asks where to work: a new branch in this checkout (`git switch --no-track -c`), or a new git worktree at `<parent of main repository folder>/<repo folder>.worktrees/<KEY>` (`git -c core.longpaths=true worktree add --no-track -b`), recommended when the tree has uncommitted changes. In a worktree it installs dependencies (the command the repository's `CLAUDE.md` names, otherwise by lockfile), lists the git-ignored files such as `.env` that the worktree does not have, and moves the session into the worktree with `EnterWorktree`; when that is refused, it prints the `cd` and `claude` lines to start a new session there. An existing local or `origin` branch for the same key is offered instead of a new one, and goes through the same where-to-work question and the same stop for uncommitted changes. It ends with a short report: branch, start point and SHA, folder, install result, `git push -u origin <name>` for the first push, and the next skill (`/fix-bug` for a Bug; otherwise `/execute-change "<Jira ticket text>"` in a repository with `openspec/`, `/new-feature` without it).

**Requirements.** git. The Composio MCP server with an active Jira connection is optional: without it the skill asks for the ticket's summary and type instead of guessing them.

**How to run.** `/start-ticket <JIRA-KEY>`, or ask in plain words ("start work on STF-1234"). It asks whether to work in this checkout or in a new worktree, unless the request already says which ("start STF-1234 in a worktree"). Declares `disallowed-tools: Edit, Write, NotebookEdit`: it writes no files and works through git commands only.

**Use it for.** The first step of every Jira ticket, before `/new-feature` or `/fix-bug`, which work on whatever branch is checked out when they start.

**Triggers on phrases like.** "start STF-1234", "start work on STF-1234", "create the branch for STF-1234", "set up a worktree for this ticket", "I'm picking up MER-12, get me a branch".

**What it does not do.** Push, create a remote branch, commit, stash, delete anything, or change the Jira ticket. Touch uncommitted files: with a dirty tree and the choice "this checkout" it says to commit or stash first and stops. Use `--force` or `-B`. Copy the git-ignored files into the worktree; it lists them and you decide. Remove branches or worktrees after the merge (the guide's cleanup step gives the commands). Create a branch that has no Jira key.

**What it produces.** A local branch, and in worktree mode a worktree folder with dependencies installed. No files of its own.

**Example.**

```
You: /start-ticket STF-1234
Claude: New branch in this checkout, or a new worktree? (worktree recommended: 3 uncommitted files)
You: worktree
Claude: STF-1234: Show the store name on receipts (Story, To Do).
  Branch: feature/STF-1234-show-the-store-name-on (new)
  Base: develop ("Base branch: develop" in CLAUDE.md)
  Start point: origin/develop at 4f2a9c1
  Folder: C:\Develop\shop-app.worktrees\STF-1234 (session moved into it)
  Install: pnpm install, finished
  Git-ignored files missing from the worktree: .env
  First push: git push -u origin 'feature/STF-1234-show-the-store-name-on'
  Next: /new-feature
```

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill start-ticket
```

**Origin.** Written at Mi9 to replace the manual branch and worktree steps in the guide on handling each kind of Jira ticket; not adapted from an external project. Eval fixtures live under [`evals/start-ticket/`](evals/start-ticket/).

**Full definition:** [`skills/start-ticket/SKILL.md`](skills/start-ticket/SKILL.md).

---

## `new-feature`

**What it does.** An investigative Q&A workflow that turns a fuzzy feature request into a fully-specified design *before* any code is written. It researches first — the relevant code, the repo's `CLAUDE.md`/`AGENTS.md` invariants, prior plans and git history, and current best practices — then surfaces every ambiguous decision as categorized questions (A/B/C…) with `[REC]`-marked defaults and a short reason, asking one category per message and locking each answer with a one-line summary, until zero ambiguity is left. After the first one or two categories it emits the full punch list of outstanding decisions proactively (a living list it re-posts as answers add or close items), and before handing off to plan mode it posts the complete locked-decision register in one message. The message that presents the plan ends with a `Next:` line: choose "No, keep planning" at plan mode's approval dialog, then `/execute-change "<plan path>"` in a repository with `openspec/` (its full route reviews the plan), or `/plan-eng-review` and `/convert-plan-to-feature` without it. In a repository with `openspec/` it first points out that `/execute-change "<Jira ticket text>"` runs the same kind of interview. No `Next:` line when it runs as a subagent.

**Requirements.** A codebase to investigate. Internet / Context7 access helps it ground recommendations in current best practices. Writes no files of its own.

**How to run.** Auto-triggers aggressively on feature / design / "is it possible to" asks, or run `/new-feature`. Declares `disallowed-tools: Edit, Write, NotebookEdit` (drops those tools while active; a per-turn guard that clears on the next message) — Bash stays available for the git-history research step.

**Use it for.** Any non-trivial change with real design surface — new modules, protocol / contract changes, cross-service behavior, security-sensitive code, significant refactors. The `[REC]` markers keep it fast: skim, say "agreed with all recommended", and spend attention only on the decisions you'd actually change.

**Triggers on phrases like.** "new feature", "design / scope / plan a feature", "add capability", "analyze options", "think hard about", "investigate", "before we implement", "what do you think about adding X", "is it possible to".

**What it does not do.** Write code — it's design-only (enforced by the `disallowed-tools` guard above) and hands off to plan mode once decisions are locked. Trigger on tiny, obvious tasks ("rename this variable"). Skip the research and make you fill in what it could have found itself. Dump every question at once.

**What it produces.** No files — a locked set of design decisions carried into the planning phase.

**Example.**

```
You: I want to add SSO to the portal
→ (after reading the auth code) Question — Category A, identity protocol:
  A1. (a) SAML  (b) [REC] OIDC — your stack already has an OAuth2 client; least new surface
  A2. Session model: (a) [REC] reuse existing JWT cookie  (b) new server session store
  Confirm A1–A2.
```

**Pairs with.** [`document-generate`](#document-generate) — this skill settles the design decisions before a line of code is written; that one documents the feature once it exists. Also [`plan-eng-review`](#plan-eng-review) — settle the design here, draft the plan, then gate the resulting plan before building.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill new-feature
```

**Full definition:** [`skills/new-feature/SKILL.md`](skills/new-feature/SKILL.md) (plus longer worked examples under `references/`).

---

## `plan-eng-review`

**What it does.** The gate between "a plan exists" and "code gets written". Reviews a written implementation plan (the plan-mode draft, a file under `docs/plans/`, or a pasted plan) before any code is written: scope challenge (which also challenges any per-phase model recommendations the plan carries — quality outranks price, so an underestimation signal in a phase forces an Opus recommendation) → what-already-exists reuse check → four dimensions (architecture — including the deletion test on every planned module (delete it in your head: if complexity vanishes it was a pass-through) and the two-adapter rule (no interface or port unless two implementations are justified, normally production + test); code quality of the planned code; tests — the heaviest, including a seams check (a planned test that must change when the implementation changes tests past the interface; fewer seams, existing ones preferred) and the dependency category — in-process, locally substitutable, remote-but-owned, true external — that decides the test strategy; performance) → verdict. Iron law: no finding without evidence — a presence finding quotes the plan or a `file:line` verified with Read/Grep; an absence finding quotes the plan text that creates the obligation plus the negative search that verified the absence; a finding that depends on external library/framework/API behavior is verified against that dependency's *current* documentation in-session, never against internal knowledge. REGRESSION RULE: if the plan modifies existing behavior and no existing test covers the changed path, a regression test goes into Required plan changes — never asked, never waived. The terminal reply, not the plan file, ends with a `Next:` line set by the verdict: fix the plan and run the review again on `NEEDS REVISION`, otherwise `/execute-change` (with `openspec/`) or `/convert-plan-to-feature` (without). No `Next:` line when it runs as a subagent.

**Requirements.** A written implementation plan to review, and the codebase it targets — the review grounds itself in the repo's `CLAUDE.md` and the files the plan touches. No tokens; network only to check current documentation when a finding depends on external-library behavior.

**How to run.** Auto-triggers when a written plan exists and you ask for it to be reviewed, or run `/plan-eng-review`. `allowed-tools: Read, Grep, Glob, Bash, Write, Agent, AskUserQuestion, WebSearch, WebFetch` (Bash is used read-only: git context, existence probes; Agent for the parallel Explore subagents in the what-already-exists reuse sweep — the reviewer then re-reads every cited `file:line` itself, since a subagent report is a lead, not evidence — and for the optional outside-voice subagent; WebSearch/WebFetch only to verify external-library behavior against current docs).

**Use it for.** Gating a plan before implementation — catching rebuilt-what-already-exists, untested behavior changes, silent failure paths, bloated scope, and underestimated model recommendations while they are still cheap to fix.

**Triggers on phrases like.** "review this plan", "eng review the plan", "is this plan sound", "architecture review before we build", "check the implementation plan before I start".

**What it does not do.** Implement the plan (whatever the verdict). Design a feature from scratch (that's `new-feature`), decompose an approved plan (`convert-plan-to-feature`), devil's-advocate a decision or idea that isn't a written plan (`anti-sycophancy`), or review written code/diffs. It never edits any plan byte outside the report — the only mutation is replacing/appending the `## ENG REVIEW REPORT` section via a single whole-file Write-splice. Findings are batched into the report (each with a `[REC]`); AskUserQuestion is reserved for genuine scope/design forks, batched per section; an unanswered fork is recorded under `UNRESOLVED DECISIONS:`, never silently defaulted. Never commits or pushes.

**What it produces.** An `## ENG REVIEW REPORT` section appended at the end of the plan file (replacing any prior report; resolved decisions carry forward on re-runs and are never re-asked, and each prior report's Required plan changes are re-verified against the amended plan so the max-8-findings cap can't silently drop one): a VERDICT (APPROVED / APPROVED WITH CHANGES / NEEDS REVISION — bound by a decision table: any CRITICAL GAP or unresolved decision ⇒ NEEDS REVISION; non-empty Required plan changes ⇒ at most APPROVED WITH CHANGES), scope-reduction opportunities, what-already-exists reuse findings, per-dimension findings (max 8 each, severity-ranked, confidence 1–10), a Required plan changes checklist, a failure-modes table (failure / test? / handled? / user-visible?), a test-coverage summary (★★★/★★/★/GAP planned-coverage legend + `COVERAGE: N/M`), a Decisions block, a NOT-in-scope list, a low-confidence appendix, and a closing `NO UNRESOLVED DECISIONS` / `UNRESOLVED DECISIONS:` marker. Terminal-only (zero writes) when the plan has no file on disk. Optional outside voice on explicit ask only: one subagent prompted to refute the verdict, tensions shown neutrally. Ships `references/review-dimensions.md`.

**Example.**

```
You: review docs/plans/csv-import.md before I start building
→ Grounded in CLAUDE.md + the 6 files the plan touches. 1 decision batch: processing
  model (sync in request vs [REC] async job). Spliced ## ENG REVIEW REPORT into the plan:
  VERDICT: NEEDS REVISION — importOrders() failure path is silent, untested, unhandled
  (CRITICAL GAP). Required plan changes: 2 (regression test for calculateTotals — the
  plan changes tested-by-nobody behavior; explicit error path for failed rows).
  What already exists: parseCsv() at src/lib/csv.ts — plan rebuilds it; reuse instead.
```

**Pairs with.** [`new-feature`](#new-feature) → plan mode → **this gate** → [`convert-plan-to-feature`](#convert-plan-to-feature) → implement → [`verify-implementation`](#verify-implementation) — design the feature, plan it, gate the plan, decompose it, build it, then gate the built code (the full chain is the [recommended workflow](#recommended-workflow--from-idea-to-verified-code)). Also [`anti-sycophancy`](#anti-sycophancy) — that skill is the skepticism *stance* for any decision or idea; this one is the structured, evidence-gated *workflow* for a written plan. They complement, not compete. Also [`document-generate`](#document-generate) — this gate reviews the plan before implementation; that skill writes the user-facing docs once the code exists.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill plan-eng-review
```

**Full definition:** [`skills/plan-eng-review/SKILL.md`](skills/plan-eng-review/SKILL.md) (plus the review checklists, calibration tables, and report skeleton under `references/`). Adapted from [`garrytan/gstack`](https://github.com/garrytan/gstack) (MIT) — rebuilt so per-finding question gates become per-section decision batching, the automatic Codex outside voice becomes an optional on-request Claude subagent, the separate test-plan/tasks artifacts fold into the single in-plan report, and gstack state is dropped. The deletion test, two-adapter rule, and seams/dependency-categories check are adapted from [`mattpocock/skills`](https://github.com/mattpocock/skills) `codebase-design` and `to-spec` (MIT, © 2026 Matt Pocock).

---

## `convert-plan-to-feature`

**What it does.** Takes a finished, approved plan — from plan mode, a conversation, or a file under `docs/plans/` — and decomposes it into a folder of independently-trackable per-feature specs. The plan answered *what* and *why*; this skill produces the *per-unit-of-work execution surface* so a team (or a fleet of agents) can pick up one feature at a time without re-reading the whole plan. The report ends with a `Next:` line: implement the features in parallel-group order, then run `/verify-implementation` on each feature file. No `Next:` line when it runs as a subagent.

**Requirements.** An approved/finished plan to convert (plan-mode output, a confirmed design in the conversation, or an existing file under `docs/plans/`). It writes under the repository's own plan location when one exists (checked via its CLAUDE.md and existing folders — e.g. `docs/up next/`), else `docs/plans/` (or a top-level `plans/` fallback). No tokens or network.

**How to run.** Auto-triggers once a plan exists and you ask to decompose it, or run `/convert-plan-to-feature`. `allowed-tools: Read, Write, Glob, Grep, AskUserQuestion`.

**Use it for.** Breaking a complex plan into separately assignable, reviewable, closeable units of work — feature tickets/specs a team or implementation agents can run in parallel.

**Triggers on phrases like.** "convert this plan into features", "split the plan up", "break this into per-feature files", "turn the plan into implementation specs", "make a feature breakdown", "decompose the plan", "create feature tickets from this plan".

**What it does not do.** Implement anything — it writes planning documents only and stops. It declares `disallowed-tools: Edit, NotebookEdit`, which drops those tools while the skill is active (a per-turn guard — the restriction clears on your next message). It never writes at the `docs/plans/` root (everything goes inside the `<initiative>/` subfolder so concurrent efforts don't collide), and it leaves the source plan where it is. It also stays out of repositories that mandate their own spec workflow (e.g. OpenSpec repos, where the change's `tasks.md` owns the breakdown) — there, its execution rigor (model rubric, parallel groups, acceptance criteria, standing implementer instructions) is ported into that artifact instead of a parallel breakdown.

**What it produces.**
- `docs/plans/<initiative>/REQUIREMENTS.md` — the index: context, blast radius, locked decisions, consolidated cross-cutting catalogs (wire-contract/enum tables, message types, error codes), deploy ordering, parallel groups (assigned mechanically from the dependency data — same group means no dependencies between them, safe to implement concurrently), a feature table with suggested models — assigned quality-first (Opus is the default; Sonnet/Haiku only for work meeting every condition of the cheaper tier; any underestimation signal forces Opus) and re-reviewed in a mandatory second pass, since a feature underestimated onto a cheaper model costs a bad implementation plus rework — a Status column (`todo` / `in progress` / `done` / `blocked` — the initiative's status board), test strategy, and open questions. On a re-run where the `<initiative>/` folder already exists it reads the existing `REQUIREMENTS.md` first, preserves every feature's Status value, and asks before overwriting any feature file whose status is past `todo`.
- `docs/plans/<initiative>/features/NN - <Feature Name>.md` — one file per feature: requirement, a **Consumes/Produces interface contract**, ordered technical steps with real file paths (no placeholders), objectively checkable acceptance criteria (a feature that modifies existing behavior must carry a criterion naming its regression test), dependency/risk notes, its parallel group in the header, and a fixed *Standing instructions for the implementer* block (verbatim in every file: ask rather than resolve open questions by assumption; verify external library/API behavior against current documentation, not internal knowledge; the file's acceptance criteria are the verification contract `verify-implementation` runs against, so a mid-feature scope change is written back into them).

**Example.**

```
You: break this approved rollback plan into feature files
→ docs/plans/stf-555-store-release-rollback/
   REQUIREMENTS.md
   features/01 - Contracts protocol v3 bump.md   (Produces: protocol v3 enums)
   features/02 - Store Agent backup engine.md     (Consumes: 01)
   features/03 - Store Agent rollback engine.md   (Consumes: 01, 02)
   … one slice each, numbered in deploy order.
```

**Pairs with.** [`plan-eng-review`](#plan-eng-review) — gate the plan before decomposing it. [`verify-implementation`](#verify-implementation) — each feature file's acceptance-criteria checklist is that skill's highest-preference input: decompose here, implement, then verify each feature against its own criteria.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill convert-plan-to-feature
```

**Full definition:** [`skills/convert-plan-to-feature/SKILL.md`](skills/convert-plan-to-feature/SKILL.md) · **README:** [`skills/convert-plan-to-feature/README.md`](skills/convert-plan-to-feature/README.md).

---

## `execute-change`

**What it does.** Executes a plan brief end to end in an OpenSpec-managed repository, unattended. It can also start one step earlier, from a raw idea: a research subagent reads the relevant code and returns a design dossier (every claim with a source — a file path, or a URL to a primary source such as official docs or a spec), the lead runs a categorized design interview (`[REC]`-marked defaults, one category per question) in rounds — each answer opens the next round's questions, a question that depends on a still-open one waits, and the interview ends only when nothing is open; a fact from the repo or the docs is looked up by a read-only subagent, never asked of you; a term that conflicts with the repo's `CONTEXT.md` glossary is challenged, a vague word gets one proposed canonical term, and an ADR is offered only for a decision that is hard to reverse, surprising without context, and a real trade-off — drafts the brief to `docs/up next/<date-time>-<slug>-plan.md` (with `## Glossary updates` and `## Decisions to record as ADRs` sections, and the research dossier appended verbatim as `## Research dossier` so later steps and a resumed run see the same facts the interview used), and waits for your approval — only an approved brief enters the pipeline. One lead session coordinates the whole feature routine — author the OpenSpec change from the brief (`openspec-propose` skill; task groups are vertical slices sized to one fresh context window — a change too wide for vertical slices is sequenced expand–contract: add the new form beside the old, migrate call sites in batches of one task group each, remove the old form last — and the brief's glossary/ADR sections are written into `CONTEXT.md` and `docs/adr/`, committed with the change) → [`plan-eng-review`](#plan-eng-review) gate → resolve the review's open decisions with the user → apply the required changes (`openspec-update-change` skill, one subagent launched after the user's answers are in, so nothing runs while the question is out) → a lead-run check of the apply step's own quotes, where every whole line it quoted must be found by `grep -F -x` in the file it named, joined by one Opus reader over `tasks.md` when a required change or a decision edits a file list, a group boundary, or a blocked-by order, and by a re-review from [`plan-eng-review`](#plan-eng-review) whenever the first verdict was `NEEDS REVISION` → implement task group by task group (the implementer runs the type check and the single test files it touches while it works, then its verify clauses, and never the full suite; the lead's own gate run is the one that counts, and it is proportionate to what the group changed: a markdown lint alone for a documentation-only group, the type check and the lint plus the runner's related-tests mode for a code group, the full suite when the change alters behavior tests elsewhere assert on, and the full gates once after the last group) → [`verify-implementation`](#verify-implementation) audit of everything the run committed — the diff from the run's start commit (the commit `HEAD` pointed at when the run began, recorded in the ledger) to `HEAD`, not the base branch against the branch — with a bounded fix loop → behavior-preserving simplification pass → reconcile `tasks.md` and stop. Every authoring, review, implementation, audit, and simplification step runs in a fresh subagent with an empty context (putting the review's open decisions to you is the lead's own step) — the lead starts a subagent for every substantial task precisely to preserve its own context for the hours-long run; it never edits source itself, checks every "done" claim against evidence on disk, and commits per checkpoint by explicit pathspec on the run's branch. The authoring step works to content rules rather than line caps: `design.md` holds only the decisions the brief leaves open, `tasks.md` gives one line per task naming the file and the change, and file lists and verify clauses are never shortened, because the concurrency gate and the audit read them. A subagent that dies on the API or the transport (an Agent tool error, or a last message such as "529 Overloaded", with no report file written) is relaunched once from its progress file, which it appended a line to for every file it finished, so finished work is not redone; a second death pauses the run. The lead itself writes little: a step-log entry is capped at five lines, and the detail stays in the report files the ledger names. **Where the run works is a blocking question at preflight**, and its answer decides both that branch and the *run root* — the directory the run works in. Three options: reuse the current branch and checkout (recommended — commits go onto whatever branch is checked out now, no new branch and no new directory); create the run's own `agent/execute-change/<timestamp>-<plan name>` branch in the current checkout; or create that branch in a dedicated git worktree under `../<repo>.worktrees/`. Only the worktree keeps your main working tree out of the run. Pick either of the other two and the main working tree *is* the run root: you cannot keep working in the repo while the run executes, and two plans cannot run on that repo at the same time — the worktree is what makes concurrent runs possible, because git refuses to check one branch out twice. The question tells you two things before you answer: whether reusing the current branch would commit an hours-long autonomous change straight onto `main` or `master` (it says so, and does not block it), and whether the working tree is dirty — commits stage explicit paths, so your unrelated modified files are never committed, but every gate run executes against those changes and a pre-existing failure can then be blamed on the implementation, so committing or stashing first is the clean path. That question, the route question that rides in the same AskUserQuestion call so Step 0 still has one pause, and the not-an-OpenSpec-repo one — all asked rather than printed as a notice you could scroll past — are the only ones the preflight asks beyond its offers to install the OpenSpec CLI and the two companion skills: it otherwise prints a readiness line (brief, branch, base, run root, route, notification state) and starts — the manual invocation is the authorization, and concurrency is decided mechanically at implementation time from the task groups' file lists. Human decisions pause the run in one batched question per step — with Remote Control on, the question pushes to your phone, waits indefinitely, and survives machine sleep. A crash or interruption resumes from the run's ledger file at the last committed checkpoint, recreating the worktree if the run uses one and it is gone. Every piece of prose the subagents write for people to read — `proposal.md`, `design.md`, the spec deltas, `tasks.md`, `CONTEXT.md`, an ADR, a commit message body — is written free of AI writing tells, through the [`unslop`](#unslop) rules; no fact, number, or technical term is changed to satisfy that. The close-out report ends with a `Next:` line: push and open the pull request, run `/pr-review` in a new session, then after the merge archive the change and remove the worktree and the branch. No `Next:` line when it runs as a subagent.

**Two routes.** The run is either full (every step above) or light, and the route is settled at preflight in the same question as the run root, so Step 0 still has one pause. The lead answers six signals from the brief's own text and prints each answer with the brief line it came from: whether the change edits a shared contract (an exported type, function, schema, or API that another package in the repo, or another repo, imports); whether it touches infrastructure or data (deploy scripts, cloud resources, alert policies, CI config, database migrations, backfills); whether it touches sensitive paths (auth, permissions, secrets, locks, concurrency, caching); whether it is broad (more than one package, or more than 8 files, which is [`plan-eng-review`](#plan-eng-review)'s own hotspot threshold); whether the brief carries a test plan (concrete test cases plus the commands or gates that prove them); and whether it has been engineering-reviewed (an `## ENG REVIEW REPORT` section whose verdict is `APPROVED` or `APPROVED WITH CHANGES`, whose closing marker is `NO UNRESOLVED DECISIONS`, and whose required changes are marked addressed, where a `## Research dossier` section does not count, since the design interview asks you questions but runs no engineering review). A brief that does not say what it touches gets a `yes` on the signal it leaves open. The recommendation follows one rule: light when the first four signals are all `no` and the test plan is present, or when the brief is both engineering-reviewed and carries a test plan; full otherwise. Your answer is the route, whatever the recommendation was, and it goes into the ledger.

The light route runs step 1 in a lighter form and then steps 6 and 7. Its author does not invoke the `openspec-propose` skill, which writes every artifact of the schema, `design.md` included, and would re-plan a brief that is already the plan: it runs `openspec new change` for the scaffold and hand-writes `proposal.md`, the spec deltas (or sets `skip_specs: true` in the change's `.openspec.yaml` when the brief changes no observable behavior, as a refactor or a tooling change does), and a `tasks.md` with the full route's columns, its task groups taken from the brief's own order section. Steps 2 to 5 and step 8 are skipped. The full route's step numbers are kept so a resume keeps its meaning: the ledger carries a `Route:` line whose absence means full, and a light run whose last completed step is anywhere from 1 to 5 resumes at step 6. There is no switch between routes once the run has started. To get the review after choosing light, stop the run, delete the ledger, and run it again with full. What the light route gives up is what [`plan-eng-review`](#plan-eng-review) catches before any code exists: a changed path with no regression test asked for, over-build inside the claim, silent-failure gaps, architecture and performance findings, and a wrong `tasks.md` decomposition. [`verify-implementation`](#verify-implementation) works from the diff and the claims made about it, so it does not replace that, which is why the rule sends every brief without a test plan to the full route, and every brief with a risk signal too unless an engineering review has already been run on it.

**Heartbeat and cleanup.** Installed as a plugin, the run also watches its own subagents. Three hooks — `SubagentStart`, `SubagentStop`, and a `Notification` hook matching `permission_prompt|agent_needs_input|idle_prompt` — fire in the lead session (not inside the subagent) and append one JSON line each to `<session project root>/.claude/execute-change-run.jsonl` — under the directory you started the session in, not the run root, because a hook starts from the payload's `cwd`, the shell's own current directory, and walks up to the nearest directory holding the run metadata file: the session's project root is the one directory every such walk from inside the project reaches, and a worktree sits outside the project, so a file written there is never reached. The lead pairs that log with a metadata file naming its own session, read from the `CLAUDE_CODE_SESSION_ID` environment variable; a hook whose payload session id does not match writes nothing, which is what keeps the hooks inert in every session that is not a run. After launching a subagent the lead arms a background watcher that re-reads that log every 180 seconds and stays quiet unless something is wrong: nine minutes with no new line, or one of those notifications. It prints one `alive: N agents running, oldest <age>` line every 30 minutes and exits once every subagent has stopped. Nine minutes of silence is not by itself a stall — `SubagentStart` fires once and nothing else arrives until `SubagentStop`, so an implementer working normally for 20 minutes looks identical to a stall in the log — so the lead lists its running agents first: an agent still running means it is working, and only an idle agent whose stop event never arrived starts the retry ladder (a status request, then a stop and one relaunch, then a pause that asks you). A permission prompt is never treated as a stall: only you can answer it, so the lead reports it at once and waits. An `IDLE` verdict gets the same check for the opposite reason: a start line can be missing (4 of 8 subagents in one session, a parallel batch of three among them logging none at all), so the replayed running set can be empty while agents are still working, and the lead confirms with the agent list before believing the batch is over. That defect was diagnosed and fixed on 2026-09-01: the hook read the metadata file at the payload's `cwd` literally, and `cwd` is the shell's current directory, so every event that fired while the shell sat in a package subdirectory was dropped, which is also why the matching stop events survived, logged after a later command had reset the directory. The hook now walks up from `cwd` to the nearest directory holding the file. The agent-list confirmation stays, because an installed copy of the older hook keeps the defect until you update the plugin, and so do the lead's own two rules: it never leaves the shell in another directory (it uses `git -C`, `pnpm -C`, or a subshell instead), and it never takes the run's worktree as an extra working directory, since a walk up from outside the project reaches nothing. Once `IDLE` has proved false in a run, or the hooks are not installed, the lead arms a plain 175-second timer instead of the log watcher and lists its agents at every tick. A subagent's stop carries no success or failure signal, so a failed step is caught by the lead's own acceptance check, not by the watcher. On Windows, when the last subagent of a batch stops, a process sweep kills what that batch left running — a process qualifies only when all three of these hold: its command line contains the run root path or it descends from the current `claude` process, it started at or after the batch began, and its executable is one of `node`, `npm`, `npx`, `pnpm`, `yarn`, `bun`, `biome`, `eslint`, `tsc`, `vitest`, `jest`, `esbuild`, `dotnet`. Shells (`bash`, `sh`, `pwsh`) are deliberately not on that list: every process the sweep exists for is a node or dotnet process, and a shell is far more often the lead's own tooling, including the watcher itself. A process started as `node script.js` from inside the run root carries no run root path on its command line, so only the parent-chain rule catches it — Windows exposes no working directory for a running process. The sweep also reaches the lead's own gate runs, which descend from the `claude` process and carry the run root path: one was killed twice in a single run, and a killed gate run reads as a real failure, because the output ends in `[ELIFECYCLE] Command failed with exit code 1` and names no failing test. So the lead parks the run metadata file, renaming it to `execute-change-run.json.parked` immediately before any gate run it starts itself and restoring it once that run ends. The hooks pass through while the file is absent, which disarms the sweep for that window; a resume restores a leftover parked file. Before believing a gate failure the lead greps the output for a failing-test marker, and none of those plus an `ELIFECYCLE` ending means killed rather than failed, so the gate is re-run.

**Requirements.** An OpenSpec-managed repo (`openspec/config.yaml`, or a store the CLI recognizes) — the preflight verifies the OpenSpec CLI is installed and current and offers to install/update it (`npm install -g @fission-ai/openspec@latest`) if not. The [`plan-eng-review`](#plan-eng-review) and [`verify-implementation`](#verify-implementation) skills installed (the preflight offers to install those too). Git — and, if you pick the worktree run root, worktree support (any modern git); that run then installs the project's dependencies in its fresh worktree before the gates run, a per-run setup cost the other two run roots do not have, because they use the dependencies already installed in the checkout. Your main working tree may stay dirty, but only the worktree run root leaves it alone: under the other two the gates execute against your uncommitted changes, so commit or stash first if you want a gate result you can trust. For the phone-push pauses: Remote Control plus "Push when actions required" enabled (one-time setup documented in `references/preflight.md`; without it the run still works, it just waits in the terminal). For the heartbeat and the process sweep: install this skill as a plugin (see above) — `npx skills add` copies the skill files without the hooks, and the run then has no stall watcher and no cleanup. The three hooks run `python`, which must be on the PATH and be Python 3. The process sweep is Windows-only; on macOS and Linux it exits without killing anything and the rest of the run is unaffected. The machine must be on and awake while steps execute.

**How to run.** **Manual-only** (`disable-model-invocation: true`) — an hours-long autonomous run that commits must never start off a description match. Invoke it explicitly:

```
/execute-change "docs/up next/csv-import-plan.md"       # existing brief → straight to the pipeline
/execute-change "add CSV import to the orders page"     # free-text idea → design interview → approved brief → pipeline
/execute-change                                         # no argument → lists docs/up next/*-plan.md candidates and asks
/execute-change "docs/up next/csv-import-plan.md"       # same brief again after a crash/interruption → resumes from the ledger
```

No tool restriction and no model pin — the lead needs its full tool set, and you launch it on the model of your choice (subagent steps default to Opus; implementation groups run on the model their `tasks.md` row names).

**Use it for.** Running the whole recommended workflow unattended in repos where OpenSpec owns the spec artifacts — from a finished brief or straight from an idea: start it, answer the design questions if you started from an idea, walk away, answer the occasional decision from your phone, come back to an audited, simplified, checkpoint-committed feature branch.

**What it does not do.** Deploy, push, open a PR, or archive the OpenSpec change — it stops after the local commits and hands you the remaining manual steps. Commit the plan brief, its ledger, or its reports folder, or use `git add -A` (every commit stages explicit paths). Resolve design forks by assumption — open questions always pause the run. Run its pipeline outside an OpenSpec-managed repo — finding one is a blocking question at preflight, offering to stop and work without the skill (recommended) or to run `openspec init` here first; it never initializes a repo without asking. Choose where it works — the run root is your answer to a blocking preflight question, not a default it picks; only the worktree option keeps your main working tree out of the run, and either current-checkout option means the run commits in that tree and you cannot work there while it executes. Demand `bypassPermissions` — an unexpected permission prompt pausing and notifying is part of the design. Kill a process outside the sweep's allowlist, or one that started before the batch it is cleaning up after — a shell is never a candidate, and neither is the background dependency install that Step 0 starts and steps 1–5 run alongside. Act in any session that is not an `execute-change` run: with no run metadata file, or a session id that does not match the one recorded in it, the hooks exit and write nothing. Block a subagent from stopping — the hooks always exit 0.

**What it produces.** Checkpoint commits (OpenSpec artifacts, one commit per implemented task group, audit fix commits, the simplification pass, the `tasks.md` reconciliation) on the branch you chose at preflight — the branch already checked out, a new `agent/execute-change/<timestamp>-<plan name>` branch in that checkout, or that branch in a worktree under `../<repo>.worktrees/` which you remove after the PR. A `<plan path>.ledger.md` next to the brief recording branch, run root, the route you picked (`Route: full` or `Route: light`, and a ledger without that line is a full-route run), the run's start commit (the full sha `HEAD` pointed at when the run began — what the step-7 audit diffs against), change ID, per-step outcomes, and decisions (you delete it at close-out). Beside it, a `<plan path>.reports/` folder with one file per pipeline step: each subagent writes its full report there, `OPEN QUESTIONS` first, and returns only the path and a short summary, so a truncated return value cannot hide an open question from the lead (you delete this folder at close-out too). And a final report: verdicts per step, decisions taken, the commit list, and the remaining manual steps — which list `git worktree remove` only when the run used a worktree. In the directory you started the session in it also writes two run-state files under `.claude/`: `execute-change-run.json`, written once at Step 0 with the session id, the `run_root` path, branch, ledger path, and start time, and deleted at close-out — its absence is what keeps the hooks inert everywhere else — and `execute-change-run.jsonl`, the hook log, one JSON object per line of kind `start`, `stop`, `notify`, `sweep`, or `resume` — the last appended by a resumed run and read by both replays as a hard reset, so the subagents that died in the interrupted run cannot leave the running set permanently occupied. Those two go there rather than in the run root because the hooks walk up from the payload's `cwd`, the shell's current directory, to the nearest directory holding the metadata file; a worktree sits outside the project, so no walk up reaches a file written there and every hook stays inert. Pick either reuse-checkout option and the two directories are the same anyway.

**Example.**

```
You: /execute-change "docs/up next/tenant-export-plan.md"
→ Preflight: OpenSpec 1.9.0 current, companions installed, push notifications on.
  Where should this run work? [1] reuse the current branch and checkout
  (recommended) [2] create branch
  agent/execute-change/20260813-1054-tenant-export-plan in this checkout
  [3] create that branch in a dedicated worktree.
  Working tree clean; current branch feature/tenant-export, not main.
  Route? Signals: shared contract yes (brief line 41), infrastructure no,
  sensitive paths no, breadth 11 files yes, test plan yes,
  engineering-reviewed no. [1] Full [REC] [2] Light.
You: 1, and 1 for the route
→ Readiness: branch feature/tenant-export, base main, route full, run root
  C:\Develop\myapp — your own checkout, so do not work in it while the run executes.
  Step 1: change tenant-export authored (proposal, design, deltas, tasks.md).
  Step 2: plan-eng-review — NEEDS REVISION, 2 unresolved decisions.
  Step 3: [push to phone] 2 questions answered from the phone.
  Steps 4–5: changes applied, quote check 9/9 found, re-review APPROVED. Commit 1.
  Step 6: groups 1–4 implemented (Opus ×3, Sonnet ×1), commits 2–5.
  Step 7: verify-implementation — FIXED (1 finding, fix commit).
  Step 8: simplify — 2 cleanups, gates green. Commit 7.
  Close-out: tasks.md reconciled (commit 8), validate --strict green. STOPPED.
  Manual next steps: deploy dev + smoke test, CLAUDE.md updates, delete brief,
  ledger + reports, archive the change, PR. (No worktree to remove — this run
  reused the current checkout.)
```

**Pairs with.** [`plan-eng-review`](#plan-eng-review) and [`verify-implementation`](#verify-implementation) — the run invokes both as its gates. The [recommended workflow](#recommended-workflow--from-idea-to-verified-code) — this skill is that chain's unattended form for OpenSpec repos; [`convert-plan-to-feature`](#convert-plan-to-feature) is the equivalent decomposition step for repos *without* a mandated spec workflow.

**Install.**

```
claude plugin marketplace add Mi9-LLC/agent-skills
claude plugin install execute-change@mi9-agent-skills
```

`npx skills add https://github.com/Mi9-LLC/agent-skills --skill execute-change` still installs the skill, but without the three hooks: no subagent log, so no stall watcher, and no process sweep. Pick one or the other — installing both registers two copies under the same name.

**Full definition:** [`skills/execute-change/SKILL.md`](skills/execute-change/SKILL.md) (plus the preflight/one-time-setup guide, the design-first entry guide in `design-entry.md`, the verbatim step-prompt templates, and the `CONTEXT.md`/ADR formats in `domain-docs.md` under `references/`, and the heartbeat-log stall watcher in `scripts/stall-watcher.sh`). The three hooks and the process sweep are documented in [`hooks/README.md`](hooks/README.md). The source-per-claim, research-dossier-in-brief, expand–contract, and serial-vs-parallel test-running rules are adapted from [`mattpocock/skills`](https://github.com/mattpocock/skills) `research`, `implement`, and `to-tickets` (MIT, © 2026 Matt Pocock).

---

## `anti-sycophancy`

**What it does.** Swaps Claude into critical-thinking-partner mode. Instead of agreeing reflexively or hedging, it argues the strongest opposing case first, names the load-bearing untested assumption, surfaces weaknesses before strengths, refuses to retreat without new evidence, and ends with a question worth sitting with. It also applies to *receiving code-review feedback* — verify a comment against the code before acting, no "great catch!", push back when a comment is wrong.

**Requirements.** None. Purely behavioral — changes only how Claude argues.

**How to run.** Auto-triggers on review / decision / feedback asks, or run `/anti-sycophancy`. Declares no `allowed-tools` (unrestricted), but it only shapes the reply.

**Use it for.** Stress-testing your own judgment on a decision, plan, interpretation, or work you're about to commit to — the friction you'd want from a sharp colleague, not the validation from a friendly one.

**Triggers on phrases like.** "should I", "I'm planning to", "I've decided", "what do you think", "is this the right call", "review my plan", "am I seeing this right", plus explicit asks: "play devil's advocate", "be brutal", "punch holes", "challenge me". Stated confidence or stakeholder buy-in ("the team agrees") *amplifies* activation rather than skipping it.

**What it does not do.** Activate on objective questions with one knowable answer — syntax, config values, debugging, conversions, proofreading — even when phrased "is this correct?" Those need execution, not opposition. It won't manufacture a flaw to look thorough; if the idea holds up, it says so. It also does not run the structured pre-implementation review of a written implementation plan — that is [`plan-eng-review`](#plan-eng-review)'s job.

**What it produces.** No files or reports — a behavioral mode that changes only how Claude argues.

**Example.**

```
You: I'm going to move all our services to a monorepo this sprint — sounds right?
→ The strongest case against: your CI is the bottleneck, not the repo layout, and a
  monorepo multiplies CI minutes before it saves anyone time. Load-bearing assumption
  you haven't tested: that cross-service changes are frequent enough to pay for it.
  What would the last 20 PRs have looked like under a monorepo — actually faster, or just
  rebased more often?
```

**Pairs with.** [`plan-eng-review`](#plan-eng-review) — anti-sycophancy supplies the skepticism *stance* for any decision or idea; plan-eng-review is the structured *gate* for a written implementation plan.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill anti-sycophancy
```

**Full definition:** [`skills/anti-sycophancy/SKILL.md`](skills/anti-sycophancy/SKILL.md).

---

## `design-author`

**What it does.** The first of five skills that run one feature from design to reviewed code with two model families: one model authors, the other reviews, and a person approves. The [prompt guide](docs/guides/Cross-model%20design%20and%20review%20skills%20prompt%20guide.md) and [workflow diagram](docs/guides/Cross-model%20design%20and%20review%20skills%20workflow.svg) show how the five are used together. This skill reads `docs/design/<feature>/brief.md`, `AGENTS.md` at the repo root, and every code path the brief names (the real interfaces, schemas and call sites, not file names). It lists what it verified in code and what it assumes, and identifies at least two materially different approaches, or says why the others fail against a specific requirement. It then writes `proposal-v1.md` with 13 numbered sections that the reviewer cites: summary, requirements trace, context, failure modes and idempotency (placed before the design for distributed, event-driven, CDC or multi-tenant work), proposed design with concrete contracts and a Mermaid diagram of the data and control flow, alternatives considered, security and tenancy (including input validation at boundaries), observability and operations, migration and rollback (feature flags, compatibility with the previous application version during rollout, the point of no return), test strategy, performance, cost and scale (any performance target from the brief, latency on the hot path, and bundle size and network requests for frontend changes), assumptions (`A1…`) and open questions (`Q1…`). Every non-obvious statement is labelled **Fact** (with a file path, doc link or brief reference) or **Assumption** (with an `A#`). Last, it writes `status.yaml` with `state: drafted`, commits, and replies with the folder it used, the proposal path, the top three risks it sees in its own design, and the open questions that need a person. Like the other four skills, it ends the reply with a `Next:` line that names the model for the next step and the exact command, here `/design-review <feature>` in the reviewing model.

**Requirements.** A feature folder `docs/design/<feature>/` with a `brief.md` that states the problem, goals, non-goals, constraints and acceptance criteria. If `brief.md` is missing or lacks any of these, the skill asks you for the missing parts, writes `brief.md` only from your answers, and does not design until the brief is complete.

**How to run.** `/design-author <feature>`, for example `/design-author bulk-price-import`, or `/design-author` alone, or a plain sentence such as "write the design proposal for bulk-price-import". Without a slug it uses the only folder under `docs/design/` that has a `brief.md` and no `proposal-v1.md`, and asks when more than one fits or none does; it never picks a folder that already has a `proposal-v1.md`. The frontmatter declares only `name` and `description`, with no `allowed-tools` or `disallowed-tools`, so the same file works in Claude Code and in Antigravity.

**Use it for.** Starting the design cycle for one feature when a second model will review the proposal before anyone writes code.

**Triggers on phrases like.** "/design-author bulk-price-import", "write the design proposal for <feature>", "author the design", "draft the proposal", "start a design cycle".

**What it does not do.** Invent a missing brief. Write implementation code beyond contracts and short illustrative snippets. Add a queue, cache, service or abstraction that the stated load and requirements do not need (one added for future needs is named as such, with its trigger). Hedge against the review ("a reviewer might object that…"). Read or write `review-*.md` or `decision-log.md`: revising the proposal after a review is the job of [`design-reconcile`](#design-reconcile).

**What it produces.** `docs/design/<feature>/proposal-v1.md`, `status.yaml` (`state: drafted`, `proposal_version: 1`, `rounds: 0`), and `brief.md` when it had to complete the brief from your answers. The review must run against a committed proposal, so it commits the files it wrote, and `brief.md` when that is not committed yet, with `design(<feature>): proposal v1` unless the command says "do not commit". It stages each file by its path, follows the repository's commit rules and hooks, and reports a failed commit without retrying it with `--no-verify`.

**Example.**

```
You: /design-author bulk-price-import
Claude: Folder: docs/design/bulk-price-import. Wrote proposal-v1.md and status.yaml
  (state: drafted) and committed them as "design(bulk-price-import): proposal v1".
  Top three risks: §4 the same CSV uploaded twice, §9 the point of no return at the
  scheduled apply, A2 (50k rows fit in one transaction) not verified.
  Open questions: Q1 which time zone the scheduled time uses (product owner).
  Next: in the reviewing model, run
    /design-review bulk-price-import
```

**Pairs with.** [`design-review`](#design-review) reviews this proposal with the other model, [`design-reconcile`](#design-reconcile) answers the review, a person saves the accepted version as `proposal-approved.md`, [`implementation-author`](#implementation-author) builds it, and [`implementation-review`](#implementation-review) checks the branch. [`new-feature`](#new-feature) is different: it runs an open design interview when there is no design folder yet, while this skill starts from a brief in `docs/design/<feature>/` and writes a proposal for another model to review.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill design-author --global -a claude-code -a antigravity
```

The installer puts one copy in `~/.agents/skills/design-author` and links it into `~/.claude/skills/design-author` (Claude Code) and `~/.gemini/config/skills/design-author` (Antigravity); on Windows the links are directory junctions, which need no Developer Mode or administrator rights (observed 2026-12-10 with `skills` 1.8.1).

**Full definition:** [`skills/design-author/SKILL.md`](skills/design-author/SKILL.md).

---

## `design-review`

**What it does.** The independent, skeptical review of a design proposal by a model that did not write it. It reads `brief.md`, the highest-numbered `proposal-vN.md` (`N` is the review round), `AGENTS.md`, and every source file the proposal cites, and opens a cited file before it asserts anything about it. In round 1 it reads nothing else in `docs/design/`: no `decision-log.md`, no other review file, no `status.yaml`. From round 2 it also reads `decision-log.md` and its own previous review (its highest-numbered earlier review file, because a proposal version can go unreviewed; with none it says so and leaves out the table), never another model's review. It then adds a "Resolution of previous findings" table, judges whether each `REJECT` and `PARTIAL` rationale in the decision log holds (and re-raises a finding once, naming the flaw, when it does not; it does this also with no earlier review of its own, and the finding is then a new one that names the log entry), reports new problems the revisions introduced, and raises no new `preference` findings. For distributed, event-driven, CDC or multi-tenant designs it checks failure and consistency (including concurrency, two requests or workers acting on the same data) and tenant isolation first, then requirements coverage, boundaries and contracts, security, operations (feature flags, migration order, rollback), performance and cost against the stated load and any target in the brief, unnecessary complexity, and testability. Each finding `R<N>-nn` has a severity (Critical, High, Medium, Low), a type (`defect`, `risk`, `assumption-to-validate`, `preference`), the proposal section, the problem, a concrete consequence and the smallest change that fixes it. The last line of the file is `VERDICT:` with `BLOCK` (a Critical finding, or a requirement the design cannot meet), `REVISE` (no `BLOCK` condition holds, and the review has at least one of: a High finding; Medium findings that change the design's shape, one alone or several together) or `ACCEPT` (no `BLOCK` or `REVISE` condition holds, and only Medium and Low findings remain); scripts parse that line.

**Requirements.** A committed `proposal-vN.md` and its `brief.md` in `docs/design/<feature>/`, and a reviewing model that did not write the proposal. The reviewed commit is always `git rev-parse --short HEAD`. Before it reads anything, the skill runs `git status --porcelain` and stops, writing nothing, when any change is uncommitted, apart from untracked review files in the feature folder; files `.gitignore` excludes do not count.

**How to run.** `/design-review <feature>`, for example `/design-review bulk-price-import`, or `/design-review` alone, or a plain sentence such as "review the design for bulk-price-import". The same command runs every round. Without a slug it uses the only folder under `docs/design/`, or else the folder whose name is part of the current branch name, and asks when more than one fits or none does. The frontmatter declares only `name` and `description`, with no `allowed-tools` or `disallowed-tools`, so the same file works in Claude Code and in Antigravity. Read-only is therefore kept by the skill's instructions and by running it on a clean checkout or a separate worktree, not by a tool restriction.

**Use it for.** Round 1 and round 2 of the design review, run by the model that did not author the proposal.

**Triggers on phrases like.** "/design-review bulk-price-import", "review the design for <feature>", "review the proposal", "round 2 review of proposal-v2".

**What it does not do.** Edit anything other than its one review file: no proposal edits, no code edits, no `status.yaml`, no commits. Rewrite the design (it recommends the smallest change per finding). Invent requirements: a requirement it thinks the brief is missing is raised as a question, not a defect. Review an implementation plan outside `docs/design/` (that is [`plan-eng-review`](#plan-eng-review)), code or a branch ([`implementation-review`](#implementation-review)), or a pull request ([`pr-review`](#pr-review)).

**What it produces.** `docs/design/<feature>/review-vN.<model>.md`, where `<model>` is the reviewer's model family in lowercase (`gemini`, `claude`): a header (reviewer, reviewed commit, round, `Date:`), a summary, the findings ordered by severity and then by proposal section, failure scenarios not covered, unanswered questions, the top three changes before implementation, and the `VERDICT:` line. The chat reply gives the folder it used, the file path, the verdict and the count of findings by severity, and ends with a `Next:` block: the `git add` and `git commit` lines for the review file (copied first into the author's working tree when the review ran in a separate checkout), then `/design-reconcile <feature>` in the authoring model, or, after `ACCEPT`, approval by hand (save `proposal-approved.md`, set `state: approved`, commit both) and `/implementation-author <feature>`. After a stop on uncommitted changes the block lists the files to commit and the same review command.

**Example.**

```
You: /design-review bulk-price-import
Claude: Folder: docs/design/bulk-price-import. Wrote review-v1.claude.md (commit a1b2c3d, round 1).
  VERDICT: REVISE. Findings: 0 Critical, 2 High, 3 Medium, 1 Low.
  Next: commit the review file, then in the authoring model run /design-reconcile.
    git add -- 'docs/design/bulk-price-import/review-v1.claude.md'
    git commit -m 'design(bulk-price-import): review v1 by claude'
    /design-reconcile bulk-price-import
```

**Pairs with.** [`design-author`](#design-author) writes the first proposal and [`design-reconcile`](#design-reconcile) answers this review; [`implementation-review`](#implementation-review) is the matching review for the code. [`plan-eng-review`](#plan-eng-review) is different: it reviews a written implementation plan (a plan-mode draft or a file under `docs/plans/`) and splices its report into that plan, while this skill reviews a proposal under `docs/design/` and writes a separate review file. [`pr-review`](#pr-review) reviews a Bitbucket pull request and posts a comment on it.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill design-review --global -a claude-code -a antigravity
```

Folders: see [`design-author`](#design-author).

**Full definition:** [`skills/design-review/SKILL.md`](skills/design-review/SKILL.md).

---

## `design-reconcile`

**What it does.** The proposal's author answers an independent review. It reads `brief.md`, the highest-numbered `proposal-vN.md`, every `review-vN.*.md` for that same `N`, `decision-log.md` from earlier rounds, `AGENTS.md`, and any source file a finding or the proposal cites. It opens the cited proposal section and code to check whether each finding is real before judging it, and records what it checked. Every finding then gets one disposition: `ACCEPT` (with the exact design change), `PARTIAL` (what it takes, what it does not, and why), `REJECT` (citing the requirement, proposal section or code that shows the finding is wrong, already handled or outside the brief), or `NEEDS-EVIDENCE` (what measurement, spike or answer would settle it, and who can provide it). Its defaults: a `preference` finding below High is `REJECT (preference)` and listed under "Deferred preferences" so a person can override it; a Critical finding it rejects or partly accepts goes under "Needs human decision"; an issue raised by several reviews is reconciled once; and two findings that conflict go to a person as a trade-off. It appends the round to `decision-log.md` first and only then writes `proposal-v<N+1>.md`: a copy of `proposal-vN.md` changed only where accepted and partially accepted findings require it, with stable section numbers, a "Changes since v<N>" list under the title, and updated assumptions and open questions. After the changes it re-reads the whole revised proposal and checks that the diagram, the contracts, the failure-mode section and the migration steps still agree. It fixes a contradiction this round caused and lists the fix; a contradiction that was already in `proposal-vN.md` goes under "Needs human decision". When it stopped for a decision or evidence and you run it again with your answers, it appends them as an "Answers" block to the same round in `decision-log.md`, applies what they require to the `proposal-v<N+1>.md` it already wrote, and invents no answer for an item you did not address. In that run `N` is the round being answered, and `proposal_version` and `rounds` keep their values.

**Requirements.** A `review-vN.<model>.md` for the current proposal version in `docs/design/<feature>/`; without one the skill stops and says so (a run that records your answers to open items needs no new review file). Run it with the model that authored the proposal.

**How to run.** `/design-reconcile <feature>`, for example `/design-reconcile bulk-price-import`, or `/design-reconcile` alone, or a plain sentence such as "reconcile the review for bulk-price-import". Without a slug it uses the only folder under `docs/design/`, or else the folder whose name is part of the current branch name, and asks when more than one fits or none does. To answer open items, put one line per item after the command, such as `R1-04: <your answer>`. The frontmatter declares only `name` and `description`, with no `allowed-tools` or `disallowed-tools`, so the same file works in Claude Code and in Antigravity.

**Use it for.** Turning the findings of a design review into one recorded decision per finding and a revised proposal with a clean delta for the next review round.

**Triggers on phrases like.** "/design-reconcile bulk-price-import", "reconcile the review", "respond to the findings", "revise the proposal".

**What it does not do.** Approve the design: it never sets `state: approved` and never creates `proposal-approved.md`. Rewrite earlier rounds of `decision-log.md` (it only appends). Edit `proposal-vN.md` or any review file. Make improvements to the proposal that no finding requires. Change source code. Accept "not applicable" or "by design" without a reference as a rationale.

**What it produces.** A `## Round <N>` section appended to `decision-log.md` (a table of ID, severity, type, disposition, rationale and change, then "Needs human decision", "Needs evidence" and "Deferred preferences"), `proposal-v<N+1>.md`, and `status.yaml` with `proposal_version: <N+1>`, `rounds: <N>`, and `state`: `reconciling` when a decision or evidence is still open, or when `rounds` is 2 or more and any review of that round has a verdict other than `ACCEPT` (it then recommends that a person decide the remaining items instead of running another round), and `in-review` otherwise, when every finding is settled and a second review should run. It commits the files it wrote with `design(<feature>): reconcile round <N>` (`design(<feature>): reconcile round <N> answers` for a run that records your answers) unless the command says "do not commit", staging each file by its path and never retrying a failed commit with `--no-verify`. The reply ends with a `Next:` block chosen in this order: no review of the current version, `/design-review <feature>` in the reviewing model; an open item, `/design-reconcile <feature>` followed by one line per item for your answer; round 2 or later without `ACCEPT`, approval by hand (with a commit) and then `/implementation-author <feature>`, also when the skill stopped for having no review of the current version; `in-review`, `/design-review <feature>` in the reviewing model.

**Example.**

```
You: /design-reconcile bulk-price-import
Claude: Folder: docs/design/bulk-price-import. Appended round 1 to decision-log.md, wrote
  proposal-v2.md, and committed them with status.yaml as "design(bulk-price-import): reconcile round 1".
  Dispositions: 3 ACCEPT, 1 PARTIAL, 1 REJECT, 1 NEEDS-EVIDENCE.
  Needs evidence: R1-04, a timing of the 50k-row apply in one transaction (platform team).
  status.yaml: state reconciling.
  Next: in the authoring model, run this with your answer:
    /design-reconcile bulk-price-import
    R1-04: <your answer>
```

**Pairs with.** [`design-review`](#design-review) writes the review this skill answers and runs again on the revised proposal; [`design-author`](#design-author) writes the first proposal; [`implementation-author`](#implementation-author) starts once a person saves `proposal-approved.md`. [`anti-sycophancy`](#anti-sycophancy) is different: it pushes back on an idea in conversation when there is no review file, while this skill answers a written review finding by finding and records each answer.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill design-reconcile --global -a claude-code -a antigravity
```

Folders: see [`design-author`](#design-author).

**Full definition:** [`skills/design-reconcile/SKILL.md`](skills/design-reconcile/SKILL.md).

---

## `implementation-author`

**What it does.** Implements an approved design as the feature's only code writer. It requires `docs/design/<feature>/proposal-approved.md` and stops when that file does not exist; it never treats the highest-numbered `proposal-vN.md` as approved. When the `state` in `status.yaml` is neither `approved` nor `implementing`, it asks you to confirm that the design is approved. When the last round of `decision-log.md` lists "Needs human decision" or "Needs evidence" items that `proposal-approved.md` does not settle, it lists them and asks before writing code. On the first run it writes `implementation-plan.md`: the gate commands taken from `AGENTS.md`, `CLAUDE.md`, `package.json` or the build configuration (never invented), then small dependency-ordered phases, each with the design sections it implements, what it depends on, one checkbox per file naming the change or the test and the acceptance criterion it proves, and how the phase is rolled back, plus a "Not mapped" section for any design section or acceptance criterion that no task covers. It then builds one phase at a time: code and tests written together, the type-check, the linter and the tests the phase touches run, every failure fixed, and a task ticked `[x]` only when the gates pass. A gate that cannot run is reported as not run and its tasks stay unticked. It stops after each phase unless you asked for all phases. After an implementation review it works through the findings in the newest `implementation-review-<short-sha>.<model>.md` (the one the prompt names, otherwise the one whose SHA comes latest in `git log` of the branch; when the SHA of any review file is not on the branch it asks which one to use) by type: it fixes `bug`, `missing` and `test-gap`; asks you about a `deviation` unless `proposal-approved.md` already specifies what the code does (otherwise it changes the code back to the design, or you update and commit `proposal-approved.md`); removes `scope-creep` unless `proposal-approved.md` now calls for it or you decide to keep it and update and commit `proposal-approved.md`; and does not fix an unsettled `design-gap` in code: it tells you that it goes back to the design cycle by hand (the corrected design is saved as the next `proposal-vN.md`, reviewed with `design-review`, and approved again), and when `proposal-approved.md` already addresses the gap it does not stop on it again, updating `implementation-plan.md` and building any added or changed tasks.

**Requirements.** `proposal-approved.md`, saved by a person, and `brief.md` for the acceptance criteria, in `docs/design/<feature>/`. A feature branch: on the base branch it asks before changing code, and there it commits only when the command says so.

**How to run.** `/implementation-author <feature>`, for example `/implementation-author bulk-price-import`, or `/implementation-author` alone, or a plain sentence such as "implement the approved design for bulk-price-import". The same command writes the plan, builds the next phase, and works through the newest implementation review. Without a slug it uses the only folder under `docs/design/`, or else the folder whose name is part of the current branch name, and asks when more than one fits or none does. Add "run all phases" or "do not commit" only when you want them. The frontmatter declares only `name` and `description`, with no `allowed-tools` or `disallowed-tools`, so the same file works in Claude Code and in Antigravity.

**Use it for.** Building an approved design phase by phase with each acceptance criterion proven by a test, and acting on the findings of an implementation review.

**Triggers on phrases like.** "/implementation-author bulk-price-import", "implement the approved design for <feature>", "continue the phases", "fix the findings of the implementation review".

**What it does not do.** Create or edit `proposal-approved.md`, or set `state: approved`. Edit the brief, a proposal, a review file or the decision log: in the feature folder it writes only `implementation-plan.md` and `status.yaml`. Add a dependency, endpoint, table, flag or abstraction the design does not name. Run migrations against a real environment, deploy, or run anything else that touches a real environment. Redesign in code: when the code cannot follow the design it stops, names the design section, the obstacle and the options, and asks. It records no approval of a deviation itself; if you accept a different approach, you change `proposal-approved.md` and commit it first and it then builds what that file says.

**What it produces.** `implementation-plan.md` (later runs tick its checkboxes, and add or change tasks only when `proposal-approved.md` has changed or an implementation review found something the plan lacks), the code and its tests phase by phase, and `state: implementing` in `status.yaml` when implementation starts or resumes from `approved`. When `proposal-approved.md` already settles every remaining finding and every task in `implementation-plan.md` is already ticked `[x]`, it edits no file and does not re-run the gates. It commits each phase whose gates passed, and the fixes for review findings once their gates pass, with `implementation-plan.md` and `status.yaml` (making no commit when the run wrote no files), unless the command says "do not commit", staging each file by its path and never retrying a failed commit with `--no-verify`. The reply lists the folder it used, the phases finished, each gate with its result, any open deviation or question, and what is left, and ends with a `Next:` block: `/implementation-author <feature>` while phases are left or a question waits for your answer, the command that makes a gate runnable when one could not run on work this run built, the four hand steps for an unsettled `design-gap`, and `/implementation-review <feature>` in the reviewing model once every phase is done or the review findings are fixed or settled.

**Example.**

```
You: /implementation-author bulk-price-import
Claude: Folder: docs/design/bulk-price-import. Wrote implementation-plan.md
  (4 phases, gates: pnpm typecheck / pnpm lint / pnpm test). state: implementing.
  Phase 1 (contracts and schema) finished: typecheck passed, lint passed, 6 tests passed.
  Committed phase 1. Left: phases 2 to 4.
  Next: in the authoring model, run
    /implementation-author bulk-price-import
```

**Pairs with.** [`implementation-review`](#implementation-review) reviews the branch with the other model; a `design-gap` goes back to the design cycle by hand: you save the corrected design as the next `proposal-vN.md`, run [`design-review`](#design-review) on it and approve it again. [`execute-change`](#execute-change) is different: it runs an OpenSpec change in an OpenSpec-managed repository, while this skill implements `proposal-approved.md` from `docs/design/`. [`convert-plan-to-feature`](#convert-plan-to-feature) splits a plan into feature spec files and writes no code.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill implementation-author --global -a claude-code -a antigravity
```

Folders: see [`design-author`](#design-author).

**Full definition:** [`skills/implementation-author/SKILL.md`](skills/implementation-author/SKILL.md).

---

## `implementation-review`

**What it does.** Independent review of a branch against the approved design, by a model that did not write the code (or in CI). It reads `proposal-approved.md` (and stops when that file does not exist), `brief.md` for the acceptance criteria, `AGENTS.md` for project conventions, and the diff against the base branch (`git diff <base>...HEAD`, base `main` unless the prompt names another), reading whole changed files and their callers where the diff alone is not enough. It may read `decision-log.md` to understand the design, but does not re-argue the decisions recorded there. It walks the design section by section (Conforms, Deviates, Missing), looks for additions the design does not call for, checks that each failure mode the design lists is handled in code, checks tenant scope, input validation, authorization and secrets handling in the diff, looks for correctness bugs and migration problems, checks that each acceptance criterion has a test that would fail if the behavior broke, and then checks observability and the `AGENTS.md` conventions. Each finding `I-nn` has a severity, a type (`bug`, `deviation`, `missing`, `scope-creep`, `test-gap`, `design-gap`), a `path:line` it opened to confirm (for a `missing` finding, the place where the item belongs or the line of `proposal-approved.md` that requires it), the problem, a concrete consequence and the smallest fix. It runs the repository's type-check, lint and test commands (taken from `AGENTS.md`, `CLAUDE.md`, `package.json` or the build configuration) unless the prompt says "do not run checks" (all three) or "do not run tests" (only the tests), and reports each result; it never runs a command that writes files, such as a lint script with `--fix` or a formatter, and reports one as not run. The last line is `VERDICT:` with `BLOCK` (any Critical finding, a `design-gap` of High or above, or failing type-check or tests), `REVISE` (no `BLOCK` condition holds, and the review has at least one of: a High finding, an acceptance criterion with Missing coverage, an unapproved `deviation`) or `ACCEPT` (no `BLOCK` or `REVISE` condition holds, and only Medium and Low findings remain).

**Requirements.** `proposal-approved.md` and `brief.md` in `docs/design/<feature>/`, and a branch with the feature's commits on top of a base branch. Nothing uncommitted: before it reads the diff the skill runs `git status --porcelain` and stops, writing nothing, when any change is uncommitted apart from untracked review files in the feature folder (files `.gitignore` excludes do not count). In stdout mode only changes to tracked files stop it, and it then prints the reason and `VERDICT: BLOCK` as the last line.

**How to run.** `/implementation-review <feature>`, for example `/implementation-review bulk-price-import`, or `/implementation-review` alone, or a plain sentence such as "review the branch against the approved design for bulk-price-import". Without a slug it uses the only folder under `docs/design/`, or else the folder whose name is part of the current branch name, and asks when more than one fits or none does. Add a base branch only when it is not `main`. The frontmatter declares only `name` and `description`, with no `allowed-tools` or `disallowed-tools`, so the same file works in Claude Code and in Antigravity. Read-only is therefore kept by the skill's instructions and by running it on a clean checkout or a separate worktree, not by a tool restriction.

**Use it for.** Checking a feature branch against its approved design before merging, run by the model that did not write the code, or in CI with the review printed for a pull request comment.

**Triggers on phrases like.** "/implementation-review bulk-price-import", "review the branch against the approved design", "check implementation conformance".

**What it does not do.** Fix anything: no edits to source, tests or design documents, and no commits. Run migrations, deployments or anything that touches a real environment. Cite a line from memory of the diff. Let pre-existing problems change the verdict: at most five go under "Out of scope observations". Propose a redesign for a `design-gap`: it describes the problem and sends it back to the design cycle. Raise style points a linter would catch.

**What it produces.** `docs/design/<feature>/implementation-review-<short-sha>.<model>.md`, where `<short-sha>` is `git rev-parse --short HEAD`: a header (reviewer, commit and base, design, checks run), a summary, a conformance table per design section, the findings, an acceptance-criteria coverage table (Covered, Weak, Missing), out-of-scope observations, and the `VERDICT:` line. In CI, or when told to, it prints the same review to stdout and writes no file; the review is then the whole reply, with nothing after the `VERDICT:` line. Otherwise the chat reply gives the folder it used, the file path, the verdict and the count of findings by severity, and ends with a `Next:` block: the `git add` and `git commit` lines for the review file, then `/implementation-author <feature>` in the authoring model after `REVISE` or `BLOCK` (the four hand steps for a `design-gap`), or "open the pull request" after `ACCEPT`.

**Example.**

```
You: /implementation-review bulk-price-import
Claude: Folder: docs/design/bulk-price-import. Wrote implementation-review-9f3e2b1.claude.md (base main).
  VERDICT: REVISE. Findings: 0 Critical, 1 High, 2 Medium.
  Checks: typecheck passed, lint passed, tests passed.
  Next: commit the review file, then in the authoring model run /implementation-author.
    git add -- 'docs/design/bulk-price-import/implementation-review-9f3e2b1.claude.md'
    git commit -m 'design(bulk-price-import): implementation review 9f3e2b1 by claude'
    /implementation-author bulk-price-import
```

**Pairs with.** [`implementation-author`](#implementation-author) writes the code and acts on this review's findings; [`design-review`](#design-review) is the matching review for the proposal. [`pr-review`](#pr-review) is different: it reviews a Bitbucket pull request and posts a comment, while this skill writes a file (or prints to stdout) and posts nothing. [`verify-implementation`](#verify-implementation) is different too: it verifies one's own finished work and fixes what it finds, while this skill is run by a model that did not write the code and fixes nothing.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill implementation-review --global -a claude-code -a antigravity
```

Folders: see [`design-author`](#design-author).

**Full definition:** [`skills/implementation-review/SKILL.md`](skills/implementation-review/SKILL.md).

---

## `coding-standards`

**What it does.** Enforces a reuse-before-build ladder when Claude writes new TypeScript/Node or C#/.NET code: reach for a built-in or standard-library API first, then (C#) a first-party `Microsoft.Extensions.*` package, then a widely-adopted library the project already uses — and only when every rung fails, write a custom implementation. One consistency exception overrides the rung order: where the project already uses one library consistently for the exact task, matching that established convention outranks introducing a rung-1 built-in alongside it — or, if the two genuinely conflict, the conflict is named to you rather than decided silently. On top of the ladder: precise types (no `any`, no `object`/`dynamic`), specific error classes instead of bare `Error`/`Exception`, C# async discipline (`CancellationToken`, no sync-over-async), and short doc comments on non-obvious members.

**Requirements.** None. Purely behavioral — it changes what code Claude writes, not what tools it can use.

**How to run.** Auto-triggers when Claude is about to write a new utility/helper/service or add/choose a dependency in TS or C#, or run `/coding-standards`. Declares no `allowed-tools`/`disallowed-tools` — it guides code-writing and must not drop tools.

**Use it for.** Keeping generated code on the platform: no hand-rolled retry loops, date parsers, deep clones, or HTTP wrappers when `fetch`, `structuredClone`, LINQ, or an already-installed library does the job — and no surprise dependencies, because a missing library is always a question to you first.

**Triggers on phrases like.** "write a helper/utility/function to X", "implement retry / parsing / validation logic", "create a service for Y", "should we add lodash/Polly/date-fns", "which library for X".

**What it does not do.** Fire on code review or critique asks, debugging of existing behavior, trivial edits (a typo, rename, one-line fix), or languages other than TypeScript/C#. It never adds a dependency on its own — a missing library is surfaced as a question, never a silent `npm install`.

**What it produces.** No files or reports — a behavioral discipline that changes the code Claude writes. It is also the canonical copy of the `## Coding standards` block checked into Mi9 repos' `CLAUDE.md` files; the `<!-- source -->` comment in those blocks points here.

**Example.**

```
You: write a helper that retries a fetch up to 3 times with backoff
→ Ladder check: no retry library in package.json. Want p-retry added, or a
  zero-dependency helper? [asks]
→ "no new deps" → small helper on fetch + setTimeout from timers/promises,
  throws RetryExhaustedError extends Error, one-line JSDoc.
```

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill coding-standards
```

**Full definition:** [`skills/coding-standards/SKILL.md`](skills/coding-standards/SKILL.md).

---

## `fix-bug`

**What it does.** Enforces a four-phase debugging discipline instead of guess-and-check: (1) root-cause investigation, (2) pattern / context analysis, (3) ranked hypotheses, one tested at a time, (4) fix the cause behind a failing test. Hard rules: no fix before root-cause investigation, and after three failed fixes, stop and question the architecture rather than trying a fourth. Phase 1 needs a reproduction loop before any diagnosis: one named command, run once with its output shown, that fails on the exact symptom, fast and deterministic (a flaky bug is pushed to the highest reproduction rate you can reach — loops, parallel runs, load, injected sleeps — before diagnosis), then minimised one element at a time. Phase 3 writes down 2–4 ranked hypotheses, each with a falsifiable prediction, and tests only the top one; a failed test moves to the next on the list. Phase 4 puts the regression test at a seam that exercises the bug as it happens at the real call site. Temporary logs carry a unique `[DEBUG-xxxx]` prefix so cleanup is one grep, and shown diagnostics are redacted (`<REDACTED>`, credentials only via environment variables). In a repository with `openspec/specs/`, it decides before the fix whether the fix needs an OpenSpec change: yes when a spec describes the behavior and the fix changes it, or the fix adds a rule a spec should state; no when the spec already describes the right behavior or no spec describes it. It writes the decision into the plan with the quoted spec line or the words it searched for. On yes, the plan's first step is the change with its full spec text, and after approval it writes the change with `openspec-propose`, ticks the tasks, runs `openspec validate --strict`, and puts the change folder in the same commit as the fix. After Phase 4 the reply ends with a `Next:` line: `/verify-implementation` with the ticket's acceptance criteria, then push, open the pull request and run `/pr-review` in a new session; an OpenSpec change is archived after the merge. No `Next:` line when it runs as a subagent.

**Requirements.** A failure you can reproduce, and a way to run it — your test runner / build / repro command (it uses `dotnet test`, `npm test`, etc.). git helps for the "what recently changed" step. No tokens or network.

**How to run.** Auto-triggers on debugging asks, or run `/fix-bug`. `allowed-tools: Read, Grep, Glob, Bash, Edit, Write`.

**Use it for.** Any failure you're about to fix — a bug, a failing or flaky test, a regression, a build break, a crash, "works locally but not in CI", or a repeated failed-fix loop. Most valuable exactly when it's tempting to skip: under time pressure and when a fix "looks obvious."

**Triggers on phrases like.** "why is this broken", "this test is flaky", "my fix didn't work", "this keeps failing", "it works locally but not in CI", or a pasted stack trace. Not for trivial self-evident edits (a typo, a rename).

**What it does not do.** Propose a fix before the root cause is found. Bundle a refactor or "while I'm here" cleanup into the fix. Keep trying on the same theory — it states the running fix-attempt count in the visible reply on every failed fix, and three failed fixes means the design is the suspect, so it stops to raise that with you.

**What it produces.** No artifacts — a debugging discipline that ends in a root-cause fix behind a failing test (red before, green after). Ships `references/` (backward root-cause tracing, defense-in-depth validation, condition-based waiting for flaky tests).

**Example.**

```
You: this test passes locally but fails in CI
→ Phase 1: read the full error, reproduce, check the recent diff, instrument the CI/build/test
  boundary to see which layer differs (not guess). Found: CI sets TZ=UTC; the test asserts a
  local-time string. One fix at the root (format with an explicit timezone), behind a test that
  fails before and passes after.
```

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill fix-bug
```

This skill was named `systematic-debugging` until 2026-12-01. If you installed it under that name, remove the old copy so two copies do not load for the same request:

```
npx skills remove systematic-debugging --global
```

**Full definition:** [`skills/fix-bug/SKILL.md`](skills/fix-bug/SKILL.md) (plus the three technique references). Adapted from [`obra/superpowers`](https://github.com/obra/superpowers) (MIT) — decoupled, Windows-clean, with .NET/xUnit + TS/Vitest examples. The reproduction-loop, ranked-hypotheses, seam, log-tag, redaction, and flaky-rate rules are adapted from [`mattpocock/skills`](https://github.com/mattpocock/skills) `diagnosing-bugs` (MIT, © 2026 Matt Pocock).

---

## `verify-implementation`

**What it does.** The post-implementation gate — `plan-eng-review`'s counterpart on the other side of the code. Takes a finished implementation plus whatever asserts it is complete (a feature file's acceptance criteria, a plan, a ticket, a PR description, or a subagent's completion report) and adversarially verifies the claim: audits the report against the actual diff (a claimed change absent from the diff is the most serious finding it can produce), re-derives every acceptance criterion from its own evidence, reads every new test body and re-runs mutation proofs to catch tautological guards — *a test that cannot be made to fail is not a guard* — re-runs the project's own quality gates reading output rather than exit codes, then **fixes what it finds** on the same branch in dedicated commits and re-runs the gates. The report ends with a `Next:` line set by the verdict: on `CLEAN` or `FIXED`, push, open the pull request and run `/pr-review` in a new session (or the next unfinished feature file); on `NEEDS ATTENTION`, fix and run it again. No `Next:` line when it runs as a subagent.

**Requirements.** A completed implementation in a git repo (the diff is the review object), and **a claim of doneness**. Written acceptance criteria are the preferred input — the `features/NN - <name>.md` files from [`convert-plan-to-feature`](#convert-plan-to-feature) are the ideal shape — but a plan, ticket, PR description, or an agent's own report works; an informal claim gets a derived acceptance table, labeled as derived. With no claim at all it refuses: there is nothing to verify against. The project's own quality gates as its `CLAUDE.md` defines them.

**How to run.** Auto-triggers when an implementation is finished and something asserts it is correct, or run `/verify-implementation`. `allowed-tools: Read, Edit, Write, Bash, Grep, Glob`. Pins `model: opus` — a weaker review returns `CLEAN` on broken work, and `CLEAN` is acted on; the failure mode of this skill is false assurance.

**Use it for.** Verifying a subagent's (or teammate's) "done" report before acting on it, gating a feature branch against its acceptance criteria before merge, checking whether new tests actually guard anything, and closing the loop on an initiative implemented from `convert-plan-to-feature` specs.

**Triggers on phrases like.** "verify the implementation", "the agent says it's done — check it", "audit this against the acceptance criteria", "is this actually done", "double-check the work before I merge", "the tests pass but I don't trust them".

**What it does not do.** Review a written plan before code exists ([`plan-eng-review`](#plan-eng-review)). Open-ended critique of an idea ([`anti-sycophancy`](#anti-sycophancy)) or debugging a known failure ([`fix-bug`](#fix-bug) — this skill starts from a claim of success, not a known failure). Manufacture findings — if the implementation is correct it says so plainly; a short review that confirms real evidence is a good review. Change a decision the plan or feature file locked, or widen scope — both go in the report, not into edits. Commit to a shared branch, push, or open a PR — fixes land on the working branch in dedicated commits, and if the work sits directly on `main` it proposes the fixes instead of committing.

**What it produces.** Fix commits on the working branch (when findings are fixable in scope), plus a six-section report: a verdict — `CLEAN` / `FIXED` / `NEEDS ATTENTION`, bound by a decision table (any unfixed finding, locked-decision conflict, or not-run gate ⇒ `NEEDS ATTENTION`) — with a one-line *Passes not run* slot naming any verification pass it skipped and why, a claim-vs-diff audit, findings most serious first each with `path:line` and fixed-or-not status, mutation proofs with verbatim failure output (each proof re-runs only the targeted test file or single test — the full suite is the separate gate pass), gate results including not-run-with-reason, and an acceptance table backed by the reviewer's own evidence. On a `CLEAN` or `FIXED` verdict against a `convert-plan-to-feature` feature file it also writes that feature's Status cell to `done` in the initiative's `REQUIREMENTS.md` — a write outside the reviewed diff, so it is named explicitly in the report (a `NEEDS ATTENTION` verdict changes no Status cell). When run as a subagent, the report is the run's return value — findings never get lost as chat text. Ships `references/` (the seven-pass checklist, the tautology catalog, the report skeleton).

**Example.**

```
You: the subagent says feature 07 (list caching) is done and tested — verify before I merge
→ Claim audit: the "pages can never change" argument has 3 premises; 2 hold, 1 is false —
  the ordering column is a caller-supplied business timestamp, and two shipped paths
  backdate it, so a backdated record lands mid-list on a page the cache marked fresh.
  Fixed: removed the line, rewrote the comment to name both backdating paths, added a
  regression guard, mutation-proved it (re-adding the line fails: expected 2, received 1).
  Gates re-run green. VERDICT: FIXED — 1 finding, fixed in 2 commits on the branch.
```

**Pairs with.** [`convert-plan-to-feature`](#convert-plan-to-feature) — its feature files' acceptance criteria are this skill's highest-preference input; decompose the plan there, verify the implementation here. [`plan-eng-review`](#plan-eng-review) — the same gate discipline on the other side of implementation (see the [recommended workflow](#recommended-workflow--from-idea-to-verified-code)). [`verify-frontend-change`](#verify-frontend-change) — browser-level evidence for frontend work; this skill verifies at the code-and-criteria level.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill verify-implementation
```

**Full definition:** [`skills/verify-implementation/SKILL.md`](skills/verify-implementation/SKILL.md) (plus the verification checklist, tautology catalog, and report skeleton under `references/`). Distilled from the review brief used in a 20-feature internal Mi9 initiative (July 2026), where each feature was implemented by one subagent and independently reviewed by another — and the reviews repeatedly beat their implementers. Not adapted from an external project.

---

## `verify-frontend-change`

**What it does.** Closes the "should work now" gap on frontend work. After a UI change it runs a five-step browser verification loop via the Chrome DevTools MCP server: start (or reuse) the dev server → open the affected page → interact with the changed behavior → require zero new console errors → record a performance trace. A change is reported *done* only when every step passes in one uninterrupted pass; any failure gets fixed and the loop reruns from the top.

**Requirements.** The [Chrome DevTools MCP server](https://github.com/ChromeDevTools/chrome-devtools-mcp) registered in Claude Code (`claude mcp add chrome-devtools --scope user npx chrome-devtools-mcp@latest` — needs Node 20.19+/22.12+/23+ and a current Chrome). Without it the skill stops and reports the change **unverified** instead of pretending. Plus a web app with a runnable dev server.

**How to run.** Auto-triggers when a frontend change is about to be declared done, and on verify-asks; or run `/verify-frontend-change`. Declares no `allowed-tools` (unrestricted) — shell and browser actions prompt per your own permission settings, including your `chrome-devtools` MCP tools.

**Use it for.** Any web-app change you'd otherwise sign off from a green build — component behavior, style tweaks, routes, client state — in any framework with a dev server (Vite, Next.js, CRA, Angular, Nuxt, Astro, SvelteKit, Remix; same loop for Rails/Django/ASP.NET-served frontends).

**Triggers on phrases like.** "verify it works", "check it in the browser", "make sure nothing broke", "does it actually render", "test the UI change" — and proactively whenever a frontend edit is about to be called done/fixed/working. Does **not** trigger for backend-only, CLI, test-only, or docs-only changes.

**What it does not do.** Call a change done from a clean edit, green build, or HMR reload. Resume mid-loop after a fix — a fix voids earlier evidence, so it reruns from Step 1. Patch forever — after 3 failed fix-and-rerun cycles on the same step it stops and questions the approach instead of trying a 4th. Invent login credentials, kill a dev server it didn't start, or hide a blocked step — "blocked, here's exactly what wasn't checked" is a valid end state; fake-verified is not.

**What it produces.** No repo artifacts — an evidence-backed verdict in chat: the URL verified, the interactions performed, console triage (new vs pre-existing), and trace numbers (LCP/CLS, flagged long tasks) with dev-mode caveats. Ships `references/` (`chrome-devtools-mcp.md` tool cheatsheet, `dev-server-playbook.md`).

**Example.**

```
You: swap the settings page's theme toggle for the new ThemePicker — done?
→ Not yet — verifying. Started `pnpm dev` (localhost:5174 — port hopped), opened
  /settings, picked "dark", saved, reloaded — persisted. Console: 1 new error
  (ThemePicker.tsx:42, `prefs` undefined) → fixed, reran from the top: 0 errors.
  Trace: LCP 1.1s, CLS 0.00, no new long tasks (dev-mode numbers).
  Verified — done. Dev server stopped.
```

**Pairs with.** [`trim-initial-bundle`](#trim-initial-bundle) — when the trace step flags heavy first-load JS on a Vite app, that skill finds and defers the vendor weight.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill verify-frontend-change
```

**Full definition:** [`skills/verify-frontend-change/SKILL.md`](skills/verify-frontend-change/SKILL.md) (plus the tool cheatsheet and dev-server playbook under `references/`).

---

## `dead-code-removal`

**What it does.** Takes an existing, dated dead-code analysis and its removal plan and re-checks every finding against the code as it is today, using parallel read-only re-check subagents. Each agent re-proves each claim from scratch with a repository-wide search rather than trusting the old evidence, and returns one of four verdicts: VALID (still unused), CHANGED (still unused, but moved, renamed, or otherwise different from the claim), INVALID (something uses it now, or the claim was wrong to begin with), or GONE (already deleted, or the named file no longer exists or is not tracked). The fresh verdicts are written into the plan and a new `NN-recheck-<YYYY-MM-DD>.md` file next to the analysis (the analysis itself gets at most one index paragraph and one table row; its original findings are not rewritten), the checked plan is shown for approval, and only then does the skill delete the statically proven dead code, one plan step at a time, in a dedicated git worktree, running the project's own quality gates after every step and comparing each result to a pre-deletion baseline. The final report ends with a `Next:` line: `/verify-implementation` in the named worktree and branch, then push, open the pull request and run `/pr-review`; or the uncommitted step, gate failure or open question to resolve first. No `Next:` line when it runs as a subagent.

**Requirements.** An existing dead-code analysis and its removal plan already on disk — a folder or a file of findings, each with a location and its evidence, plus a document that turns the findings into ordered deletion steps (the plan can be the same file as the analysis). A git repository, since the deletion phase works in a dedicated worktree, created beside the repository, detached at a base commit the skill asks you to choose before it creates anything. The repository's own quality gates (format check, lint, typecheck, build, tests), run once as a baseline before anything is deleted and again after every step. If no analysis exists at all, the skill stops and says so — it checks and executes an analysis, it does not produce one from scratch.

**How to run.** Auto-triggers when a dead-code report, an unused-code list, or a dead-code removal plan already exists and the user wants it re-checked or acted on. Declares no `allowed-tools`. Pins `model: opus`.

**Use it for.** Bringing a dead-code analysis back up to date after other commits have moved lines, added callers, or deleted files since it was written, and then removing whatever the fresh re-check still proves is unused.

**Triggers on phrases like.** "re-check the dead code analysis", "update the code validity of the dead-code report", "is this dead-code list still accurate", "the analysis is a week old, check it and start removing", "execute the dead-code removal plan", "start Step 1 of the dead code plan in a worktree".

**What it does not do.** Find dead code from scratch when no analysis exists yet — produce the analysis first. Delete one file or symbol the user names directly. Fix static-analyser smells. Delete anything whose deadness depends on configuration, deploy settings, or traffic — this skill deletes on static proof only, and leaves runtime-gated suspects in place for a person to decide. Fix a gate failure forward — a step whose gate result is worse than the baseline is reverted path by path (not patched), recorded under Skipped, and the run continues with the next step, skipping any later step that depends on it; the one exception is a lint auto-fix that only reorders imports, and only when the user approved it in advance. Delete a defect it finds along the way — a branch that never runs because of a bug (an uninjected dependency, an unregistered plugin) is reported as a bug to fix, never deleted, and state that production code writes but only tests read is recorded as a follow-up. Commit or push without the user's approval — it stages only the current step's files, each by its explicit path, never `git add -A` or `git add .`, and shows the staged list and the proposed commit message before every commit.

**What it produces.** A dedicated git worktree with the deletions applied: the re-check documents as the branch's first commit and then one commit per plan step, each made only once the user approves it. A document git ignores is edited where it is and reported as not committed. A new dated file next to the analysis, `NN-recheck-<YYYY-MM-DD>.md`, recording the commit range, the method, the counts per area, and every INVALID, CHANGED, and GONE item with its evidence. The plan itself edited in place: a status line with the re-check date and commit, corrected line numbers, INVALID items removed or rewritten, and cascade items, missed test files, and missed documents added to the step they belong to. A final check over the whole result: a clean build and test run with the task runner's cache turned off, and a search of the code and the documents for every removed name and deleted file. A final report in six sections: what was removed (files, symbols, and commit hash per step), what was skipped and why, every change that is not a pure deletion (such as a removed configuration validation rule that changes start-up behaviour), every gate result per step and for the final check against the baseline, every defect and follow-up found (never deleted, only reported), and which plan steps are left and what each one needs.

**Why it pins `model: opus`.** The failure mode this skill has to avoid is a re-check that calls an item VALID when the code as it stands today already uses it. A weaker model is more likely to return that wrong verdict on live code, and that verdict is what leads straight into deleting something that is not actually dead.

**Where it came from.** Distilled from a live run on a TypeScript monorepo on 2026-09-24, six days and fourteen commits after the original analysis was written: five re-check agents checked about 245 items, found 11 INVALID or GONE and 29 CHANGED, and at least 4 of the INVALID items sat in files that no commit had touched since the analysis — showing that "did this file change?" is not a safe stand-in for a real re-check. It also adopts ideas from three published skills — `parcadei/continuous-claude-v3`'s `dead-code`, `code-yeongyu/oh-my-openagent`'s `remove-deadcode`, and `pproenca/dot-skills`'s `knip-deadcode`: re-checking each item right before deleting it, reverting a failing step instead of fixing forward, comparing gate results to a baseline, a false-positive checklist, re-scanning for cascade dead code after each deletion, one category of findings per commit, a separate test-only verdict left for the user to decide, and asking to split a step that holds more than about 50 items.

**Example.**

```
You: the dead-code analysis is a week old — check it and start removing what's still dead
→ Base commit? [current head recommended]
You: current head
→ Worktree ../<repo>.worktrees/dead-code-removal-<YYYY-MM-DD> created, detached at that commit. Baseline gates green.
  5 re-check agents checked 62 items: 4 INVALID (each with the file and line now using it),
  2 GONE, 9 CHANGED (line number moved), 3 cascade items found. Checked plan: 4 steps, 47 items.
  Show the checked plan for approval? [shown]
You: approved, go
→ Step 1 (12 whole-file deletions): gates green, matches baseline. Staged files and commit
  message shown — approve to commit?
```

**Pairs with.** [`session-cleanup`](#session-cleanup) — this skill deliberately leaves its worktree in place once done ("removing it is the user's decision once the branch is merged"), which is exactly `session-cleanup`'s job to do once that happens.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill dead-code-removal
```

**Full definition:** [`skills/dead-code-removal/SKILL.md`](skills/dead-code-removal/SKILL.md) (plus the re-check agent brief and the false-positive checklist under `references/`).

---

## `trim-initial-bundle`

**What it does.** Finds heavy vendor libraries that ship on a React + Vite app's **initial JavaScript load** but are only needed behind a lazy route or click, and gets them off first load — shrinking download/parse cost, LCP, and TTI. It decides everything from the **built `dist`** (a zero-dependency analyzer ranks what's actually on first load), never from source guesses, then diagnoses *why* a library leaks and fixes it. The report ends with a `Next:` line: once every Phase 5 check passes, commit the changes, then `/verify-implementation`, push, open the pull request and run `/pr-review`; or the failed check to fix first. No `Next:` line when it runs as a subagent.

**Requirements.** A **React + Vite / Rollup / Rolldown** app (not Next.js, not raw Webpack). A **production build it can run** — the method works off `dist/`, so the build must succeed and produce `index.html` + `.js` chunks. **Node** for the bundled analyzer (`scripts/analyze-initial-load.mjs`, zero dependencies). git is used only at the verify step (clean-baseline comparison). *Windows note:* it builds from the project root with absolute paths — never `cd` into `dist` during a rebuild (Vite's `emptyOutDir` fails with `EPERM`).

**How to run.** Auto-triggers on bundle / first-load / "why is X in the main chunk" asks, or run `/trim-initial-bundle`. `allowed-tools: Bash, Read, Edit, Write, Grep, Glob, WebFetch`.

**Use it for.** "Our JS bundle is too big", "the app loads slowly", "why is recharts / monaco / cmdk in the main chunk", "lazy-load this heavy dependency", "improve LCP / TTI / Lighthouse on our Vite app".

**Triggers on phrases like.** "reduce / shrink / trim the bundle", "first-load / initial-load size", "why is `<library>` in the entry / index chunk", "defer / lazy-load `<heavy dep>`", "what's bloating my Vite build", "speed up first load".

**What it does not do.** Run on Next.js or raw Webpack — it says so and stops. Commit or push. Assert anything it hasn't grepped out of `dist`. Add a `manualChunks` entry to "isolate" a lib (it only *removes* one once proven). Edit before you approve the plan.

**What it produces.** First, a read-only ranked initial-load report plus a per-candidate leak diagnosis (eager import / un-tree-shaken barrel re-export / `manualChunks` hoist). Then a plan presented **for your approval** — library, size, leak mechanism with grep evidence, exact edits, projected brotli/gzip saving. On approval it applies one fix at a time, rebuilds, re-runs your gates, compares against a clean baseline, and reports before/after sizes. Ships `references/` (diagnosis + verification) and the analyzer under `scripts/`.

**Example.**

```
You: our Vite dashboard's first load is huge — why is recharts in the main chunk?
→ Built dist; analyzer: recharts-*.js = 142 kB br on the initial load.
  Leak: barrel `export { Chart } from './charts'` consumed by the always-mounted layout.
  Plan: drop the dead re-export + lazy-split <Chart>. Projected saving ~142 kB. Approve?
→ (after approval & rebuild) recharts now only in the lazy Reports chunk; initial JS 480→338 kB.
```

**Pairs with.** [`verify-frontend-change`](#verify-frontend-change) — after trimming, verify the app still renders and behaves in a real browser.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill trim-initial-bundle
```

**Full definition:** [`skills/trim-initial-bundle/SKILL.md`](skills/trim-initial-bundle/SKILL.md) (plus the diagnosis / verification references and the `analyze-initial-load.mjs` analyzer under `scripts/`).

---

## `update-dependencies`

**What it does.** Research-first dependency updater for any JavaScript/TypeScript project. Auto-detects the package manager and workspace layout, classifies outdated packages into safe (patch/minor) and major groups, bulk-applies the safe bumps behind a green gate, then handles each major individually — reading real release notes and changelogs first, migrating code for breaking changes, and reverting any group that won't go green. The report ends with a `Next:` line: review and commit the changes on the work branch, then `/verify-implementation`, push, open the pull request and run `/pr-review`; or the update failure to fix first. No `Next:` line when it runs as a subagent.

**Requirements.** A JS/TS project with exactly one lockfile at the root (npm, pnpm, yarn Classic, yarn Berry, or bun) and that package manager on `PATH`. **git with a clean working tree** — it stops and asks you to stash/commit if the tree is dirty. Internet access (it researches every major before touching it). It respects the project's declared Node target (`engines.node` / `.nvmrc` / `.node-version`) and skips bumps that would require a newer Node. No prebuilt artifact needed — it runs whatever quality gates exist and skips the ones that don't.

**How to run.** **Manual-only** (`disable-model-invocation: true`) — it never auto-activates. Invoke it explicitly:

```
/update-dependencies                    # update everything outdated
/update-dependencies zod                # scope to one package (+ its lockstep ecosystem)
/update-dependencies react vitest       # scope to several
```

`allowed-tools: Bash, Read, Grep, Glob, Edit, Write, WebSearch, WebFetch, Agent`.

**Use it for.** Keeping a project current without reading every changelog yourself — periodic maintenance runs, pre-release sweeps, or a scoped single-package upgrade that needs safe migration.

**What it does not do.** Commit or push (changes stay on the work branch for you to review). Run on a dirty tree or with an ambiguous lockfile (it stops and asks). Make behavioral decisions on its own — a changed runtime default or a removed feature with several replacements pauses for you. Adopt a version needing a newer Node than the project targets.

**What it produces.** A work branch with the edits applied: the current branch when its name already has a Jira key (a `start-ticket` branch), `feature/<KEY>-update-dependencies` off the detected default branch when a Jira key is given as an argument, otherwise a safety branch `agent/update-dependencies/<timestamp>-<rand>` off the detected default branch, with the edits applied there, and an end-of-run chat report: **Updated / Migrated / Skipped-Reverted / Warnings / Branch**. Your working branch is never touched.

**Example.**

```
You: /update-dependencies
→ Branch agent/update-dependencies/20260630-a1c4 off the detected default branch (origin/main here).
  Safe pass: bumped 18 patch/minor (vite 7.0.2→7.0.6, …) — gates green.
  Majors: zod 3→4 migrated (2 files); react-router 6→7 skipped (needs Node 22, project targets 20).
  No commits made. Review with `git diff`.
```

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill update-dependencies
```

**Full definition:** [`skills/update-dependencies/SKILL.md`](skills/update-dependencies/SKILL.md) · **README:** [`skills/update-dependencies/README.md`](skills/update-dependencies/README.md) (plus the per-PM command reference and lockstep-ecosystem table under `references/`).

---

## `security-vulnerability-scan`

**What it does.** OWASP Top 10:2025-aligned static vulnerability scanner. Reads your source tree — web frameworks, IaC, container configs, dependency lockfiles, secrets — and writes a structured, severity-ranked assessment to disk. Never runs your app.

**Requirements.** A source tree in the working directory. (If the directory is empty it asks for a GitHub URL and clones it with `gh` — that path needs network access.) The core static checks need nothing else. *Optional* dependency-auditors and secret-scanners (`npm audit`, `pip-audit`, `gitleaks`, `trivy`, `osv-scanner`, …) deepen the scan if they're installed, and are cleanly skipped if not. No tokens or credentials.

**How to run.** Auto-triggers on security/review asks, or run `/security-vulnerability-scan`. `allowed-tools: Read, Grep, Glob, Bash, Write`.

**Use it for.** PR reviews, periodic full-repo sweeps, onboarding to an unfamiliar codebase, or any "is there anything obvious" check. Designed to over-trigger rather than miss a real risk.

**Triggers on phrases like.** "review this code", "security review", "audit this app", "scan for vulnerabilities", "OWASP check", "find secrets", "harden security", "pentest this", "is this safe to ship".

**What it does not do.** Modify anything — never touches source, configs, dependencies, lockfiles, `.env*`, or `.gitignore`; the only write is under `audit/`. It declares `disallowed-tools: Edit, NotebookEdit`, which drops those tools while the skill is active (a per-turn guard — the restriction clears on your next message). It surfaces a "add `audit/` to `.gitignore`" suggestion but won't edit `.gitignore` itself. The report body proposes no code edits.

**What it produces.** A Markdown report at `<project-root>/audit/<YYYY-MM-DD>/report.md` (a same-day re-run writes `report-HHMMSS.md` so nothing is overwritten) with findings ranked Critical / High / Medium / Low, OWASP A0X:2025 + CWE mappings, `file:line` citations, attack scenarios, remediations, and a prioritized fix list. **Read-only on your source tree.** It echoes the report path and previews the top 3 findings in chat.

**Example.**

```
You: security review this repo before I open the PR
→ Wrote audit/2026-06-30/report.md (12 findings). Top 3:
  SEC-001 (Critical) Hard-coded Stripe live key — src/config.ts:12 — A04:2025
  SEC-002 (High)     SQL built by string concat — src/db/orders.ts:88 — A03:2025
  SEC-003 (Medium)   Missing auth check on /admin/export — A01:2025
```

**Pairs with.** [`live-app-security-audit`](#live-app-security-audit) — the runtime counterpart. This skill reads the source; that one probes the deployed instance. Their reports land side-by-side under `audit/<date>/`.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill security-vulnerability-scan
```

**Full definition:** [`skills/security-vulnerability-scan/SKILL.md`](skills/security-vulnerability-scan/SKILL.md) (plus per-category reference docs under `references/`).

---

## `live-app-security-audit`

**What it does.** Runtime security audit of a deployed, live web app. Runs seven checks against the running target — security headers, TLS / SSL Labs grade, frontend-bundle secret search (including the Supabase anon-vs-`service_role` triage), `localStorage` / `sessionStorage` token exposure, unauthenticated endpoint inspection, login rate-limiting, and password-reset / login username enumeration — and writes a structured assessment.

**Requirements.** A deployed, reachable URL and outbound HTTPS. A mandatory **authorization gate (Step 0)**: you confirm the exact target and that you own or are authorized to test it — if you can't, the skill stops. The two *active* probes (rate-limit, enumeration) need your explicit consent, and the enumeration check works best if you supply a test-account email you control. It leans on `securityheaders.com` and the SSL Labs API when reachable and falls back to a local `curl` HTTPS check otherwise. No API token required.

**How to run.** Auto-triggers on live-audit asks (it'll ask for the URL if you don't give one), or run `/live-app-security-audit`. `allowed-tools: Read, Grep, Bash, WebFetch, Write`.

**Use it for.** Auditing a "vibe-coded" SPA you just shipped, checking that build-time env vars didn't leak into the bundle, sanity-checking production headers/TLS, and probing the most common runtime weaknesses on small / fast-shipped apps.

**Triggers on phrases like.** "audit my live site", "audit https://…", "are my API keys in the bundle", "Supabase anon key exposed", "check my security headers", "what's my SSL Labs grade", "JWT in localStorage", "test my login rate limit", "production security audit".

**What it does not do.** Touch the live app's data or your source tree — it declares `disallowed-tools: Edit, NotebookEdit` to drop those tools while the skill is active (a per-turn guard; the restriction clears on your next message). Send any payload beyond the documented probes. Skip Step 0 — a hedged "I think I own it" is treated as No, and a prior session's authorization does not carry over. It caps active probes (≤15 login attempts, one endpoint per run) and uses RFC-reserved `@example.invalid` emails so no real account is touched. On finding a new attack path it stops and recommends rotation rather than exploiting it.

**What it produces.** A Markdown report at `<project-root>/audit/<YYYY-MM-DD>/live-audit.md` (same-day re-runs append `-HHMMSS`), mirroring the static scan's path so both sit side-by-side under `audit/<date>/`. Findings are ranked Critical → Informational with CWE mappings, redacted evidence, attack scenarios, and remediations. **Read-only on your source and the live app.** A Critical bundle secret makes the reply lead with "Rotate this credential immediately."

**Example.**

```
You: audit my deployed app at https://myapp.example.com — did I leak any keys?
→ Step 0: confirm you own/are authorized to test this target, and OK active probes? (yes)
→ Wrote audit/2026-06-30/live-audit.md. Top findings:
  LIVE-001 (Critical) Supabase service_role key in assets/index-4f2a.js — rotate now
  LIVE-004 (High)     No Strict-Transport-Security header on /login
```

**Pairs with.** [`security-vulnerability-scan`](#security-vulnerability-scan) — run both for source + runtime coverage.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill live-app-security-audit
```

**Full definition:** [`skills/live-app-security-audit/SKILL.md`](skills/live-app-security-audit/SKILL.md) (plus per-check reference docs under `references/`).

---

## `pr-review`

**What it does.** Reviews a Bitbucket pull request end to end and posts the summary back to the pull request, through the Composio MCP tools. Six things in order: fetch the pull request and its diffstat (following the pagination, and falling back to a local `git diff` when Bitbucket reports the diff as truncated); check the skip conditions before anything is cloned (closed, draft, needs no review, or already carrying this skill's own comment at the current head, recognised by its fixed first line `Code review by pr-review` and the head named on its `Reviewed at head <hash>.` line; when the head has moved since that comment, or the comment names no head, it asks whether to re-review instead of stopping; a review comment anyone else posted is not a skip condition); pin a throwaway checkout of the head commit so no line number in the review can move while it is being written, then cross-check that checkout's `--numstat` against Bitbucket's own diffstat and stop if the two disagree; run a parallel diff pass of four agents (two on `CLAUDE.md` and `.claude/rules/` compliance, two on bugs and security), where **every candidate finding then has to survive a separate validation subagent** and an unvalidated finding is dropped rather than reported; run a verification pass that treats every claim in the commit messages and the pull request description as a claim to settle against a primary source rather than as evidence, and that runs the target repository's own gates in the pinned checkout after installing its dependencies there with the install command its own CI runs; write the full report, then post the comment without asking and show its text in the terminal. The terminal reply, never the posted comment, ends with a `Next:` line. For the pull request's author (git user email or name matches the author): give each open finding an outcome and run `/pr-review` again in a new session after a fix, or `/pr-review-request` when the verdict is approve or approve with changes. For a reviewer: the author gives each finding an outcome, and the reviewer approves or requests changes in Bitbucket. No `Next:` line when it runs as a subagent.

**The part that earns its keep** is the verification pass. Reading a diff tells you what the change *says*. It cannot tell you whether the change is *true*: whether the library really behaves the way the commit message says at the version pinned, whether the checklist item the commit claims to have closed is actually ticked, whether the design document the pull request adds supports the code or was written by the same author as the code and is therefore part of what is under review. A claim that could not be settled goes in the report's "what was NOT checked" section with the exact source that would settle it, so a verified claim and an unexamined one never read the same.

**Requirements.** The Composio MCP server registered for the session (`~/.claude.json` or a project `.mcp.json`); with no Composio tools the skill stops rather than falling back to `gh`. A local clone to pin from, which is the current checkout by default, or a clone path or URL passed as the fourth argument for a pull request in another repository. `shellcheck` on PATH if the change touches shell scripts; without it the report says only `bash -n` ran.

**How to run.** Auto-triggers on any Bitbucket pull-request review ask. A bare number (`review PR 29`) resolves the repository from `git remote get-url origin`, and asks rather than guessing when origin is not a Bitbucket remote; `review PR 12 in <workspace>/<repo>` names one explicitly; `--no-comment` does everything up to the report and posts nothing; `--re-review full` or `--re-review new-commits` re-reviews with no question asked, for a `claude -p` run with no person present: `full` reviews the whole pull request again, also at a head already reviewed, and `new-commits` reviews only the commits after the head of its last comment (or, with none added, reports the status of the earlier findings). Declares no `allowed-tools`, because the Bitbucket tools are the user's own MCP registration and cannot be listed; it does declare `disallowed-tools: Edit, NotebookEdit`, since the one file it writes is the report and `Write` covers that (a per-turn guard that clears on your next message, and it does not reach the subagents Step 5 launches, so the never-rules stay workflow discipline too). Pins `model: opus`: this skill posts its conclusion onto a real pull request where a team acts on it, so a weak "no issues found" is the failure that costs the most.

**Severity is assigned from a rubric, not by feel.** `references/severity-rubric.md` draws the lines real reviews fell on: rate on the failure mode rather than on the size of the diff (a one-line change whose failure is silent and permanent outranks a large one that fails loudly); bounded against unbounded usually separates HIGH from MEDIUM; a wrong justification for correct code is a real finding, because the next person changes the code on the stated reason; documentation-only findings are marked and capped at MEDIUM; packaging can raise a finding a level when it removes the cheap escape route, as a risky change committed together with a fix that must not be reverted does.

**Use it for.** Reviewing a teammate's pull request before approving it, reviewing your own before asking anyone else to, and checking a pull request an agent wrote. Being AI-generated is explicitly not a skip condition.

**Triggers on phrases like.** "review PR 29", "review this pull request", "can you review the PR", "review pull request 12 in workspace/repo", a pasted `bitbucket.org/.../pull-requests/<n>` URL, "write me a PR review report", "post a review comment on that PR".

**What it does not do.** Write the message that asks colleagues to review a pull request: that is [`pr-review-request`](#pr-review-request), and on such a request this skill stops before it fetches anything. Push code, merge, or edit the pull request branch. Work on GitHub, or use `gh`: Bitbucket through Composio only. Write any file in the repository except the one report. Put a link of any kind in the posted comment, including a link to the report, or a secret in either. Ask before posting the comment: it always posts, in an interactive session, a `claude -p` run, or a subagent alike, unless you pass `--no-comment`. Review a pull request that is closed, a draft, or already carries this skill's own review comment at the current head (its first line is always `Code review by pr-review`, and its second line names the head it reviewed): it stops and says which condition stopped it. When the head has moved since that comment, it asks whether to re-review instead. With `--re-review` it neither stops nor asks.

**What it produces.** `docs/reviews/pr-review-<repo>-<n>.md`, or the location the repository's own `CLAUDE.md` names for review documents. Reviewing a pull request in a *different* repository from the one you are standing in, the report goes to the scratchpad instead, so nothing is written into an unrelated checkout. The report carries both full commit hashes so the reviewed range can be reproduced, every finding with quoted evidence and concrete replacement code (a finding with no quoted evidence does not go in at all), a section for what was checked and found correct, a section for what was *not* checked with the command that would settle each item, a remediation plan with dependencies and acceptance criteria, and a verdict. A finding that was re-rated or withdrawn mid-review is recorded in both places rather than quietly edited, and if the comment is already posted a threaded reply says so. Then one self-contained summary comment on the pull request, posted without a question.

**Example.**

```
You: review PR 29
-> Pinned 487771d (merge base bea2757); numstat matches Bitbucket's diffstat, 8 files, +589/-41.
   Diff pass: 11 candidates, 6 survived validation. Verification pass: the commit says it closed
   a security-checklist item, but `git diff --name-only` over the range does not contain that
   file and line 353 is still unticked. One finding re-rated HIGH to MEDIUM after reading the
   library source: that retry is bounded at 5 attempts, so the branch fails loudly. The
   correction is recorded in the report. 0 CRITICAL, 0 HIGH, 4 MEDIUM, 12 LOW.
   Report: docs/reviews/pr-review-<repo>-29.md
   Posted the summary comment to the PR: [shows the full text]
```

**Pairs with.** [`verify-implementation`](#verify-implementation) - the same adversarial stance applied to your own finished work against its acceptance criteria, before it ever becomes a pull request. [`plan-eng-review`](#plan-eng-review) - the same evidence discipline one stage earlier, on the written plan.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill pr-review
```

**Full definition:** [`skills/pr-review/SKILL.md`](skills/pr-review/SKILL.md) (plus the report template and the severity rubric under `references/`, and `pin-pr-head.sh` / `shellcheck-safe.sh` under `scripts/`). Written at Mi9 out of a run of real Bitbucket reviews; the rubric's examples are the cases those reviews actually turned on. Not adapted from an external project. Description trigger sweep on 2026-09-16 under real registration (`evals/pr-review/`): 6/6 Bitbucket positives fired, 7/8 hard negatives quiet; the one miss is a bare "review PR 29" in a GitHub checkout, which the skill body stops by asking for the repository. First live run the same day (PR 300 of `licensing-and-deployment-portal`, `--no-comment`): approve, 0 findings. Re-run on 2026-12-16 with `claude-opus-5-5` after the exclusion was changed to name "Review request for <URL>": 6/6 positives fired and 8/8 hard negatives stayed quiet (`evals/pr-review/description-ab-2026-12-16.md`).

---

## `pr-review-loop`

**What it does.** Takes an open Bitbucket pull request from "needs a review" to "every finding has an answer". Each round starts a new Claude Code session that runs [`pr-review`](#pr-review) and posts every finding on the pull request. The session you started then checks each finding against the code, fixes the valid ones in one commit, runs the project's checks, pushes, and replies under the review comment with a table: fixed, wrong (with the evidence), or valid but not fixed (with the reason), and the count of findings still open per severity. The review session is archived as soon as its review is on the pull request and its report is copied. Then a new session reviews the new commits and checks every earlier answer. The run ends when a review has nothing open, or after 5 rounds.

**Why separate sessions.** A session that wrote or fixed the code tends to agree with itself. The reviewer therefore starts with an empty context, gets no opinion about the code, and never fixes anything; the fixing session never reviews. When the fixing session calls every finding wrong and changes nothing, one more round lets a new reviewer check those reasons.

**Requirements.** The Claude Code desktop app: the skill needs the app's tool that starts a session, and in a terminal it says so and stops. A checkout of the pull request's repository: type the command there, because the fixes are made in it, and with a URL of another repository the skill stops. The Composio MCP server with a Bitbucket connection. [`pr-review`](#pr-review) installed, in a version that knows `--re-review`. The right to push to the pull request's branch.

**How to run.** Type the command, or ask for the review and the fixes in your own words: "review and fix PR 29", "review PR 29 and fix the findings", "keep reviewing and fixing until PR 29 is clean". Your request is the approval for the pushes and replies of that run, and for archiving the review sessions it starts. "Review PR 29" alone runs [`pr-review`](#pr-review), which pushes nothing. Claude does not start the loop on its own after it opens a pull request.

```
/pr-review-loop https://bitbucket.org/<workspace>/<repo>/pull-requests/<n>
/pr-review-loop <n>        # the repository of the current checkout
```

**Use it for.** Your own pull request before you ask a colleague for a review, and a pull request that an agent wrote.

**When it asks you.** A fix needs a product decision, a reviewer does not accept the reason for "wrong", the push is refused, a check fails for a reason outside the change, a review session twice posts nothing, or someone else opened the pull request. Otherwise it runs without questions. In a permission mode other than bypass or auto, the desktop app asks you to approve each archiving, so the skill then archives all review sessions at the end of the run and no round waits for you.

**What it does not do.** Merge, approve, decline or force-push. Fix problems that are older than the pull request: it lists them. Work on GitHub. Review only once without changing code: that is [`pr-review`](#pr-review). Have the fixes of round 5 reviewed: it pushes them and says that no review has seen them. Delete a session: you can reopen an archived review session from the Archived list. A review session that stopped without posting a review is not archived, so you can open it and see why.

**What it produces.** On the pull request: the outcome of every review session and of every fix session. That is one review comment per round, one reply under each review that had findings (also when nothing was fixed), a one-line comment for a review session that stopped without a review, and a corrected description when a fix made it wrong. On the branch: at most one commit per round. In the chat: the findings per round with their outcomes, everything not fixed with the reason, the state of the build, and any review session that could not be archived.

**Example.**

```
You: /pr-review-loop https://bitbucket.org/<workspace>/<repo>/pull-requests/29
-> Round 1: 4 findings (1 HIGH, 1 MEDIUM, 2 LOW). 3 fixed in 1a2b3c4, 1 wrong: the null case is
   already handled in the caller.
   Round 2: no new findings; the reviewer accepted the reason. Clean.
   All checks passed, the build is green. Nothing merged.
   Next: /pr-review-request https://bitbucket.org/<workspace>/<repo>/pull-requests/29
```

**Pairs with.** [`pr-review`](#pr-review) does each review. [`pr-review-request`](#pr-review-request) asks your colleagues for a review after a clean run.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill pr-review-loop
```

**Full definition:** [`skills/pr-review-loop/SKILL.md`](skills/pr-review-loop/SKILL.md) (plus the text each review session gets, `references/reviewer-brief.md`). Written at Mi9 on 2026-12-29 from a review loop that was first run by hand.

---

## `pr-review-request`

**What it does.** Writes the message you paste into Google Chat to ask colleagues to review one or more open pull requests. It keeps the team's existing header: line 1 `*<TICKET> <Component>: <summary>*` (the whole line in bold, with no other markup in it), one mention line (`Hi @<reviewer> This PR is ready for review.`, or `These PRs are` for more than one), and one `<Repo label> PR: <url>` line per pull request. After the header come two short paragraphs of plain text, with no section labels, bullets or backticks: why the change was made (the problem and its concrete effect, with the numbers a source gives), then what was done, described by what happens and not by which files changed. When the change makes something behave differently in a way the reviewer has to know, such as a step that has to run before the deployment, it adds one sentence about it. The message is written in the first person, the way a developer explains a change to a teammate, and avoids the wording that marks text as generated: no opening "This PR", no AI vocabulary, no em dashes, no closing line. It leaves out file and function names, changes that are not part of the fix (a regenerated lock file, a renamed helper), lines about what did not change, a list of what the pull request does not do, and gate and test results: the gates pass before a review is requested, so that line would be the same in every message. Before writing, it reads each pull request's title, description, commits and diff stat, the diff where those do not answer a question, and the ticket, a CHANGELOG entry or a spec or plan document when one exists. Every number, limit, reason and behavior claim in the message has to come from one of those sources or from your own words. A fact no source gives is left out and named in a short note above the message. If the description and the diff disagree, the diff is used and the note says so. The whole message stays within about 150 words: a larger pull request gets its main change and one sentence for the rest, not a longer message. The note's last line is a `Next:` line for after the merge: archive the OpenSpec change when the diff stat lists one, then remove the worktree and the branch. No `Next:` line when it runs as a subagent.

**Requirements.** A way to read the pull request: the Composio MCP server for Bitbucket (the same tools `pr-review` uses), the `gh` CLI for GitHub, a local checkout of the repository, or the description and diff stat pasted into the chat. With none of these it asks for the pasted text; it does not write the message from a URL alone. Where it has to ask and the session has no `AskUserQuestion` tool (a `claude -p` run, a subagent), it puts the question in the reply and stops without writing a message.

**How to run.** Auto-triggers when you ask for a review request or a "ready for review" message, or run `/pr-review-request <url> [<url> ...]`. You can also give the ticket key, the reviewer names and the part to stress (the reason or a behavior change). Declares no `allowed-tools`, because the Bitbucket tools are your own MCP registration and cannot be listed; declares `disallowed-tools: Edit, Write, NotebookEdit`, since its only output is text in the chat (a per-turn guard that clears on your next message). No `model:` pin; it runs on the session's model.

**Use it for.** Announcing your pull request, or several pull requests for one ticket across repositories, so that a reviewer knows what was done and why before opening the diff.

**Triggers on phrases like.** "write a review request for PR 50", "ask the team to review these PRs", "draft the Google Chat message for my pull request", "announce PR 394 and PR 27 for review", or a pasted pull request URL with "ready for review, write the message".

**What it does not do.** Review the pull request: that is [`pr-review`](#pr-review), and "review PR 29" goes there. Post to Google Chat or to the pull request, write a file, or change the pull request's title or description. Write a prompt for another AI session to review the work (that is [`delegation-prompt`](#delegation-prompt)). Invent a reviewer name: with no names given it writes `@<reviewer>` and says so. Guess a number or a reason. Run the gates, or report gate and test results in the message. Say the work was written or reviewed with an AI tool. Write for a pull request that is merged, declined or a draft without asking first.

**What it produces.** No files. One fenced code block in the chat with the raw Google Chat markup, and a short note above it of at most six lines, one line per item. The markup is limited to what Google documents for a person typing in the compose box, checked on 2026-11-24: `*bold*` for line 1 and bare URLs, nothing else. It uses no `#` headings and no `[text](url)` links, because Google documents neither for a message a person types. The note reminds you to enter the mention again in Chat by typing `@` and choosing the person, which is how Google documents a mention. Pasting is the one thing Google does not document. It was tested once, on 2026-11-24: a message from an earlier version of this skill, pasted into Google Chat and sent, showed bold section labels, inline code, `•` bullets and a linked URL.

**Example.**

```
You: write the review request for https://bitbucket.org/<workspace>/<repo>/pull-requests/50
Claude: `@<reviewer>` is a placeholder. In Chat, replace it by typing `@` and
  choosing the person from the suggestion menu.

    *ORD-340 Orders: Stop duplicate shipments when the carrier retries a webhook*

    Hi @<reviewer> This PR is ready for review.

    Orders PR: https://bitbucket.org/<workspace>/<repo>/pull-requests/50

    When our reply to the carrier took longer than 10 s, the carrier sent the
    same event again, up to 5 times, and we created a new shipment each time.
    The ticket lists 41 orders that were shipped twice in March.

    I changed the webhook so it saves each event before it does anything else.
    If the same event comes in again, it's ignored and no second shipment is
    created. ... The new database migration has to run before this version
    starts.
`````

(The example is invented, so that no real system is described, and it is wrapped to fit this page. In the real block each paragraph is one line, because a line break in the block is a line break in Chat. If you select the block with the mouse in a terminal, you copy the terminal's wrapped lines; use `/copy` and choose the code block.)

**Pairs with.** [`pr-review`](#pr-review): this skill asks for the review, that one performs it. [`delegation-prompt`](#delegation-prompt): the same "carry over only what you can trace to a source" rule, for a prompt handed to another AI session instead of a message to colleagues.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill pr-review-request
```

**Origin.** Written at Mi9 on 2026-11-24 from one review request a user accepted. Its first version had no team header, and the user asked to keep the header and add the detail after it; that is why the header is fixed and the sections come second. The Google Chat markup rules were checked the same day against Google's pages ([Add formatting to your Google Chat messages](https://support.google.com/chat/answer/7649118), [Mention someone or add someone to a message](https://support.google.com/chat/answer/14170425), [Format messages](https://developers.google.com/workspace/chat/format-messages)). Google does not document what happens to this markup when text is pasted, and the skill says so; the one paste test above did not record whether the *Live Markdown* setting was on. The worked example in the skill and on this page is invented. On 2026-12-16 the four labelled sections (*Why*, *What changed*, *Behavior to check*, *Also in the PR*) were replaced by two plain paragraphs with no file names, at the user's request, so that the message reads like a person wrote it; the limit went from about 350 to about 150 words. Not adapted from an external project. Eval fixtures are under [`evals/pr-review-request/`](evals/pr-review-request/) (9 trigger positives, 10 hard negatives, 8 behavior scenarios). **Run on 2026-11-24** with `claude-fable-5-2` under real registration, every run in `dontAsk` mode so that nothing could post to Bitbucket: 9 of 9 positives loaded the skill and 10 of 10 hard negatives stayed quiet, after one description fix ("reply to the reviewer's comments" had loaded it). All 8 behavior scenarios pass, after three fixes the runs led to: `pr-review` had loaded first on "Review request for <Bitbucket URL>" and now excludes that request, the note above the message had grown to 8 lines and is capped at six, and one run added the AI line because the prompt asked for it, which the rule now rules out (3 of 3 re-runs leave it out). **Not measured:** reading a pull request through Composio, `gh` or a checkout, since every scenario carries its facts inline. Results are in [`results-2026-11-24.md`](evals/pr-review-request/results-2026-11-24.md). **Re-run on 2026-12-16** with `claude-opus-5-5` after the change to two plain paragraphs (behaviour set only): 7 of 8 scenarios pass after one fix (the note above the message had quoted a fake key from the diff). Scenario 6, worded "Review request for <URL>, ...", loaded no skill and got a code review instead, on both the new and the old version. The same day both descriptions were changed to name that wording (the `pr-review-request` one also had to be cut back under the 1,024-character limit), and the re-run scored 3 of 3 on scenario 6 and 9 of 9 positives and 10 of 10 hard negatives on the trigger set. Results are in [`results-2026-12-16.md`](evals/pr-review-request/results-2026-12-16.md).

**Full definition:** [`skills/pr-review-request/SKILL.md`](skills/pr-review-request/SKILL.md).

---

## `document-generate`

**What it does.** Writes human-facing documentation files — Diataxis tutorials, how-to guides, reference pages, and explanations — for a named feature, module, or whole project. Reads the implementation and tests end-to-end before writing a word (codebase archaeology), classifies what's needed across the four Diataxis quadrants via a decision matrix, gets the partition plan approved, then writes in a fixed order: reference, explanation, how-to, tutorial.

**Requirements.** A codebase to document — the whole project, or a named feature/module/file within it. No bundled script, token, or network dependency; it works entirely from the repo's own source, tests, and existing docs.

**How to run.** Auto-triggers on doc-writing asks, or run `/document-generate`. `allowed-tools: Read, Grep, Glob, Bash, Write, Edit, Agent`.

**Use it for.** Producing an actual documentation file for a feature, module, or project — a tutorial that gets a newcomer to a working result, a how-to for one specific task, a reference page covering the full public surface, or an explanation of a design decision.

**Triggers on phrases like.** "write docs for this", "generate documentation", "document this feature / module / project", "create a tutorial for X", "write a how-to for X", "add reference docs".

**What it does not do.** Answer a "how does X work?" question asked in conversation — that gets answered directly, no files produced. Author `CLAUDE.md` or `AGENTS.md` agent context (never touched by this skill). Design a feature that isn't built yet (`new-feature`) or decompose an approved plan into specs (`convert-plan-to-feature`). Run an automated stale-docs sweep across a diff — "document the changes I just made" gets redirected at Step 0 to name the actual targets, since the code is the documentation source, not the diff. Commit or push, under any circumstance.

**What it produces.** New or extended Markdown files in the resolved docs home — target-local convention, then repo `docs/`, then a detected doc framework (Docusaurus / MkDocs / VitePress / Nextra, with its sidebar updated), then a new root `docs/` as the last resort — written in order reference → explanation → how-to → tutorial, plus link lines added to the README's documentation section (a minimal `## Documentation` section is appended if none exists) and any existing docs sidebar. Ends with a report: files new/extended, quadrant counts, quality-gate results, a per-example verification list (executed / traced / illustrative), and a Corrections field for anywhere existing docs contradicted the code.

**Example.**

```
You: document the retry helper in src/retry.ts
→ Archaeology: retry(fn, opts) — maxAttempts (default 3), baseDelayMs (default 100);
  maxAttempts=0 throws RangeError (retry.test.ts:71).
  Partition plan: reference (new) + how-to (new) — approved as-is.
→ Wrote docs/reference-retry.md, docs/how-to-retry-flaky-calls.md. 1 link line added to
  README's ## Documentation.
  Corrections: README said the default maxAttempts is 5; src/retry.ts:14 says 3 — both
  new docs and the README now say 3.
```

**Pairs with.** [`new-feature`](#new-feature) and [`plan-eng-review`](#plan-eng-review) — those settle decisions before the code is built; this skill documents it once it exists.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill document-generate
```

**Full definition:** [`skills/document-generate/SKILL.md`](skills/document-generate/SKILL.md) (plus the quadrant templates, anti-mixing table, and collision-policy detail under `references/`). Adapted from [`garrytan/gstack`](https://github.com/garrytan/gstack) (MIT) — rebuilt so the commit/push/PR-update tail is dropped (this skill never commits), the `gstack-redact` binary becomes a placeholder-credentials rule, the confirm-above-5-docs threshold becomes an always-on partition-plan approval gate, upstream's inline-summaries-plus-standalone-files default narrows to standalone files plus minimal link lines, and the gstack machinery is dropped.

---

## `unslop`

**What it does.** Edits prose to remove the patterns that mark text as AI-written. It works from a fixed list of 41 patterns in seven groups: **content** (puffery, name-dropping, "highlighting… / ensuring…" phrases, promotional adjectives, vague attributions, "despite challenges… continues to thrive", answering an objection nobody raised, rejecting a fake alternative that never comes back, writing about the previous version instead of current behavior), **language** (AI vocabulary such as "delve", "crucial", "tapestry", "landscape"; "serves as / boasts" instead of "is"; "not just X, but Y" and its tailing-negation form; forced groups of three; synonym cycling and repeated sentence openings; false "from X to Y" ranges), **style** (em dashes, mid-sentence colons, bold on every noun, bold-label lists that restate the line, title-case headings, decorative emoji, curly quotes, hyphenated pairs kept after the noun, a heading whose first sentence only repeats the heading), **communication artifacts** (chatbot phrases, cutoff disclaimers, sycophantic openers, fake-candid openings such as "Honestly?" and "Here's the thing", announcing the next point with "Let's dive in"), **filler** (phrases, hedging stacks, generic conclusions), **jargon** (abstract metaphor nouns such as "substrate", "wedge", "north star", "flywheel", with the concrete replacement for each; fake deep truth such as "at its core" and "the real question is"; formulaic sayings such as "X is the Y of Z" and "the currency of"), and **plain speech** (name the mechanism or number instead of the feeling, one idea per sentence, active voice including missing subjects, cut adverbs, the plain word, no rows of dramatic fragments). The process is: scan for the patterns, rewrite while preserving meaning and tone, then self-audit for anything still obviously machine-written.

**The false-positive guard.** A `## What not to flag` list keeps the skill off writing that was never machine-written: perfect grammar, a mixed casual/formal register, dry prose with none of the specific tells, one em dash on its own, curly quotes a word processor inserted, one short sentence used for emphasis, deliberate repeated openings, real caveats and legal notices, real alternatives weighed in a design document, and a watched phrase sitting inside a quotation, a title, or an example that discusses the phrase rather than using it. One tell proves nothing; several together are evidence. A companion `## Keep the author's own voice` list names what the edit must not delete: specific unusual details, unresolved tension, era-bound references, genuine asides, and variety in sentence length.

**Requirements.** None. Behavioral — it changes how Claude edits and writes prose.

**How to run.** `/unslop` on a file or pasted text, or ask to "unslop", "de-AI", or "humanize" a piece of writing. Claude also applies it on its own when it writes a new documentation page, README, or announcement. Declares no `allowed-tools`/`disallowed-tools`.

**Use it for.** Documentation, README files, blog posts, announcements, emails, PR descriptions, release notes — anything people will read where "this was written by an AI" is a cost.

**Triggers on phrases like.** "unslop this", "make it sound less like AI", "remove the AI tells", "humanize this text", "de-AI the README", "this reads like ChatGPT wrote it". The same words aimed at Claude's own replies rather than at a piece of writing ("humanize your responses", "your answers sound like ChatGPT") belong to `clear-and-short` instead.

**What it does not do.** Touch code, code comments, commit messages, or Claude's own chat replies (their length, wording, and AI tells are `clear-and-short`'s job — the two skills are complementary: `clear-and-short` decides how much to say in chat, `unslop` cleans up prose written for other readers). It does not change the meaning, facts, numbers, or the established technical terms of the text, and it does not add opinions or a first-person voice the author did not write. A project style guide (for example a house rule on heading case) overrides any conflicting pattern.

**What it produces.** No files or reports of its own — it edits the text it is given in place, or returns the rewritten text when given a paste.

**Example.**

```
Before:  This groundbreaking release serves as a testament to our commitment to
         developer experience — delivering not just speed, but reliability and
         elegance. Experts agree it's a pivotal moment for the ecosystem.

After:   Version 3.0 cuts cold-start time from 900 ms to 120 ms and removes the
         three flaky retry paths reported in #412, #418, and #430.
```

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill unslop
```

**Origin.** Adapted from the `unslop` skill in [`cursor/plugins`](https://github.com/cursor/plugins/tree/main/pstack/skills/unslop) (`pstack`, MIT, © 2026 Lauren Tan). All 31 of its patterns are kept. Upstream's "Adding soul" section (have opinions, use "I", let some mess in) and its "must always apply" trigger are dropped: the first conflicts with the plain-facts style used across this catalog, the second would fire on every turn including code and chat. Ten further patterns, three extensions to existing ones, and both the `## What not to flag` and `## Keep the author's own voice` sections are adapted from [`blader/humanizer`](https://github.com/blader/humanizer) (MIT, © 2025 Siqi Chen), whose list comes from [Wikipedia: Signs of AI writing](https://en.wikipedia.org/wiki/Wikipedia:Signs_of_AI_writing); humanizer's "Add personality only when it fits" section is dropped for the same reason upstream's "Adding soul" was.

**Full definition:** [`skills/unslop/SKILL.md`](skills/unslop/SKILL.md).

---

## `clear-and-short`

**What it does.** Cuts the number of words in Claude's chat replies without making them harder to read. The compression happens at the level of **which facts get stated**, never **how the words are formed**: preamble and pleasantries, tool-call narration ("now I will read X"; before a call it writes nothing, or one short line such as "Checking both repos." when the calls take more than a few seconds), restating your question back at you, comments on the question or on its own approach ("that is checkable rather than a judgement call", "Let me verify in both repos"), the same fact repeated in a heading and a bullet and a closing line, a closing summary on a reply that is already short, surveys of options that were never going to be recommended, decorative tables and emoji, long raw logs, and hedging all go. Full sentences, articles, correct verb forms, negations, numbers, file paths, and verbatim code and error strings all stay. It also writes in **simple English** for readers whose first language is not English: the common word over the rare synonym ("use" not "utilize"), one idea per sentence of about 20 words or fewer, no idioms or figurative verbs ("the fix is merged", not "the fix landed"), concrete names instead of umbrella words ("the system", "the pipeline"), technical terms kept as names and defined in plain words the first time they appear. Questions to the user are asked one at a time with numbered options and a `[REC]` default, so the answer can be one number. This is the deliberate opposite of telegraphic "caveman" compression: dropping articles saves roughly 5-8% of tokens and costs every reader real effort — most of all anyone reading in a second language — while the structural cuts save far more and cost nothing.

**Two entry points.** Asking for shorter replies ("be brief", "too many words") switches on every rule. Asking only for a less machine-sounding voice ("humanize your responses", "remove the AI tells", "stop writing like an AI") switches on the simple-English and no-AI-tells rules and leaves the length caps off: the request is for a different voice, not for less content, so nothing the answer needs is dropped. The no-AI-tells rules cover the tells that the simple-English ones miss: em dashes, "not just X, but Y", forced groups of three, AI vocabulary ("crucial", "delve", "robust", "seamless"), "serves as" instead of "is", puffery, bold-label lists that restate the line, sycophantic openers, feeling-words in place of facts, colons used as mid-sentence connectors, fake-candid openings ("Honestly?", "Look,", "Here's the thing"), fake deep truth ("at its core", "the real question is", "fundamentally"), announcing the next point ("Let's dive in", "here's what you need to know"), answering an objection the user did not raise ("To be clear", "Don't get me wrong"), and rows of dramatic fragments. Either request also switches the mode on for the rest of the session, and a later message asking for the other one adds it.

**The voice half is on by default.** With the plugin installed you do not have to ask for it: the hook emits the voice directive on the first prompt of every session, so replies are in plain voice from the start. It emits the voice directive and not the length one deliberately — this is a default, and a default must not silently drop content you never asked to lose. It emits once per session, not on every prompt: re-injecting the same text every turn adds nothing and would conflict with an explicit "normal mode" later in the session. Sessions already seen are recorded in `~/.claude/.clear-and-short-sessions.json`; entries older than 7 days are pruned, the file is written atomically, and a missing or corrupt file never blocks a prompt. A prompt that matches the skill's own patterns keeps today's behavior exactly — "be brief" still upgrades to the length rules, "normal mode" still turns the skill off — and it also closes out the default for that session, so the voice directive can never fire a turn later and tell Claude to drop length rules you just asked for.

**Three things hold the default back.** A first prompt that asks for the mode *off* — "normal mode", "stop clear-and-short", "stop being brief", "you can be verbose again", "back to normal" — now emits nothing and closes out the default for that session; before, such a prompt got the voice directive on the very message asking for the mode to be off. The default also fires only when the environment variable `CLAUDE_CODE_ENTRYPOINT` is `cli` (an interactive terminal) or absent, never when it is `sdk-cli`: it does not fire in `claude -p`, SDK runs, or automated eval harnesses, where it silently changed output being measured for something else. The payload's `source` field is checked too when present, but the `claude -p` payload on Claude Code 2.1.251 carries none, which is why a `source`-only check let the default fire there on 2026-08-28. A prompt that explicitly matches the skill's patterns is still honored whatever the entrypoint or source. And setting the environment variable `CLEAR_AND_SHORT_NO_DEFAULT` to any non-empty value turns the default off while matched prompts keep working; that is the documented opt-out, where before the only way out was uninstalling the plugin.

**Requirements.** Install it as a plugin rather than with `npx skills add` (see above): the plugin carries the `UserPromptSubmit` hook that makes the mode switch on reliably. The hook runs `python`, which must be on the PATH and be Python 3 — on macOS and Linux, where the interpreter is often `python3` only, the hook does nothing and reports no error. The skill itself is purely behavioral and needs nothing: it changes how Claude writes, not what tools it can use.

**How to run.** With the plugin installed the voice half needs no request at all — it is on from the first prompt of every session (see above), and asking for shorter replies adds the length rules on top of it. To ask explicitly: `/clear-and-short`, or just ask for shorter or simpler replies ("be brief", "too many words", "use simple English"), or for a less machine-sounding voice ("humanize your responses", "remove the AI tells"). It then stays on for the rest of the session until you say "normal mode" or "stop clear-and-short" — it does not drift back to long form or to harder words as the session grows. Declares no `allowed-tools`/`disallowed-tools`.

**Use it for.** Spending your context budget on the work instead of on prose about the work — long agent sessions, repeated investigation summaries, and any workflow where you read many status reports. Also for keeping replies readable when English is not your first language: shorter, but still ordinary English sentences.

**Triggers on phrases like.** "be brief", "keep it short", "from now on keep it short", "shorter answers", "too many words", "stop repeating yourself", "you are too verbose", "use fewer tokens", "save tokens", "stop narrating every tool call", "use simple English", "plain English", "I am not a native speaker" — and, for the voice entry point, "humanize your responses", "remove the AI tells", "your replies sound like ChatGPT", "stop writing like an AI", "de-AI your answers", "no more em dashes". A phrase that names a file or document instead ("humanize this README", "de-AI the docs") goes to `unslop`, not here. It triggers on the first such request even when the same message also asks an ordinary question — answering shorter just once is not a substitute, because loading the skill is what makes the change hold for the rest of the session.

**What it does not do.** Shorten anything written for other people to read — code, comments, commit messages, documentation, PR/issue/ticket text, and memory files stay at normal length in normal prose; that prose is `unslop`'s job, and this skill owns only the length, wording, and AI tells of Claude's own chat replies. It also steps back to full prose on its own for security warnings, destructive or irreversible action confirmations, multi-step instructions you will follow by hand where the order matters, and whenever you repeat a question (a repeat means the short answer did not land, so it answers at greater length and in simpler words, not less). A shorter report never turns a partial result into a clean one: anything skipped, failed, uncertain, or assumed is still reported.

**What it produces.** No files or reports — a behavioral discipline that changes how Claude writes in the chat.

**Example.**

```
Normal:  I've finished looking into this. The issue you're running into is
         caused by the auth middleware, which is checking token expiry with
         a strict less-than comparison instead of less-than-or-equal. That
         means a token expiring exactly on the boundary is rejected. I've
         gone ahead and fixed that. Let me know if you'd like anything else!

clear-and-short:
         `auth/middleware.ts:42` compares token expiry with `<` instead of
         `<=`, so a token expiring on the boundary is rejected. Fixed.
         Tests pass.
```

**Install.**

```
claude plugin marketplace add Mi9-LLC/agent-skills
claude plugin install clear-and-short@mi9-agent-skills
```

Restart the session, then type "be brief" to confirm the skill loads. Do not also run `npx skills add … --skill clear-and-short`: that installs a second copy under the same name, without the hook.

**Origin.** Adapted from [`juliusbrussee/caveman`](https://github.com/juliusbrussee/caveman) (MIT, © 2026 Julius Brussee). Caveman's structural cuts are kept (plus its rules against invented abbreviations and arrows, which save no tokens); its grammar compression and six intensity levels are dropped. It is roughly caveman's `lite` level, extended with the simple-English and question rules.

**Full definition:** [`skills/clear-and-short/SKILL.md`](skills/clear-and-short/SKILL.md). The hook is documented in [`hooks/README.md`](hooks/README.md).

---

## `delegation-prompt`

**What it does.** Writes the prompt you paste into a *different* Claude Code session, agent, or teammate's chat so that session does the next job on work this one just finished: review the pull request, test the change on another machine or under load, port the same fix to a sibling repository, audit what was built. It writes the brief; it does not do the job. Output is one fenced code block with the whole prompt and nothing else, preceded by one to three lines naming the mode it chose and why. Before writing a word it decides the mode. **Checking mode** (the receiving session will review, audit, verify, or test): this session's conclusions are withheld, risk areas are written as questions with no answers attached ("does the run order survive?", never "the run order survives"), and things that look like defects but are claimed deliberate are framed as claims to judge, because a reviewer handed the answer confirms it instead of verifying it. **Extending mode** (the receiving session will continue, implement, port, or build on the work): every settled decision is stated plainly so nothing is re-derived. A task that is both is split into a checking section and an extending section inside the single block. In both modes the prompt names concrete identifiers (PR number and URL, repo, branch, paths, the exact tool or MCP server, the installed skill to invoke), states the provenance ("written by an AI session; treat claims in commit messages as claims to verify"), lists environment traps with what the failure looks like (the stale install, the cache that fakes a pass, the service that must be running), states ground rules (read-only, do not push), and says where the output goes and in what shape.

**Requirements.** None. Behavioral: it changes what Claude writes into the chat.

**How to run.** Auto-triggers on a "write me a prompt for another session" ask, or run `/delegation-prompt`. Declares no `allowed-tools`/`disallowed-tools`. It does not write the prompt to a file unless asked.

**Use it for.** Handing a review, a load test, an audit, a port, or any follow-up to someone who was not in this conversation, without leaking the answer key to a reviewer or making an implementer redo settled work.

**Triggers on phrases like.** "write me a prompt for another session", "give me something to paste into a fresh session", "write a prompt to review this", "brief another agent to test / port / audit this", or just "generate the prompt" / "write it up for the reviewer" after a piece of work is done.

**What it does not do.** Save context so the *same* work can continue after a pause or a full context window (that is `session-handoff`). Perform the follow-up task itself. Invent detail to fill a gap: every number, filename, version, command, or decision in the prompt must trace to the user's words, a file it read, or a command it ran, otherwise it is cut or marked unknown ("the author did not say which other files changed; establish that yourself"), because an invented fact in a delegation prompt reaches a session that cannot contradict it. Put a token, password, API key, or connection string in the prompt; it names where the credential lives instead.

**What it produces.** No files. One fenced code block in the chat.

**Example.**

```
You: we're done with PR #114. Generate the prompt for the session that reviews it.
Claude: Checking mode: the other session reviews this one's work, so my
  conclusions stay out and the risk areas are questions, not reassurances.

    Review pull request #114 in acme/billing-service (branch
    feature/BIL-401-invoice-rounding, opened against develop):
    https://github.com/acme/billing-service/pull/114

    Read + comment only. Do not push, merge, or edit code.
    ...
    ## Repo facts you need
    Run `npm run fixtures:build` before the integration tests. Without it they
    fail with an ENOENT that looks like a code bug.
    ...
```

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill delegation-prompt
```

**Origin.** Written at Mi9 with `skill-creator`; the "carry over only what you can trace to a source" rule was added after the skill's own eval runs showed prompts inventing an incident timing profile, a load-scenario description, and a "the only file changed" claim that were in nobody's message (those runs used an earlier eval set, since replaced). Eval fixtures live under [`evals/delegation-prompt/`](evals/delegation-prompt/).

**Full definition:** [`skills/delegation-prompt/SKILL.md`](skills/delegation-prompt/SKILL.md).

---

## `session-handoff`

**What it does.** Creates comprehensive handoff documents so a fresh AI agent session can pick up work with zero ambiguity, and resumes from them later. Two modes: **CREATE** — scaffold a handoff, fill in state/decisions/next-steps, validate it before finalizing; **RESUME** — list available handoffs, grade staleness against the current repo state, then load the handoff (and its chain of predecessors, if any) before starting work.

**Requirements.** **Python 3.9+** (the bundled scripts use built-in generics like `list[str]`; stdlib only — `argparse`, `os`, `re`, `subprocess`, `datetime`, `pathlib` — nothing to `pip install`). A git repository improves the auto-filled metadata (branch, recent commits, modified files) but isn't required. No tokens or network.

**How to run.** Auto-triggers on save-state / handoff / resume asks, or run `/session-handoff`. Declares no `allowed-tools` (unrestricted).

**Use it for.** Preserving context before a long session runs out of room, handing off to a different agent or teammate, or picking a project back up after a break without re-deriving what you already figured out.

**Triggers on phrases like.** "save state", "create handoff", "I need to pause", "context is getting full", "load handoff", "resume from", "continue where we left off". Also self-triggers proactively after substantial work (5+ file edits, complex debugging, an architecture decision).

**What it does not do.** Let you finalize a handoff with secrets detected or a validation score below 70 — `validate_handoff.py` scans for API keys, passwords, tokens, private keys, and common connection-string/bearer-token patterns before sign-off. Let a resume proceed blind — `check_staleness.py` grades the handoff FRESH → SLIGHTLY_STALE → STALE → VERY_STALE from time elapsed, commits since, files changed, and branch divergence, and a VERY_STALE result is a signal to create a fresh handoff rather than trust the old one.

**What it produces.** A Markdown handoff at `.claude/handoffs/YYYY-MM-DD-HHMMSS-<slug>.md` — metadata, current state summary, codebase understanding, decisions made with rationale, immediate next steps, pending work, critical files, patterns discovered, and gotchas — optionally linked to a predecessor with `--continues-from` to form a chain. The documented workflow writes only under `.claude/handoffs/`. Ships `scripts/` (`create_handoff.py`, `list_handoffs.py`, `validate_handoff.py`, `check_staleness.py`) and `references/` (`handoff-template.md`, `resume-checklist.md`).

**Example.**

```
You: context is getting full, save state before we continue tomorrow
→ python "${CLAUDE_SKILL_DIR}/scripts/create_handoff.py" implementing-user-auth
  Wrote .claude/handoffs/2026-07-08-143022-implementing-user-auth.md
  Validation: 88/100, no secrets detected, no TODOs remaining.
  First step next session: wire the refresh-token rotation in src/auth/session.ts.
```

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill session-handoff
```

**Full definition:** [`skills/session-handoff/SKILL.md`](skills/session-handoff/SKILL.md) · **README:** [`skills/session-handoff/README.md`](skills/session-handoff/README.md) (plus the handoff template and resume checklist under `references/`).

---

## `session-cleanup`

**What it does.** Runs the cleanup phase after a piece of work is finished, merged, or deployed: deletes the branches, plan documents, spec artifacts, scratch files, and background processes the session itself created, and leaves everything else in place with a note saying why. Two separate questions decide every deletion, and the skill's core claim is that conflating them is how a careful session does damage. **Is it mine?** — the ownership test, run before any git check: list what this session created, and treat anything else as belonging to a teammate, another agent session in the same checkout, or the state the repository was in on arrival. A branch can be stale, merged, and obviously finished and still not be yours to delete; when you are unsure whether you created something, you did not. **Is it recoverable?** — checked before the delete, not after: `git ls-remote --heads origin` and `git branch -r --contains <sha>` decide whether the work exists anywhere but this one local ref. Beyond that it covers `git branch -d` failing in both directions: it refuses a squash-merged branch whose content shipped an hour ago, and it also *succeeds* on a branch merged only to its own upstream and never to the target, printing a warning and deleting anyway, so a clean `-d` is not evidence the work landed. `git diff --stat <branch> <target>` and `git merge-base --is-ancestor refs/heads/<branch> <target>` settle it, and the report says which check was used. Three further restrictions: a protected list excluded before anything else (the repo's real default branch read from `git symbolic-ref`, the current branch, and long-lived `main`/`develop`/`staging`/`production`/`release/*` names, still reported when they carry unpushed commits); every branch name and path single-quoted in a shell command, because `$(id)`, `` `id` ``, `a;b` and `a&b` are all legal branch names that a bare `git branch -D $(id)` would execute; and a dirty worktree never removed under a batch confirmation, since its uncommitted changes exist nowhere else, plan documents (a file reading *"Status: not started"* is queued work, not finished work), spec artifacts (where the workflow archives a change, the archive is the record and archiving *is* the cleanup), processes (identify by what they are doing, not by name — a `gcloud` or `node` process may be the user's), worktrees (`git worktree remove`, never `rm -rf`, which leaves a registration in `.git/worktrees` that blocks the branch from being checked out anywhere else), and shared checkouts (the branch can change between two commands, so re-check `git branch --show-current` before committing, and message the other session before moving anything). The report is structured as removed / kept and why / at risk, because the exceptions are the part the user has to act on.

**Requirements.** A git repository, for the branch checks. Everything else works anywhere.

**How to run.** Auto-triggers on "clean up", "tidy up", "remove the branches", "delete the temp files", "kill the processes you started", or a question about what is left over after a merge — and is meant to fire whenever a deletion of a branch, plan file, or spec change is about to happen, even without the word "cleanup". Or run `/session-cleanup`. Declares no `allowed-tools`/`disallowed-tools`: the never-rules are workflow discipline, not a tool restriction.

**Use it for.** The end of a finished task, especially in a checkout that teammates or other agent sessions share. Also as a pre-flight check on any single deletion you are unsure about.

**Triggers on phrases like.** "clean up after yourself", "tidy up the branches", "what's left over", "delete the plan file now it's done", "kill the background processes", "remove the scratch files".

**What it does not do.** Delete anything it did not create — a stale branch, an implemented-looking plan, someone else's scratch file are all reported instead. Leave a work product of its own in the scratchpad: a report or dossier a skill wrote there is either deleted, when its facts are already recorded somewhere findable, or moved to a place with a reader as a change you approve, because nothing indexes a session's scratchpad and no later session reads it. Use `git add -A` or `git add .` (staging is by explicit path, because in a shared checkout a sweep picks up work nobody has read). Commit or discard uncommitted changes that belong to someone else. Trust `git branch -d` about a squash-merged branch. Delete a commit that exists on no remote branch. Delete a remote branch: `git push origin --delete` removes the copy that made the local delete reversible and takes the branch from everyone else, so cleanup deletes local refs only and the remote one is left to the user or to the merge platform. Free disk space on the machine (Temp folders, caches, Docker disks): that is [`windows-disk-cleanup`](#windows-disk-cleanup).

**What it produces.** No files. A cleanup report in the chat: what was removed, what was kept and why, and anything at risk — including a mistake that was made and reversed, because a cleanup that quietly deleted and restored something looks identical to one that never erred.

**Example.**

```
You: we're done — clean up
Claude: Removed: agent/csv-import (squash-merged in #10 — `git branch -d`
  refused it, but `git diff --stat` against develop is empty), 3 scratch
  files under .scratch/csv-import/, the vitest watcher I started.

  Kept: feature/legacy-rounding — fully contained in develop and looks
  finished, but this session did not create it. Delete it with
  `git branch -d feature/legacy-rounding` if you want it gone.

  At risk: agent/notify-admin holds fafd2c2, which `git branch -r
  --contains` places on no remote. Deleting that branch destroys those
  246 lines, so I left it.
```

**Pairs with.** [`execute-change`](#execute-change), which stops after its local commits and leaves a ledger, a reports folder, a plan brief, and a run branch or worktree behind for you to remove. [`session-handoff`](#session-handoff), when the work is pausing rather than finished — hand it over before cleaning up, not after.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill session-cleanup
```

**Origin.** Written at Mi9 from one real session's cleanup phase on 2026-09-04, including its two mistakes: a branch deleted because it was merged rather than because it was ours, and a plan document deleted while it still read "Status: not started". Not adapted from an external project. The `description` was chosen by a three-variant A/B against real `.claude/skills` registration on 2026-09-04 (42 queries plus 11 re-checks, `claude-opus-5`): the shipped description, one with the proactive clause removed, and the current one, which leads with the use-when clause and carries do-NOT carve-outs naming `session-handoff`, `retro` and `/simplify`. All three scored 14/14 — every positive fired, all eight hard negatives stayed quiet — so the set found no difference between them and the current wording was adopted on a pre-registered tiebreak, not on a measured win. **The behaviour eval is still owed**: nothing has yet checked that the skill changes which things get deleted. Results and caveats in [`evals/session-cleanup/`](evals/session-cleanup/). The protected-branch list, the branch-name quoting rule and the dirty-worktree refusal were prompted by reading [`trailofbits/skills`](https://github.com/trailofbits/skills) `git-cleanup` (CC-BY-SA-4.0), which covers branches and worktrees more thoroughly than this skill did and covers ownership, files and processes not at all. Its wording is **not** reused: every rule here was rewritten from behavior verified against git in this session, so the skill stays MIT. That verification also produced the `-d`-succeeds-on-upstream case above, which their skill states and this one now demonstrates.

**Full definition:** [`skills/session-cleanup/SKILL.md`](skills/session-cleanup/SKILL.md).

---

## `repo-change-summary`

**What it does.** Answers "how much did this repo change in month X?" with one deterministic table. A bundled POSIX-shell script (`scripts/summary.sh`) runs a validated `git log` pipeline across **all branches** — each commit counted once, merge commits excluded from the line/file/commit counts — and reports lines added, lines deleted, total lines changed (added + deleted — churn, not net), files modified two ways (distinct, and summed across commits), commits, pull requests merged, and distinct authors. The script prints a finished Markdown table and writes a styled, self-contained HTML report; the model relays the table verbatim and never re-derives a number by hand. A companion script (`scripts/multi-summary.sh --group NAME`) does the same for a **named group of repos**, processing them in parallel (bounded to 4 at a time) — one combined report with a rollup table (totals row; authors counted as distinct people across the group, never the column sum; repos whose fetch failed marked `*`; repos ordered by total changed ascending, smallest first) followed by every repo's full table in that same order. Groups are machine-local `.list` files under `~/.claude/repo-change-summary-groups/` (one repo path per line), kept outside the skill because clone paths differ per machine. An optional `--per-author` flag appends a per-developer **activity** table (lines, files, commits, plus PRs authored-and-merged via the Bitbucket API — git merge commits credit the merger, not the author) — ordered by total changed ascending (a presentation choice, not a ranking), explicitly labeled activity-not-performance, with any developer's single dominating file (lockfile, generated code) called out in a footnote rather than hidden. Bot identities (built-in: Bitbucket Pipelines; extendable via `bot-emails.list`) are excluded from the developer table and footnoted with their commit count, while the repo rollup keeps every commit.

**Requirements.** `git` and a POSIX shell (Git Bash on Windows works) — no other dependencies. By default the script runs `git fetch` first so remote-only branches are included; a fetch failure is non-fatal (falls back to local branches with a warning), or skip the fetch with `--no-fetch`. The `--per-author` PR column additionally needs Python 3.9+ and Bitbucket credentials already stored for git (`git credential fill`; set `BITBUCKET_EMAIL` if your git email isn't your Atlassian login) — without them the column is omitted with a note, everything else still works. Emailing the report (`--email`) additionally needs Python 3.9+, a locally-installed headless Chrome or Edge (to render the HTML report to PDF), and SMTP credentials in a `repo-change-summary.env` file (kept in `~/.claude/`) — without these the email flags are simply unavailable and the rest of the skill is unaffected.

**How to run.** Auto-triggers on monthly change-volume asks, or run `/repo-change-summary`. `allowed-tools: Bash`; no `model:` pin, so it runs on the session's model. Flags: `--month YYYY-MM` (default: current month), `--repo PATH` (default: current directory), `--out DIR` (where the HTML report lands; default: current directory), `--no-fetch`, `--no-open` (don't open the report in a browser), `--exclude PATTERN` (repeatable; excludes a file from every count by basename, with `*`/`?` glob support — see "What it does not do" for the default-excluded list). Optional emailing: `--email`, `--to LIST` (implies `--email`), `--subject STR`, `--email-dry-run` (preview only, sends nothing), `--env-file PATH`, `--mailmap PATH` — always dry-run first; see "What it produces" and `skills/repo-change-summary/references/emailing.md`.

**Use it for.** Monthly reporting numbers — "how many lines changed in June", "how many PRs did we merge last month", a churn snapshot for a status update.

**Triggers on phrases like.** "how many lines changed this month", "how many files did we modify in June", "how many pull requests were merged last month", "repo churn for 2026-06", "diff volume in May", "monthly change summary", "generate the monthly change report / HTML summary", "give me the summary report for STF" (a named repo group).

**What it does not do.** Count a commit twice because it sits on several branches, or count merge commits' diffs (merged work is never double-counted). Count stash entries, tag-only commits, reverts that quote a merge subject, commit bodies that merely discuss a PR, or the same PR number twice — PRs are counted as distinct numbers from platform merge markers (GitHub / Bitbucket incl. its squash merges / GitLab), so markerless squash- or rebase-merges are not counted. Split one person into two authors over a name spelling — `.mailmap` is respected. Report the net line delta — "total lines changed" is churn (added + deleted). Count lockfiles or CI config toward any total by default — `package-lock.json`, `yarn.lock`, `pnpm-lock.yaml`, `composer.lock`, `Gemfile.lock`, `Cargo.lock`, `poetry.lock`, `Pipfile.lock`, `go.sum`, `pubspec.lock`, and `bitbucket-pipelines.yml` are excluded from every count out of the box — the default list lives in a shared `scripts/exclude-lib.sh` that both scripts source; add more with repeatable `--exclude PATTERN`, matched by basename with `*`/`?` glob support (an exact match is the fast path, character classes are not supported, and matching is case-sensitive). Modify the repo — it only reads git history and writes the one HTML report to `--out`. Never commits or pushes.

**What it produces.** A Markdown summary table in the conversation, plus a self-contained styled HTML report named `YYYY-MM-DD-HHMM-repo-change-summary-<month>.html` in the output directory, opened in the default browser (suppress with `--no-open`). In group mode: one combined Markdown summary (rollup + per-repo tables) and one combined HTML report named `…-repo-change-summary-<group>-<month>.html`, with inline-SVG bar charts (no JS/CDN — offline-portable): lines changed by repo, and per developer (lines + PRs authored) when `--per-author` is on. With `--email`, also a PDF of that HTML report attached to an email with a modern, email-safe HTML body rendering the same summary table (plain-text alternative: the raw Markdown) — always **preview-first**: `--email-dry-run` resolves recipients and builds the PDF without sending, and only a confirmed re-run actually sends.

**Example.**

```
You: how many lines of code changed in this repo in June?
→ June, 2026 — Repository change summary (all branches · each commit counted once ·
  merges excluded): 12,480 added · 7,912 deleted · 20,392 total changed ·
  214 distinct files · 532 file-touches · 187 commits · 23 PRs merged · 6 authors.
  HTML report: ./2026-07-17-1512-repo-change-summary-2026-06.html
```

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill repo-change-summary
```

**Full definition:** [`skills/repo-change-summary/SKILL.md`](skills/repo-change-summary/SKILL.md) (plus the `summary.sh` script under `scripts/`).

---

## `windows-disk-cleanup`

**What it does.** Finds what fills a Windows machine's disk, says what can be removed without harm and how, and checks the result after you run the commands. A bundled read-only PowerShell script (`scripts/Measure-DiskUsage.ps1`) measures the drive's free space, the `TEMP` and `TMP` variables, the largest folders in the user profile and `AppData` with both their reported size and the space they really take on disk, a list of known locations (package caches, crash dumps, Windows Setup logs, AI model folders, placeholder folders), large folders whose name matches no installed program, Docker and WSL virtual disks, and repeating Temp growth such as Visual Studio Installer copies. The skill then sorts every large item into five groups — safe to delete, caches, shrink (do not delete), your call, do not delete — and gives one command per item. It checks each claim before making it: a folder is called a leftover only after four checks (no installed program or Store package, no running process, no environment variable or PATH entry pointing into it, and no extension of an installed editor such as VS Code using it); the Temp folder is named by full path, because the user's `TEMP` variable can point to another folder; a folder this shell cannot read is reported as not checked, not as empty; a database server or Docker volume is looked inside before its removal is suggested. A second script (`scripts/Clear-DiskSpace.ps1`) deletes the safe groups in one run when you start it: items in `AppData\Local\Temp` older than 2 days, VS Code `workspaceStorage` folders unused for 60 days (this also deletes the VS Code chat history kept for those folders), the leftover folders passed in `-LeftoverPaths`, kernel crash dumps, and Windows Setup monitor logs. `-DryRun` shows the sizes without deleting; without it the script restarts itself elevated (one UAC prompt) for the two Windows folders. After you run the commands, the skill measures again and explains every item that did not change.

**Requirements.** Windows with Windows PowerShell 5.1 or PowerShell 7. Admin rights only for the Windows folders (`LiveKernelReports`, `Panther\monitor`) and for the Docker disk shrink; everything else runs as the normal user.

**How to run.** Auto-triggers on a request to free disk space or to check what can be removed, on a question about whether the folders an uninstalled program left behind can be deleted, or on pasted `du`, TreeSize or WinDirStat output with that question. Or run `/windows-disk-cleanup`. Declares no `allowed-tools`: the rule that the agent never deletes is workflow discipline, not a tool restriction.

**Use it for.** A full system drive, or a check every few months of what has grown since the last one.

**Triggers on phrases like.** "free up disk space", "what can I delete from C:", "what is taking all the space", "check what files and folders can be removed", "Cursor is uninstalled but its folders are still in my profile, can those go?", "I ran the commands, check again".

**What it does not do.** Delete anything itself — it measures, explains, and hands over the commands, even when asked to run them. Delete a virtual disk (`.vhdx`), anything under `C:\Windows` other than crash dumps and setup logs, `C:\Windows\Installer`, restore points, or Docker volumes without listing them first. Clean up after a coding session in a repository (branches, scratch files, worktrees) — that is [`session-cleanup`](#session-cleanup). Work on Linux or macOS.

**What it produces.** No files. A report in the chat: the five groups as tables with on-disk sizes, the commands (each marked when it needs an admin shell), what could not be checked and why, and after a re-check a before/after comparison with the reason for anything unchanged. The cleanup script is given by its full path in the installed skill's folder; nothing is copied.

**Example.**

```
You: check what can be removed from C:
Claude: Measured. Free: 1,075 GB of 1,661 GB.
  Safe to delete: AppData\Local\Temp 159.9 GB (Visual Studio Installer
  copies left by its BackgroundDownload task, and loose .node files).
  Shrink: the Docker folder 122.5 GB (docker_data.vhdx) — quit Docker
  Desktop first, then compact it.
  Caches: pnpm 12.8 GB.
  Note: your TEMP variable points to C:\Temp, not AppData\Local\Temp —
  the commands below name the folder by full path.
You: ran all of it, check again
Claude: Free: 1,312 GB (+237). Temp 159.9 → 0.1 GB, Docker folder
  122.5 → 53.9 GB, pnpm 12.8 → 7.9 GB; the other 3.7 GB is the net
  change of smaller items. CrossDevice shows 54 GB but takes 0.04 GB on disk
  (phone placeholders) — nothing to free there.
```

**Pairs with.** [`session-cleanup`](#session-cleanup), which cleans what a coding session left in a repository; this skill cleans the machine.

**Install.**

```
npx skills add https://github.com/Mi9-LLC/agent-skills --skill windows-disk-cleanup
```

**Origin.** Written at Mi9 on 2026-11-05 from one real cleanup across two days, including its mistakes: a Temp command written as `$env:TEMP` cleaned `C:\Temp` instead of the 160 GB `AppData\Local\Temp`; a script path given to run before the script was copied there; a Docker disk shrink that could not work while Docker Desktop was running; and a 54 GB folder that turned out to be phone placeholders using 0.04 GB. Each became a rule. Not adapted from an external project. **Trigger sweep on 2026-11-06** (`evals/windows-disk-cleanup/`, 15 prompts, `claude-opus-5-5`, real registration, every run in `dontAsk` mode so no prompt could delete files): 6 of 7 positives loaded the skill and 8 of 8 hard negatives stayed quiet. "Delete the temp files on my C drive" went to this skill and the same words scoped to a repository's `.scratch` folder went to `session-cleanup`. The one miss, "Cursor is uninstalled but its folders are still in my user profile. Can those go?", stayed quiet in 3 of 3 runs, because the description did not name the leftover folders of an uninstalled program. The description gained that clause, and a second sweep the same day (17 prompts, adding a second leftover wording and an uninstall-question negative) scored 8 of 8 positives and 9 of 9 hard negatives, with the Cursor prompt loading the skill in 3 of 3 runs. **The skill's behavior once loaded has not been measured.**

**Full definition:** [`skills/windows-disk-cleanup/SKILL.md`](skills/windows-disk-cleanup/SKILL.md) (plus the locations and procedures under `references/` and the two scripts under `scripts/`).

---

## Contributing

To add or modify a skill:

1. Create or edit a directory under `skills/<skill-name>/` containing a `SKILL.md` (YAML frontmatter with `name` + `description` + optional `allowed-tools`, plus a Markdown body). Long-form reference docs go under `skills/<skill-name>/references/`; helper scripts under `scripts/`. If the skill ships a standalone `skills/<skill-name>/README.md`, keep it in sync with the `SKILL.md` — divergent copies silently mislead users.
2. Add a row to the **Skills at a glance** table and a per-skill section to this README, mirroring the template every section above uses: *what it does*, *requirements*, *how to run*, *use it for*, *triggers on*, *what it does not do*, *what it produces*, *example*, *pairs with* (if any), *install*, *full definition*. Consumers discover skills from this README — an undocumented or vaguely-documented skill is effectively unshipped, and generates support questions.
3. Keep the table-row count, the `## ` section count, and the `skills/` directory count in agreement.
4. Open a PR against `main`. Teammates pick up the new version on their next `npx skills add … --skill <name>`.

**A skill that needs a hook also needs a plugin entry.** `npx skills add` installs skill files only, so a hook cannot reach a teammate that way. Put the hook script under `hooks/`, add the skill to `.claude-plugin/marketplace.json`, and declare the hooks **inline in that entry**, as an object mapping hook event names to matcher arrays — a marketplace entry rejects a hooks file path, and a hooks file at the repo root would load into every plugin here, because all entries use the repo root as their plugin root. Then document it in both [`hooks/README.md`](hooks/README.md) and the skill's section here — whose **Install** block must then show the `claude plugin` commands rather than `npx skills add`. [`clear-and-short`](#clear-and-short) and [`execute-change`](#execute-change) are the worked examples.

There are no versions to bump and no catalogs to update — `npx skills add` always pulls the current state of the branch it points at. Tag releases (e.g. `v1.0.0`) only when you want to offer a `--ref`-able pin.

## License

[MIT](LICENSE).

## Documentation

For more on Claude Code Agent Skills, see the [official Anthropic documentation](https://code.claude.com/docs/en/skills) and [`anthropics/skills`](https://github.com/anthropics/skills) for the canonical layout.

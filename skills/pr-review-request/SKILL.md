---
name: pr-review-request
description: >-
  Write the Google Chat message that asks colleagues to review one or more open pull requests: the
  team header, then two short paragraphs in plain words that read as written by a person (why the
  change was made, and what was done), every fact read from the pull request, its diff and the
  ticket. Use it when the user wants a review request, a
  "ready for review" message or a pull request announcement for the team chat: "write a review
  request for PR 50", "ask the team to review these PRs", "draft the Google Chat message for my
  pull request", "announce PR 394 and PR 27 for review", or a pasted PR URL with "ready for
  review, write the message". Outputs one code block to paste and posts nothing. Do NOT use it
  to review a pull request, which is pr-review's job, even when "PR" and "review" both appear
  ("review PR 29", "can you review this pull request"); to brief another AI session to review the
  work (delegation-prompt); to reply to a reviewer's comments on a pull request; or to write the
  pull request's own title or description.
disallowed-tools: Edit, Write, NotebookEdit
argument-hint: "<pull request URL or number> [more URLs or numbers]"
---

# Pull request review request

The user has one or more pull requests open and wants colleagues to review them. You write the
message they paste into Google Chat. You do not review the pull request, and you do not post
anything.

The reader is a colleague who has not seen the diff. After reading the message they should know
what was done and why, before they open the pull request. The diff shows them the files, so the
message does not list them. It tells the story of the change in the words a developer would use
when explaining it to a teammate at their desk.

The message must read as if the user wrote it by hand. A message with file names, bold labels and
bullet lists reads like a generated report, and people skim it. A message that only says "ready for
review" tells the reviewer nothing. A long message does not get read.

## What you produce

- One fenced code block that holds the whole message. The raw Google Chat markup goes inside the
  block, so that the asterisks survive copying.
- Above the block, a short note of at most six lines, one line per item, in this order:
  1. the reviewer mention has to be entered again in Chat (see "Reviewer mentions");
  2. what you left out because no source gave it (the ticket key, a figure, what a file changes),
     all on one line;
  3. each difference you found between the description and the diff;
  4. anything the user should fix before sending, such as a secret in the diff. Name the file and
     the setting, never the secret's value: the note is copied and shared too;
  5. when you could not read the diff, that the message rests on the pasted text alone;
  6. a last line that starts `Next:` and says what to do after a teammate merges the pull request:
     when its diff stat lists `openspec/changes/<name>/`, archive that change (the
     `openspec-archive-change` skill or `openspec archive <name>`) through its own pull request;
     then remove the worktree, if you made one, and the source branch, named. With several pull
     requests, name the change and the branch of each. Leave the archive out when you did not read
     the diff stat. Running as a subagent, leave this line out; the session that launched you knows
     the next step.

  Nothing else goes in the note: not how you chose a word, not what the message already says, and
  not a list of everything you did not read.
- Below the block, nothing. No summary and no offer to post it.

Fence the block with three backticks.

Do not write the message to a file, and do not send it anywhere. This skill declares
`disallowed-tools: Edit, Write, NotebookEdit` because its only output is text in the chat. It
declares no `allowed-tools`: the Bitbucket tools are the user's own Composio MCP registration and
cannot be listed here.

If the user says that Chat shows a line break in the middle of a paragraph, the text was selected
with the mouse in a terminal, and that copies the terminal's wrapped lines. Tell them to copy the
block with `/copy`, which copies the reply's own text and offers the code block as a choice.

## Input

- One or more pull request URLs. They are usually Bitbucket URLs of the form
  `https://bitbucket.org/<workspace>/<repo>/pull-requests/<n>`. One ticket often has pull requests
  in several repositories; they all go in one message.
- A bare pull request number means that pull request in the repository that
  `git remote get-url origin` points at. If that does not resolve to one repository, ask.
- Optional: the ticket key, the reviewer names, and the part to stress (the reason or a behavior
  change).

## When you have to ask

Several steps below say to ask the user. Ask with `AskUserQuestion` when the session has that
tool. When it does not (a `claude -p` run, a subagent), put the question in the reply and stop.
Stopping means that you write no message block: not a partial one, and not one built on the most
likely answer. Only the user's own words answer the question. The state of the repository, the
pull request title and what is usual in other pull requests do not.

## Step 1: Read the pull requests

Read every pull request before you write a word. For each one you need the title, the description,
the state and the draft flag, the source and destination branch, the commits, and the diff stat
(the changed files with added and removed line counts).

**Bitbucket.** Use the Composio MCP tools: call `COMPOSIO_SEARCH_TOOLS` to load the tool schemas,
then run them through `COMPOSIO_MULTI_EXECUTE_TOOL`. These slugs are the ones the `pr-review` skill
uses and are verified to exist. Do not invent others.

- `BITBUCKET_GET_PULL_REQUEST`: title, description, state, draft flag, branches.
- `BITBUCKET_GET_PULL_REQUEST_COMMITS`: the commit messages.
- `BITBUCKET_GET_PULL_REQUEST_DIFFSTAT`: the changed files. The response is paginated: follow
  `response.data.next` until it is absent. `values[].new.path` is null for a deleted file, so fall
  back to `values[].old.path`.
- `BITBUCKET_GET_PULL_REQUEST_DIFF`: the unified diff. If `response.data.truncated` is true, the
  diff is incomplete. Read the missing part from a local checkout or leave those files undescribed.
- `BITBUCKET_GET_FILE_FROM_REPOSITORY`: one file at a commit, for a CHANGELOG entry or a design
  document that the pull request adds.

**GitHub.** Use `gh pr view <url> --json title,body,state,isDraft,baseRefName,headRefName,commits,files,additions,deletions`
and `gh pr diff <url>`.

**A local checkout** of the repository can replace or complete either one. Use read-only git
commands against the remote-tracking branches: `git log --oneline origin/<destination>..origin/<source>`,
`git diff --stat origin/<destination>...origin/<source>` and `git show`. Compare
`git rev-parse origin/<source>` with the pull request's head commit first. Bitbucket gives that
hash as 12 characters, so the two match when the short one is the start of the long one. If they
differ, run `git fetch origin` and compare again. Never check out, switch or pull a branch: the
working tree belongs to the user.

**Read the diff itself when the description and the diff stat do not answer a question** the
message has to answer: what one change does, whether a limit is 128 or 256, whether a config file
changed. For a small pull request, read all of it. For a large one, read the files behind the
changes the message describes. A diff you read only in part (a large pull request, a truncated
response) supports claims about the files you read and no claim about the rest.

**Then read what explains the change**, when it exists:

- The ticket. If the user did not paste it, look for a Jira tool with `COMPOSIO_SEARCH_TOOLS` or
  use an Atlassian connector if the session has one. If neither is there, continue without the
  ticket and do not describe its content.
- A CHANGELOG entry in the diff stat.
- A spec, plan or design document in the diff stat or named in the description, for example
  `design.md`, `openspec/changes/<name>/` or a file under `docs/plans/`. This is usually the best
  source for *Why* and for an accepted trade-off.

**If a pull request cannot be read** (no Composio tools, no `gh`, no local checkout, nothing
pasted), ask the user to paste the description and the diff stat. Do not write the message from
the URL and the title alone.

**If a pull request is not open, or is a draft, say so and ask before you write.** The mention line
says the pull request is ready for review, and for a merged, declined or draft pull request that is
false.

## Step 2: Every claim has a source

The message is sent under the user's name to people who act on it. A reviewer who reads "a repeated
event is ignored" does not check what happens to a repeated event. So every specific claim in the
message (a number, a limit, a behavior change, a reason) must come from one of these:

- the pull request title or description, or a commit message,
- the diff or the diff stat,
- the ticket, a CHANGELOG entry, or a spec or plan document,
- the user's own words in this conversation.

When no source gives a fact, leave it out, and say in the note above the block what is missing. Ask
only when the header cannot be written without the answer. Never fill a gap with a plausible guess:
a guessed request rate or row count reads the same as a real one, and nobody in the chat can tell
them apart.

Three rules follow from this:

- **A number the diff can confirm is confirmed in the diff.** A length limit, a timeout, a retry
  count. If the description says 128 and the code says 256, the code is right: write 256 and tell
  the user about the difference in the note.
- **A number only a document states is carried as stated.** A production measurement, a request
  rate, a memory figure. Do not round it, recompute it, or extend it to a case the source did not
  cover.
- **The message does not say what stayed the same.** "Config is unchanged" or "no API changes" is
  a claim a reviewer relies on, and the pull request description is often wrong about it. Leave
  such lines out, even when the description has one.

## Step 3: Write the message

The message has two parts. The header is the team's existing format and stays as it is. The body
comes after it.

### The header

```
*STF-1330 LDA: Fix multi-release deployments running newest-first*

Hi @<reviewer> These PRs are ready for review.

LDA PR: https://bitbucket.org/<workspace>/<repo>/pull-requests/394

DMS PR: https://bitbucket.org/<workspace>/<repo>/pull-requests/27
```

- **Line 1 is `*<TICKET> <Component>: <summary>*`, in bold.**
  - The whole line is between one pair of asterisks, with no space after the first one or before
    the last one. It is the only bold text in the message.
  - Keep `*`, `_`, `~` and backticks out of the line. Markup inside bold text was not tested in
    Chat.
  - The ticket key comes from the user, the pull request title, the branch name
    (`bugfix/ORD-340-carrier-webhook-retries`) or the commit messages. If none of them has one, write
    the line without a key and say so in the note.
  - The component is the short name the team uses for the product or repository: the name the user
    gave, or the prefix the pull request title already carries. If there is neither, use the
    repository name from the URL. Do not make up an abbreviation. With several repositories, it is
    the component the ticket or the main pull request names; if that is not clear, ask.
  - The summary says what the change does, starting with a verb: "Fix ...", "Stop ...", "Add ...".
    Take it from the pull request title, and rewrite it when the title is vague ("Redis fixes").
- **The mention line** is `Hi @<reviewer> This PR is ready for review.` for one pull request and
  `Hi @<reviewer> These PRs are ready for review.` for more than one. It is the only greeting in
  the message.
- **One `<Repo label> PR: <url>` line per pull request**, with a blank line between them. The label
  follows the same rule as the component. The URL is the pull request's main page, without a
  `/diff` suffix or a query string.

### Reviewer mentions

- If the user gave no reviewer names, write `@<reviewer>` and say in the note that it is a
  placeholder. Never invent a name, and never take one from the pull request's reviewer list or
  from a commit author unless the user tells you to.
- If the user gave names, write them as given: `Hi @Name1 @Name2 This PR is ready for review.`
- In both cases the note says that the mention has to be entered again in Chat. Google's page
  tells a person to enter `@` and then the person's name, and, in its steps for editing a message,
  to select the name from the suggestion menu. It does not document that a pasted `@Name` becomes
  a mention, so treat the pasted one as plain text and do not tell the user that it will notify
  anyone.

### The body

After the header come two short paragraphs of plain text. No section labels, no bullets, no bold.

1. **Why.** The problem and what it caused: what went wrong or could go wrong, for whom, and how
   much, with the numbers a source gives. One to three sentences.
2. **What was done.** What the change does, described by what happens and not by where it sits in
   the code. One to four sentences. With several pull requests, say in plain words which repository
   does which part ("In the Agent, ...").

When the change makes something behave differently in a way the reviewer has to know (a different
response for a caller, a step that has to run before the deployment, a trade-off that was accepted
on purpose), add one plain sentence about it at the end of the second paragraph. Name an accepted
trade-off as accepted and say where it was agreed ("we agreed on that in the design review", "the
ticket accepts it"), without a file path. When nothing like that is in the sources, add nothing.

If no source gives the reason, write only the second paragraph and say in the note that the reason
is missing. Do not make one up.

**What stays out of the message:**

- File names, paths, function, class and table names, config keys and code values. Describe the
  thing in words: "the carrier webhook", not `carrierWebhook.routes.ts`; "the invoice total", not
  `calculateTotal`. A library name with its new version is fine when the upgrade is part of the
  change.
- Changes that are not part of the fix: a regenerated lock file, a renamed test helper, tooling, an
  archived spec. The reviewer sees them in the diff.
- What did not change (see Step 2).
- A list of what the pull request does not do. A design document's non-goals do not go in the
  message.
- Gate and test results. The gates (lint, typecheck, tests, build) pass before a review is
  requested, so a line saying that they pass is the same in every message and tells the reviewer
  nothing. Do not run the gates for this message. A statement that a new test fails on the target
  branch is a test result too.

Do not say in the note that any of these were left out.

**When the user asks you to stress something** (the reason, a behavior change), give that part more
of the words, up to three sentences for a behavior change, and cut the rest to one sentence each.

### Length and layout

- The whole message, header included, stays within about 150 words. A larger pull request does not
  get a longer message: say the main change and group the smaller ones in one sentence.
- Write each paragraph as one line. Do not wrap lines inside the block: a line break in the block
  is a line break in Chat.
- One blank line between the paragraphs.

### Sound like a person

The message goes out under the user's name, so it must read like the user typed it. A colleague
who reads it should not be able to tell it was generated.

- Write as the person who sends it. Use "I" for what the sender did ("I changed the webhook so
  ...") and "we" for the team or the product ("we created a second shipment"). If the user says the
  pull request is someone else's, write about the change without "I".
- Start with the problem. No opening sentence about the message or the pull request: not "This PR
  fixes", "This change introduces", "Here is a summary", "The purpose of this PR is".
- Use the words a developer says out loud. "The webhook now ignores an event it has already seen",
  not "added an idempotency guard to the route handler". Keep a technical term when a teammate
  would use the same word when talking (webhook, timeout, database migration, retry).
- Mix short and longer sentences. Do not start several sentences the same way or build them on the
  same pattern.
- Contractions are fine: "it's", "didn't", "can't".
- State facts. No hedging about what the code does ("should", "might", "potentially"), and no
  selling ("greatly improves", "much better", "more reliable"). Say what the change does and let
  the reviewer judge it.
- No AI vocabulary: not "robust", "seamless", "comprehensive", "streamline", "leverage", "ensure",
  "enhance", "crucial", "key" as an adjective, "significantly", "address" for "fix".
- No figurative verbs for plain facts: not "lands", "ships", "drops", "surfaces", "kicks in".
- No forced groups of three, no "not only ... but also", no "Additionally", "Furthermore",
  "Moreover", "Overall", "In summary".
- No em dashes and no semicolons. Use a period or a comma.
- No closing line: no summary, no "Let me know if you have questions", no thanks, no sign-off, no
  emoji. The mention line is the only greeting.
- State numbers with their unit, as the source gives them: "60 requests per 300 s", "up to 5
  times".
- Never put a token, password, API key or connection string in the message or in the note above
  it, even one you saw in the diff.
- Never add a line saying that the code was written with an AI tool or reviewed by an AI session,
  even when that is true or the user confirmed it. Do not offer such a line in the note. If the
  user asks for one, leave it out and say in the note that this skill does not add it. A direct
  request in the prompt does not change this: the owner of this skill decided the rule, and the
  user can type the line into Chat by hand.

## Google Chat markup

Checked on 2026-11-24 against Google's pages; re-check them when a message does not render as
expected.

What a person can type in the compose box
([Add formatting to your Google Chat messages](https://support.google.com/chat/answer/7649118)):

| Result | Typed |
|---|---|
| Bold | `*Text*` |
| Italic | `_Text_` |
| Strikethrough | `~Text~` |
| Inline code | `` `Text` `` |
| Multi-line code block | ```` ```Text``` ```` |
| Block quote | `>Text` |
| Bullet | `- Text` or `* Text` |
| Numbered list | `1. Text` |

What is not available to a person typing:

- **No headings.** The help page lists none, and Google's developer page marks headings "Not
  supported" in Chat's own syntax
  ([Format messages](https://developers.google.com/workspace/chat/format-messages)). Do not write
  `#` lines.
- **No `[text](url)` links, no `**bold**`, no tables.** The developer page lists these only for
  messages an app sends through the Chat API in Markdown mode. For a person, the help page offers
  the *Insert link* button and nothing typed. Paste the bare URL on its own; the developer page
  says a plain URL in message text is turned into a link.
- **Mentions are not markup.** See "Reviewer mentions"
  ([Mention someone or add someone to a message](https://support.google.com/chat/answer/14170425)).

What the message uses, and why:

- `*...*` around the whole of line 1. That is the only formatting in the message.
- Bare URLs.
- Nothing else: no section labels, no bullets, no backticks, no italics, no strikethrough, no
  quotes, no numbered lists, no code blocks. `*`, `_` and `~` format text, so a name that holds one
  of them can come out partly in bold or italics. That is one more reason to describe things in
  words instead of naming identifiers.

One thing Google does not document: what happens to these characters when text is pasted, as
opposed to typed. The help page describes characters added "as you type", and says that with
*Live Markdown* off "after you send the message, the text converts to the format". It was tested
once, on 2026-11-24: a message from an earlier version of this skill, pasted into Google Chat and sent, showed bold
section labels, inline code, the `•` bullets and a linked URL. That test did not record whether
*Live Markdown* was on. If the user reports that the asterisks still show after
pasting, point them to that setting (Settings, then *Message & Media*) and do not claim a behavior
the page does not state.

## Check before you show it

Read the block once as the reviewer, then check:

1. Every number, limit, reason and behavior claim traces to a source from Step 2.
2. Line 1 is `*<TICKET> <Component>: <summary>*`, with the asterisks and no other markup, and the
   mention line is singular for one pull request and plural for more.
3. There is one link line per pull request, and each URL is the one the user gave, without a
   suffix.
4. The body is at most two plain paragraphs: why, then what was done, with at most one sentence on
   a behavior change unless the user asked to stress it.
5. No file name, path, function, class, table or config key, and no backticks, bullets or section
   labels in the body.
6. No line about what did not change, what the pull request does not do, or gate and test results,
   and no line says the code or the review was done with an AI tool.
7. Read it as the colleague who gets it. If a sentence sounds like a report or a press release,
   rewrite it the way you would say it out loud. Check the "Sound like a person" list once more: no
   opening "This PR", no AI vocabulary, no em dash, no semicolon, no closing line.
8. No `#`, no `[text](url)`, no `**`, no line wrapped inside a paragraph.
9. No real name that the user did not give, and no secret in the block or the note.
10. The note above the block says the mention has to be entered again, and names what was left out.
11. The whole message is within about 150 words.

## Worked example

The example is invented: the service, the ticket and every number are made up, so that no real
system is described here.

The user asked for a review request for one pull request and gave no reviewer names. The pull
request touched the webhook route, the shipment service, the request schema, a new nightly job and
a database migration, and also regenerated `package-lock.json` and renamed a test helper. The
ticket was available in the session.

The note above the block:

> `@<reviewer>` is a placeholder. In Chat, replace it by typing `@` and choosing the person from the
> suggestion menu.
>
> Next: after a teammate merges the pull request, remove the worktree, if you made one, and the
> branch `bugfix/ORD-340-duplicate-shipments`.

The block:

```
*ORD-340 Orders: Stop duplicate shipments when the carrier retries a webhook*

Hi @<reviewer> This PR is ready for review.

Orders PR: https://bitbucket.org/<workspace>/<repo>/pull-requests/50

When our reply to the carrier took longer than 10 s, the carrier sent the same event again, up to 5 times, and we created a new shipment each time. The ticket lists 41 orders that were shipped twice in March.

I changed the webhook so it saves each event before it does anything else. If the same event comes in again, it's ignored and no second shipment is created. Saving the event and creating the shipment now happen in one step, so a failure halfway can't leave one without the other. Saved events are deleted after 30 days. The new database migration has to run before this version starts.
```

What to notice:

- The header is the team's format, with line 1 in bold. The body comes after it and does not
  replace it.
- The first paragraph gives the reason with numbers a reviewer can weigh: 10 s, 5 repeats, 41
  orders shipped twice.
- The second paragraph says what happens now, not which files changed. The lock file and the
  renamed test helper are not mentioned.
- The last sentence is the one thing the reviewer has to know before the deployment.
- It reads like a developer wrote it: "I changed", "it's ignored", no labels, no bullets, no
  opening "This PR".
- The message is about 130 words. Every number in it would have to be in the diff or the ticket.
  None is estimated.

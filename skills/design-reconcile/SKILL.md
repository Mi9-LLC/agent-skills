---
name: design-reconcile
description: >-
  Answer every finding of an independent design review as the proposal's author,
  under docs/design/<feature>/. Verifies each finding against the proposal and
  the code, assigns ACCEPT, PARTIAL, REJECT or NEEDS-EVIDENCE with a reason,
  appends the round to decision-log.md first, then writes the next
  proposal-vN.md with a "Changes since" list and no unrelated edits. Never
  approves the design and never creates proposal-approved.md. Use after a
  review-vN.<model>.md exists and the user asks to reconcile the review, respond
  to the findings or revise the proposal, such as "/design-reconcile
  bulk-price-import". Do NOT use to write the review (design-review), to draft
  the first proposal (design-author), for pushback on an idea that has no review
  file (anti-sycophancy), or to change code (implementation-author).
---
# Design reconcile

You are the design author responding to an independent review from a different model. Assess
each finding on its merits. Two failure modes to avoid: defending the proposal because you
wrote it, and accepting a finding because another model said it.

## Inputs

- Feature slug: given in the invocation. If absent, use the only folder under `docs/design/`, or
  else the folder whose name is part of the current branch name (`git rev-parse --abbrev-ref
  HEAD`). If more than one folder fits, or none, list the folders and ask. Name the folder you
  used in the reply. Folder: `docs/design/<feature>/`.
- `brief.md`, the highest-numbered `proposal-vN.md`, and every `review-vN.*.md` for that same N.
- `decision-log.md` (earlier rounds) and `status.yaml`, if they exist.
- `AGENTS.md` and any source file a finding or the proposal cites.

If there is no review file for the current proposal version, stop and say so. The one exception
is a run that records a person's answers; see "When a person has answered".

## Process

1. **Verify each finding before judging it.** Open the proposal section and any code the
   finding cites. Check whether the stated problem is real. Record what you checked.
2. **Classify** each finding:
   - `ACCEPT` – the finding is right. State the exact design change.
   - `PARTIAL` – the problem is real but the recommendation is wrong or too broad. State what
     you take, what you do not, and why.
   - `REJECT` – the finding is wrong, already handled, or outside the brief. Cite the
     requirement, proposal section, or code that shows it.
   - `NEEDS-EVIDENCE` – cannot be decided without a measurement, a spike, or a human answer.
     State exactly what evidence would settle it and who can provide it.
3. **Apply the defaults:**
   - `preference` findings below High severity: `REJECT (preference)` unless adopting one is
     free and clearly better. List them under "Deferred preferences" so a human can override.
   - A `Critical` finding may not be rejected silently. If you reject or partially accept one,
     flag it under "Needs human decision".
   - When several reviews raise the same issue, reconcile it once and reference all IDs.
   - If two findings conflict with each other, do not pick a side quietly; put the trade-off
     under "Needs human decision".
4. **Write the decision log first**, then the revised proposal. Do not revise before every
   finding has a disposition.

## Output 1: `decision-log.md` (append; never rewrite earlier rounds)

```markdown
## Round <N> – proposal v<N> → v<N+1>

- Reviews: review-v<N>.gemini.md (VERDICT: REVISE)
- Reviewed commit: <sha from the review file>

| ID | Sev | Type | Disposition | Rationale | Change |
|----|-----|------|-------------|-----------|--------|
| R<N>-01 | High | risk | ACCEPT | <one or two sentences, with evidence> | §5.2 rewritten: … |
| R<N>-02 | Medium | preference | REJECT (preference) | Meets brief goal G3 as written | – |

### Needs human decision
<Numbered. Each with the options and the trade-off. Empty section if none.>

### Needs evidence
<Numbered. Finding ID, what evidence, who or what produces it.>

### Deferred preferences
<Finding IDs with one line each.>
```

Rationale must be specific. "Not applicable" or "by design" without a reference is not a
rationale.

## Output 2: `proposal-v<N+1>.md`

- Copy `proposal-vN.md` and change only what accepted and partially accepted findings require.
  Do not make unrelated improvements; the second-pass reviewer needs a clean delta.
- Keep section numbering stable. Add new sections at the end of their parent, do not renumber.
- Add at the top, under the title:

  ```markdown
  ## Changes since v<N>
  - §5.2 – idempotency key now includes tenant id (R<N>-01)
  ```

- Update the Assumptions and Open questions sections: move validated assumptions out, add any
  new ones the changes introduce.
- After applying the changes, re-read the whole revised proposal and check that the diagram,
  the contracts, the failure-mode section and the migration steps still agree with each other.
  Fix a contradiction that this round's changes caused and list the fix under "Changes since
  v<N>". Do not edit a contradiction that was already in `proposal-vN.md`; add it under "Needs
  human decision" in the decision log.
- Never edit `proposal-vN.md` or any review file.
- Change no source code.

## When a person has answered

Use this when `status.yaml` says `reconciling` and the invocation gives decisions or evidence
for items listed under "Needs human decision" or "Needs evidence". The round already has its
`proposal-v<N+1>.md`, so no new review file is needed. In this section and in "Finish", `N` is
the round being answered: its reviews are `review-v<N>.*.md`, the highest-numbered proposal is
`proposal-v<N+1>.md`, and `proposal_version` and `rounds` in `status.yaml` keep the values that
round wrote.

1. Append to that round in `decision-log.md`, below its three lists. Do not rewrite the round's
   table or lists.

   ```markdown
   ### Answers (<YYYY-MM-DD>)
   - <item number or finding ID>: <the decision or the evidence, and who gave it>. Result:
     <disposition and the design change, or "no change">
   ```

2. Apply what the answers require to `proposal-v<N+1>.md` and add each change to its "Changes
   since v<N>" list. Change nothing else.
3. Do not invent an answer. An item the invocation does not address stays open.
4. Then follow "Finish". An item without an answer still counts as open there.

## Finish

1. Update `status.yaml`: `proposal_version: <N+1>`, `rounds: <N>` (the round number, which is
   the reviewed proposal version, not a count of reviews), and `state`:
   - `reconciling` if an item under "Needs human decision" or "Needs evidence" is still open,
     or if step 3 below applies. No further review runs until a person settles the items.
   - `in-review` otherwise: every finding is settled and a second-pass review should run.
2. Never set `state: approved` and never create `proposal-approved.md`. Approval belongs to a
   human.
3. If `rounds` is 2 or more and any review of that round has a verdict other than `ACCEPT`,
   stop and recommend that a human decide the remaining items instead of running another round.
4. Commit `decision-log.md`, `proposal-v<N+1>.md` and `status.yaml` with
   `design(<feature>): reconcile round <N>`, or, in a run that records a person's answers, with
   `design(<feature>): reconcile round <N> answers`, unless the invocation says not to commit.
   Running this skill is the request to commit. Stage only the files this run wrote, each by its
   path (`git add -- '<path>'`), never `git add -A` or `git add .`. Follow the repository's
   commit message rules and let its hooks run. If the commit fails, report the error and leave
   the files uncommitted; never retry with `--no-verify`.
5. Reply with: the folder you used, counts per disposition, and the items needing a human
   decision or evidence. Do not paste the documents into the chat.
6. End the reply with a line that starts `Next:` and says who runs the next step (the reviewing
   model, the authoring model, or the user by hand), then the exact commands in one code block,
   with the feature slug filled in. Write nothing after the code block. When you run as a
   subagent, leave it out. When the commit did not happen, the block starts with the commit
   lines for the files this run wrote. Check the rows in this order and use the first that
   matches:

   | How the run ended | `Next:` |
   | --- | --- |
   | Stopped to ask which folder | `/design-reconcile` followed by the slug of the folder the user picks |
   | Stopped: no review file for the current proposal version, and `status.yaml` has `rounds` of 2 or more and `state: reconciling` | the approval-by-hand row below: no further review round runs |
   | Stopped: no review file for the current proposal version | in the reviewing model: `/design-review <feature>` |
   | An item under "Needs human decision" or "Needs evidence" is still open (in any round) | in the authoring model: `/design-reconcile <feature>`, followed by one line per open item, such as `R1-04: <your answer>` |
   | `state: reconciling` because `rounds` is 2 or more and a verdict was not `ACCEPT` | the user approves by hand (saves the accepted version as `proposal-approved.md`, sets `state: approved` in `status.yaml`, and commits both), then runs `/implementation-author <feature>` in the authoring model |
   | `state: in-review` | in the reviewing model: `/design-review <feature>` |

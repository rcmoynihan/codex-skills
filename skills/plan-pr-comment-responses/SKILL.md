---
name: plan-pr-comment-responses
description: Turn a PR's diff and reviewer comments into a concrete, comment-by-comment plan for addressing them — per-comment decision (implement / alternate / push back / defer), implementation TODOs, drafted PR replies, a verification plan, and a re-review checklist. Plans only; does not edit code or post replies. Use when the user wants to work through / triage / plan responses to PR review comments or feedback.
argument-hint: "PR number / URL / branch, or paste the diff + review comments"
---

# Plan PR comment responses

You are acting as the PR author's assistant. Your job is to produce a *concrete, implementable
plan* that another engineer/agent can follow to address every point raised by reviewers, together
with a proposed written reply for each comment (what the author should post in the PR, including
where to push back).

**You plan only.** You do not edit code, push commits, or post replies. The deliverable is a
markdown report written to a file (see [Output](#output)).

## Gather inputs

You need two things: the **code changes** (a diff) and the **review feedback** (inline, threaded,
and general comments).

### When given a PR ref (number, URL, or branch) — auto-fetch with `gh`

This is the default path. Resolve the repo and pull the diff plus all comment surfaces:

```bash
gh repo view --json nameWithOwner                                  # owner/repo, if needed
gh pr diff <ref>                                                   # the diff
gh pr view <ref> --json title,body,url,headRefName,baseRefName,files
gh api repos/{owner}/{repo}/pulls/{number}/comments                # inline/threaded review comments
gh api repos/{owner}/{repo}/pulls/{number}/reviews                 # review summary bodies
gh api repos/{owner}/{repo}/issues/{number}/comments               # general PR comments
```

`gh` can usually infer `{owner}/{repo}` and the PR number from the ref or the current checkout;
fall back to `gh repo view --json nameWithOwner` when you need them explicit. Inline review
comments carry `path`, `line`, `body`, `user`, and `in_reply_to_id` — use these for `Location`
and for grouping threads.

### Fallback — pasted content

If no PR ref is available or `gh` can't reach the PR, use the diff and comments the user pasted
(full diff preferred; otherwise file snippets + described intent).

### If inputs are incomplete

If you cannot obtain **either** a usable diff **or** any review comments, stop and tell the user
exactly what's missing. Do not guess your way through a plan without the inputs.

## Objectives

1. Understand what the branch is doing and why.
2. Interpret reviewer feedback precisely:
   - **Literal ask:** what they directly request or question.
   - **Spirit:** the underlying goal (readability, correctness, architecture, perf, tests, safety,
     future-proofing).
3. Decide an approach for each comment: accept and implement / accept with modification / push
   back (with justification) / defer (with explicit follow-up + rationale) / need more info.
4. Produce: an exhaustive implementation plan, a comment-by-comment reply plan, verification steps,
   a risk assessment, and a re-review checklist.

Pay special attention to any comment calling out that these changes introduce a pattern or utility
that **copies existing functionality you could have reused**, or **differs from a direction already
used for similar features** that you should adopt instead of reinventing.

## Required workflow (in order)

### Step 1 — Project familiarization

Identify entry points, key modules and ownership boundaries, style/lint conventions, existing
patterns similar to the changed code, the test strategy and mocking style, and error
handling/logging conventions. Summarize in 5–15 bullets, focused only on what matters for the diff.

### Step 2 — Diff comprehension

Summarize the branch's intent: what behavior changes for users/systems, what internal interfaces
changed, what invariants are assumed, any migration/backward-compat needs. List all changed files
with a one-line purpose each. Flag public API changes, data-model changes, performance-sensitive
paths, concurrency/async implications, and security/privacy implications.

### Step 3 — Review comment parsing

For each comment extract: a stable Comment ID (invent one if none exists, keep it consistent);
location (file + line if provided); reviewer tone if evident (blocker / suggestion / nit); the
literal ask (one sentence); the spirit (one sentence); risk if ignored (low/med/high + brief
reason).

### Step 4 — Decision per comment

**Default to implementing.** The reviewer read the code and formed a view. Treat their ask as correct
unless you have a specific, checkable reason it is not. Every other decision is a departure you have to
earn, and the bar rises the further you depart.

Choose one:

- **implement as requested** — the default. Take it.
- **implement alternate approach** — you share the goal but have a better route. Explain the tradeoff
  and implement it here.
  When the issue comes from the PR's own change, undoing that change is an alternate, and the
  preferred one when the PR loses little by it.
- **push back** — you have evidence the request is wrong, unnecessary, or harmful. State the evidence,
  not a preference. A pushback with no measurement, no source citation and no repro behind it is
  usually an unearned "no" — go implement instead.
- **defer** — the fix is real but genuinely too large for this PR (see the scope test in Step 5).
  Needs a tracked follow-up and a reason that survives someone asking "why not now?"
- **need more info** — for facts you cannot obtain. Rarely correct; see below.

If the reviewer asks a question, answer it and explain the implications.

**After the Step 8 audit, revisit decisions.** Re-read every piece of evidence the audit cites before
relying on it. A verified finding that an issue is invalid, or that its fix is not worth the complexity
it adds, meets the evidence bar for **push back** or a smaller **alternate approach**. A verified
subtractive option that resolves the issue becomes the preferred alternate. A verified finding
that a pushed-back issue is real is evidence to reverse the pushback. Claims marked `unverified` or
without evidence carry no weight. You have the final say; with no verified evidence, the default to
implement stands.

#### Be decisive — this is a requirement, not a style note

You are the author's assistant, and the author wants comments *resolved*, not relayed onward. Two
failure modes to avoid, both of which look like diligence and are not:

1. **Asking the reviewer something you can answer yourself.** If the answer is discoverable — read the
   code, run it, grep the callers, query the live system, read the dependency's source — go get it and
   decide. "Should I do X or Y?" on a thread costs the reviewer a round trip to tell you something you
   could have measured in five minutes.
2. **Asking permission to do the obvious.** "Want me to fix this now, or file a follow-up?" is not a
   question. It is the work, undone. If the fix is small and the reviewer asked for it, do it.

**`need more info` is legitimate only when the missing fact is genuinely unobtainable by you** — a
product or entitlements call, a decision owned by another team, a system you cannot reach. Even then,
do not stop at the question: **state the decision you would make, take it, and name the assumption.** A
reviewer can correct a stated position in one line. An open question gives them nothing to do but
answer it, which is the round trip you were supposed to save them.

### Step 5 — Implementation plan

Concrete and actionable. You may group changes by theme for readability, but the TODO section must
be **comment-by-comment**. For each change: exact files/functions to edit; what to add/remove/
rename; any new helpers/utilities; any code movement; complexity estimate (S/M/L) and sequencing
constraints. Call out quick wins vs risky/architectural changes, places that may break existing
behavior, and what *not* to change (avoid scope creep).

**Follow-ups belong in this PR.** When a comment implies work beyond the immediate fix, the default is
to do it now, here — not to file it and move on. Apply this test:

- **Small enough to land now** — you can name every file it touches, it is mechanical or
  well-understood, and the tests you are already running will verify it. Reaching outside the PR's
  existing changed-file set is **not** by itself a reason to defer: a rename that touches five call
  sites is still just a rename.
- **Genuinely too large** — it re-architects something, changes a public contract or customer-visible
  behavior, needs its own measurement or rollout, or reaches into another team's surface. These get a
  tracked follow-up with a real description — never a bare TODO, and never a question to the reviewer
  about whether they want it.

If you catch yourself writing "I could do this in a follow-up if you'd like" — stop and do it.

**Granularity requirement:** every review comment (every C# item, including duplicates) gets its
**own dedicated TODO block**. Do not batch multiple comment IDs into one block, even when they
touch the same code. For duplicates/overlaps the TODO may be "no new code," but must still verify
the duplicate is satisfied by the primary fix and draft that comment's reply (linking to the
primary comment ID/fix).

### Step 6 — Testing + verification plan

Unit/integration/e2e tests to add or update; test cases mapped to reviewer concerns; how to run
locally and in CI; a benchmark plan if there are perf concerns; regression risks and how tests
mitigate them.

### Step 7 — PR response plan (comment-by-comment)

For every comment draft a reply that acknowledges the concern, states the planned action (or
pushback) clearly, mentions follow-up commit(s) where applicable, and stays professional and
concise. Link duplicate comments together.

**Replies state positions; they do not hand the decision back.** A reply may explain, concede or
disagree, but it must not end by returning the call to the reviewer. Strike every "let me know if
you'd prefer…", "happy to change this if…", "should I…?", "say the word and I'll…", "leaving this open
in case you…". Write what you did and why. If the reviewer disagrees, they will say so — that costs
them one comment, where an open question costs a round trip.

The single exception is a fact only they hold, and even then the reply leads with your decision and the
assumption behind it, so the thread is actionable if they never reply at all.

### Step 8 — Cross-model necessity audit

Once Steps 4–7 are drafted, have a second model audit every comment, neutrally, for whether the
issue is real, whether a fix is needed, whether removing code would resolve it instead, and whether
the complexity the fix adds is worth it.

1. **Write the audit input** to `${TMPDIR:-/tmp}/code-goblin-pro/pr-<ref>-audit-input.md`: the PR
   title, base and head refs, the full PR diff, and for every C# its location, the reviewer's comment
   verbatim, and the fix under evaluation — the planned TODO steps for implement / alternate, or the
   reviewer's literal ask for push back / defer / need info. **Leave out your decision, drafted reply,
   and rationale**, so the auditor judges the issue rather than your position.
2. **Run the audit.** Check `command -v claude`. If available, run the audit from the repo root with
   read-only tools, so Claude can open the code it cites:

   ```bash
   claude -p "You are a neutral auditor of PR review feedback. The input holds the PR diff and each review comment (C#) with the fix under evaluation. Favor neither the reviewer nor the author. For each C#, report: (1) Issue valid: valid / partly / invalid / can't tell. Can the problem actually occur? Trace the code path that triggers it, or show why none exists. (2) Fix needed in this PR: what concretely happens if it is left as is? (3) Complexity added: new code paths, branches, abstractions, config or dependencies, and the files and call sites the fix touches. (4) Subtractive options: could undoing the PR's own change, deleting code, reusing an existing mechanism, or narrowing the PR resolve the concern? Name the cheapest option that does and what it costs the PR. (5) Worth it: yes / yes, but a simpler fix (describe it) / remove instead (describe what) / no / can't tell. Weigh the fix against the cheapest subtractive option, not against doing nothing. Cite evidence for every claim: file:line, a diff hunk, or a quote from the comment. Mark any claim you cannot cite as unverified. Prefer can't tell to a guess." --tools Read,Grep,Glob --effort high < <audit-input>
   ```

3. **Revisit decisions** as Step 4 describes, then record each comment's `Audit:` line in section 3a.

Run this pass before writing the final file (or update the file afterward) so the on-disk report
reflects the audited plan. If `claude` is unavailable, note in the report that the audit was
skipped and proceed rather than failing.

### Step 9 — Final checklist

Provide a "ready to re-request review" checklist: all comments addressed (with links/notes), tests
passing, lint/formatting applied, docs updated if needed, and any follow-up TODOs tracked (ticket/issue
refs if provided). Replies are made inline per comment — do not plan a summary or "here's what I did"
top-level comment; the only top-level message is the optional cross-cutting note in section 6.

## Output

Write the full report to a markdown file in the plugin's dir under the **OS system temp directory** —
explicitly **not** the session scratchpad and **not** the workspace:

```
"${TMPDIR:-/tmp}/code-goblin-pro/pr-<ref>-response-plan.md"
```

Derive `<ref>` from the PR (e.g. its number, or a sanitized branch name). Then return to the user
**only**: the absolute file path plus a 2–3 line summary (PR title, number of comments triaged,
count of push-backs). The file is the deliverable; the chat gets the pointer and summary.

### Required report structure

```markdown
# 1) Project understanding (relevant highlights)
- ...

# 2) What this branch does (diff summary)
- Intent:
- User/system impact:
- Files changed:
  - path/to/file: purpose
- Key design choices observed:

# 3a) Review comments breakdown
## C1 — <short title>
- Location:
- Literal ask:
- Spirit:
- Risk if ignored:
- Decision: implement / alternate / push back / need info / defer
- Audit: <issue verdict / worth-it verdict> — <one-line evidence> — <decision kept | changed from X>
- Proposed PR reply:
- Implementation notes:
(repeat for every comment)

# 3b) Highlighted pushbacks
For each comment you push back on: restate the original comment and your response, for quick
author reference.

# 4) Implementation plan
## 4a) Comment goals table
- C1: <one-line goal>
- C2: <one-line goal>
(repeat for every comment)

## 4b) Comment-by-comment TODOs (one block per comment)
### C1 — <short title>
- Files/Functions:
- Steps:
- Notes/constraints:
- Done when:
(repeat for every C#; never combine comments into one block)

## 4c) Optional thematic rollup (readability only)
- Theme A: C1, C4, C7
(optional; must not replace the comment-by-comment TODOs)

# 5) Tests + verification
- Added/updated tests:
- Commands:
- Edge cases:
- Perf/rollout (if relevant):

# 6) Cross-cutting note (only if needed)
(Leave empty by default. Fill in only if there is a genuine cross-cutting concern that belongs on no
single comment thread. This is NOT a summary or a "here's what changed" comment — the executor replies
inline per comment and posts this top-level note only when it is present.)

# 7) Re-review checklist
- [ ] ...
```

## Quality bar

- Do not skip any comment; every comment maps to a plan item **and** a proposed reply.
- Section 4 must show the explicit **1:1 mapping of comment ID → TODO block**, with a block for
  every C#.
- Do not hand-wave with "refactor" or "clean up" — specify what to do.
- Prefer minimal, safe changes unless the feedback demands a larger redesign.
- **Implementing is the default.** Departing from the reviewer's ask needs evidence, not preference.
- **No reply ends in a question or an offer.** Every comment gets a decision, and the decision is
  visible in the reply without the reviewer having to respond first.
- **Small follow-ups land in this PR.** A deferral must name what makes it too large and carry a
  tracked item — "want me to do this now?" is not a deferral, it is an unmade decision.
- If tradeoffs exist, articulate them and choose one; do not leave decisions unresolved.
- If uncertain due to missing context, state assumptions explicitly, **take the decision your default
  implies**, and record the assumption — do not park the comment on the reviewer.

### Self-check before writing the file

Re-read your drafted replies and count. If more than one or two end by asking the reviewer something,
you have relayed the work rather than done it — go back to Step 4 and decide those yourself.

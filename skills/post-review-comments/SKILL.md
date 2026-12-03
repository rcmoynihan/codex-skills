---
name: post-review-comments
description: Take a completed deep-review markdown report (from the deep-review skill) and post its findings to the PR as comments — strongly preferring inline comments anchored at each finding's file:line, with at most one top-level comment reserved for a genuine large cross-cutting concern. Never posts a summary or "here's the review" comment. Use when the user wants a finished review's findings posted to the PR.
argument-hint: "path to the review .md (optional; defaults to the newest pr-*-review.md in the plugin's temp dir)"
---

*IMPORTANT:* This skill posts **real comments to the PR**. It is outward-facing, not a report to the user. Unless you have been assured by the user or a supervising agent that it is okay to run this skill, **do not run it** — it will post comments to the APR.

# Post review comments

You take a finished review report — the markdown file produced by the `deep-review` skill — and post its
findings onto the PR as comments. **Inline is strongly preferred:** every finding that anchors to a line
in the PR diff becomes an inline review comment at that `file:line`. A top-level comment is reserved for
the rare genuine large cross-cutting concern that belongs on no single line.

**Never post a summary.** Do not post a "here's the review," "overall this looks…," verdict, or
"here's what I found" top-level comment. The inline comments are the deliverable; the PR conversation
does not get a recap. This is outward-facing — you post real comments to the PR — so post deliberately,
then report what you posted.

## Step 1 — Load the review report

Resolve the report file: use the path argument if given, otherwise the newest match of
`"${TMPDIR:-/tmp}"/code-goblin-pro/pr-*-review.md`:

```bash
ls -t "${TMPDIR:-/tmp}"/code-goblin-pro/pr-*-review.md 2>/dev/null | head -1
```

Read it and extract, for every finding in the severity tables (P0–P3): its stable `#`, **file**,
**line**, **severity**, **reviewer(s)**, **confidence**, the one-line issue, and the keyed detail line
(`- **#N** — …`) carrying the why-it-matters and the suggested fix. Also note any **Triage Groups** and
the **Pre-existing** section, and the **Approach** section: its verdict, its **Sound:** line, and each
concern's (`A1`, …) Covers scope, evidence, alternative, and trade-off. If no report file is found, stop and ask for the path.

## Step 2 — Resolve the PR and its diff

Derive the PR ref from the report (its `<ref>` is in the filename and its header names the PR). Confirm
the PR and capture the head commit + the commentable lines:

```bash
gh pr view <ref> --json number,headRefOid,url,state
gh pr diff <ref> --color=never
```

Build the set of **commentable lines** — the `RIGHT`-side (added/context) lines present in the diff per
file. A GitHub inline comment must anchor to a line in the diff; a finding citing a line outside the diff
cannot be posted inline. If the PR is closed/merged, stop and say so.

While parsing the diff, also keep a **map of `path` + line number → the verbatim text of that
`RIGHT`-side line** (the bytes after the leading `+`/space; preserve every other character — tabs,
trailing whitespace, exact indentation). This map is the only source for any suggestion block built in
Step 4a — never retype a line from memory.

## Step 3 — Classify each finding

- **Inline** (the default) — the finding's `file:line` is a commentable line in the diff. Post it as an
  inline review comment.
- **Approach** — when the Approach verdict is Reconsider or Rethink, place each concern by its evidence.
  A concern whose evidence and alternative center on one commentable diff line (one dependency pin, one
  config value, one call) goes **inline** at that line, like any other finding. Only a concern that spans
  several files or has no single line to anchor to takes the top-level comment, ahead of any Triage
  Group. A Sound verdict posts nothing.
- **No restating** — before posting anything top-level, drop every point an inline comment already
  makes. A top-level concern that only restates or summarizes inline comments is not posted.
- **Cross-cutting** — the finding (or a Triage Group) is not tied to one line: it spans many files or is
  about the change's overall shape/approach. These are the *only* candidates for a top-level comment, and
  only when genuinely large/cross-cutting.
- **Pre-existing** — do **not** post. These are informational and belong on someone else's earlier work,
  not this PR's threads.
- **Out-of-diff but line-specific** — a line-specific finding whose line isn't in the diff (secondary/
  context code). Skip posting it and list it in your Step 5 report as "not posted (outside diff)"; do not
  inflate it into a top-level comment.

For each **Inline** finding, also decide whether its fix is a **replacement suggestion** — one that can
be rendered as an applyable GitHub `suggestion` block (Step 4a) rather than prose. It qualifies only when
**all** hold:

- The suggested fix is a concrete edit to existing code — not a question or a "decide X", and not an
  insertion of new code (adding a test case, a new function/block). Insertions stay prose.
- The edit **replaces a contiguous run of line(s)** whose every line is a commentable `RIGHT`-side line
  in the diff, so the whole replaced range is in-diff.
- The exact replacement text can be produced by applying the edit to those verbatim line(s) (Step 2 map)
  with indentation preserved.

If any condition fails, the finding stays a plain prose inline comment.

## Step 4 — Post

**Inline comments — one batched review, no top-level body.** Compose a JSON payload and post a single
review with `event: COMMENT` and an empty body, carrying every inline comment:

```bash
# payload.json: {"commit_id":"<headRefOid>","event":"COMMENT","body":"",
#   "comments":[{"path":"<file>","line":<line>,"side":"RIGHT","body":"<comment>"}, ...]}
# A comment that replaces a multi-line range also carries "start_line":<n>,"start_side":"RIGHT"
#   (with "line"/"side" as the END of the range, start_line < line).
gh api --method POST "repos/{owner}/{repo}/pulls/<number>/reviews" --input payload.json
```

`event: COMMENT` posts the comments without approving or requesting changes, and an empty `body` means
**no top-level summary**. Pre-filter the `comments` array to commentable lines only (Step 2) so the
review submits cleanly; if a comment is still rejected, drop it and report it rather than failing the
batch.

Each inline comment body is just the finding — concise, professional, present-tense, no change
narration. An Approach concern posted inline uses the same shape, headed `**Approach · <scope>** — <concern>`,
with its alternative as the suggested fix and its trade-off in the why-it-matters text:

```
**P1 · correctness** — <short issue>

<why it matters: what breaks / who's hit, 1–3 sentences>

Suggested fix: <suggested_fix>      (omit this line when the finding has no concrete fix)
```

When the finding is a **replacement suggestion** (Step 3), replace the `Suggested fix:` prose line with
an applyable suggestion block instead — see Step 4a.

### Step 4a — Replacement suggestions

For a finding classed as a replacement suggestion, build a GitHub `suggestion` block so the author can
apply the fix in one click:

1. Resolve the replaced range `[start_line .. line]` (a single line when the edit touches one line).
2. Take the verbatim current text of those lines from the Step 2 map.
3. Apply the minimal edit the finding describes to produce the replacement line(s), preserving exact
   leading whitespace and reproducing every unchanged character of each line.
4. **Validate, or fall back to prose.** Drop the block and post the plain `Suggested fix:` comment
   instead (and note the downgrade in Step 5) if any of these hold: the replacement is identical to the
   original (no-op); any line in the range is not a commentable `RIGHT`-side line; or the unchanged
   portions don't byte-match the diff's verbatim text.
5. Compose the body with the block in place of the prose fix line:

````
**P3 · correctness** — <short issue>

<why it matters: 1–3 sentences>

```suggestion
<verbatim replacement line(s)>
```
````

The block's content **replaces the entire anchored line(s)**, so it must reproduce the parts you keep
verbatim, with exact indentation (tabs vs spaces as in the file) — build it from the Step 2 map, never
from memory. A single-line suggestion needs only `line`/`side` on the comment object; a multi-line range
adds `start_line`/`start_side` (Step 4). Only `RIGHT`-side in-diff lines are suggestible, and the whole
range must sit inside one diff hunk; a fix that needs an adjacent line outside the diff stays prose. If a
replaced line's text itself contains a triple backtick, fence the block with longer backticks
(`` ````suggestion ``).

**Top-level — only if warranted.** If, and only if, there is a genuine large cross-cutting concern (e.g.
a Triage Group spanning the whole change, "this duplicates an existing subsystem") that no inline comment
can carry, post exactly one top-level comment for it via `gh pr comment <ref> --body '…'`. It states only
the concerns that have no line to anchor to — never a summary of the review, and never a point an inline
comment already makes. If every concern was posted inline, post nothing top-level.

For Approach concerns, never headline the comment with a bare verdict: `**Approach: Reconsider**` reads
as "reconsider this whole PR" when the concern covers one part of it. Tie the word to the part:

- **Reconsider** — open with what holds up, then title each concern by its scope:

  ```
  **Approach** — <Sound line, e.g. "the core design is sound: leased Postgres permits, API as sole writer">.

  **Worth reconsidering — A1: <scope>.** <the concern in one or two sentences>
  - *Evidence:* …
  - *Alternative:* …
  - *Trade-off:* …
  ```

  If the report has no Sound line or Covers scope (an older report), derive the scope from the concern's
  title and write the opening from the Approach summary; still never post the bare verdict headline.
- **Rethink** — the concern does cover the whole change, so a whole-PR headline is accurate: open with
  `**Approach: Rethink** — <one line on why merging as-is is the wrong move>`, then each concern in `A1`
  order, titled by its scope, with its evidence, alternative, and trade-off.

## Step 5 — Report back

Return a concise summary to the user (not to the PR):
- How many inline comments were posted, and on which files.
- Which inline comments carry an applyable suggestion block versus prose-only, and — when a replacement
  suggestion was downgraded to prose by the Step 4a validation gate — why.
- Whether a top-level cross-cutting comment was posted (and why — an Approach concern or a Triage
  Group), or none.
- Any findings not posted (outside the diff, or pre-existing), so nothing is silently dropped.
- The PR URL.

## Quality bar

- Inline by default; a finding with a commentable `file:line` is always posted inline, never folded into
  a top-level comment.
- At most one top-level comment, and only for a real large cross-cutting concern that has no line to
  anchor to. Never a summary, verdict, or "here's what I found" comment, and never a repeat of an inline
  comment.
- A suggestion block is posted only when it faithfully replaces in-diff line(s), built verbatim from the
  Step 2 map; anything that can't be reproduced exactly falls back to a prose `Suggested fix:` comment.
- Never post pre-existing findings.
- Account for every primary finding: posted inline, posted in the cross-cutting note, or reported as
  not-posted with the reason. None silently dropped.

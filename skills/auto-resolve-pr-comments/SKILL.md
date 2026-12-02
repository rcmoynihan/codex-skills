---
name: auto-resolve-pr-comments
description: Autonomously resolve a PR's review comments end to end with no human review of the plan — runs plan-pr-comment-responses to produce the response plan, then immediately runs execute-pr-response-plan to implement, validate, verify, push, drive CI green, and post/resolve replies. Use when the user wants a PR's comments handled fully hands-off.
argument-hint: "PR number / URL / branch"
---

# Auto-resolve PR comments

Chain the PR-comment skills into one run: produce the response plan, execute it end to end
**without stopping for the user to review the plan in between**. This skill adds no behavior of its
own; it only orchestrates.

1. **Plan.** Invoke the **`plan-pr-comment-responses`** skill on the given PR ref to
   generate the response-plan file. Do **not** pause for the user to review it — proceed straight
   to step 2.
2. **Execute.** Invoke the **`execute-pr-response-plan`** skill, pointed at the plan
   file just produced, and let its full pipeline run.

For all actual behavior, mechanics, and guardrails, see those skills:
- `skills/plan-pr-comment-responses/SKILL.md`
- `skills/execute-pr-response-plan/SKILL.md`

Hands-off means steps 1–2 run without pausing for plan review. It does not mean the run never
stops: the executor surfaces genuine blockers rather than forcing through (CI still red after its retry
cap, a TODO that can't be implemented as specified, no plan file found).

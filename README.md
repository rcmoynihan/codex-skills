# codex-skills

Riley's personal collection of agent skills and resources, packaged for the [OpenAI Codex
CLI](https://developers.openai.com/codex) as the `code-goblin-pro` plugin plus a set of custom
subagents.

## Layout

```
.codex-plugin/
  plugin.json          # Codex plugin manifest (name, version, description, author, skills)
.agents/
  plugins/
    marketplace.json   # marketplace entry so `codex plugin marketplace add` can find the plugin
skills/
  <skill-name>/
    SKILL.md           # one skill per directory
    agents/openai.yaml # optional: present only for explicit-only skills (no implicit invocation)
    references/        # optional supporting files (e.g. code-review/references/findings-contract.md)
agents/
  <agent>.toml         # custom subagents a skill spawns by name (installed to ~/.codex/agents/)
reference/
  global-agent-rules.md
config.example.toml    # recommended [agents]/[features] config
install.sh             # link agents/*.toml into ~/.codex/agents/ + apply recommended config
update.sh              # refresh local agent links and the Codex plugin cache
uninstall.sh           # reverse install.sh
```

Two directories look alike but are different: `agents/` (no dot) holds the subagent **TOML**
definitions that ship in this repo; `.agents/` (with a dot) is Codex's own home for the plugin
marketplace file.

### Why skills and agents install differently

A Codex plugin can bundle **skills** but not **subagents**. Skills come in through the plugin;
the 29 worker subagents are TOML files that Codex loads from `~/.codex/agents/` (global) or a
project's `.codex/agents/` (project-scoped). `install.sh` links them into the global directory.

## Where skills write artifacts

Skills that produce artifacts — review reports, PR response plans, grill / swarm-code
run state, specs, and design docs — write them to a single dedicated dir under the OS
temp dir:

```
${TMPDIR:-/tmp}/code-goblin-pro/
```

`${TMPDIR:-/tmp}` is the base (honoring a per-user `$TMPDIR` on macOS, falling back to `/tmp`); the
`code-goblin-pro/` subdir namespaces every skill's files in one place, keyed by run (e.g.
`grill-<slug>/`, `swarm-code-<date>-<slug>/`, `pr-<ref>-review.md`). Any new skill that writes
scratch or deliverable files uses this dir. One deliberate exception: `survey-terrain` writes its
terrain pack to `<repo>/.grill/terrain.md` (gitignored) — the pack must outlive tmp cleanup and be
discoverable per repo.

## Skills

Every skill can be forced with `$<skill-name> ...` or selected from the `/skills` menu. Skills with
`agents/openai.yaml` are explicit-only; skills without it can also trigger from matching natural
language.

| Skill | Invoke with | Use it for |
|---|---|---|
| `agent-orchestration` | `$agent-orchestration` | Designing an agent system: whether one agent is enough, which orchestration pattern fits, and how agents coordinate. |
| `auto-resolve-pr-comments` | `$auto-resolve-pr-comments <PR>` | Planning, implementing, validating, pushing, and resolving PR review feedback end to end. |
| `code-review` | `$code-review [PR/branch]` | Producing a local multi-persona code-review report without editing, posting, committing, or pushing. |
| `coding-agent-pitfalls` | `$coding-agent-pitfalls` | Checking a coding-agent plan or result against common failure modes: scope creep, shaky grounding, overengineering, and weak verification. |
| `design-grill` | `$design-grill [spec/run]` | Grilling the technical design of a compiled spec one question at a time — architecture, data/state, interfaces, execution, ops — with a durable on-disk agenda; the spec is locked input. |
| `drive-claude-code` | `$drive-claude-code <task>` | Delegating work to the Claude Code CLI from the shell. |
| `drive-codex` | `$drive-codex <task>` | Delegating work to a nested Codex CLI run (`codex exec`). |
| `execute-pr-response-plan` | `$execute-pr-response-plan [plan.md]` | Carrying out an existing PR response plan through implementation, validation, commit, push, CI, replies, and thread resolution. |
| `handoff` | `$handoff <next session purpose>` | Writing a handoff document for another agent to continue the work. |
| `hello-world` | `hello world` or `$hello-world` | Smoke-testing that the plugin is installed and skills can fire. |
| `interrupt-resume` | `resume` or `$interrupt-resume` | Continuing an interrupted task from the existing context. |
| `learn-from-pr-comments` | `$learn-from-pr-comments [plan.md]` | Folding the lessons from a PR's review comments back into the `code-review` reviewer profiles as minimal, de-duplicated rule additions. |
| `opp-grill` | `$opp-grill <problem>` | Interviewing a problem/opportunity with no solution idea yet — one question at a time — then generating candidate directions and ending at a go / no-go / defer / adopt commit gate. |
| `plan-pr-comment-responses` | `$plan-pr-comment-responses <PR/comments>` | Turning PR review comments into a comment-by-comment implementation plan and drafted replies. |
| `post-review-comments` | `$post-review-comments [review.md]` | Posting findings from a completed `code-review` report onto the PR, preferring inline comments. |
| `prior-art-check` | `$prior-art-check [spec/run]` | Checking whether an existing solution already satisfies a compiled spec before the design phase — the buy-vs-build gate, ending at a build / adopt / adopt-with-gaps / defer verdict. |
| `prompt-engineering` | `$prompt-engineering` | Writing or reviewing prompts for direct model calls, tool-using agents, and multi-agent systems. |
| `review-and-comment` | `$review-and-comment [PR/branch]` | Running `code-review` and `post-review-comments` as one hands-off PR review flow. |
| `spec-grill` | `$spec-grill <idea>` | Grilling the product side of an idea one question at a time — what it is, who it's for, what it must do — with a durable on-disk agenda; technical asides are parked for the design grill. |
| `state-it-plainly` | `$state-it-plainly` | Restating the previous answer in plain, jargon-free language. |
| `survey-terrain` | `$survey-terrain [repos/paths]` | Surveying an existing product/codebase/org into a durable terrain pack (`<repo>/.grill/terrain.md`) the grill chain consumes presence-based. |
| `swarm-code` | `$swarm-code <spec/design/plan> [--draft-pr]` | Implementing an already-settled spec/design or completed plan-mode plan on a review-ready branch through plan, delivery, and review/refine phases. |
| `to-design` | `$to-design [spec.md or grill run]` | Converting a completed design grill plus spec into the technical design doc: architecture, data/state, interfaces, operations, risks, and verification. |
| `to-idea` | `$to-idea [grill run]` | Formalizing a completed opp-grill session into an idea brief: the problem frame with its evidence grades, the considered directions, and the commit verdict. |
| `to-spec` | `$to-spec [grill run]` | Converting a completed spec grill or current conversation into a product PRD/spec: the system's what and why. |

Explicit-only skills: `auto-resolve-pr-comments`, `design-grill`, `drive-claude-code`, `drive-codex`,
`execute-pr-response-plan`, `handoff`, `learn-from-pr-comments`, `opp-grill`, `prior-art-check`,
`spec-grill`, `state-it-plainly`, `survey-terrain`, `swarm-code`, `to-design`, `to-idea`, and
`to-spec`.

## Canonical Build Flow

Use this flow when an idea needs to become code through the full skill suite. The core chain is
**spec-grill → to-spec → design-grill → to-design → swarm-code**; the bracketed steps are optional
on-ramps and gates:

```text
[survey-terrain]  [opp-grill -> to-idea] ->  spec-grill -> to-spec -> [prior-art-check] -> design-grill -> to-design -> swarm-code
```

Each grill writes its run state under `${TMPDIR:-/tmp}/code-goblin-pro/grill-<slug>/`, and its
companion compiler writes the artifact into that same run dir.

0. `$survey-terrain [repos/paths]` (once per repo, optional) surveys the existing product, codebase,
   and org into a durable terrain pack at `<repo>/.grill/terrain.md`. The grill chain consumes it
   presence-based, so brownfield runs start oriented and greenfield runs are untouched.
1. `$opp-grill <problem>` (optional, earliest stage) interviews a problem or opportunity that has no
   articulable solution idea yet, generates candidate directions, and ends at a go / no-go / defer /
   adopt commit gate — a no-go is a success. `$to-idea` compiles the run into the idea brief that
   `spec-grill` consumes (`grill-<slug>/idea.md`).
2. `$spec-grill <idea>` pressure-tests the product side of an idea through a one-question-at-a-time
   interview and ends with a resolved agenda, open questions, and known risks. `$to-spec` synthesizes
   it into the product PRD/spec — the behavioral contract and invariants — at `grill-<slug>/spec.md`.
3. `$prior-art-check [spec/run]` (optional gate) checks whether an existing solution already satisfies
   the compiled spec before the design phase, ending at a build / adopt / adopt-with-gaps / defer
   verdict. Research only; it never re-opens the spec.
4. `$design-grill [spec/run]` grills the technical side of the compiled spec — architecture,
   data/state, interfaces, execution, ops — holding the spec as locked input. `$to-design` compiles
   the run into the technical design doc in the same `grill-<slug>/` run dir.
5. `$swarm-code <spec/design path> [--draft-pr]` consumes the settled spec/design and implements it
   on a `swarm/<slug>` branch. It never re-opens product or design decisions; if the input is
   under-specified, it stops with an ambiguity register and routes the missing decision back to
   `spec-grill` or `design-grill`.

For PR feedback, use `$plan-pr-comment-responses` followed by `$execute-pr-response-plan`, or
`$auto-resolve-pr-comments` for the hands-off version — which also runs `$learn-from-pr-comments` to
feed the lessons back into the `code-review` reviewer profiles.

`code-review` ships the `code-review-*` agents under `agents/`: the skill spawns `code-review-lead`,
which spawns the reviewer-persona workers as its own children. The grills and gates (`opp-grill`,
`spec-grill`, `design-grill`, `prior-art-check`, `survey-terrain`) share the `grill-*` workers —
`grill-planner`, `grill-facilitator`, `grill-tracer`, and `grill-scout` — for agenda planning,
facilitation, run-tracing, and scouting (the lighter lanes use only the scout). `to-design` ships
the `to-design-*` critics and scouts. `swarm-code` nests one level deeper still — the skill spawns a
phase lead, which (in the review phase) spawns the reused `code-review-lead`, which spawns the
reviewer workers — so the suite needs `agents.max_depth >= 3` (see `config.example.toml`).

## Installing

1. **Skills** — add this repo as a plugin marketplace and install it:

   ```
   codex plugin marketplace add rcmoynihan/codex-skills
   ```

   then install `code-goblin-pro` from the plugin browser (`codex /plugins`).

2. **Subagents + config** — from a clone of this repo:

   ```
   ./install.sh
   ```

   This links `agents/*.toml` into `~/.codex/agents/` and adds the recommended `[agents]` /
   `[features]` config (or prints the keys to merge, if you already define those tables). Reverse it
   with `./uninstall.sh`. Point either at a non-default location with `CODEX_HOME=/path ./install.sh`.

Then verify by asking Codex to run the `hello-world` skill.

## Updating a Local Install

From a clone of this repo:

```
./update.sh
```

`update.sh` syncs the global subagent links, registers this checkout as the local marketplace when
needed, writes a Codex cachebuster suffix into `.codex-plugin/plugin.json`, and reinstalls the
plugin with `codex plugin add <plugin>@<marketplace>`. Start a new Codex thread after the command
finishes so the refreshed skills and plugin metadata are loaded.

Plugin refreshes update `.codex-plugin/plugin.json`; include that manifest with commits that publish
skill or plugin metadata updates.

For narrower updates:

```
./update.sh --agents-only
./update.sh --plugin-only
```

The agent sync prunes stale symlinks that point into this checkout and links every current
`agents/*.toml` file into `~/.codex/agents/`. Plugin refreshes use the marketplace name from
`.agents/plugins/marketplace.json` and the plugin name from `.codex-plugin/plugin.json`.

A Git-backed marketplace install uses Codex's marketplace refresh before reinstalling the plugin:

```
codex plugin marketplace upgrade code-goblin-pro
codex plugin add code-goblin-pro@code-goblin-pro
```

## Adding a skill

Create `skills/<skill-name>/SKILL.md` with YAML frontmatter:

```markdown
---
name: my-skill
description: One line describing what the skill does and when to use it.
---

# My Skill

Instructions for Codex go here.
```

Keep the `description` specific about *when* to trigger — that's how Codex decides to select the
skill implicitly. To make a skill explicit-only, add `agents/openai.yaml` beside `SKILL.md`:

```yaml
policy:
  allow_implicit_invocation: false
```

Supporting files (scripts, references, templates) can live alongside `SKILL.md` in the same directory.

## Adding a subagent

Create `agents/<agent-name>.toml`:

```toml
name = "my-agent"
description = "When Codex should spawn this agent."
model = "gpt-5.5"                 # required — Codex must resolve a child model to spawn the agent
model_reasoning_effort = "high"   # optional
sandbox_mode = "read-only"        # optional; omit for default workspace write access

developer_instructions = '''
The agent's full instructions.
'''
```

`model` is not optional in practice: spawning a named subagent that omits it fails with
`spawn_agent could not resolve the child model` under ChatGPT auth, so every shipped agent sets it.

Run `./update.sh --agents-only` to link it into `~/.codex/agents/`.

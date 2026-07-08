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
the 38 worker subagents are TOML files that Codex loads from `~/.codex/agents/` (global) or a
project's `.codex/agents/` (project-scoped). `install.sh` links them into the global directory.

## Where skills write artifacts

Skills that produce artifacts — review reports, PR response plans, grillmaster / swarm-code /
big-think run state, specs, and design docs — write them to a single dedicated dir under the OS
temp dir:

```
${TMPDIR:-/tmp}/code-goblin-pro/
```

`${TMPDIR:-/tmp}` is the base (honoring a per-user `$TMPDIR` on macOS, falling back to `/tmp`); the
`code-goblin-pro/` subdir namespaces every skill's files in one place, keyed by run (e.g.
`grillmaster-<slug>/`, `swarm-code-<date>-<slug>/`, `pr-<ref>-review.md`). Any new skill that writes
scratch or deliverable files uses this dir.

## Skills

Every skill can be forced with `$<skill-name> ...` or selected from the `/skills` menu. Skills with
`agents/openai.yaml` are explicit-only; skills without it can also trigger from matching natural
language.

| Skill | Invoke with | Use it for |
|---|---|---|
| `agent-orchestration` | `$agent-orchestration` | Designing an agent system: whether one agent is enough, which orchestration pattern fits, and how agents coordinate. |
| `auto-resolve-pr-comments` | `$auto-resolve-pr-comments <PR>` | Planning, implementing, validating, pushing, and resolving PR review feedback end to end. |
| `big-think` | `$big-think <problem>` | Understanding a hard problem before solving it: diagnose, frame, orient, survey, or decide, ending in a decision record. |
| `code-review` | `$code-review [PR/branch]` | Producing a local multi-persona code-review report without editing, posting, committing, or pushing. |
| `coding-agent-pitfalls` | `$coding-agent-pitfalls` | Checking a coding-agent plan or result against common failure modes: scope creep, shaky grounding, overengineering, and weak verification. |
| `drive-claude-code` | `$drive-claude-code <task>` | Delegating work to the Claude Code CLI from the shell. |
| `drive-codex` | `$drive-codex <task>` | Delegating work to a nested Codex CLI run (`codex exec`). |
| `execute-pr-response-plan` | `$execute-pr-response-plan [plan.md]` | Carrying out an existing PR response plan through implementation, validation, commit, push, CI, replies, and thread resolution. |
| `grillmaster` | `$grillmaster <idea>` | Stress-testing a plan or idea one question at a time, with an on-disk agenda that resists conversational drift. |
| `handoff` | `$handoff <next session purpose>` | Writing a handoff document for another agent to continue the work. |
| `hello-world` | `hello world` or `$hello-world` | Smoke-testing that the plugin is installed and skills can fire. |
| `interrupt-resume` | `resume` or `$interrupt-resume` | Continuing an interrupted task from the existing context. |
| `plan-pr-comment-responses` | `$plan-pr-comment-responses <PR/comments>` | Turning PR review comments into a comment-by-comment implementation plan and drafted replies. |
| `post-review-comments` | `$post-review-comments [review.md]` | Posting findings from a completed `code-review` report onto the PR, preferring inline comments. |
| `prompt-engineering` | `$prompt-engineering` | Writing or reviewing prompts for direct model calls, tool-using agents, and multi-agent systems. |
| `review-and-comment` | `$review-and-comment [PR/branch]` | Running `code-review` and `post-review-comments` as one hands-off PR review flow. |
| `state-it-plainly` | `$state-it-plainly` | Restating the previous answer in plain, jargon-free language. |
| `swarm-code` | `$swarm-code <spec/design/plan> [--draft-pr]` | Implementing an already-settled spec/design or completed plan-mode plan on a review-ready branch through plan, delivery, and review/refine phases. |
| `to-design` | `$to-design [spec.md or grillmaster run]` | Converting a completed grill plus spec into the technical design doc: architecture, data/state, interfaces, operations, risks, and verification. |
| `to-spec` | `$to-spec [grillmaster run]` | Converting a completed grill or current conversation into a product PRD/spec: the system's what and why. |

Explicit-only skills: `auto-resolve-pr-comments`, `big-think`, `drive-claude-code`, `drive-codex`,
`execute-pr-response-plan`, `grillmaster`, `handoff`, `state-it-plainly`, `swarm-code`,
`to-design`, and `to-spec`.

## Canonical Build Flow

Use this flow when an idea needs to become code through the full skill suite:

```text
grillmaster -> to-spec -> to-design -> swarm-code
```

1. `$grillmaster <idea>` pressure-tests the idea through a one-question-at-a-time interview. It
   writes the run state under `${TMPDIR:-/tmp}/code-goblin-pro/grillmaster-<slug>/` and ends with a
   resolved agenda, open questions, and known risks.
2. `$to-spec [grillmaster run dir]` synthesizes the grill into a product PRD/spec, the system's
   behavioral contract and invariants. It writes
   `${TMPDIR:-/tmp}/code-goblin-pro/spec-<slug>.md`.
3. `$to-design [spec.md or grillmaster run dir]` turns the PRD/spec into the technical design: the
   architecture, data/state, interfaces, runtime flows, operations, risks, ADRs, and verification
   strategy. It writes `${TMPDIR:-/tmp}/code-goblin-pro/design-<slug>.md`.
4. `$swarm-code <spec/design path> [--draft-pr]` consumes the settled spec/design and implements it
   on a `swarm/<slug>` branch. It does not re-open product or design decisions; if the input is
   under-specified, it stops with an ambiguity register and routes the missing decision back to
   `grillmaster`, `to-spec`, or `to-design`.

For a smaller or earlier-stage question, use `$big-think` to reach a decision record before entering
the build flow. For PR feedback, use `$plan-pr-comment-responses` followed by
`$execute-pr-response-plan`, or `$auto-resolve-pr-comments` for the hands-off version.

`code-review` ships the `code-review-*` agents under `agents/`: the skill spawns
`code-review-lead`, which spawns the reviewer-persona workers as its own children. `big-think` ships
the `big-think-*` workers (`analyst`, `scout`, `red-team`, `idea`, `premortem`) that its main-thread
orchestrator dispatches by name across the two diamonds. `grillmaster` ships the
`grillmaster-*` workers for agenda planning, facilitation, tracing, and scouting. `to-design` ships
the `to-design-*` critics and scouts. `swarm-code` nests one level deeper still — the skill spawns a
phase lead, which spawns a sub-lead (a task-lead or the reused `code-review-lead`), which spawns the
workers — so the suite needs `agents.max_depth >= 3` (see `config.example.toml`).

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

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
the 54 worker subagents are TOML files that Codex loads from `~/.codex/agents/` (global) or a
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
scratch or deliverable files uses this dir. The one deliberate exception is `powerstorm`, which keeps
its per-run spec set in a repo-local, gitignored `.powerstorm/` beside the code.

## Skills

| Skill | Invoke with | What it does |
|---|---|---|
| `drive-claude-code` | `$drive-claude-code` | Delegate coding tasks to the Claude Code CLI from the shell. |
| `drive-codex` | `$drive-codex` | Delegate coding tasks to a nested Codex CLI (`codex exec`). |
| `handoff` | `$handoff` | Compact the current conversation into a handoff doc for another agent. |
| `powerstorm` | `$powerstorm` | Run a structured multi-agent brainstorm that turns a rough problem into an implementation-ready spec set. |
| `big-think` | `$big-think` | Understanding-first thinking harness — triage a hard problem into a posture (diagnose / frame / orient / survey / decide), fan out lenses to build a locked understanding through a hard Understanding Gate, then diverge on approaches and converge on a recommended decision record. |
| `code-review` | `$code-review` | Multi-persona review of a branch/PR — a review-lead spawns always-on plus diff-warranted reviewer subagents in parallel and writes a markdown report to the plugin's temp dir. |
| `post-review-comments` | `$post-review-comments` | Post a finished code-review report's findings to the PR — strongly inline, top-level only for a genuine cross-cutting concern, never a summary. |
| `review-and-comment` | `$review-and-comment` | Run `code-review` then `post-review-comments` back-to-back, hands-off. |
| `hello-world` | `hello world` | Minimal smoke test that confirms the plugin is installed. |

`hello-world`, `code-review`, and `review-and-comment` are implicitly invocable — Codex pulls them
in automatically when a task matches the `description`. The rest ship an `agents/openai.yaml` with
`policy.allow_implicit_invocation: false`, so they only fire when you invoke them explicitly (`$name`
or the `/skills` menu).

`powerstorm` ships a set of dedicated subagents under `agents/` (the `powerstorm-*` workers) that
the skill spawns by name through its phases. `code-review` ships the `code-review-*` agents the same
way: the skill spawns `code-review-lead`, which spawns the reviewer-persona workers as its own
children. `big-think` ships the `big-think-*` workers (`analyst`, `scout`, `red-team`, `idea`,
`premortem`) that its main-thread orchestrator dispatches by name across the two diamonds.
`swarm-code` nests one level deeper still — the skill spawns a phase lead, which spawns a sub-lead (a
task-lead or the reused `code-review-lead`), which spawns the workers — so the suite needs
`agents.max_depth >= 3` (see `config.example.toml`).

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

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
the 16 worker subagents are TOML files that Codex loads from `~/.codex/agents/` (global) or a
project's `.codex/agents/` (project-scoped). `install.sh` links them into the global directory.

## Where skills write artifacts

Skills that produce artifacts — review reports and PR response plans — write them to a single
dedicated dir under the OS temp dir:

```
${TMPDIR:-/tmp}/code-goblin-pro/
```

`${TMPDIR:-/tmp}` is the base (honoring a per-user `$TMPDIR` on macOS, falling back to `/tmp`); the
`code-goblin-pro/` subdir namespaces every skill's files in one place, keyed by run (e.g.
`pr-<ref>-review.md`). Any new skill that writes scratch or deliverable files uses this dir.

## Skills

Every skill can be forced with `$<skill-name> ...` or selected from the `/skills` menu. Skills with
`agents/openai.yaml` are explicit-only; skills without it can also trigger from matching natural
language.

| Skill | Invoke with | Use it for |
|---|---|---|
| `auto-resolve-pr-comments` | `$auto-resolve-pr-comments <PR>` | Planning, implementing, validating, pushing, and resolving PR review feedback end to end. |
| `code-review` | `$code-review [PR/branch]` | Producing a local multi-persona code-review report without editing, posting, committing, or pushing. |
| `execute-pr-response-plan` | `$execute-pr-response-plan [plan.md]` | Carrying out an existing PR response plan through implementation, validation, commit, push, CI, replies, and thread resolution. |
| `handoff` | `$handoff <next session purpose>` | Writing a handoff document for another agent to continue the work. |
| `hello-world` | `hello world` or `$hello-world` | Smoke-testing that the plugin is installed and skills can fire. |
| `interrupt-resume` | `resume` or `$interrupt-resume` | Continuing an interrupted task from the existing context. |
| `plan-pr-comment-responses` | `$plan-pr-comment-responses <PR/comments>` | Turning PR review comments into a comment-by-comment implementation plan and drafted replies. |
| `post-review-comments` | `$post-review-comments [review.md]` | Posting findings from a completed `code-review` report onto the PR, preferring inline comments. |
| `review-and-comment` | `$review-and-comment [PR/branch]` | Running `code-review` and `post-review-comments` as one hands-off PR review flow. |

Explicit-only skills: `auto-resolve-pr-comments`, `execute-pr-response-plan`, and `handoff`.

## Workflows

For PR feedback, use `$plan-pr-comment-responses` followed by `$execute-pr-response-plan`, or
`$auto-resolve-pr-comments` for the hands-off version.

`code-review` ships the `code-review-*` agents under `agents/`: the skill spawns `code-review-lead`,
which spawns the reviewer-persona workers as its own children. Because `code-review` nests
skill → `code-review-lead` → reviewer workers, the suite needs `agents.max_depth >= 3` (see `config.example.toml`).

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

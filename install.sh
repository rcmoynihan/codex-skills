#!/usr/bin/env bash
# Install the code-goblin-pro Codex subagents and recommended config.
#
# Codex plugins can bundle skills but not subagents, so the 54 worker agents in
# ./agents/*.toml are symlinked into your Codex agents directory here. The skills
# themselves install via the plugin (see README).
#
# Override the target with CODEX_HOME (defaults to ~/.codex).
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGENTS_SRC="$REPO_DIR/agents"
CODEX_HOME="${CODEX_HOME:-$HOME/.codex}"
AGENTS_DST="$CODEX_HOME/agents"
CONFIG="$CODEX_HOME/config.toml"
BEGIN="# >>> code-goblin-pro (managed) >>>"
END="# <<< code-goblin-pro (managed) <<<"

echo "Installing code-goblin-pro agents into: $AGENTS_DST"
mkdir -p "$AGENTS_DST"

count=0
for f in "$AGENTS_SRC"/*.toml; do
  [ -e "$f" ] || continue
  ln -sf "$f" "$AGENTS_DST/$(basename "$f")"
  count=$((count + 1))
done
echo "Linked $count agent file(s)."

mkdir -p "$CODEX_HOME"
touch "$CONFIG"

if grep -qF "$BEGIN" "$CONFIG"; then
  echo "Config already contains the managed block; leaving it as-is."
elif grep -Eq '^[[:space:]]*\[agents\]|^[[:space:]]*\[features\]' "$CONFIG"; then
  cat <<'WARN'

NOTE: your config.toml already defines [agents] and/or [features]. To avoid
creating duplicate TOML tables, it was NOT modified automatically. Please add
these keys yourself:

  [features]
  multi_agent = true

  [agents]
  max_depth = 5      # >= 3 required (swarm-code nests skill -> lead -> sub-lead -> worker)
  max_threads = 10

WARN
else
  cp "$CONFIG" "$CONFIG.bak.$(date +%s)" 2>/dev/null || true
  {
    [ -s "$CONFIG" ] && echo
    echo "$BEGIN"
    echo "# Recommended settings for the code-goblin-pro orchestration skills."
    echo "[features]"
    echo "multi_agent = true"
    echo
    echo "[agents]"
    echo "max_depth = 5"
    echo "max_threads = 10"
    echo "$END"
  } >> "$CONFIG"
  echo "Appended recommended config to $CONFIG."
fi

echo
echo "Agents installed. Install the skills with the plugin (see README):"
echo "  codex plugin marketplace add rcmoynihan/codex-skills"
echo "  # then install code-goblin-pro from the plugin browser"

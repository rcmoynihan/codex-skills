#!/usr/bin/env bash
# Install the code-goblin-pro Codex subagents and recommended config.
#
# Codex plugins can bundle skills but not subagents, so the 16 worker agents in
# ./agents/*.toml are copied into your Codex agents directory here. The skills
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

managed_config_body() {
  cat <<'CONFIG'
# Recommended settings for the code-goblin-pro orchestration skills.
[agents]
enabled = true
max_depth = 5
max_threads = 10
CONFIG
}

echo "Installing code-goblin-pro agents into: $AGENTS_DST"
mkdir -p "$AGENTS_DST"

# Codex does not load agent files that are symlinks, so agents are copied. A manifest records which
# files this script installed, so agents removed from the repo are pruned on the next run.
MANIFEST="$AGENTS_DST/.code-goblin-pro-agents"

pruned=0
for f in "$AGENTS_DST"/*.toml; do
  [ -L "$f" ] || continue
  case "$(readlink "$f")" in
    "$AGENTS_SRC"/*) rm -f "$f"; pruned=$((pruned + 1)) ;;
  esac
done
if [ -f "$MANIFEST" ]; then
  while IFS= read -r name; do
    [ -n "$name" ] && [ ! -e "$AGENTS_SRC/$name" ] && [ -f "$AGENTS_DST/$name" ] || continue
    rm -f "$AGENTS_DST/$name"
    pruned=$((pruned + 1))
  done < "$MANIFEST"
fi

count=0
: > "$MANIFEST"
for f in "$AGENTS_SRC"/*.toml; do
  [ -e "$f" ] || continue
  name="$(basename "$f")"
  rm -f "$AGENTS_DST/$name"
  cp "$f" "$AGENTS_DST/$name"
  echo "$name" >> "$MANIFEST"
  count=$((count + 1))
done
echo "Removed $pruned stale agent file(s)."
echo "Installed $count agent file(s)."

mkdir -p "$CODEX_HOME"
touch "$CONFIG"

if grep -qF "$BEGIN" "$CONFIG"; then
  cp "$CONFIG" "$CONFIG.bak.$(date +%s)" 2>/dev/null || true
  tmp_config="$(mktemp "$CONFIG.XXXXXX")"
  tmp_body="$(mktemp "$CONFIG.body.XXXXXX")"
  managed_config_body > "$tmp_body"
  awk -v b="$BEGIN" -v e="$END" -v body="$tmp_body" '
    $0==b {
      print
      while ((getline line < body) > 0) print line
      close(body)
      skip=1
      next
    }
    skip && $0==e {skip=0; print; next}
    !skip {print}
  ' "$CONFIG" > "$tmp_config" && mv "$tmp_config" "$CONFIG"
  rm -f "$tmp_body"
  echo "Updated managed config block in $CONFIG."
elif grep -Eq '^[[:space:]]*\[agents\]' "$CONFIG"; then
  cat <<'WARN'

Your config.toml already defines [agents]. Merge the following settings into
that table:

  [agents]
  enabled = true
  max_depth = 5      # >= 3 required (deep-review nests skill -> code-review-lead -> reviewer workers)
  max_threads = 10

WARN
else
  cp "$CONFIG" "$CONFIG.bak.$(date +%s)" 2>/dev/null || true
  {
    [ -s "$CONFIG" ] && echo
    echo "$BEGIN"
    managed_config_body
    echo "$END"
  } >> "$CONFIG"
  echo "Appended recommended config to $CONFIG."
fi

echo
echo "Agents installed. Use ./update.sh --plugin-only to refresh the local plugin cache."

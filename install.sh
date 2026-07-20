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

managed_config_body() {
  cat <<'CONFIG'
# Recommended settings for the code-goblin-pro orchestration skills.
[features]
multi_agent = true

[agents]
max_depth = 5
max_threads = 10
CONFIG
}

echo "Installing code-goblin-pro agents into: $AGENTS_DST"
mkdir -p "$AGENTS_DST"

pruned=0
for link in "$AGENTS_DST"/*.toml; do
  [ -L "$link" ] || continue
  target="$(readlink "$link")"
  case "$target" in
    "$AGENTS_SRC"/*)
      [ -e "$target" ] && continue
      rm -f "$link"
      pruned=$((pruned + 1))
      ;;
  esac
done

count=0
for f in "$AGENTS_SRC"/*.toml; do
  [ -e "$f" ] || continue
  ln -sf "$f" "$AGENTS_DST/$(basename "$f")"
  count=$((count + 1))
done
echo "Removed $pruned stale agent link(s)."
echo "Linked $count agent file(s)."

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
elif grep -Eq '^[[:space:]]*\[agents\]|^[[:space:]]*\[features\]' "$CONFIG"; then
  cat <<'WARN'

NOTE: your config.toml already defines [agents] and/or [features]. To avoid
creating duplicate TOML tables, it was NOT modified automatically. Please add
these keys yourself:

  [features]
  multi_agent = true

  [agents]
  max_depth = 5      # >= 3 required (code-review nests skill -> code-review-lead -> reviewer workers)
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

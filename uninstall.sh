#!/usr/bin/env bash
# Remove the code-goblin-pro Codex subagents and the managed config block.
# Override the target with CODEX_HOME (defaults to ~/.codex).
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGENTS_SRC="$REPO_DIR/agents"
CODEX_HOME="${CODEX_HOME:-$HOME/.codex}"
AGENTS_DST="$CODEX_HOME/agents"
CONFIG="$CODEX_HOME/config.toml"
BEGIN="# >>> code-goblin-pro (managed) >>>"
END="# <<< code-goblin-pro (managed) <<<"

echo "Removing code-goblin-pro agents from: $AGENTS_DST"
removed=0
if [ -d "$AGENTS_DST" ]; then
  for link in "$AGENTS_DST"/*.toml; do
    [ -L "$link" ] || continue
    target="$(readlink "$link")"
    case "$target" in
      "$AGENTS_SRC"/*)
        rm -f "$link"
        removed=$((removed + 1))
        ;;
    esac
  done
fi
echo "Removed $removed agent link(s)."

if [ -f "$CONFIG" ] && grep -qF "$BEGIN" "$CONFIG"; then
  cp "$CONFIG" "$CONFIG.bak.$(date +%s)" 2>/dev/null || true
  awk -v b="$BEGIN" -v e="$END" '
    $0==b {skip=1}
    skip && $0==e {skip=0; next}
    !skip {print}
  ' "$CONFIG" > "$CONFIG.new" && mv "$CONFIG.new" "$CONFIG"
  echo "Removed managed config block from $CONFIG."
fi
echo "Done."

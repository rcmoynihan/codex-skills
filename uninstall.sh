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
MANIFEST="$AGENTS_DST/.code-goblin-pro-agents"
removed=0
if [ -d "$AGENTS_DST" ]; then
  for f in "$AGENTS_DST"/*.toml; do
    [ -L "$f" ] || continue
    case "$(readlink "$f")" in
      "$AGENTS_SRC"/*) rm -f "$f"; removed=$((removed + 1)) ;;
    esac
  done
  if [ -f "$MANIFEST" ]; then
    while IFS= read -r name; do
      [ -n "$name" ] && [ -f "$AGENTS_DST/$name" ] || continue
      rm -f "$AGENTS_DST/$name"
      removed=$((removed + 1))
    done < "$MANIFEST"
    rm -f "$MANIFEST"
  fi
fi
echo "Removed $removed agent file(s)."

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

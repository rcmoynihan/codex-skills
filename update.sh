#!/usr/bin/env bash
# Refresh the local Codex installation from this checkout.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CODEX_BIN="${CODEX_BIN:-codex}"

usage() {
  cat <<'USAGE'
Usage: ./update.sh [--agents-only | --plugin-only]

Refresh the local Codex install from this checkout.

Options:
  --agents-only   Sync ~/.codex/agents copies only.
  --plugin-only   Refresh the Codex plugin cache only.
  -h, --help      Show this help.
USAGE
}

sync_agents=1
sync_plugin=1
mode=""

while [ "$#" -gt 0 ]; do
  case "$1" in
    --agents-only)
      if [ -n "$mode" ]; then
        echo "Choose either --agents-only or --plugin-only." >&2
        exit 2
      fi
      mode="agents"
      sync_plugin=0
      ;;
    --plugin-only)
      if [ -n "$mode" ]; then
        echo "Choose either --agents-only or --plugin-only." >&2
        exit 2
      fi
      mode="plugin"
      sync_agents=0
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
  shift
done

if [ "$sync_agents" -eq 1 ]; then
  "$REPO_DIR/install.sh"
fi

if [ "$sync_plugin" -eq 0 ]; then
  exit 0
fi

if ! command -v "$CODEX_BIN" >/dev/null 2>&1; then
  echo "Codex CLI not found: $CODEX_BIN" >&2
  exit 1
fi

read -r PLUGIN_NAME MARKETPLACE_NAME < <(
  python3 - "$REPO_DIR" <<'PY'
import json
import sys
from pathlib import Path

repo = Path(sys.argv[1])
plugin = json.loads((repo / ".codex-plugin" / "plugin.json").read_text(encoding="utf-8"))
marketplace = json.loads((repo / ".agents" / "plugins" / "marketplace.json").read_text(encoding="utf-8"))
print(plugin["name"], marketplace["name"])
PY
)

marketplace_status="$(
  "$CODEX_BIN" plugin marketplace list --json | python3 -c '
import json
import os
import sys

name = sys.argv[1]
repo = os.path.realpath(sys.argv[2])
payload = json.load(sys.stdin)

for marketplace in payload.get("marketplaces", []):
    if marketplace.get("name") != name:
        continue
    root = marketplace.get("root")
    if isinstance(root, str) and os.path.realpath(root) == repo:
        print("match")
    else:
        print("conflict")
    sys.exit(0)

print("missing")
' "$MARKETPLACE_NAME" "$REPO_DIR"
)"

case "$marketplace_status" in
  match)
    ;;
  missing)
    "$CODEX_BIN" plugin marketplace add "$REPO_DIR"
    ;;
  conflict)
    echo "Marketplace '$MARKETPLACE_NAME' is configured for a different root." >&2
    echo "Run '$CODEX_BIN plugin marketplace list' and remove the conflicting marketplace first." >&2
    exit 1
    ;;
  *)
    echo "Unexpected marketplace status: $marketplace_status" >&2
    exit 1
    ;;
esac

PLUGIN_VERSION="$(
  python3 - "$REPO_DIR" <<'PY'
import json
import re
import sys
from datetime import datetime, timezone
from pathlib import Path

repo = Path(sys.argv[1])
manifest_path = repo / ".codex-plugin" / "plugin.json"
manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
base_version = str(manifest["version"]).split("+", 1)[0]
cachebuster = datetime.now(timezone.utc).strftime("%Y%m%d%H%M%S")
version = f"{base_version}+codex.{cachebuster}"
if not re.fullmatch(r"[A-Za-z0-9.+_-]+", version):
    raise SystemExit(f"Unsupported plugin version: {version}")
manifest["version"] = version
manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
print(version)
PY
)"

echo "Plugin version: $PLUGIN_VERSION"
"$CODEX_BIN" plugin add "$PLUGIN_NAME@$MARKETPLACE_NAME"

echo
echo "Open a new Codex thread to load the refreshed plugin."

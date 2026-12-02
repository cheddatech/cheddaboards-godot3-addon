#!/bin/sh
# Cloud saves smoke test for the Godot 3 SDK.
#   GODOT=/path/to/godot3 smoke/run-cloud.sh
# Offline checks always run. For the live checks also set CB_GAME_ID and
# CB_SESSION (a session token for a linked account in a game with cloud saves).
set -e
if [ -z "$GODOT" ] || [ ! -x "$GODOT" ]; then
  echo "Godot 3 binary not found; set GODOT=/path/to/godot3"
  exit 2
fi
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -r "$WORK"' EXIT
mkdir -p "$WORK/addons/cheddaboards"
cp "$ROOT/addons/cheddaboards/CheddaBoards.gd" "$WORK/addons/cheddaboards/"
cp "$ROOT/smoke/CloudSmoke.gd" "$WORK/"
printf 'config_version=4\n\n[application]\n\nconfig/name="cb-smoke"\n' > "$WORK/project.godot"
"$GODOT" --no-window --path "$WORK" -s CloudSmoke.gd

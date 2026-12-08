#!/usr/bin/env bash
# launch.sh - play the game: stop Qwen4 (GPU), start the NPC model, run Godot, stop the NPC model on exit.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
echo "stopping Qwen4 servers to free the GPU..."; systemctl --user stop 'strata-qwen4-*' 2>/dev/null || true
"$ROOT/tools/npc-serve" start || { echo "NPC model failed to start; aborting" >&2; exit 1; }
trap '"$ROOT/tools/npc-serve" stop' EXIT
godot --path "$ROOT" "$@"

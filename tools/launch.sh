#!/usr/bin/env bash
# launch.sh - play the game: stop Qwen4 (GPU), start the NPC model, run Godot, stop the NPC model on exit.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# Crew: tell the dispatcher Tomato's agent is off duty, and remember which Qwen4 unit to bring back.
if [ -x "$ROOT/tools/crew" ]; then
  unit=$(systemctl --user list-units --state=active --no-legend --plain 'strata-qwen4*' 2>/dev/null | awk 'NR==1{print $1}')
  crew_state="${CREW_STATE_HOME:-$HOME/.local/state/crew}"
  [ -n "$unit" ] && mkdir -p "$crew_state" && echo "$unit" > "$crew_state/tomato-unit"
  "$ROOT/tools/crew" pause tomato >/dev/null 2>&1 || true
fi
echo "stopping Qwen4 servers to free the GPU..."; systemctl --user stop 'strata-qwen4*' 2>/dev/null || true
_cleaned=0
on_exit() {
  [ "$_cleaned" = 1 ] && return; _cleaned=1
  "$ROOT/tools/npc-serve" stop
  # Crew: back on duty; restarts the Qwen4 unit only if a crew run is in progress.
  [ -x "$ROOT/tools/crew" ] && "$ROOT/tools/crew" resume tomato >/dev/null 2>&1 || true
}
"$ROOT/tools/npc-serve" start || { echo "NPC model failed to start; aborting" >&2; on_exit; exit 1; }
trap on_exit EXIT
# Closing the terminal (HUP) or Ctrl-C/kill must still clean up: the EXIT trap alone was skipped
# on 2026-12-16 (Tomato left paused, NPC server left holding VRAM).
trap 'on_exit; exit 129' HUP
trap 'on_exit; exit 130' INT
trap 'on_exit; exit 143' TERM
# Rescan the project so new class_name scripts and assets merged by the crew are registered
# (a plain run does not rebuild the class cache). A few seconds.
godot --headless --path "$ROOT" --import >/dev/null 2>&1 || true
godot --path "$ROOT" "$@"

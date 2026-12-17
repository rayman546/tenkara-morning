# Playtest notes: F1 in-game bug notes (2026-12-16)

Status: **Topher 2026-12-16** asked to bring in the r/ClaudeAI "put a chat window inside the game" workflow
(u/wipos): press a key while playing, screenshot + short note, the agent picks it up. Spec by Claude.

## Why

Today Topher describes bugs in words after the session ("the shimmer… a tick every couple seconds"), and I
have to guess the spot. A note pinned to the exact frame, area, position and clock removes the guessing and
lets a crew job reproduce it with gshot.

## How it fits our flow (differs from the post)

- The post's agent side auto-fixes each note with `claude -p`. **Ours does not**: the Qwen4 crew does the
  work (Topher 2026-12-16). Notes are **triaged by the orchestrator into crew jobs**, batched after a
  playtest (the post's own comment: batch to save tokens).
- Notes live **outside the repo**: `~/Games/vibes/tenkara-reference/playtest-notes/` (never committed),
  overridable with env `TENKARA_NOTES_DIR`, so they work from any worktree (main or `_integration`).
- Dictation: Superwhisper types into the note box, so voice notes come free.

## In game (dev only)

- **F1** (new input action `dev_note`, unbound elsewhere): capture the current frame **before** any UI
  opens (`get_viewport().get_texture().get_image()` on the frame F1 was pressed), pause the game tree, open a
  small panel: thumbnail + one multi-line text box + Send / Cancel.
- **Mark the spot (v1):** click on the thumbnail to drop up to 3 numbered pins; their image coordinates are
  saved and drawn as red rings on a second copy of the screenshot (`<id>-marked.png`).
- **Send** (Ctrl+Enter or button) saves, closes, unpauses; **Esc** cancels. While open, no game input fires.
- A tiny "Note saved" toast. The counter of unsent notes shows in the pause menu ("Playtest notes: 3").
- **Dev only:** active only when `OS.is_debug_build()` (editor and `tools/launch.sh`); never in an export.

## Saved per note: `<YYYY-MM-DD_HHMMSS>.png`, `-marked.png` if pins, `.json`

`note`, `pins` ([[x,y],…] image px), `area_id`, `scene`, player `position` + facing, camera position/yaw,
`clock` {day, hour, season, paused}, `fishing` {state, tension, fly, rod, lane}, `fight` {fish_id, tier,
stamina, line_out} when fighting, `fps`, `git_commit` (read `.git/HEAD` → ref → hash) + `worktree` path,
the last 30 lines of the Godot log (`user://logs/godot.log`), and `status: "new"`.

## Orchestrator side: `tools/playtest-notes`

- `tools/playtest-notes list` → unprocessed notes (time, area, first line of the note).
- `tools/playtest-notes show <id>` → JSON pretty-print + image paths.
- `tools/playtest-notes mark <id> <status> [job-id]` → `triaged` / `queued <job>` / `wontfix` / `dup <id>`.
- `tools/playtest-notes scenario <id>` → writes a gshot scenario that loads the note's scene, teleports the
  player, sets the clock and camera, so a crew job can reproduce the frame.
After a playtest Topher says "notes are in"; the orchestrator reads every note and screenshot, groups them,
writes crew jobs that cite the note ids and their repro scenarios, marks them, and reports.

## Tests (crew)

Capture happens before the panel exists (panel not in the image); files + JSON schema written to a temp
`TENKARA_NOTES_DIR`; pins drawn on the marked copy only; input actions blocked while open; Esc writes nothing;
feature inert when `is_debug_build()` is false (test seam); `tools/playtest-notes` list/mark/scenario on
fixture notes (Python unittest).

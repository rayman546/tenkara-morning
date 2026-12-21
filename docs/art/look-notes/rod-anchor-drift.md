# Rod anchor drift (back view) — diagnosis, 2026-12-20

Topher (playtest 2026-12-20, stream2, DRIFTING, angler from behind): "the rod is jumping
horizontally between the center of the player and his hand." Reproduced and diagnosed; no
game code changed in this job.

## Cause

The drawn rod's butt is placed at `_angler.hand_position()` every frame
(`game/scripts/area_base.gd:2646`), and the rod polyline is built from that hand via
`_rod_spring.bend_points(hand, ...)` at `game/scripts/area_base.gd:2764-2765`.
`CharacterSprite.hand_position()` (`game/scripts/character_sprite.gd:120-131`) reads
`manifest.hand_r[anim][view][frame_index]` and negates x when the sprite is flipped.

Fallback question: every anim/view has a complete `hand_r` row, so **no frame falls back**;
the fallback is the dormant hip-height guess `[0.2, 0.95]` at
`game/scripts/character_sprite.gd:126`.

During DRIFTING the body is locked on the **idle** loop: `_on_fishing_state_changed`
(`game/scripts/area_base.gd:1128-1160`) has no DRIFTING branch, and `Angler._physics_process`
(`game/scripts/angler.gd:355-359`) calls `play("idle")` every physics frame while standing,
so the cast pose never survives; the 4-frame idle loop at 4 fps cycles the socket row once
per second.

The idle back sockets contain a frame-3 outlier (manifest and source JSON agree):
`idle.back34` x = [-0.22, -0.22, -0.22, **+0.03**], y = [0.90, 0.86, 0.88, **1.04**];
`idle.back` x = [0.11, 0.11, 0.12, **+0.27**]. Frame 3 jumps +0.25 m across the body centre
(and 0.16 m up); back jumps +0.15 m. front/front34/side rows are consistent. So in back34
the butt jumps once per second between the hand side and the body centre — the report.

Where the data comes from: `game/assets/characters/angler/manifest.json` is a char-build
artifact — `tools/char-build all art/characters/angler_v2/build.json` (out
`game/assets/characters/angler`, hand_r source `art/characters/angler_v2/hand_r.json`). The
outliers live in `art/characters/angler_v2/hand_r.json` (idle back34 f3 `[0.0321, 1.0375]`,
idle back f3 `[0.2713, 0.8123]`) and were written by the skin-blob detection in
`tools/char_build/build.py` `cmd_hands` (`build.py:464-527`): it picks skin-coloured blobs
per built frame (dropping the topmost head-column blob as "face") and moves the socket onto
the nearest blob when it is farther than `max_gap` (6 px). On idle frame 3 it latched onto
the wrong blob, so the socket was written at body centre. The sprite hand does not move
between idle frames — both `idle_back34_0.png` and `idle_back34_3.png` show the right hand
at the body's left side, same height (opened and compared) — a detection bug, not an art bug.

## What the frames show

`tests/scenarios/rod_anchor_drift.json`: stream2, cast west-of-north so the fly drifts
through the back sectors; 6 shots 0.15 s apart plus a per-shot eval dict (state/anim/view/
frame/flip + hand and rod-tip world positions). Screen projection was dropped: `unproject_position` on the scene camera put the angler's
feet below the viewport — probe artifact, not used. Run
`GSHOT_FAST=0 tools/gshot` into `../tenkara-reference/review/2026-12-20-rod-anchor/`; all
six frames opened; evals frames 2, 3, 3, 0, 1, 1, all `state DRIFTING`, `anim idle`,
`view back34`, `flip_h false`. Hand world x: 2.2802 / 2.5321 / 2.5321 / 2.2815 / 2.2792 /
2.2792 around the angler at x 2.5. Frames 02/03 (frame 3): rod butt at the torso centre,
rod more upright. Frames 01/04/05/06 (frames 0-2): butt at the left edge of the torso, rod
leaning left. The butt hops ~0.25 m (~34 px at 1280 wide) once per second — Topher's frame.

## Affected

back34 (both mirror signs) and back views — any behind/behind-side view, matching Topher's
frame. Front views are clean.

## Proposed fix

Data first: correct the idle frame-3 values in `art/characters/angler_v2/hand_r.json` for
back34/back to neighbouring-frame values (e.g. back34 f3 → [-0.22, 0.88], back f3 →
[0.11, 0.87]), and/or tighten the blob detection in `tools/char_build/build.py:464-527`
(face cut / `min_blob_px` / `max_gap`); then re-run `tools/char-build all
art/characters/angler_v2/build.json` to regenerate `game/assets/characters/angler/`.
Optional separate ticket: a DRIFTING branch at `area_base.gd:1128`.
# Idle chair fix — review frames (2026-12-19)

Scenario: `tests/scenarios/idle_chair_fix.json`, `GSHOT_FAST=1 tools/gshot ... .crew-scratch/idle-chair/` (exit 0, no WARN/TIMEOUT).
All three frames opened. Only what the pixels show; geometry claims from the design doc are NOT re-verified here.

## 01_playtest_angle (hour 7.12, angler at -4.07, 0.3, -11.21)

- HUD reads 07:07, "Idle — Sakasa Kebari", "E sit & idle fish" prompt visible; sunrise light comes from the RIGHT (brighter sky and lit grass on the right), with the angler's and chair's shadows falling to the LEFT.
- Angler sprite centre-frame, wooden camp chair immediately to the angler's right (screen-right of the sprite), on the grass bank between the angler and the water.
- Chair (slightly angled relative to the camera): the pale seat cushion and the front legs / X-brace face the camera, with the slatted backrest visible behind the seat against the hill backdrop.
- So the chair faces roughly toward the camera / foreground pond water, backrest toward the north hill — consistent with "backrest toward the hill, seat toward the water".
- Chair legs meet the ground; no visible floating, no mesh clipping through the grass or the angler sprite, no shadow artifacts on the chair itself.

## 02_midday_front (hour 12.0, angler at -3.0, 0.3, -11.8)

- HUD reads 12:00, flat noon light, short shadows.
- Angler dead-centre; the wooden bridge is at screen-right over the water.
- The camp chair is NOT separately visible in this frame — at this position the angler sprite (standing between camera and chair) hides it. Nothing of the chair peeks out from behind the sprite. UNVERIFIED for chair orientation in this frame; frames 01 and 03 carry the orientation evidence.

## 03_midday_side (hour 12.0, angler at -1.8, 0.3, -11.5)

- HUD reads 12:00; angler centre, bridge and water channel screen-right, hill backdrop left/background.
- Chair is fully visible, screen-LEFT of the angler, front/3-quarter to the camera (essentially the same orientation as frame 01).
- The pale seat cushion is visible toward the viewer with the slatted backrest behind it (hill/background side) — the chair faces roughly toward the camera / foreground pond water, backrest toward the hill.
- Legs on the ground; no floating, no clipping into the terrain or props; no stray shadow on the chair.

## Notes / open questions

- The two frames where the chair is visible (01, 03) agree: the chair faces roughly toward the camera / foreground water with the backrest toward the hill. No clipping, floating or shadow defects seen on the chair in those frames. Frame 02 occludes the chair with the angler sprite.
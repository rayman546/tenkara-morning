# Polish `polish-1219` frame verification (2026-12-19)

Captured with temporary gshot scenarios in `.crew-scratch/polish-1219/` (1600×900, `GSHOT_FAST=1`),
every frame opened with the image tool. Zoom crops are 3× NEAREST upscales of the same PNG.
Note: at the default stream2 camera (offset_z 11) Old Wren at z=6.5 falls below the frame, so frame
02 was re-shot with the angler moved to `Vector3(6.5, 0.25, 7.5)` (snapped to y 0.817) so Wren stands
beside, not behind, the angler; `Stream2/Npc_old_ranger.global_position` evaluates to exactly
`(2.5, 0.25, 6.5)`.

## 01 — `01_house_radio_left.png` / `01_radio_zoom.png` (player_house, hour 9.0)

- Full frame: angler stands mid-room at `(3.0, 0.36, -2.9)`, fly-tying desk against the east wall on
  the right, HUD 09:00, warm interior light.
- 3× zoom (`01_radio_zoom.png`): the `ph_radio_b` box on the right of the desk shows a **front face
  aimed toward screen-left (−X, toward the room)** carrying a perforated dot-textured speaker grille
  and a small lighter square element (dial); the box's darker right side and plain wood top are also
  visible. It rests flat on the desk surface behind the feather/tying board — no overhang of the desk
  edge, no visible clipping into the feathers or the small pinned board in front of it. Left-facing
  orientation confirmed from these pixels. (An earlier capture at a different angler spot showed thin
  antennas; they are not clearly resolved in this recapture, so nothing is claimed about them here.)

## 02 — `02_stream2_wren_0900.png` (stream2, hour 9.0, clear)

- Angler at centre; Old Wren stands ~4 m to his left, **fully visible and unobscured** (no figure in
  front of him). Zoom (`02_wren_zoom.png`): Wren's complete silhouette — flat brown cap, blue shirt,
  dark trousers, boots — is seen head-to-boots against **dry sand**, with his cast shadow on the sand
  and his feet planted on it; the blue water with white glitter dashes lies entirely *behind* him,
  above the sand/water boundary. **Dry-standing confirmed from pixels, no defect.**

## 03 — `03_stream2_night_0000.png` (stream2, hour 0.0, clear)

- Scene reads as true midnight: cliffs and trees near-black, sand dim blue-grey. The water band is
  dark blue-green with only **faint sparse pale specks** (moonlit shimmer) — no full-brightness cyan
  reflection and no bright sun-glitter band. Compare 09:00 (frame 02) where the same band is bright
  blue with dense white dashes. **Night dimming works.**

## 04 — `04_stream2_dawn_0530.png` (stream2, hour 5.5, clear)

- Dawn: medium-blue water band with **dense white glitter dashes across the whole surface**, the
  shimmer is fully intact (not dimmed like midnight, not washed out like midday). Sand and bank
  warmly lit. **Dawn shimmer preserved.**

## 05 — `05_stream2_clear_1200.png` vs `05_stream2_rain_1200.png` (stream2, hour 12.0)

- Clear baseline: bright blue water, crisp white glitter, sun HUD icon, no particles.
- Rain: scene correctly darkened/tinted (rain cloud icon in HUD, overcast lighting), but the 3× zoom
  (`05_rain_zoom.png`) shows the streaks are **perfectly vertical white bars — the slanted-rain fix is
  NOT WORKING in the rendered frames** even though `weather_fx.gd` sets
  `m.particle_flag_align_y = true` (line 306) with `direction = (0.35, -1, 0)`. Likely the particle
  billboard mode overrides align-y. **Remaining defect; needs a real fix, not just a re-capture.**

## `tools/weather-frame-check.py` exact output

Run on `.crew-scratch/polish-1219/wfc/` (copies: `05_stream2_clear_1200.png`→`stream2_clear.png`,
`05_stream2_rain_1200.png`→`stream2_rain.png`, plus `stream2_overcast/snow/fog.png` from the same run):

```
/home/tomato/Games/vibes/tm-crew/tomato/tools/weather-frame-check.py:28: DeprecationWarning: Image.Image.getdata is deprecated and will be removed in Pillow 14 (2027-10-15). Use get_flattened_data instead.
  return sum(1 for v in diff.getdata() if v > 12) / (im.size[0] * im.size[1])
ok   tint overcast: mean 60.7 vs clear 75.8 (-19.8%, need <= -6%)
ok   tint rain: mean 56.7 vs clear 75.8 (-25.1%, need <= -6%)
ok   tint snow: mean 59.6 vs clear 75.8 (-21.4%, need <= -6%)
ok   tint fog: mean 70.0 vs clear 75.8 (-7.6%, need <= -6%)
FAIL particles rain: upper-band speck fraction 2.56% (overcast 1.27%, need overcast + 0.08pp .. 2.4pp; more means slabs/bubbles, not rain)
ok   particles snow: upper-band speck fraction 2.27% (overcast 1.27%, need overcast + 0.08pp .. 2.4pp; more means slabs/bubbles, not rain)
```

Exit code 1: the **rain speck line fails** (2.56% vs 2.4pp cap), consistent with the un-tilted,
high-contrast vertical bars seen in the zoom.

## Verdict

- **TESTED (frames opened):** radio front-left orientation and flat seating (01), Old Wren dry and
  unobscured on the bank (02), night water dimmed with faint shimmer (03), dawn glitter intact (04),
  rain tint/particles present (05).
- **Remaining defects (from pixels + check output):**
  1. The slanted-rain fix is NOT WORKING: streaks render as vertical bars, not slanted —
     `particle_flag_align_y` has no visible effect (probably billboard-mode interaction).
  2. `weather-frame-check.py` exits 1 on the rain speck-density line (2.56% > 2.4pp), same root cause.
- gshot printed Godot exit-time RID/paged-allocator `ERROR` lines after the last `SHOT` (leaked at
  process exit); no `WARN`/`TIMEOUT` lines were printed.
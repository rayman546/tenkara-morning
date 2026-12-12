# Stream2 terrain materials (job terrain-mats, round of 2026 look work)

Scenario: `tests/scenarios/look_stream2_mats.json` (stream2, natural bites off,
idle shot then `move_up` 0.8 s for the near shot). Final renders in
`shots/m9/mats3/` (earlier rounds `mats1`, `mats2` kept alongside).

## Frames (opened, one line each)

- **mats_idle.png** (spawn view, DOF-blurred): pale cream gravel spit fills the
  foreground under the angler — it reads as a bright pale bar, its fine grain
  not resolvable at this distance (the texels are sub-pixel by design at
  `gravel_cell_scale_m` 0.06). The dark band across the middle is the water
  box with its sun glitter (water shader, not mine); a green-tinted blurred
  mass behind is the grass slope. No holes or seams.
- **mats_near.png** (moved up to the wall): the cliff reads as large broken
  stone planes (0.45 m cells) with a 1-texel crack network and per-cell tone
  steps — lit tan faces, cooler dark faces under the overhangs and notch; not
  a flat beige wall, and not small cobbles. Above the wall the grass band is
  green (spring bank tint), not sepia. The gravel spit at the bottom is pale
  and fine. No holes, seams or spikes (displacement forced off).

## What was tuned (only `<kind>_*` keys were touched; `rock_*` untouched)

Starting numbers from the job brief, then two rounds of looking:

- Round 1 (`mats1`): cliff was a flat bright beige wall (base 0.42 with the
  shared `rock_albedo_scale` 2.3 blew the lit faces out); gravel too hot.
- Round 2 (`mats2`): darker base, more dark-face contrast — better on the
  overhangs, still too uniform on the flat left face.
- Round 3 (`mats3`, final): per-cell hash nudge added so flat faces get tone
  steps; lit tone reduced.

Final numbers in `data/look.json`:

| key | value |
|---|---|
| cliff_base_color | [0.29, 0.27, 0.235] (brief: [0.42, 0.40, 0.36]) |
| cliff_cell_scale_m | 0.45 (as brief) |
| cliff_moss_amount | 0.5 (as brief) |
| cliff_dark_tone | 0.3 (new; rock 0.5) |
| cliff_light_tone | 1.35 (new; rock 1.5) |
| cliff_cell_nudge | 0.35 (new; rock 0.05) |
| cliff_band_lit | 0.38 (new; rock 0.45) |
| cliff_albedo_scale | 1.8 (new; rock 2.3) |
| gravel_base_color | [0.62, 0.58, 0.50] (as brief) |
| gravel_cell_scale_m | 0.06 (as brief) |
| gravel_moss_amount | 0.0 (as brief) |
| gravel_crack_amount | 0.3 (as brief) |
| gravel_albedo_scale | 1.2 (new; rock 2.3) |
| bed_base_color | [0.30, 0.31, 0.27] (as brief) |
| bed_cell_scale_m | 0.12 (as brief) |
| bed_wet_amount | 0.9 (as brief) |
| bed_moss_amount | 0.5 (as brief) |

`look_stats` on the final frames: mats_near std 57.5 / bright 1.4% / dark
32.4%; mats_idle std 62.0 / bright 5.7% / dark 28.1% (both "ok").

## Still wrong, not mine

- **Water**: the stream band is a very dense field of white sun-glitter
  speckle (water shader `water_glitter_*`), reads as noise at this sun angle.
- **Blur**: the idle frame's DOF is extremely heavy (background is an almost
  abstract smear); the look-target says that is intentional, but the grass
  slope cannot be judged from it.
- **Cliff left face** is still the flattest part of the wall (uniform sun
  response); true layering there would need a height-banded tone term in
  rock.gdshader, which is outside this job.
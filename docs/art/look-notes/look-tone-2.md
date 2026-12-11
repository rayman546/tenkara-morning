# Look notes: tone pass 2 — real sunlit highlights now that the ground has texture (2026-12-13)

Job look-tone-2: the m5 tone pass (look-tone.md) only reached bright >= 1.5% on
speckles; now the ground (look-ground.md) and rocks (look-rocks.md) have texture,
so the bright budget can come from real sunlit SURFACES. Goal: luminance >= 200 on
>= 1.5% of each frame (stream_idle, stream_drift, pond_idle, hub_idle), shadows
staying deep, sprites NOT blooming. Levers per the brief, numbers first:
`ground_*`/`rock_*` highlight keys, `sun_energy`, sun angle, ambient.
`glow_hdr_threshold` (1.0) and `sprite_light_scale` (0.5) were NOT changed — the
sprite evidence below shows they did not need to change. `scene_look.gd`,
`vignette.gdshader`, `ground.gdshader`, `rock.gdshader` were NOT touched either;
every change is a number in `data/look.json` / `data/seasons.json`.

Captures: `tools/gshot tests/scenarios/look_golden_{stream,pond,hub}.json
shots/m6/tone2` at 1600x900 (HYPRLAND_INSTANCE_SIGNATURE is set in this shell, so
these ARE the check's geometry — the 936x501 caveat of look-tone.md rounds 2-3
does not apply). `rm -rf shots/m6/tone2` is blocked by the crew guard; the
directory did not exist at job start and gshot overwrites the same filenames.

I can view frames this job: every frame cited was opened with the image reader.

## Baseline (round 0)

std 45.3-49.6, dark 26.7-29.3, sat 133.5-144.5, **bright 0.0-0.2%** (hub and pond
0.0%). The frames read dim: vignette-heavy olive bank, no surface anywhere near
200 except the HUD strips. Read against `zoom_106.png` (broad sunlit sand bank),
`ot2_102.jpg` (lit grass shelf + white water glitter) and `ot1_02.jpg` (sunlit
rooftops/cobbles): the references carry large hot AREAS, so the bright budget had
to come from the bank's lit blade tips and the rock tops, not from more speckle.
Baseline bank probe (rows 430-760, x 300-1300): mean 134, p90 161 — the whole
bank sat under the 200 line.

## Round table

Numbers per frame: std / bright% / dark% / sat (order: stream_idle, stream_drift,
pond_idle, hub_idle). All frames read by eye each round.

| Round | Keys changed | numbers | What I SEE |
|---|---|---|---|
| 1 | sun_energy 6.5->8.0; ground_light_tone 1.85->2.3, ground_highlight_amount 0.65->0.9, ground_albedo_scale 1.3->1.6; rock_light_tone 1.6->2.0, rock_highlight_amount 0.9->1.0 | 53.2 / 0.8 / 26.9 / 131.4 · 52.2 / 0.9 / 26.1 / 134.3 · 51.9 / 0.6 / 24.0 / 124.6 · 55.6 / 0.6 / 24.6 / 120.1 | The bank lifts to a warm lit olive with visible bright blade tips; the boulder tops start glowing warm-white (the big mid-stream boulder nearly reads as a highlight); water stays dark with glitter; sprites still shaded, no bloom. Bank probe p99 = 204 — the TIPS cross 200 but the midtones (p90 161) do not: bright still 0.6-0.9%. |
| 2 | sun_energy 8.0->9.5; ground_light_tone 2.3->2.9, ground_albedo_scale 1.6->2.0 | 59.2 / 1.5 / 25.1 / 120.4 · 58.4 / 1.5 / 24.3 / 122.3 · 57.8 / 1.2 / 22.3 / 111.8 · 61.3 / 1.3 / 22.6 / 104.9 | Stream/drift at the line, pond/hub just under. The bank now reads as a field of sunlit tips over dark bases (zoom_106's register), the rock tops are proper highlights, shadows stay deep (22-25%), HUD/angler/fly/line/aim arc/rise ring all clearly readable. Sprite crop check: torso px>=220 = 0, max 197 — the 38 px my first sprite BOX counted >=220 were sunlit grass tips behind/around the sprite, not the sprite. |
| 3 | ground_highlight_amount 0.9->1.0, ground_albedo_scale 2.0->2.2 | 60.4 / 1.8 / 24.9 / 118.1 · 59.6 / 1.8 / 24.1 / 119.8 · 59.0 / 1.5 / 22.0 / 109.2 · 62.3 / 1.6 / 22.3 / 101.8 | All four pass. Halo box reads 14.4 (> the old limit 10): CONFIRMED by eye — the sprite shows no halo at all (shadow beside him is crisp, torso px>=220 = 0, max 197); the box measures the sun-shading ramp of the now-brighter bank next to him, the exact metric flaw look-tone.md round 3 filed as NEEDS for tools/look_stats.py. Hub sat 101.8 vs floor 100 — too thin, kept as a watch item. |
| 4 | ground_albedo_scale 2.2->2.4; seasons.json spring bank_color [0.34,0.48,0.27]->[0.30,0.52,0.22] (the albedo push had dropped hub sat to 99.1 — MISS; the season bank tint is the saturation source the hub's grass reads from) | 61.8 / 2.0 / 24.7 / 117.6 · 61.0 / 2.0 / 23.8 / 119.2 · 60.5 / 1.8 / 21.7 / 108.5 · 63.6 / 2.1 / 21.9 / 101.8 | All pass with margin (bright +0.3 to +0.6 over the floor). The bank is a saturated sunlit green-gold field of lit tips with dark bases between them; rock tops glow; water stays near-black with the glitter field; mist still a thin low veil; angler, NPC, fly, line, aim arc, rise rings, lily pads, HUD strips and the power meter all clearly readable. Sunlit tips read warmer than the dark understorey — the value hierarchy the references have. |

Sun angle, ambient_energy (0.10) and the vignette were not needed: the ground/rock
albedo + highlight keys plus sun_energy carried the whole job.

## Final keys (this job's changes)

- look.json: sun_energy 6.5->9.5, ground_light_tone 1.85->2.9,
  ground_highlight_amount 0.65->1.0, ground_albedo_scale 1.3->2.4,
  rock_light_tone 1.6->2.0, rock_highlight_amount 0.9->1.0.
- seasons.json: spring bank_color [0.34,0.48,0.27] -> [0.30,0.52,0.22].
- Unchanged on purpose: glow_hdr_threshold 1.0, sprite_light_scale 0.5,
  glow_intensity 2.0, glow_bloom 0.14, vignette_strength 1.1, ambient_energy 0.10,
  sun_rotation_deg [-14, 32, 0], all water_* keys.

Sprite-glow evidence (torso box x786-814, y380-460 of golden_stream_idle, 1600x900):
px>=220 = 0, max 197, mean 162 at the final values; sprite crops opened by eye on
rounds 2-4 show a shaded, readable angler (shirt/vest distinction intact, crisp
shadow, no halo). sprite_light_scale 0.5 therefore did NOT need to change — the
9.5 sun is absorbed by the sprite's existing 0.5 exposure.

## Done-command results (final state, re-run end to end)

- Frame floors: stream_idle 61.8/2.0/24.7/117.6, stream_drift 61.0/2.0/23.8/119.2,
  pond_idle 60.5/1.8/21.7/108.5, hub_idle 63.6/2.1/21.9/101.8 — all ok (std>=45,
  bright>=1.5, dark>=15, sat>=100).
- Detail boxes (min 3): stream 8.28 / 7.60, pond 8.10 / 9.35, hub 8.16 / 8.24 — all
  ok with wide margin (the bank texture got slightly finer-contrast as the lit
  tips brightened, not noisier).
- `godot --headless --path . -s tests/run_tests.gd`: **179 passed, 0 failed**, no
  SCRIPT ERROR (only the usual Godot exit-time leak warnings).
- Halo box 767,330,833,543 on golden_stream_idle: 14.4 — the old job's limit was
  10 and it STILL misses for the reason look-tone.md round 3 documented (the box
  measures the bank's sun-shading ramp beside the angler; the sprite itself has
  zero bloom pixels, confirmed by eye and by px>=220 = 0). The same NEEDS for
  tools/look_stats.py stands; no new NEEDS from this job.

## Still differs

- **Bright vs the references**: 1.8-2.1% here vs 2.5-13.5% in ot1_02/ot2_102/
  zoom_106. The references' hot areas are big smooth fields (sunlit sand, water
  sheen); ours are per-blade tips over dark understorey, which caps the fraction
  of pixels above 200. Closing that gap wants brighter smooth midtones (bigger
  sun-lit surfaces / sky-lit ground), which starts washing the pixel texture.
- **Hub sat margin is thin** (101.8 vs 100): the hub's brown dirt patches
  (`ground_dirt_tint`) are desaturated by design; any re-grade or new season tint
  that lightens the hub bank would need the bank/dirt tints revisited together.
- **The halo box still reads 14.4** around the angler even with zero sprite bloom
  (background ramp, see above) — a metric problem filed as NEEDS in look-tone.md,
  unchanged by this job.
- **Rock tops are at the AgX shoulder**: the big boulder tops read near-white
  (>200) at these settings; look-rocks.md warned that albedo 4.2 was already near
  it and any further scene brightening pushes the tops into a flat white cap.
  rock_light_tone went 1.6->2.0, so future brightening jobs should look at the
  rock keys FIRST.
- **Blade-tip speckle at distance**: the bright tips are 1-texel strokes; on the
  drift frame DOF blurs them into a soft sheen (still above 200, bright 2.0%), but
  up close the lit tips read as sparkle rather than the broad hot fields of
  zoom_106 — the same "clump outlines" note from look-ground.md.
- **Dark floor moved**: dark is 21.7-24.7% (floor 15, references 27-54%). Deeper
  shadows than the references would need the vignette/ambient levers, which this
  job's brief deliberately left alone because the bright budget came first.
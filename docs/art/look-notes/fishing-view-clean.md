# Fishing view clean: no fade band, no foreground blur, no leftover rain

Job `fishing-view-clean`. Three faults in the overhead fishing view on Heron Reach
(`reed_marsh`, angler on the pier at (-5, 0)), seen with `tools/two-view`:

1. a see-through dithered band crossed the pier between camera and angler — the
   occlusion bubble's dithered cutout (`occlusion_cutout.gdshader`), which punches
   a hole in any wrapped geometry closer than the angler; from the overhead camera
   the pier/bridge deck between camera and angler is exactly that geometry. The
   near-camera fade is NOT the cause here (non-town areas keep
   `near_cam_fade_dist` at 0). Fix: `AreaBase._update_occlusion_view_fade()` grows
   the bubble's `depth_margin_m` with `view_blend()` (0 -> tuned value, 1 -> 1e6 m
   = nothing can be punched); the walk view keeps today's bubble exactly.
2. at 35/45 deg the foreground (part of the pier, the aim marker) was blurred by
   the NEAR depth-of-field pass. Fix: `update_dof_focus`/`_apply_dof_band` scale
   the near edge toward 0 as `view_blend()` goes to 1 (floor still applies); the
   walk view band is unchanged.
3. `tools/two-view` with `--weather clear` still showed falling rain in some
   frames because the rain/snow emitters were already running and in-flight
   particles outlive the settle wait (rain 1.4 s, snow 5 s). Fix: the tool now
   evals `emitting=false`, `amount_ratio=0` and `restart()` on both WeatherFx
   particle systems after the blend has landed, before any view is shot.

Tests: `tests/test_two_view_camera.gd` gains `test_fishing_view_fades_occlusion_bubble`
(walk margin == tuning, fishing margin grown) and `test_fishing_view_disables_near_dof_blur`
(walk near band alive, fishing near edge at the floor). 10/0 passed;
`test_look_dof_idle.gd` 4/0; `test_stream2_camera.gd` 1/0.

## Frames (all opened, one line each)

Run: `tools/two-view reed_marsh -5 0 shots/fishing-view-clean/<spot>_<pitch> --pitch N`
(pier) and `-5 5.5` (bank), clear weather, hour 8.

### pier_35 (`shots/fishing-view-clean/pier_35/`)
- `reed_marsh_walk.png`: ground-level walk view — angler on the pier over the water,
  reed islets, forest wall behind, accuracy ring on the water; pier deck solid,
  no dithered band, no rain. Unchanged walk view.
- `reed_marsh_mid.png`: mid-swing (blend 0.5) — pier seen from higher; deck solid
  end to end, no see-through band, foreground strip still at the frame edge.
- `reed_marsh_fishing.png`: 35 deg overhead — pier deck fully solid from the
  foreground grass to the angler (no dithered cutout band), foreground grass and
  pier sharp (no near blur), aim swirl marker sharp on the water, no rain.

### pier_45 (`shots/fishing-view-clean/pier_45/`)
- `reed_marsh_walk.png`: same walk view as pier_35 — solid pier, no rain, unchanged.
- `reed_marsh_mid.png`: mid-swing — pier solid, angler centred, no band, no blur.
- `reed_marsh_fishing.png`: 45 deg overhead — deck solid from foreground to angler,
  foreground grass/pier sharp, aim swirl sharp, no rain. The old blurred-foreground
  and dithered-band faults are gone at this pitch.

### pier_55 (`shots/fishing-view-clean/pier_55/`)
- `reed_marsh_walk.png`: walk view unchanged — solid pier, no rain.
- `reed_marsh_mid.png`: mid-swing — pier solid, no band.
- `reed_marsh_fishing.png`: 55 deg overhead — deck completely solid (no cutout
  band anywhere on it), foreground grass and pier sharp, aim marker (white ring +
  dot) sharp, water sparkle sharp, no rain. Framing note (not this job): at 55 deg
  the angler's hat touches the top frame edge.

### bank_45 (`shots/fishing-view-clean/bank_45/`)
- `reed_marsh_walk.png`: walk view from the bank behind the pier — angler on the
  shore, pier ahead, foreground plants sharp, signpost left, no rain.
- `reed_marsh_mid.png`: mid-swing from the bank — pier and bank plants solid and
  sharp, no band, no rain.
- `reed_marsh_fishing.png`: 45 deg overhead from the bank — pier deck solid from
  the waterline to the bank (no dithered band), bank grass/plants and pier sharp
  (near DOF off), aim swirl sharp on the water, no rain.

## Verdict
All three faults are gone in every fishing frame at 35/45/55 deg and from the bank:
no see-through dithered band on bridges/piers/ground cover, no foreground blur
(including the aim marker), no leftover rain under clear weather. The walk views
are untouched.
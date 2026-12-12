# stream2 camera framing (m8, camera job)

Goal: frame the angler AND the far bank (cliff top, tier-1 and tier-2 fronts)
from the spit, with the camera floor relative to the angler. GODOT axes
(x right/downstream, y up, z toward camera); the terrain SPEC is Blender axes.

## What changed and label per item

| Item | Label | Evidence |
|---|---|---|
| `area_base.gd` `_build_camera(data)` reads the optional area json `"camera": {"offset_y", "offset_z", "look_y"}` (fallback: tuning `cam_base_offset_y/z` 6.4/9.2, look_y 0.85) | TESTED | `test_stream2_camera.gd` passes (2/2) and the stream test proves the fallback keeps the tuning offset exactly; gshot render of stream2 shows the override in effect |
| `stream2.json` camera `{"offset_y": 5.0, "offset_z": 11.0, "look_y": 2.4}` | TESTED | frustum test green (all 5 points in frustum, angler >= 150 px @ 900) and `shots/m8/camera/stream2_idle.png` opened after the final value |
| Relative camera floor `maxf(target_pos.y, angler.y + 1.8)` in `_process` | CHANGED (untested) | No test or probe exercises it: in stream2 it can never bind (target y = angler y + 5.0, well above angler y + 1.8), and no other area uses a small enough offset_y. Editing `tests/test_stream2_camera.gd` to cover it is outside this job's file list, so it is labelled CHANGED-untested; the only behaviour change is for hypothetical areas whose angler y > 0 with an offset_y under 1.8. |
| Old areas (stream/pond/hub) unchanged | TESTED | `tools/frame-diff tests/golden/look shots/m8/golden` all OK; every frame sits inside its `tests/golden/look/tolerance.json` limit |

Not verified: the aim/fight camera on stream2 was checked once by probe (see below),
but not with a real hooked fish — the probe forced `Fighting` state via
`Fishing._set_state("FIGHTING")`, so `get_fish_world_pos()` fell back to a clamped
origin point rather than a live fish. Colour/texture/grading of the area is NOT
verified by this job (m9 does the look).

## Numbers tried (one lever at a time)
Starting point from the job: offset_y 5.0, offset_z 11.0, look_y = today's 0.85.
Reasoning: from the spit the cliff top is ~13 deg below the horizon, so the
camera must look flatter than stream's ~35 deg down with the 32 deg vertical FOV.
look_y (the height above the angler's feet the camera aims at) is the main lever:
raising it tilts the view up so the tiers enter the frame.

Frustum geometry (camera at angler + (0, 5, 11), 32 deg vertical FOV, all test
points on x = 2.5, so only the vertical axis matters). Camera depression angle
theta = atan((5.0 - look_y) / 11); allowed band for a point at depression alpha
is [theta - 16, theta + 16] deg. Point depressions from the camera: feet 24.4,
head 16.7, cliff top 8.2, tier-1 6.6, tier-2 front 1.8 deg.

| offset_y | offset_z | look_y | theta | Result |
|---|---|---|---|---|
| 5.0 | 11.0 | 0.85 (today) | 21.2 deg | Rejected on paper before rendering: far bank crowds the frame top, huge sky, opposite of the brief's intent. |
| 5.0 | 11.0 | 1.4 | 18.7 deg | Rendered `.crew-scratch` round (frame opened): more cliff face shows, but the angler's head breaks the far-bank ridge line and the tiers hug the top edge. |
| 5.0 | 11.0 | 2.0 | 15.3 deg | Rendered first (frame opened). Far bank enters the frame, but the margin is thin: tier-2 front projects ~8% (~72 px @ 900) below the top edge, i.e. ~2.5 deg out of the 16 deg half-FOV, and the tier-2 shelf above it was clipped. Reviewer flagged this as measurably less headroom than claimed. |
| 5.0 | 11.0 | **2.4 (chosen)** | 13.3 deg | Rendered `shots/m8/camera/stream2_idle.png` (opened): tier-2 front now ~14% (~125 px @ 900, ~4.5 deg) below the top edge and the shelf above it is in frame; feet keep ~4.9 deg of bottom margin (24.4 vs theta+16 = 29.3 deg). Angler sits in the lower ~40% of the frame on the spit with the aim arc fully visible. |

look_y 2.4 is inside the job's allowed 0.5-2.5 and slightly above the 1.8-2.2
suggestion; the 2.2-2.5 band was chosen after the reviewer's margin note. The
offsets never needed to leave the job's starting values (allowed 4.0-7.0 /
9.0-14.0).

## What the frames show (opened, not assumed)
- `stream2_idle.png` (look_y 2.4): angler lower-centre on the pale spit; the
  dark far-bank ridge with the tier shelves behind it crosses the middle of
  the frame; wide hazy sky above. Compared with look_y 2.0 the whole far bank
  sits ~6% lower in frame, which is the extra headroom the lever buys.
- old-stream panel (look_compare `cmp.png`): higher, more top-down camera;
  the new framing is flatter and shows the far bank, as intended.
- Aim probe (`.crew-scratch/shots_af/stream2_aim.png`, opened): camera drops
  in closer with the aim offset, reticle on the water beside the angler,
  "Hold SPACE to swing" hint; angler and far bank still framed, nothing cut.
- Fight probe (`.crew-scratch/shots_af/stream2_fight.png`, opened): camera
  closer, angler right-of-centre with rod bent, Line Tension / Fish Stamina
  panel up; framing intact. Note both probes note that raising `_cam_look_y`
  to 2.4 also shifts the AIMING/FIGHTING framings on stream2 only (those
  branches mix `_cam_look_y` fractions then subtract the full value); the
  probes show both still frame acceptably, but this was not compared against
  the old 0.85 value frame-by-frame.

## What still looks wrong (NOT this job - m9 does the look)
- Heavy warm fog washes the frame: the far-bank tiers read as dark bands, the
  cliff face is featureless in this light, and the sky is a bright warm
  gradient.
- The water on the spit edge is a flat dark band with glitter noise; no depth
  read yet.

## Golden check
Old areas unchanged: `tools/frame-diff tests/golden/look shots/m8/golden`
passes with every frame inside its `tests/golden/look/tolerance.json` limit.
The exact deltas are per-render animation noise (water glitter/ground
shimmer) and shift between runs, so they are cited only as "within tolerance",
not as reproducible evidence; nothing in this job touches the old areas'
camera values.

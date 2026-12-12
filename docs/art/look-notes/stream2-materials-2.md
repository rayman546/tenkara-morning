# Stream2 materials, round 2: cliff per-face shading, strata, gravel tone

Follow-up to `stream2-materials.md` (job cliff). Scenarios:
`tests/scenarios/look_stream2_mats.json` and `tests/scenarios/look_water_all.json`,
rendered into `shots/m9b/cliff-1` and `shots/m9b/cliff-2`. Reference opened every
round: `/home/tomato/Games/vibes/tenkara-reference/octopath/ot1_02.jpg` (stone walls).

## Causes and fixes

**(a) Dark rectangles on the right-hand cliff blocks.** rock.gdshader took each
cell's tone from the normal of a UNIT SPHERE centred on the object origin
(`inverse(MODEL_MATRIX)` of the cell centre). Right for boulders (their meshes
are unit spheres), wrong for terrain: on a flat cliff face the sphere normal
points every which way, so cells whose sphere direction faced away from the sun
went dark at random — dark rectangles on faces that are geometrically identical.
Fix: new uniform `use_mesh_normal` (default **false**, boulders unchanged).
vertex() now passes the final NORMAL through as `varying vec3 world_normal`, and
fragment() uses `wn = normalize(world_normal)` when the flag is on, so the
per-cell tone is the face's real lighting plus the cell nudge. The unit-sphere
code path is kept for the boulder default. `SceneLook.terrain_rock_material()`
sets it to true (like `noise_amount`, which was already forced off there);
`rock_material()` never touches it.

**(b) Crazy paving, not layered rock.** Fix: new uniforms `strata_stretch`
(default 1.0) and `strata_y` (default 0.0). In the cell lookup,
`cs_p.x /= max(strata_stretch, 0.01)` widens cells along x and
`cs_p.y += world_pos.y * strata_y / cell` makes the cell pattern change with
world height, so vertical faces get horizontal bands. Both defaults are a
no-op, so the boulder pattern is bit-identical. **Cell-centre reconstruction
(`cc`/`wc_c`) was NOT changed**: it is only consumed by the unit-sphere normal,
which terrain never uses (use_mesh_normal is on there) and boulders never see a
strata value other than the no-op default, so the reconstruction stays correct
in both cases.

**(c) Cliff tone.** With the face normal driving the tone, the wall gets real
light/shade across its faces; the beige was tamed by lowering the albedo scale
(1.8 -> 1.5) — the lit faces stay warm-tan (dawn sun) instead of flat cream.

**(d) Gravel blown out.** `gravel_base_color` [0.62, 0.58, 0.50] -> [0.44,
0.41, 0.36] and `gravel_albedo_scale` 1.2 -> 1.0. It now reads clearly lighter
than the dark water but as warm grey-tan sand, not white.

## Values changed in data/look.json (cliff_* and gravel_* only; rock_* untouched)

| key | old | new |
|---|---|---|
| cliff_albedo_scale | 1.8 | 1.5 |
| cliff_strata_stretch | (new) | 6.0 (started 3.0, still read as paving) |
| cliff_strata_y | (new) | 1.5 |
| gravel_base_color | [0.62, 0.58, 0.50] | [0.44, 0.41, 0.36] |
| gravel_albedo_scale | 1.2 | 1.0 |

`SceneLook.terrain_rock_material()` now also sets `use_mesh_normal` true and
reads `strata_stretch`/`strata_y` via `_kind_f` (defaults 1.0/0.0). New tests in
`tests/test_terrain_materials.gd`: the cliff material has use_mesh_normal true
and strata_stretch == look.json's `cliff_strata_stretch`; the boulder material
from `rock_material()` leaves use_mesh_normal false/unset.

## Frames (opened, one line each)

- cliff-1/mats_idle: dark rectangles GONE (face-normal tone works); gravel no
  longer white, reads pale warm sand; cells still round flagstones at stretch
  3.0 — (b) not fixed yet.
- cliff-1/mats_near: cells now 3x wider than tall but the crack network still
  reads as broken flagstones, not beds; tone even tan, slightly hot.
- cliff-1/water_stream2_drift: cliff readable behind the drift, no dark faces;
  gravel lighter than water but pale.
- cliff-2/mats_idle (stretch 6.0, albedo 1.5): cells are wide horizontal beds
  with staggered vertical joints, close to ot1_02's wall courses; gravel is a
  warm light tan clearly brighter than the water, not white.
- cliff-2/mats_near: the wall reads as layered stone — long horizontal cells
  with height-banded tone (lit top courses, cooler lower band), crack lines
  follow the beds; no dark rectangles, no spikes, no holes.
- cliff-2/water_stream2_drift: layered cliff stays readable through the DOF
  behind the drifting fly; gravel spit and dark teal water separate cleanly.
- water_stream2.png (both rounds): NOT OPENED (drift frame covers the same
  view; drift is the check frame).

Not opened elsewhere: `water_stream2.png`. Everything else in the shots/m9b/
cliff-* folders was opened.

## Checks

- Full suite: `228 passed, 0 failed`, no SCRIPT ERROR.
- Golden: stream/pond/hub re-rendered into shots/m9b/golden, frame-diff all
  four OK (mean 0.000, 0 changed px) — boulders provably unchanged.
- look.json diff touches only cliff_/gravel_ keys; tests/golden/look untouched.
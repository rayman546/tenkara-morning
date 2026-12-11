# Look notes: rocks — lumpy, crackled, mossy stone instead of grey eggs (2026-12-12)

Job: every rock was a smooth grey "egg" (`SphereMesh`, one flat `base_color`,
smooth normals). This job gives rocks the same treatment `ground.gdshader`
already gives the bank (untouched here): a crisp world-space texel look, plus
real stone shape. `game/shaders/rock.gdshader` now: (1) **vertex**-displaces
the unit sphere with fbm value-noise of the object-space position, seeded per
rock from `MODEL_MATRIX[3]` so no two boulders match, and flattens the part
below `rock_base_flat` so the rock sits into the bank/water instead of
balancing on a point; (2) fragments with a world-XZ texel grid at
`rock_texel_density` 32 (the ground's density / the angler's ppu, so a rock
texel is the same on-screen size as a grass texel), a tone picked PER FACET
(dark cool shade / light warm sunlit) from the facet's cell id and its
normal-vs-sun dot, ridged-noise cracks sampled at texel centres, moss gated
on world `normal.y` (nothing mossy on sides) in ~1 m patches, an up-facing
sun lift for the top edges, and an object-space "wet base" ramp that darkens
the lower part of every rock. All tunables are `rock_*` keys in
`data/look.json` read by `SceneLook.rock_material()`; nothing else touched.

Geometry: `area_base._build_terrain` scales the unit sphere per rock
(`2r x 1.4r x 2r`), so the shader's object-space noise and base cut are
scale-consistent, and builds `Stone_<n>` from a new `stones` list in
`data/areas/{stream,pond}.json` (stream 14, pond 13; radius 0.06-0.2 m clamped
in code; no colliders; along the water's edge plus a few in the shallows).

References read this job: `ot2_102.jpg`, `ot1_02.jpg`,
`zoom_102_water.png` (Octopath): rocks read as dark grey-green with a
bright warm sunlit top, dark bases where they meet ground/water, and coarse
facet/blocky texture at this zoom, not per-pixel speckle.

Captures: `tools/gshot tests/scenarios/look_golden_{stream,pond,hub}.json
shots/m6/rocks` (the `rm -rf shots/m6/rocks` step is blocked by the crew
guard; gshot overwrites the same filenames, as in look-ground.md). Frame
floors for this job: std >= 45, dark >= 15, sat >= 100. Baseline (HEAD
frames, rocks as eggs) measured here: stream idle std 46.2, drift 45.1.

## Round table

Detail = look_stats detail boxes; "boulder std" = std of the 260x220 crop
around the mid-stream boulder in golden_stream_idle (baseline egg: 40.2).

| Round | Keys changed | Checks | What I SEE |
|---|---|---|---|
| 1 | full shader rewrite: `rock_noise_scale` 2.3, `rock_noise_amount` 0.13, `rock_texel_density` 32, `rock_facet_texels` 2, `rock_base_flat` -0.26, `rock_base_compress` 0.45 | shader compile FAILED (`NORMAL_MATRIX` is not a Godot 4 identifier) — rocks fell back to the plain material | Not a rock at all: blown-out glowing eggs, the old shape. Proved only that the fallback renders. |
| 2 | fixed normals (`(MODEL_MATRIX * vec4(NORMAL,0)).xyz`); first working lumpy rocks, base_color 0.47 warm tan | stream idle/drift ok (frame not floored this early) | Rocks are lumpy with visible facet blocks — shape fixed! But the tone is too bright and too orange/tan: reads as bread, not stone. Moss/cracks invisible at these amounts. |
| 3 | `rock_base_color` 0.47 -> 0.27 (walked), light facets toned down | ok | Clearly darker stone, but flat: the facet bands read as one muddy tone; no sun direction visible; moss and cracks still not visible in frame. |
| 4 | `rock_light_tone` 1.3, `rock_highlight_amount` 0.45 | ok | Warm sunlit tops appear, cool shade side appears. Silhouette is convincingly boulder-like. Still reads too uniform — cracks and moss remain invisible. |
| 5 probe | moss_amount 1.0 / crack_amount 2.0 maxed temporarily | — | PROOF both effects render (crop shows green upward faces and dark crack lines). They were just too subtle at shipping values. Reset after the probe. |
| 6 | `rock_crack_amount` 0.55, `rock_crack_scale_m` 0.28, `rock_moss_amount` 0.55; base_color 0.21 | ok | Cracks visible as dark ridged lines; moss visible as green caps on upward faces. Rock now reads "outdoor stone". Slightly too warm still against the references. |
| 7-9 | `rock_base_color` -> (0.20, 0.21, 0.195); sun/shade response added in the fragment (dot with `sun_direction`, `rock_shade_amount` 0.5); `rock_moss_tint` [0.26,0.36,0.15] | ok | After reading the three Octopath refs: grey-green cool body, warm sunlit top edges, dark side away from the sun, moss only on tops — much closer to ot2_102's bank rocks. |
| 10-12 | `rock_dark_tone` 0.55, `rock_albedo_scale` 1.5, stronger grain | crop diff vs r10: mean 0.73 luma | Visually the same rock; the lesson: past this brightness AgX compresses albedo changes to near-nothing — frame std has to come from a luminance RAMP, not more albedo. |
| 13 | `rock_albedo_scale` 2.6 (brute-tested 6.0 first to prove the knob works: boulder std 33.1 -> 42.2) | stream idle 45.7 ok, **drift 44.6 MISS** | Rocks brighter with facets still visible, not bleached. But the two water boulders in the drifted (DOF-blurred) frame lost their internal contrast vs the old smooth eggs: blur ate the facet texture, and the eggs' smooth bright-top/dark-rim ramp survived. |
| 14 | `rock_albedo_scale` 3.2, `rock_shade_amount` 0.62 | drift 44.8 MISS | Same look, marginally brighter. Region diff confirmed: only the two boulder cells changed, everything else identical to baseline. |
| 15 | +2 stones near the riffle (`[-5.6,-1.55,0.11]`, `[-3.9,-1.35,0.09]`; stream now 14 = the cap), top-edge lift 0.45 -> 0.55 | drift 44.8 MISS | Stones read nicely along the waterline, but small bright stones don't move the drifted frame's std. Dropped that line. |
| 16-17 | new object-space "wet base" ramp (varying `obj_y`, darkens the rock's lower part 38-45%): a bright-top/dark-base ramp inside every rock, which survives DOF blur | drift 45.0 then 44.9 — still a hair under | The ramp looks right (dark waterline base, bright top, matching the refs' dark rock feet) but it alone is not enough; the 0.45 variant measured worse than 0.38 (mean luma drop costs std). |
| 18 | `rock_albedo_scale` 4.2, wet ramp 0.40 | stream idle 46.3 / drift 45.1 ok, pond 45.5 ok, hub 49.9 ok | The boulder reads as stone at a glance: coarse warm sunlit facets, moss caps on the upward faces, dark crack lines, dark wet base sitting into the water, lumpy seeded silhouette. Stones along the waterline are small lumps of the same material. Fly line, rise ring, aim ring, lily pads, angler and NPC all clearly readable in every frame; nothing hides the fly or the ring. |
| 19 FINAL (reviewer fixes) | three shallow stones moved out of the angler's wade lane (see below); `rock_base_color` / `rock_wet_amount` / `rock_top_lift` are now real look.json keys (the wet ramp, top lift and rock tint were shader/`area_base` literals); the wet smoothstep rewritten with edge0 < edge1; the world normal now divided by the instance scale before transform (the moss gate and sun response were under-weighted in y); the texel grid sheared by world y (the old xz-only grid extruded one facet column up every boulder's flank) | **re-measured, final:** stream idle 46.3 / drift 45.2, pond 45.5, hub 49.9 (all >= 45, dark 27.9-28.7, sat 135-144); detail stream 7.49 / 6.95, pond L 3.36 (pond R box 1280,560,1400,610: 4.27); `TEST_ONLY=test_look_ground.gd` 4/4; full suite 171 passed, 0 failed | Same rock at a glance; the facets now break up diagonally instead of in vertical stripes, the moss sits more cleanly on the up-facing tops, and the three moved stones no longer sit where `clamp_to_walkable` / autoplay put the angler (z -1.50/-1.55, past `wade_bounds.min_z` -1.35). |

Reviewer round (2026-12-12), what changed and why:

- **Placement:** stream stones `[-2.2, -1.30]`, `[3.6, -1.25]`, `[-3.9, -1.35]`
  sat 0.75-0.85 m water-side of the edge (z = -0.5) but *inside* `wade_bounds`
  (min_z -1.35), where `angler.clamp_to_walkable` and
  `autoplay._natural_stand_pos` can put the angler (x=3.6 is within +-1.2 of
  the `tailout_east` lane x 3.3). With no colliders the angler would wade
  straight through them. All three moved to z <= -1.45 (real shallows,
  outside the walk bounds): `[-2.2, -1.50]`, `[3.6, -1.50]`, `[-3.9, -1.55]`.
- **Tunables:** `rock_base_color` [0.20, 0.21, 0.195], `rock_wet_amount` 0.40
  and `rock_top_lift` 0.55 added to `data/look.json` and read by
  `SceneLook.rock_material()`; the hard-coded tint in `area_base.gd` is gone
  (the builder now calls `SceneLook.rock_material()` with no argument).
- **Shader:** `smoothstep(-0.05, -0.42, ...)` (edge0 > edge1, undefined in
  GLSL) rewritten as `1.0 - smoothstep(-0.42, -0.05, ...)`; `world_normal`
  divided by the instance scale (inverse-transpose for a pure scale) so the
  moss gate and sun response use a true world normal; facet/crack grid offset
  by `world_pos.y * (0.42, -0.30)` so a boulder's flank no longer repeats one
  vertical facet column.

## Final tuning (data/look.json)

`rock_roughness` 0.9, `rock_texel_density` 32.0, `rock_facet_texels` 2.0,
`rock_dark_tone` 0.45, `rock_light_tone` 1.6, `rock_crack_amount` 0.75,
`rock_crack_scale_m` 0.28, `rock_moss_amount` 0.75, `rock_moss_up` 0.25,
`rock_moss_tint` [0.26,0.36,0.15], `rock_highlight_amount` 0.9,
`rock_shade_amount` 0.62, `rock_albedo_scale` 4.2, `rock_noise_scale` 2.3,
`rock_noise_amount` 0.13, `rock_base_flat` -0.26, `rock_base_compress` 0.45,
`rock_base_color` [0.20,0.21,0.195], `rock_wet_amount` 0.40, `rock_top_lift`
0.55. (Round 19's re-measure: stream idle std 46.3, drift 45.2, pond 45.5,
hub 49.9; detail 7.49 / 6.95 stream, 3.36 pond-L, 4.27 pond-R.)

## Tests

- `TEST_ONLY=test_look_ground.gd` — 4 passed, 0 failed.
- `TEST_SKIP=test_look_foreground.gd` full suite — **171 passed, 0 failed**,
  no SCRIPT ERROR (only the usual Godot exit-time leak warnings, which the
  baseline prints too).

## Still differs

- **Crack darkening (0.72) and the facet thresholds (0.28/0.68) are shader
  literals**, not look.json keys — deliberate: they set the character of the
  stone, and exposing them invites re-tuning them into noise. `wet_amount`
  and `top_lift` (the two knobs that make the rock read) are exposed.
- **Facet blockiness up close.** At `rock_facet_texels` 2 the tone bands are
  chunky quads; zoom_102_water's rock has finer grain inside each facet. A
  per-facet sub-noise exists but AgX flattens it at this albedo — raising it
  reads as "noise static" (the ground job's lesson), so I left it.
- **The wet ramp is object-space**, so a rock half-sunk in water is stained
  along its whole lower half rather than exactly at the waterline; there is
  no water-height uniform. Looks acceptable at these camera distances, wrong
  up close.
- **Albedo 4.2 is near the AgX shoulder**: the sunlit top of the biggest
  boulder in the drifted frame touches `bright` (0.1-0.2% of frame, floor is
  on std only, but any future brightening of the scene will push this over).
- **All stones share the one material and moss rule**: side-by-side along
  the pond's south shore they look like siblings; per-stone moss variation
  would need a second seed routed through the material instance.
- **Placement is hand-tuned**, not validated against every cast point: the
  three moved stones now sit outside `wade_bounds`, and I saw no overlap with
  the rise ring in the golden frames, but I did not run every cast position
  (the foreground test that would cover this was excluded by TEST_SKIP).
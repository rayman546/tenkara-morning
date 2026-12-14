# Town M24: morning light + tree shadows/fade (2026-12-14, crew: tomato)

Data-only look job on `data/areas/town.json`: the 06:30 morning was too dark under the old
low sun with shadow-casting trees, and the near-camera trees blurred out the m23 frames. No
script, tuning or model file changed by this job (the shader/tuning support landed with the
m24 engine job: `tree_shade_blob.gdshader`, the `near_cam_fade_dist`/`near_cam_fade_band`
uniforms in both occlusion cutout shaders, and `tree_near_cam_fade_m: 9.0` /
`tree_near_cam_fade_band_m: 2.5` in `data/tuning.json`).

## (a) Why 06:30 was too dark, and the fix

The dawn sun sat at ~14 deg elevation (`sun_rotation_deg` pitch), so a 12 m cedar cast a
shadow of roughly 12 / tan(14 deg) = **~48 m** — the town's tree line swallowed the plaza,
the roads and most lots in long black bars. With `ambient_energy: 0.25` there was not enough
fill light left inside those bars: whole quarters read near-black in the m23 frames.

The fix keeps the low-sun mood but stops the trees from eating the town:

- **`cast_shadow: false` on all 18 town tree props** (`t_cedar_a/b`, `t_maple_a/b`,
  `t_willow_a/b`). The tree *models* stop casting; **building, lot and prop shadows are
  untouched** — the Lot buildings still cast (`SHADOW_CASTING_SETTING_ON`), so the town
  keeps its grounded dawn look.
- **ShadeBlob ground shade discs**: each tree now gets a 2-triangle no-shadow disc under
  its canopy (`shade_radius_m` 3.6 cedars / 3.0 willows / 2.4 maples, `shade_alpha: 0.42`,
  drawn by `tree_shade_blob.gdshader`) — one soft pooled shadow per tree instead of forty
  metres of rasterised canopy shadow.
- **Ambient up**: `ambient_energy: 0.25 -> 0.52`, `ambient_color` warmed to `[0.66, 0.76, 0.90]`
  so the shadow-free ground still reads as dawn, not daylight.
- **Sun retuned**: `sun_energy: 2.55 -> 2.75`, `sun_rotation_deg: [-22.0, 32.0, 0.0]` —
  the sun comes round to rake across the scene instead of straight down the tree line.

## (b) Why the near-camera trees blurred (m23 frame 01) and the fade fix

The fixed town camera sits ~5.7 m up / ~9 m back, and in frame **01** of
`tests/scenarios/town_m23_bridge_dressing.json` a dark near-black cedar canopy eats the
lower-left corner. That is what `near_cam_fade` addresses: tree props carry
`"near_cam_fade": true`, AreaBase wraps their materials, and both occlusion cutout shaders
fade fragments out between `near_cam_fade_dist` (9.0 m from the camera,
`tree_near_cam_fade_m`) and `near_cam_fade_band` (2.5 m, `tree_near_cam_fade_band_m`) using
a **Bayer-dither** cutoff. The fade keys on camera depth, so *any* tree inside that radius
dissolves pixel-stepped instead of popping — not only trees strictly between camera and
angler. Buildings and non-tree props keep `near_cam_fade_dist = 0.0` (no fade), so only the
occluding trees disappear.

The other m23 DOF masses are **not** covered by this change: `near_cam_fade` is set only on
tree props, and the archived m23 note attributes the masses in **04 / 04b / 04e** to
near-camera *props* (the vending machine, lamppost and laundry pole) and **05 / 05b** to the
shrine hall. Those masses remain until those props get their own treatment or better shot
positions. Label: **CHANGED, reasoned only** — this job ran the m23 scenario through gshot
after the change (scene loads, no WARN/TIMEOUT) but did not open any m24 frame, so the
fade's visual result is UNVERIFIED.

## (c) Integrity and budgets

- **All trees kept**: the 15 trees already placed by m23/m23-orientations are untouched
  (positions, heights, sinks), and 3 more were added to reach 18 so the light test's
  `>= 18 tree props` holds: `t_cedar_a` [52.0, 0.3, -14.0], `t_maple_a` [54.0, 0.3, -2.0],
  `t_willow_a` [-56.0, 0.3, 20.0] — all on dry land outside the pond inlet, on the east
  perimeter and the west bank where the stands were thinnest. Every one of the 18 carries
  `cast_shadow: false`, `near_cam_fade: true`, its `shade_radius_m` and `shade_alpha: 0.42`.
- **Bridge untouched**: `pond_inlet` stays at `[-47.0, 0.24, 6.5]` (test-checked).
- **Budgets (measured after the change)**: the m23 scenario was re-run through
  `tools/gshot` with the updated town.json (no WARN/TIMEOUT); at the plaza frame **04**,
  `Town.perf_summary()` reads **draw_calls 154** (budget 450) and **primitives 991738**
  (under the 1 000 000 cap, ~8.3k headroom). Pre-change m23 measured 141 / 952094 at the
  same frame, so the 3 added tree models plus the 18 ShadeBlob instances account for roughly
  +13 draw calls and +39.6k primitives (the split between models and blobs is not isolated;
  no per-item triangle arithmetic is claimed).
- **What the suite asserts**: the headless tests only check the 1M triangle cap
  (`TRI_BUDGET` in `test_town_barriers.gd` / `test_town_bridge_dressing.gd`); there is no
  draw-call test. The 154/450 line comes from the gshot eval above, not from a test.

Checks: full suite `godot --headless --path . -s tests/run_tests.gd` -> `N passed, 0 failed`,
no SCRIPT ERROR; `TEST_ONLY=tests/test_town_light_trees.gd` -> 3 passed, 0 failed;
`TEST_ONLY=tests/test_stream2_return_walk.gd` -> 2 passed, 0 failed; gshot re-run of
`tests/scenarios/town_m23_bridge_dressing.json` -> EVAL draw_calls 154 / primitives 991738
(no frames opened: this job had no vision pass).

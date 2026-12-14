# Look note: Circumference Pond (m26) — terrain install, bake, dressing, and the bank-rim ring (2026-12-14)

Milestone note for `m26 Circumference Pond`: the new `circumference_pond` area that replaces the shelved
Mirror Pond, wired to Cedar Town's east exit. It records what was installed, what the bake and the
terrain-check measured, how the area is dressed, the camp-chair / idle-lane hook, the town visibility-range
trim that came with it, and the bank-rim stair-stepping picture from the full-ring walk test. This job
(`m26-scenarios-and-look-note`) added the two gshot scenarios and this note; the install/wire/trim work
cites commits `c54c230`, `ef692fd`, `ed25e4e`, `2000de5` and `tests/test_circumference_pond.gd`.

## Terrain install

`game/assets/models/circumference_pond_terrain.glb` went in with `tools/model-install --external`
(commit `c54c230`). `circumference_pond_terrain.source.json`: origin
`tenkara-reference/trellis-test/out/pond_terrain/final/circumference_pond_terrain.glb`,
sha256 `1319e685…c782`, 28,270 tris, kind `terrain`, source "blendkit heightfield + relief (Claude)".
The sibling `.kit.json` carries 11 sockets — `water_plane`, `spawn_angler`, `stance_pier`,
`stance_island`, `stance_marsh`, `camp_chair`, `footbridge_a`, `footbridge_b`, `footbridge_centre`,
`inlet`, `sign_to_town` — and the area data's stances/bridges/signpost positions line up with them
(`sockets_note` in `data/areas/circumference_pond.json`). The camp chair prop `p_camp_chair.glb`
(TRELLIS pixelified, `p_camp_chair.source.json`) was installed in the same commit.

## Height bake

`data/areas/circumference_pond_height.json` (`tenkara-heightmap-1`), re-baked from the installed GLB:
`glb_sha256` matches the source json, grid `x0 = -15.0, z0 = -16.0`, cell `0.25 m`, `121 x 113`
(covers x -15..15, z -16..12 — the area bounds are x -14..14, z -15..11), sampled heights
`-1.651 .. 2.867 m` (pond bed below water level 0.0, bank terrace and far rim above).

## Terrain-check 81/81

Commit `c54c230` records `tools/terrain-check` at **81/81 PASS** on the final GLB (heights at the named
socket points, slope lines, and the `.kit.json` sockets). The checks file itself lives outside the repo
(`tenkara-reference/trellis-test/out/pond_terrain/`), so this job did NOT re-run it; the 81/81 line is
cited from that commit, not re-measured here.

## Dressing (`data/areas/circumference_pond.json`)

- Water: one `waters` rect `pond` (x -9..8.5, z -13.5..3, level 0.0, the area's teal).
- Lanes (6): `riffle_run` (inlet, fast), `marsh_edge`, `island_drop`, `willow_deep`, `pier_drop`,
  `idle_shallows` (the camp-chair idle lane, quality 0.6).
- Props: `p_camp_chair` at `[-3.0, 0.3, -12.6]` (rot 180, snapped to terrain), two 8 m willows
  (`t_willow_a/b`, near-cam fade + shade blob), six `t_cattail_clump`s (four on the west marsh at
  x ~ -8, two on the inlet banks at z ~ -11), three shrubs. No trees/lights beyond that.
- Bridge: the scripted `p_footbridge_walk` across the inlet at `[3.546, 0.3, -12.2]`, rot 90
  (6.02 m long, deck 0.28 m above bank, rail-only colliders).
- Signpost `to_town` at `[-9.5, 0.3, -0.3]` -> town with `target_spawn [46.0, 0.3, 0.0]`
  (the `pending_spawn` return hook, commit `ef692fd`).
- Look block mirrors town's morning (sun 2.75, mist 0.12, cliff/gravel albedo 0.85, ground tone 1.1)
  with pond-specific DOF bands (far 5 m, idle band 12 m).
- Ecology: `ecology_id "pond"` carries the species; `species_caps` minnow/crucian/bluegill/carp +
  `fish_koi_trophy_t4` (5, spring/autumn 05:00-20:00) — the koi trophy the pond exists for.

## Camp chair + idle_shallows hook

Data side: `"camp_chair": [-3.0, 0.3, -12.6]` and `"idle_lane": "idle_shallows"`. Code side
(commit `ef692fd`, `game/scripts/area_base.gd`): `_build_camp_chair()` records the spot (the real
`p_camp_chair` GLB prop renders it; the code only adds the interaction), `_near_camp_chair()` is a
2.0 m radius test, and `interact` (E) within that radius starts/stops `Idle.start(area, idle_lane,
"keep")` — sit-and-idle-fish on the `idle_shallows` lane, HUD hint "E sit & idle fish" /
"E stand up (idle fishing)". The context hint checks the chair before signposts/NPCs, so the chair
wins inside its radius.

## Town visibility-range trim

Commit `ed25e4e` trimmed the town-only culling ranges in `data/tuning.json` to keep the town under
the 900k-primitive budget once the pond area existed: `prop_vis_range_m` 34 -> 30,
`tree_vis_range_m` 46 -> 40, `lot_vis_range_m` 52 -> 42 (fade margin 4 m unchanged).
`AreaBase` reads these keys only for `area_id == "town"`; Circumference Pond props are small in
number and keep the near-cam-fade treatment from their `near_cam_fade: true` flags.

## Bank-rim stair-stepping

The baked rim is terraced, not smoothly sloped (visible in the height grid: the bank rises in
discrete steps around the water). `tests/test_circumference_pond.gd` (commit `2000de5`) samples the
full ring — spawn -> east shore -> footbridge -> camp chair -> west shore -> `to_town` -> spawn —
on the baked terrain and requires every 0.25 m step to change height by at most **0.20 m**
(`MAX_STEP_DY`), with finite `ground_y` everywhere, plus a stepping-stone hop chain island <-> shore
(stone tops 0.1 m per the terrain kit's checks). So the stair-stepping is real but bounded: the angler
walks the whole rim without a jump, and the island is reachable on foot over the stones. The inlet
footbridge deck (0.28 m above bank, 12.2 deg ramps) is the only raised crossing on the ring.

## Scenarios added by this job (and what they printed)

- `tests/scenarios/m26_pond_ring_and_views.json` — loads `circumference_pond.tscn` directly, shoots
  `01_spawn_pier` … `08_to_town_sign` at the stance/socket positions, with `CircumferencePond.perf_summary()`
  at the pier, island, footbridge and camp-chair spots. Ran with `tools/gshot` (real time): 8 shots saved,
  perf `91-100` draw calls / `60.0` fps / `203,167-218,735` primitives, final `Game.state_summary()`
  angler at `[-9.5, 0.3, -0.3]`. Frames NOT opened (no vision on this job): **CHANGED**, numbers from EVAL only.
- `tests/scenarios/m26_new_game_pond_loop.json` — title -> Space -> town, walks the east road to the
  `exit_E` sign (E travel), catches on TWO lanes (`pier_drop` fish_crucian_t1 from `stance_pier`,
  `island_drop` fish_minnow_t1 from `stance_island`; natural bites off, scripted rise+strike, K keep),
  returns via the pond `to_town` sign and sells both fish at Hana's counter (B + Enter). Only the town
  east road is actually walked: the angler is teleported (`Angler.set("global_position", …)`) to each
  pond stance, to the `to_town` sign before E, and to the market before B; the casts, strikes, keeps,
  travel and sale are then real game inputs. Ran with
  `tools/gshot`: town walk reached x = 49.29 (sign in range), both fights reached `CAUGHT` inside the
  wait, `Creel.count()` 1 then 2, post-travel `angler_pos [46.0, 0.3, 0.0]` (the `target_spawn`
  arrival the job asked to verify), after the sale `Creel.count()` 0. Total real time ~100 s, inside
  gshot's 120 s limit (fight waits trimmed 32 s -> 22 s after measuring a crucian fight ends by ~18 s).
  Frames NOT opened: **CHANGED**.

Label summary: the scenario files and this note are **CHANGED** — both gshot runs above passed on their
EVAL output (positions, states, creel counts) but no frame was opened on this non-vision job, so every
frame-dependent claim above (what each shot shows) is UNVERIFIED. The 81/81 terrain-check, the
visibility trim and the ring-walk bounds are cited from commits/tests, **CHANGED** here (not re-run by
this job).
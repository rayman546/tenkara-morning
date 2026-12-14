# Town M25: retire stream/hub, Shift sprint, <900k budget, HOUSE roof blur, P2 rewrites (2026-12-14, crew: tomato)

Look/flow note for the m25 milestone (ROADMAP "NOW" queue, decisions of 2026-12-13 [Topher]:
Cedar Town is the start area and the only hub; sprint on Shift; town under 900,000 primitives
with no tree removal). The original job was documentation + gshot scenarios only; the m25 fix-up additionally
changed one script, `game/scripts/world/ecology.gd` (see the P0 defect entry below). No
tuning, data or model file was changed. Every claim below cites a commit, a data file or a
scenario in this repo; frames are NOT opened by this job (no vision pass), so anything that
needs eyes is labelled and handed to `tests/scenarios/m25_blur_and_shops.json`.

## P0: stream + hub retired (commit `1cb998d`, merged `7ad2898`)

- The original lower `stream` and the `hub` trading post are deleted; `town` is the hub.
  DESIGN.md "World map" is the record. The `stream2` (Cedar Brook upper) area survives as
  the west branch and keeps the stream species: all 6 of its `species_caps`
  (`fish_iwana_t1`, `fish_ayu_t1`, `fish_kajika_t1`, `fish_amago_t2`, `fish_yamame_t2`,
  `fish_char_trophy_t3`) still carry `area_id: "stream"` in `data/species.json`; the
  ecology lookup briefly broke with the stream.json deletion and is fixed again (see the
  defect entry below).
- NPCs migrated: **Dot** (shopkeeper) is the town tackle shop at lot **L4**
  (`b_rod_shop`, door `[21.2, 0.344, -2.33]`); **Old Wren** (old_ranger) now spawns in
  stream2 at `[0.5, 0.25, 5.2]`, next to the west-bank gravel. Hana (fishmonger) stays at
  the fish market L12 (door `[-20.21, 0.324, -2.11]`).
- The hard-coded `"stream"` area defaults in scripts were replaced; old saves carrying
  `area_id` `"stream"` or `"hub"` migrate to `"town"`.
- **Defect (fixed in the m25 fix-up, `game/scripts/world/ecology.gd`):** the ecology
  resolver used to call `DataLoader.load_area("stream")` on the deleted stream.json and
  fall back to **default caps**, so stream2 fishing ignored the species caps in
  `stream2.json`. The fix-up made `ecology.gd` resolve ecology ids on its own, with no
  `DataLoader` call at all: `_ensure_area()` reads `data/areas/<area_id>.json` directly
  when that file exists (stream2 -> `stream2.json`) and takes the `ecology_id` field from
  the file; an id with no file of its own (a bare "stream") is its own ecology id, and
  its caps come from the area that declares it — `data/areas/*.json` is scanned (skipping
  `*_height.json`) for `ecology_id == "stream"`, i.e. stream2.json. A cached
  `area_id -> eco_id` map (`_eco_of`) replaces the post-`_ensure_area`
  `DataLoader.ecology_id()` rewrites in every public method, so `keep("stream", ...)`
  never reaches the missing stream.json. `tests/test_eco_bite_area.gd` (0 engine notes)
  and the stream2 population checks in `tests/test_m25_retire_and_budget.gd` pass.
  (A `missing file .../stream.json` engine *note* can still appear from callers outside
  this job's file list — `notebook_panel.gd` calls `Journal.biggest("stream")` and
  `journal.gd`/`hatch.gd` map ids through `DataLoader.ecology_id`; a note, not a failure.)
- Guard test: `tests/test_m25_retire_and_budget.gd` (species caps under the "stream"
  ecology, Dot's `shop_area` purchase path headless in town, level-2 gate wording, save
  migration, and the town scene carrying visibility ranges + `near_cam_fade_dist`).
- Full new-game loop (title -> town -> exit_W -> stream2 -> talk Old Wren -> catch a fish
  -> to_town -> Hana/fish market sell) is scripted in
  `tests/scenarios/m25_new_game_loop.json` (CHANGED, not run by this job).

## P1: sprint on Shift (commit `a44d043`, wired `c6a9346`)

- New `sprint` input action bound to **Shift** (`project.godot`); `data/tuning.json`
  carries `sprint_speed_mul: 1.8`. `Angler.effective_move_speed()` multiplies the base
  3.2 m/s walk; the boost applies only on dry ground while IDLE
  (`_sprint_boost_applies`: `wade_depth <= 0`, not wading, `fishing_state == "IDLE"`), so
  `is_sprinting` can never claim a boost that did not apply. The HUD context hint reads
  "Shift sprint".
- Crossing the 100 m town road (x -50 -> +50): walk 100 / 3.2 = **31.25 s**, sprint
  100 / 5.76 = **17.4 s** — sprinting saves ~14 s per crossing. Reasoning only: the
  timing measurement is `tests/scenarios/m25_sprint_timing.json`, which places the angler
  at `[-35.0, 0.3, 0.0]` and holds `move_right` for 4.0 s twice; around the second hold it
  presses and releases the `sprint` action with the public `KeyBot.hold_action("sprint",
  true/false)` helper (`game/scripts/keybot.gd` — a bare `Input.action_press` eval fails
  with "Invalid named index 'Input' for base type Object"), EVAL-ing
  `Town/Angler.get("global_position")` after each run. Expect ~12.8 m vs ~23.0 m of travel
  in the 4 s window (reviewer run before the KeyBot fix measured 12.85 m twice: no sprint
  was held, so the second run re-measured walking).

## P1: town under 900,000 primitives via visibility ranges (wired `c6a9346`)

- Before: the m23 plaza frame measured **991,738 primitives** (ROADMAP queue says
  "now 991,777"; the m24 note measured 991,738 at the same frame) — over the new
  **900,000** target while staying under the 1,000,000 cap. No trees may be removed
  [Topher], so the fix is distance culling, not deletion.
- `AreaBase._apply_visibility_range()` (town only) sets `visibility_range_end` +
  `vis_fade_margin_m: 4.0` with `VISIBILITY_RANGE_FADE_SELF` so nothing pops. Ranges from
  `data/tuning.json`: `prop_vis_range_m: 34.0` (non-tree props), `tree_vis_range_m: 46.0`
  (tree props `t_*` >= 4 m tall), `lot_vis_range_m: 52.0` (all lot buildings, including
  box-placeholder lots).
- After-state measurement: `tests/scenarios/m25_blur_and_shops.json` ends at the central
  plaza and EVALs `Town.perf_summary()` — CHANGED, not run by this job; the printed
  `primitives` is the number to compare against 900,000.

## P1: HOUSE roof foreground blur in `05_shrine_hill.png` — root cause and fix

- **Root cause.** The m23 view `05_shrine_hill` stands the angler at `[-37.89, 1.64, -14.5]`
  on the shrine hill. The fixed town camera sits `cam_base_offset_y 6.4` / `cam_base_offset_z
  9.2` behind the angler, i.e. around `[-37.9, ~8, ~-5.3]` — **inside the horizontal
  footprint of the HOUSE lot** (`[-35.56, 0.4, -7.04]`, 9.9 x 9.2 m, 6 m tall, `b_house_b`).
  The HOUSE roof therefore sits between lens and subject, a few metres from the camera and
  inside the near-DOF blur band, and rendered as the soft dark smear over ~40% of the frame
  (ROADMAP: "the foreground blur smear still covers about 40% of frame 05").
- **Fix (`c6a9346`).** Town lots now go through `_apply_near_cam_fade(holder)` plus the
  lot visibility range, and `_wrap_occlusion_material()` stamps `near_cam_fade_dist: 9.0` /
  `near_cam_fade_band_m: 2.5` on **every** wrapped town material (buildings included), so a
  roof within 9 m of the camera dithers out instead of smearing. Trees got the same
  treatment in m24 (`near_cam_fade: true` + `tree_near_cam_fade_m: 9.0`).
- **Verification (eyes needed, UNVERIFIED here).** `tests/scenarios/m25_blur_and_shops.json`
  re-shoots `05_shrine_hill` and `05b_shrine_hill_west` at the same positions plus three
  crown-blocking views (`06/07/08_tree_crown_a/b/c`): the angler stands ~6.5-7.5 m **north**
  (-z) of a cedar (`[-46, -27]`, angler `[-46, -33.5]`), willow (`t_willow_b [-55, 3]`,
  angler `[-55, -4]`) and maple (`[-28, -13]`, angler `[-28, -19.5]`), so the camera (9.2 m
  south of the angler) looks straight through the crown, which sits ~2.7-3.5 m from the lens
  — well inside the 9 m near-cam fade. (First draft placed the angler 3.5 m *south* of each
  tree, putting the crown ~12.7 m from the lens and outside the fade; corrected.)
  Open those frames before closing the ROADMAP item.

## P2: shrine + cart reinstalls (commit `3cd5c0d`, merged 2026-12-13)

- The P2 asset fixes from `ASSET-REQUESTS/20261213-m24b-asset-fixes-2.md` (TRELLIS
  pixelified v2, Claude) are reinstalled into the game:
  - `b_shrine_hall.glb` — **base darken** (the m23 note logged the shrine as "a big flat
    pale panel plus near-black roof planes"; 6000 tris).
  - `p_cart_sacks_a.glb` — **front blob cut** (3654 tris); this is the cart in
    `04d_market_sack_cart`.
- Both were installed with `tools/model-install --external` (`.source.json` records origin
  path + sha256). ROADMAP still lists the P2 item unchecked; the reinstall itself is in —
  what remains is opening `05/05b/04d` in `m25_blur_and_shops.json` to confirm the darker
  base and the cut read at game light (UNVERIFIED, no vision pass on this job).

## Checks

- The fix-up job ran, headless: `TEST_ONLY=tests/test_eco_bite_area.gd` and
  `TEST_ONLY=tests/test_m25_retire_and_budget.gd` (rerun after the reviewer fix: no
  `missing file` notes from `ecology.gd` anymore), plus `test -e` on all four delivered
  files. No gshot run: the scenarios are still the verification for other jobs.
- Labels: scenarios = **CHANGED** (edited, reasoned about, not run); this note +
  `game/scripts/world/ecology.gd` = **TESTED** for the ecology resolver via the two
  headless test files above (no frame opened: no vision pass on this job). The primitive
  count, sprint timing and blur-fix claims are **NOT A BUG** notes from commits/data
  unless a future run prints otherwise.

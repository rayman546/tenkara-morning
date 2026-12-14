# Town M23: pond footbridge + nature/shrine/street dressing (2026-12-13, crew: tomato)

Pillars: 3 "A diorama at dawn", 5 "Unhurried, never punished". Data-only job: `data/areas/town.json`
gained one `bridges` entry, 60 new `props` (80 total; the 20 T3b barrier props are untouched) and 5
warm `lights`; the scenario `tests/scenarios/town_m23_bridge_dressing.json` crosses the bridge and
shoots the dressing. No script, test or model file was touched.

## What was placed (town.json)

- `bridges`: `pond_inlet` = `p_footbridge_walk.glb` at `[-47.0, 0.24, 6.5]`, rot 0, length 6.02,
  width 1.7, deck_height 0.28, ramp_len 1.3 (deck top 0.52 m over the inlet; AreaGeo walks it both
  ways: the angler walks south in 02 and north in 03).
- Nature (17 trees/shrubs + 5 cattails): cedars `t_cedar_a/b` 12 m x5 (NW hill -46,-27 / -33,-24;
  west of the pond -56,-10 / -53,10 / -54,16), **east perimeter 48,-22 and 47,24**, maples
  `t_maple_a/b` 6 m x3 (-50,-7 / -28,-13 / **52,-44**), willows `t_willow_a/b` 8 m x4 (pond banks
  -44,25 / -38,26 / -52,22 / -55,3), shrubs `t_shrub_a/b` 1.2 m x6 (-38.2,-2.6 / -31.5,-11.5 /
  -39.5,-2.5 / 5,30 / **30,-14** / **14,-48**), cattails `t_cattail_a` 1.4 m x5 on the pond rim
  (-46,3.5 / -44,3.2 / -30,3.2 / -24,3.4 / -30,26). The east/north entries (bold) are the ones added
  after the review: everything else sat at x <= -28, so the L1-L9 side (x > 25) had no trees at all.
  Sinks: cedars -0.19/-0.22, maples -0.15, willows -0.16 (the -0.02 x height rule from
  town-m23-nature-orientations.md).
- Shrine: `b_shrine_hall` 4.5 m, rot_y 90 (cream facade panel toward the west approach), y_offset
  -0.18 at `[-37.89, 1.64, -18.18]` (NW hill).
- Stone walls `w_stone_wall_a` 0.9 m, y_offset -0.18, x4 flanking the T3b barrier clusters
  (-6,-50 rot 90 / -4.4,48.5 rot 90 / 36.5,-32.9 rot 45 / -36.9,32.4 rot 45).
- Sack carts `p_cart_sacks_a/b` 1.3 m x3: two by L12 Fish Market (**-27,-4** rot 90 / -16.5,-12 rot
  20), one at the plaza edge (13.5,9.5 rot 200).
- Street: picket `p_fence_picket` 0.95 m (y_offset -0.20) x3 + rail `p_fence_rail` 1.1 m x2 at lot
  edges (-35.5,-12.2 / -41.2,-7 / 7.8,28.4 / 12.9,22.8 / **25.3,-44.5**); flowerbeds `p_flowerbed`
  0.6 m x3 (-38,-1.4 / -33.2,-1.4 / 20.5,-33.5); vegbeds `p_vegbed_a/b` 0.5/0.45 m x4 (**-41.5,-13**
  / **-29.5,-13.5** / 2.5,32 / 13.5,35.4); lampposts `p_lamppost` 3.2 m x5 with matching `lights`
  (OmniLight3D, y 3.0, colour [1.0,0.82,0.55], energy 2.2, range 7.0) at (6,2.6) (-6,-2.6)
  (2.6,-14) (-2.6,14) (10,-2.6); plaza edge: `b_busstop` 2.6 m (13,-8), `p_vending` 1.8 m
  (-12,-8.5), `p_postbox` 1.5 m (-9.5,-13.5), `p_bins` 0.9 m (-6,12); `p_bicycle` 1.05 m x2
  (4.5,18 / 22.5,-29.5) and `p_laundry_pole` 1.9 m x2 (**13.6,29** / 30.5,26.5).
- Every new prop is `solid: false`; all 16 `Door_*` sockets, the eight roads and the plaza centre are
  clear (checked against the town height grid: no prop in a water cell, none within 1.8 m of a door,
  none on a road centreline).
- **Lot-pad edge vs inside:** after the review, six props that sat *inside* a lot rectangle were
  nudged outside it — `p_fence_picket` 25.3,-40.6 -> 25.3,-44.5 (was 0.85 m inside L3),
  `p_vegbed_a` -39.5,-10.5 -> -41.5,-13 (1.01 m inside HOUSE), `p_vegbed_b` -31.6,-10.5 ->
  -29.5,-13.5 (0.99 m), `p_laundry_pole` 11.5,26.5 -> 13.6,29 (0.91 m inside L8), `w_stone_wall_a`
  -4.2,-48.4 -> -6,-50 (0.21 m inside L15), `p_cart_sacks_a` -23.5,-2.6 -> -27,-4 (0.09 m inside
  L12). Two of them are now in shots: the cart in **04d** and the laundry pole in **04e**.
  Four props are still *deliberately* on a pad, at its edge, on purpose: the three `t_shrub_a/b`
  hydrangeas at (-38.2,-2.6), (-31.5,-11.5), (-39.5,-2.5) and the two `p_flowerbed` at (-38,-1.4) /
  (-33.2,-1.4) are the angler's own garden on the HOUSE pad - that is what **06** is shooting.
  `t_shrub_b` (17.5,-11.5) is 0.43 m inside L4; left as-is on purpose (a shrub against the lot wall
  reads as planting, not as an object in the way) and not shown in any frame.

## Frames (12 shots, every one opened)

- **01_bridge_south_approach** (from (-47, 0.3, 12.5), south of the span) - the footbridge is the
  subject, not a sliver: plank deck with visible board seams running away from camera, both log
  railings with posts, the teal pond filling the right half with sparkle, the north-bank landing and
  cattail clumps at the far end, mottled grass in the lower half. A dark near-camera canopy eats the
  lower-left corner (near-field DOF, pre-existing town look).
- **02_bridge_mid_deck** (one `move_up` of 1.4 s) - the angler stands on the deck between the rails,
  feet on planks, one square support leg standing in the water below, north bank with cattails and
  the dirt road behind, dark shaded inlet to the left, open pond to the right.
- **03_bridge_north_bank** (a second `move_up` of 1.6 s) - she is across: standing on the north bank
  at the water's edge, the dirt road band raking with long dawn shadows behind her, cattail clumps at
  her right, bridge structure entering from the lower left, pond bottom-right.
- **04_plaza_street_dressing** (from (-8, 0.3, -6)) - the vending machine is in shot: a pale cabinet
  with an orange door stripe standing on the grass at the left, its shadow raking across the plaza
  flagstones, the red postbox at the top-centre on the cobbled path, the north-south road running up
  the frame. A soft DOF mass covers the lower-right ~25% (a near-camera prop, not the props in shot).
  `Town.perf_summary()` at this frame: **draw_calls 141** (budget 450), primitives 952094, fps 95.
- **04b_plaza_busstop_lampposts** (from (8, 0.3, -1)) - two lampposts are in frame: the near one with
  a turned wooden post and a dark lantern head (unlit at 06:30 dawn - the OmniLight does the work,
  not an emissive), a second post 3 m behind-left, and the bus stop shelter at the top-right with its
  washed-out bench. Long lamppost shadows cross the flagstones; a DOF mass covers the lower-left
  ~20%.
- **04c_plaza_bins_lamp_bicycle** (from (0, 0.3, 23)) - the two white `p_bins` at the top-left, a
  lamppost beside them, the north-south road running up the centre in sun and shade, and the
  `p_bicycle` at the top-right leaning against the plaza edge (dark spindly silhouette, wheels thin
  as the manifest warned).
- **04d_market_sack_cart** (from (-23, 0.3, -1)) - the `p_cart_sacks_a` at (-27,-4) is in shot at the
  left: two-wheeled cart, grey sack load, standing on the grass beside the fish market's stone apron,
  with the market stalls, produce crates and a vendor's figure to the right, dirt road across the
  bottom.
- **04e_resident_lane_laundry** (from (13.6, 0.3, 23)) - the resident lane: the `p_laundry_pole`
  immediately left of the angler (thin post with lines and hanging cloth - reads thin, as flagged),
  a house wall and porch at the left, cobbled lot strip under it, grass and the dirt road across the
  top-right, a DOF mass at the lower left.
- **05_shrine_hill** (from (-37.89, 1.64, -14.5), 3.7 m south of the hall) - the hall fills the top
  of the frame: dark roof planes over a large pale cream facade panel, its shadowed plinth meeting the
  stone-paved hill pad the angler stands on, grass and dark tree shade around. **The roof ridge is
  cut by the top edge.**
- **05b_shrine_hill_west** (from (-41, 0.4, -16), 5.5 m west of the hall) - the same hall from the
  approach side: dark hipped roof planes, the pale facade panel with a dark frame, the eave band and
  the dark plinth under it, the stone pad to its right, the angler standing on the grass left of it.
  **The ridge is again at/over the top edge.** The camera is fixed for the whole game (~5.7 m up,
  ~9 m back, ~31 deg down, no per-shot aim or FOV knob in this job's file list), and at 5.5 m a 4.5 m
  hall cannot fit; at 8-14 m it does fit but shrinks into an unlit dark mass behind the hill trees
  (tried -46,-17.5 / -48,-19 / -50,-17 / -52,-20 / -44,-15, all worse). What these two frames prove
  is the placement and the sink: the pad edge, the plinth and the wall/eave band are all in frame and
  nothing floats - no gap under the hall, no slab popping through the grass.
- **06_house_gardens** (from (-35.56, 0.3, -0.9)) - the angler's house: wooden porch with sacks and
  jars, stone lot pad, two pink hydrangea shrubs to her left, the two `p_flowerbed` planters flanking
  her on the grass strip (grey stone rims, red/yellow flower heads, dark soil), dirt road below, long
  lamppost shadows at the right. The dark slatted object at the upper left is `p_fence_rail` at
  (-41.2,-7): from this camera it reads as a dark rack rather than a fence. The `p_vegbed_a/b`
  (moved to -41.5,-13 / -29.5,-13.5) are behind the house and out of this frame.
- **07_east_perimeter_trees** (from (43, 0.3, -18)) - the new east perimeter cedar `t_cedar_a` at
  (48,-22): flared trunk with root plates and dark faceted canopy planes filling the top-right, its
  shadow raking down-left across open mottled grass, no lot in sight - the bare stretch this frame
  used to be.

## Observed asset flaws / notes

- Near-field DOF in town is aggressive: any prop within ~5 m of the fixed camera becomes a soft mass
  eating 20-25% of a frame (01, 04, 04b, 04e, 05, 05b, 06). Pre-existing town look (the same masses
  appear in pre-dressing town frames); shot positions were chosen to keep it out of the props being
  proved.
- `b_shrine_hall` reads as a big flat pale panel plus near-black roof planes from every approach the
  camera can reach; the roof ridge does not fit at legible range (see 05/05b). Manifest-documented:
  no entrance steps, TRELLIS unit-height caveat.
- `p_lamppost` has no emissive lantern (manifest), so at 06:30 the head is a dark shape; the added
  OmniLight3D is the only light source. Poles are 1-2 px wide at plaza range and vanish against
  flagstones unless the camera is within ~5 m.
- `p_fence_rail` is too dark/thin to read as a fence from the game camera (06); the same model is
  legible in 04e.
- `p_bicycle` wheels and `p_laundry_pole` uprights are hairline-thin (04c, 04e), matching the
  manifest's "thin props are 1-2 px".
- `p_vending` front panel, cattail grey-white base tufts, and the washed-out busstop bench all read
  as the manifests described; none looked broken in-frame.
- No z-fighting, floating props or sunken bushes in any of the 12 frames; the -0.15..-0.22 sinks do
  not pop any root plate out of the ground.

## Checks run (all from the project root)

- `TEST_ONLY=test_town_bridge_dressing.gd,test_town_barriers.gd,test_town_buildings.gd,test_scene_budgets.gd
  godot --headless --path . -s tests/run_tests.gd` -> **12 passed, 0 failed**, no SCRIPT ERROR
  (includes `test_town_scene_total_triangles_under_one_million`).
- full suite `godot --headless --path . -s tests/run_tests.gd` -> **282 passed, 0 failed**.
- `tools/crew-check gshot tests/scenarios/town_m23_bridge_dressing.json --fast --expect area_id:town`
  -> **CREW-CHECK PASS**, 12 SHOT lines, `draw_calls 141.0` (<= 450).
- `tools/frame-diff tests/golden/look shots/m23_golden` -> **FRAME-DIFF OK** for golden_hub_idle,
  golden_pond_idle, golden_stream_idle, golden_stream_drift: mean 0.000, changed px 0 each.
- UNVERIFIED: nothing; every frame listed above was opened from the run in `.crew-scratch/final/`.
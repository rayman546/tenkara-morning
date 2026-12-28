# Heron Reach (reed_marsh) — both-views scenery lock

Job `heron-both-views` (rev 2). Data-only pass over `data/areas/reed_marsh.json` for the three locked
views (walk, mid-swing, 45° fishing). Evidence: `tools/two-view reed_marsh` at seven spots — bank
(-5, 5.5), pier (-5, 0), east (12, 5.5), south (8, 5.5), plus far (0, -12), west (-11, 5.5) and
south-edge (0, 13) — 21 before frames and 21 after frames in `shots/heron-both-views/` (not
committed); every frame opened. No lanes, spawns, exits, water rects, walk bounds, light settings,
look keys or shaders touched.

## 1. Void / floating edges in any frame

**Not observed.** All before frames were opened: no see-through backfaces, no floating slabs, no
grey voids. The dark wall on the east/south frames is the shaded NE hillside (`tp_rock_tile`
cliff), solid; the west stone wall is the far-bank terrain wall. No data change made. If a void
appears at a spot not rendered here, it is terrain/apron mesh territory (code), not prop data.

## 2. Scenery over the angler or fished water in mid/fishing frames

**Final state (data):**

- The trail-lantern post sits at its original main position: prop `(-8, 0.55, 5)` and light
  `lantern_a` `(-8.268, 2.009, 5)`. The earlier pass-1 move to z 7 was rejected after opening the
  frames: at z 7 the post stands in front of the walking camera as a blurred smear
  (`shots/heron-fix/bank/reed_marsh_walk.png` vs the rejected rev). Back at z 5 the lantern renders
  as a fairly large bright orb/halo — on the left in the bank frames (the upright object there is
  the lantern post itself: top board + hanging glowing orb) and near the bridge in the west frames:
  a bright glow beside the path, clear of the camera in all six
  `shots/heron-fix/{bank,west}/reed_marsh_*.png` frames; the glow touching open water in the
  bank fishing view is accepted as-is.
- Rev 2's six `fern_clump.glb` removals are kept: `(7.75, 5.75)`, `(8.25, 5.0)`, `(8.25, 6.0)`,
  `(9.0, 5.75)` (south) and `(10.75, 5.75)`, `(11.0, 6.5)` (east). The bank and west frames
  confirm the fern band sits beside the angler, boots and legs clear; no clump between camera and
  angler in any of the six frames.

**Not fixable in data:** the soft blurred corner blobs in the pier fishing frame are the DOF near
band on the shore grass (look/dof code), not a prop.

## 3. Faint seam on the south apron

**Reproduced at the south-edge spot; not fixable in data.** The four original cameras put the
z = 14 apron junction behind them, so rev 1's "no seam" proved nothing. Rev 2 rendered
`before/southedge` and `after/southedge` at (0, 13): the walking view shows no seam (camera on the
apron looking north), but mid and fishing show a dark horizontal band with a thin bright line
across the frame at the terrain/apron junction behind the angler
(`after/southedge/reed_marsh_mid.png`, `after/southedge/reed_marsh_fishing.png`). The seam is the
first-row discontinuity of the apron mesh, not a data defect: `AreaBase._build_edge_aprons()` /
`_build_edge_apron()` in `game/scripts/area_base.gd` (~L4656–4760) build the `EdgeApron_s`
MeshInstance3D from SurfaceTool rows whose edge heights come from `_edge_apron_edge_height()`,
shaded by the `_apron_shader` double-sided copy of `terrain_tile.gdshader`. Removing the band needs
code (weld/blended normals + heights across the terrain-row/apron-row junction); no apron setting
(`metres`, sides, tile) changes it. `edge_apron` left as-is (`tests/test_edge_apron.gd` asserts
sides w/e/s).

## 4. Upright object next to the water that reads as a line from above

**Resolved — signpost kept, lantern at its main spot.**

- The **west signpost** `signpost_w.glb` at (-12.5, 6.0) is wayfinding, not clutter: the
  `signposts` entry is back to its main model `signpost_w.glb` (the rev's fern-clump swap is
  reverted). `shots/heron-fix/west/reed_marsh_{walk,mid,fishing}.png` show the two-armed wooden
  signpost in the foreground left by the path with the "E travel to Circumference Pond" prompt;
  the arrow-board signpost is only visible in the west frames — in the bank frames the upright
  object on the left is the trail-lantern post, not the signpost.
- The **trail-lantern post** (`trail_lantern.glb`) is back at its main position z 5 (§2): in the
  west frames it stands right of the angler near the footbridge with its bright glow, signpost
  foreground left with the prompt; in the bank frames it is the upright object on the left (top
  board + hanging glowing orb), clear of the walking camera, not a smear.

No flat card prop exists in this area's data (props are only fern/cattail/boulder/flowerbed
clumps, boulders and the lantern), so no billboard card needed removing.

## Checks

- `godot --headless --path . -s tests/run_tests.gd` → `932 passed, 0 failed`, no `SCRIPT ERROR`.
- `TEST_ONLY=test_reed_marsh.gd` → 8 passed, 0 failed; `TEST_ONLY=test_edge_apron.gd` → 10 passed,
  0 failed.
- After frames re-rendered for all seven spots and opened (21 frames).

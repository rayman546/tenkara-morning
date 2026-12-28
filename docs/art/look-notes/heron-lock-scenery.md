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

**Fixed (data), two parts.**

- Pass 1: the trail-lantern post stood at the water's edge with its glow blob over open water in
  the bank fishing view. Prop `(-8, 0.55, 5)` → `(-8, 0.55, 7)` and light `lantern_a`
  `(-8.268, 2.009, 5)` → `(-8.268, 2.009, 7)` (same delta, ground flat 0.55, light stays within
  2.5 m of the prop per `tests/test_reed_marsh.gd`).
- Rev 2: `fern_clump.glb` props between the camera and the angler buried his legs/feet at the
  south and east spots. Removed six data props: `(7.75, 5.75)`, `(8.25, 5.0)`, `(8.25, 6.0)`,
  `(9.0, 5.75)` (south) and `(10.75, 5.75)`, `(11.0, 6.5)` (east). After frames confirm:
  `after/south/reed_marsh_{mid,fishing}.png` and `after/east/reed_marsh_{mid,fishing}.png` show
  boots and legs clear of clumps; the remaining fern band sits beside, not in front of, the angler.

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

**Resolved — two objects, both named.**

- The upright line at the water's edge in the bank views is the **trail-lantern post**
  (`before/bank/reed_marsh_walk.png`, `before/bank/reed_marsh_fishing.png`); moved inland in §2.
- The **signpost board** `signpost_w.glb` at (-12.5, 6.0) is the other upright object, visible in
  `before/west/reed_marsh_{walk,mid,fishing}.png`. Per the brief it is swapped for an existing
  clump: the `signposts` entry keeps its id/targets (required by `tests/test_zone_wiring.gd`) but
  `model` is now `fern_clump.glb`. `after/west/reed_marsh_walk.png` shows the fern clump in its
  place; the exit prompt stays because it is driven by `exits`, not the prop.

No flat card prop exists in this area's data (props are only fern/cattail/boulder/flowerbed
clumps, boulders and the lantern), so no billboard card needed removing.

## Checks

- `godot --headless --path . -s tests/run_tests.gd` → `932 passed, 0 failed`, no `SCRIPT ERROR`.
- `TEST_ONLY=test_reed_marsh.gd` → 8 passed, 0 failed; `TEST_ONLY=test_edge_apron.gd` → 10 passed,
  0 failed.
- After frames re-rendered for all seven spots and opened (21 frames).

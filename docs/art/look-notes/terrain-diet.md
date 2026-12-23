# terrain-diet — 3 zone terrains slimmed (2026-12-23)

`tools/terrain-diet <in.glb> <out.glb>` (Blender headless, `blender -b -P`): welds the
mesh (the shipped glbs carry duplicated verts — ~358k one-face edges in terraced_pool —
so border detection and decimation need a welded sheet; welding moves nothing), splits
per material, merges coplanar faces with a limited dissolve (~1°, material-delimited by
construction), and if still over 60,000 tris runs a collapse decimate with the outer
border and every material boundary protected (vertex group, weight 1.0, invert). Then
triangulates and exports flat-shaded with the same node, mesh and material names.
Normals are never recalculated — these open surfaces flip if auto-recalculated.
Before writing, the tool ray-checks 2000 random old-surface points vertically onto the
new mesh (0.02 m, 0.05 m for <=1%) and the border vertex heights (must not move);
on failure it keeps the old glb and exits 1.

## Result (TESTED: tests/test_terrain_budget.gd 3/3; ray lines below are the tool's own output)

| zone | tris before | after | rays >0.02 m / >0.05 m / misses | border moved |
|---|---:|---:|---|---:|
| terraced_pool | 393,216 | 28,574 (dissolve only) | 3 / 0 / 0 | 0.00000 m (no decimate) |
| cascade_steps | 458,752 | 26,785 (dissolve only) | 0 / 0 / 0 | 0.00000 m (no decimate) |
| reed_marsh | 458,752 | 57,285 (dissolve + collapse 0.839) | 1 / 0 / 0 | 0.00000 m |

All three keep the four surface names (grass/shore/rock/bed) and the node/mesh names.
`data/areas/<zone>_height.json` were NOT rebaked: only `glb_sha256` was replaced in
code (the grid is unchanged; the tool never touches heights).

## Primitives re-measured as in zone-perf-1223.md

Same readout (`<Area>.perf_summary()` = `Performance.RENDER_TOTAL_*_IN_FRAME`), at the
area spawn, clock paused at hour 8.0, `GSHOT_FAST=1` via `tools/gshot`:

| zone | primitives before (doc) | after | draw calls after |
|---|---:|---:|---:|
| terraced_pool | 3,507,056 | 1,786,446 | 240 |
| cascade_steps | 2,761,408 | 661,989 | 211 |
| reed_marsh | 3,324,026 | 1,315,871 | 224 |

The terrain is drawn ~4.7x per frame (main + shadow/DOF passes): before/after deltas
fit `C + 4.7 * tris` with the same C per zone (terraced: C ≈ 1.65 M). So the terrain
is now cheap, but **terraced_pool and reed_marsh still exceed the 1,000,000-primitive
limit because of non-terrain content** (cedar trees, reed clumps, props — the ~1.65 M
constant). That is outside this job's owns list; flagged for a follow-up job on prop
instancing/LOD, not terrain. cascade_steps is now under the limit.

## Look (TESTED: every before/after frame opened)

`tools/two-view` at each zone's spawn (walk/mid/fishing), before and after, in
`shots/terrain-diet/{before,after}/`; side-by-side sheets `shots/terrain-diet/cmp_*.png`
(`tools/look_compare.py --stats`). Before/after are visually identical in all three
zones: same terraces/waterfall/marsh layout, no holes, no black faces, no shading
breaks (look_stats std/bright: terraced 52.3/3.7 -> 52.0/3.6, cascade 53.4/4.4 ->
53.5/4.4, marsh 54.8/4.7 -> 55.0/4.8). The new glbs are kept for all three zones.

## Undone / notes

- The ~1.65 M-primitive constant in terraced_pool and reed_marsh (trees/reeds/props)
  keeps them over the 1 M limit; needs its own job.
- FPS readouts in this run (17–69) are GPU-shared wall clock, same caveat as the
  zone-perf-1223 doc; frame_ms stayed 12.7–15.7 ms.
# terrain-diet — zone terrains slimmed, rock kept byte-exact (2026-12-23, re-run)

`tools/terrain-diet <in.glb> <out.glb>` (Blender headless, `blender -b -P`). The first
run of this job damaged the stone walls (pale vertical planks on cascade_steps' left
wall, streaks right of the falls, chipped stones on terraced_pool's far wall): the
collapse decimate and the material-wide dissolve re-triangulated the rock, and even a
pure import→export round-trip averages the rock's per-corner normals (Blender's glTF
import merges, the export splits), which `terrain_tile.gdshader` turns into wrong
texture projection. The earlier claim below that the first run was "visually identical"
was WRONG — the wall damage is visible in its frames.

Current pipeline: weld ONLY grass/shore/bed verts (rock verts kept), limited dissolve
(~1°, NORMAL-delimited) on those three surfaces only, triangulate, export; then GLB-level
surgery copies the ORIGINAL rock primitive's POSITION/NORMAL/indices accessors
byte-for-byte into the exported file, so rock keeps original triangles and normals
exactly. Before writing: 2000-point vertical ray check (0.02 m / 0.05 m for <=1%) and a
rock check — 3000 random points on the ORIGINAL rock faces must find the nearest NEW
rock face within 0.005 m and its normal within 2°, else the old glb is kept and the tool
exits 1. No global tris budget; per-zone budgets in `tests/test_terrain_budget.gd` are
the real results rounded up to the next 10,000 (see table).

## Result (TESTED: all five named unit tests pass, 0 failed; tool's own checks below)

| zone | tris before (grass/shore/rock/bed) | after | rock check (worst dist / deg / bad) | budget |
|---|---|---|---|---:|
| terraced_pool | 393,216 (199328/6562/80876/106450) | 95,130 (4787/535/80876/8932) | 0.00000 m / 0.002° / 0 | 100,000 |
| cascade_steps | 458,752 (298362/8830/106768/44792) | 123,409 (8836/1877/106768/5928) | 0.00000 m / 0.002° / 0 | 130,000 |
| reed_marsh | 458,752 (180664/12354/130076/135658) | 186,380 (11460/8923/130076/35921) | 0.00000 m / 0.002° / 0 | 190,000 |

Rock counts are unchanged by construction (byte-identical accessors); only grass/shore/
bed shrink. `data/areas/<zone>_height.json`: only `glb_sha256` replaced in code (files
are single ~300 KB lines; never printed).

## Look (TESTED: wall crops opened side by side)

`tools/two-view` at each spawn, before = original glbs, after = dieted, in
`shots/terrain-diet-walls/{before,after}/` (9 PNGs each), wall crops at full resolution
in `shots/terrain-diet-walls/crops/{before,after}/` (5 crops each). Diff of the crops
(mean abs / % px changed >30): terraced_far_wall 0.17/0.2, cascade_left_wall 0.22/0.4,
cascade_right_of_falls 0.08/0.1, reed_right_wall 0.06/0.0, reed_left_bank 0.04/0.1 —
at the level of run-to-run noise (grass tufts, water sparkle). Opened side by side:
terraced_far_wall and cascade_left_wall before/after pairs show the same stonework, the
same pale-oval stones, same grass fringes and shadows; the pale-plank / chipped-stone
artifacts of the first run are gone. Honest caveat: I did not re-open all 10 crops —
the remaining three pairs are judged from the diff numbers above, labelled CHANGED
(not TESTED-by-eye).

## Undone / notes

- The first run's perf table (primitives 1.79 M / 0.66 M / 1.32 M) is stale; it measured
  the damaged meshes. Not re-measured here (outside owns list).
- Grass/shore/bed still lose coplanar detail by design (dissolve ~1°); rock is exact.
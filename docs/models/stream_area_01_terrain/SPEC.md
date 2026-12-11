# stream_area_01_terrain: the new stream area's ground (m7)

The base terrain shell for the new stream area (`stream2`): walkable near bank, a gravel casting spit, a
two-level stream channel (upper run, riffle, lower pool), a rock cut-cliff and two grassy terraces behind it.
NO rocks, trees, water, props in this model: those are placed separately later. The game does not use this
model yet (m8 makes it playable), so nothing in `game/` changes in m7.

Source: Topher's Gemini spec (2026-12-11), with the numbers made consistent (Gemini's trail and spit
overlapped, so the angler spawned inside the trail) and checked: `checks.json` here is the contract.

- **blendkit:** category `terrain_piece`, model dir `assets-src/models/stream_area_01_terrain/`, 4 review passes.
- **Axes:** Blender metres. +X = right/downstream, +Y = away from the camera (toward the far bank), +Z = up.
  Origin (0,0,0) = centre of the lower pool at the lower water surface. `b.finish(origin=(0, 0, 0))`.
- **Size:** exactly 36 m (X -18..18) by 28 m (Y -14..14); Z from -1.5 (skirt bottom) to 4.2-4.8 (tier 2 top).
- **Budget:** 1800-3500 triangles, exactly 4 materials.
- **Camera:** 3/4 view from the -Y side, about 31 degrees down. At the default zoom the angler (1.75 m) is about
  215 px tall: about 120 px per metre. A 2 m texture tile covers about 240 px.

## Layout (top view: layout.png)

![layout](layout.png)

| Region | Outline (X, Y in m) | Top height Z | Material |
|---|---|---|---|
| Foreground lip | X -18..18, Y -14..-11.5 | falls from 1.10 (at Y -11.5) to 0.90 (at Y -14) | grass |
| Trail terrace | X -18..18, Y -11.5 up to the near edge: Y -3.2 for X < -3; Y -8.5 for X -3..11; Y -5.6 for X > 11 | 1.10 flat | grass top, rock sides |
| Gravel spit | X -3..11, Y -8.5..-2.5 | 0.25 flat | gravel |
| Spit water edge | along Y -2.5, X -3..11 | bevels down about 30 degrees from 0.25 into the pool | gravel |
| Ramp | X 4..7, from Y -8.5 (z 1.10, exactly at the trail edge) to Y -5.5 (z 0.25) | slope about 16 degrees, max 20 | gravel |
| Upper run (stream bed) | X -18..-5, Y -3.2..4.6 | bed 0.15-0.35 (deepest in the middle); water plane later at 0.55 | bed |
| Riffle | X -5..-1.8, same Y | 3 shelves stepping down left to right: about 0.35, 0.10, -0.15 | bed |
| Lower pool (bed) | X -1.8..18, from the near edge (spit / trail) to Y 4.6 | -0.20 at the sides, -0.95 in the middle (Y about 0); water later at 0 | bed |
| Cut cliff | X -18..18, Y 4.6..8.5 | face rises from the water, top 1.8-2.4 (varies along X) | rock |
| Tier 1 | X -18..18, Y 8.5..11 | 2.40 flat | grass top, rock sides |
| Tier 2 | X -18..18, Y 11..14 | 4.2-4.8, stepping along X | grass top, rock sides |
| Skirt | all four outer sides | every block goes down to Z -1.5: the sides read as a solid diorama block | rock (bed in the channel cross-section) |

The flat walk areas are measured, so keep them flat. Edges that are not measured (cliff faces, tier fronts, the
spit's water edge, riser outlines) should be irregular and faceted in job 2.

## Sockets (`b.socket(name, at, dir)`, exact)

| Name | at (x, y, z) | dir | Meaning |
|---|---|---|---|
| water_upper_plane | (-11.5, 1.0, 0.55) | (0, 0, 1) | upper water surface height |
| water_riffle_cascade | (-3.4, 0.5, 0.28) | (0, 0, 1) | foam strip over the riffle |
| water_lower_plane | (8.0, 0.0, 0.0) | (0, 0, 1) | lower water surface height |
| spawn_angler_spit | (2.5, -5.0, 0.25) | (0, 1, 0) | angler start, on the spit, facing the water |
| prop_zone_bench_sign | (-6.0, -8.5, 1.10) | (0, 1, 0) | flat spot for a bench/sign |
| exit_upstream | (-17.0, -8.5, 1.10) | (-1, 0, 0) | left area exit |
| exit_downstream | (17.0, -8.5, 1.10) | (1, 0, 0) | right area exit |

Colliders: `b.collider(False)`. The game will collide with the terrain mesh itself (m8). blendkit's box
colliders cannot carry walkable/blocker tags, and the default box would fill the whole 36 x 28 m block.
Tags: `b.tags("terrain", "stream_area_01", "hd2d_diorama", "water_ready", "flow_left_to_right")`.

## Materials (exact lines; names are what the game maps in m8)

    G = b.mat_tex("grass",  "tex_stream_grass_bank", tile=2.0, fallback=(0.14, 0.20, 0.07))
    V = b.mat_tex("gravel", "tex_stream_gravel_bar", tile=2.0, fallback=(0.24, 0.20, 0.13))
    R = b.mat_tex("rock",   "tex_stream_cliff_rock", tile=2.0, fallback=(0.15, 0.14, 0.11))
    C = b.mat_tex("bed",    "tex_stream_bed_cobble", tile=2.0, fallback=(0.05, 0.06, 0.06))

The four textures are already in the blendkit library (made 2026-12-11). Do not run bk-tex.

## Verification

    tools/terrain-check assets-src/models/stream_area_01_terrain/out/draft/stream_area_01_terrain.glb docs/models/stream_area_01_terrain/checks.json

This measures 38 heights, 9 slope lines (walk corridor, ramp, spit, lip) and the 7 sockets against the table
above. It prints one PASS/FAIL line each, with the measured value.

## Deliberate changes from the Gemini spec
- Trail/spit overlap removed: the trail's near edge steps back to Y -8.5 behind the spit, and the ramp starts exactly at it.
- Colliders: the game uses the mesh (see above), not tagged boxes.
- No vertex-colour wear for now: whether the game shows glTF vertex colours is an m8 question.
- Textures: generated at 256 px (not 64) with the prompts in `assets-src/textures/stream2-batch.json`.
  Whether the game uses them or its own ground/rock shaders on these material slots is decided in m8.
- Camera scale is about 120 px/m (Gemini assumed 32).

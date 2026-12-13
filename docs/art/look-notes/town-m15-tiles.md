# Look notes: town m15 tiles (64 px/m master-palette ground tiles)

Job: town-tiles (m15-town-tiles, Pillar 3 "a diorama at dawn"). Cedar Town's baked
terrain (7 glTF materials: grass / road / plaza / pad / shore / rock / bed) now paints
with the ten 64x64 px tiles in `game/assets/textures/tiles/` (installed losslessly from
`trellis-test/out/tiles/tiles_final`, every pixel inside `data/palette_master.gpl`),
through the new world-space shader `game/shaders/terrain_tile.gdshader` (64 px = 1 m,
nearest + repeat, texel-quantized 2-octave value-noise patches, one texture per pixel
so no colour is invented). Town surfaces are wired via `terrain.tiles` in
`data/areas/town.json`; stream2/hub keep their procedural ground shaders (regression
test). Reproduce: `GSHOT_FAST=1 tools/gshot tests/scenarios/town_m15_tiles.json
shots/m15_tiles`.

## Frames (all 6 READ with the image tool)

- `01_spawn_west_road` (-35.56, 0.3, -0.9) — foreground: brown dirt road (road_dirt,
  wheel ruts visible, tilt-shift blur toward the camera); middle band: mottled
  grass_a with grass_b patch blotches; upper: HOUSE lot — pale flag/pad tile with the
  stone-rimmed house porch, barrels and rock garden. No seams, no colour banding; the
  1 m tile scale reads correctly against the 1.75 m angler.
- `02_square_plaza_cobble` (0.0, 0.3, -5.5) — the town square: running-bond plaza_flag
  paving filling the foreground (reads crisp at this scale), grass lawn both sides,
  a dirt road spoke running north away from camera, brown dirt continuing at the very
  top edge. Plaza/dirt border is a clean texel-quantized line.
- `03_pond_edge` (-38.0, 0.3, 3.0) — dirt road band across frame, moss-green grass
  strip, dark shore_mud band at the water edge, then pond water with sun glints
  (pond_bed under the surface reads dark through the tint). House pad + porch upper
  right. Shore transition mud->water looks natural.
- `04_motion_a` (-35.56, 0.3, -0.9) — same framing as 01 (re-teleport check).
- `04_motion_b` (-35.52, 0.3, -0.9) — 0.04 m east of a; angler and long morning
  shadow sit a hair right; ground texture stays locked to the world.
- `04_motion_return` (back at -35.56, 0.3, -0.9) — indistinguishable from 04_motion_a
  except the angler's idle-animation phase.

## Repeat / shimmer check (numbers)

Whole-frame mean per-channel diff (0-255 scale) and count of pixels differing by >16:

| pair | mean | px>16 | read |
|---|---|---|---|
| 04_motion_a vs 04_motion_return | 0.0115 | 76 | texture fully stable on return: no drift, no shimmer accumulation; the 76 px are the angler's idle sway |
| 04_motion_a vs 04_motion_b | 4.1495 | 223188 | the 0.04 m (~1.3 px at ~32 px/m) camera+angler shift: high-frequency tile edges each contribute a hairline diff |

The sharpest evidence against shimmer is the blurred foreground band of the motion
frames: 0 px differ by >16 between a and b at the tile texture there (mean 0.955,
pure smooth blur), and the return matches a to 0.0115 mean. The tile pattern in
`02_square_plaza_cobble` shows no repeating ghost lines at 2x scale; the faint
cross-fade ghosting the tiles README warns about on grass_b/road_dirt_b is not
visible at gameplay camera distance.

## Draw calls

The terrain arrives as ONE MeshInstance3D carrying 7 surfaces, one ShaderMaterial
override each — 7 draw calls for the whole terrain, exactly as
`tests/test_town_tiles.gd::test_town_terrain_maps_seven_materials_in_one_draw_call_each`
asserts (the test runs headless and passes). Rock uses triplanar world-space
sampling (use_triplanar true), road mixes dirt_a/dirt_b patches with the road_cobble
inner radius (18 m around the world origin = the square), grass patches grass_b in.
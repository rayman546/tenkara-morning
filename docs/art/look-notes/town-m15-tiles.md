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

## Detile + spoke UV fix (orchestrator review of m15_tiles round 1)

The round-1 review caught two tiling flaws: (a) `lot_pad` and `grass` showed an
obvious 1 m x 1 m wallpaper grid across large areas; (b) the wheel ruts in
`road_dirt_a/b` (which run along V) crossed the east-west road like railroad ties
and repeated every 1 m. Fix, all in `game/shaders/terrain_tile.gdshader`:

- **`use_detile`** (`grass`, `pad`, `shore`, `rock`, `bed`; FALSE for `plaza` so
  `plaza_flag` keeps its straight running-bond flagstones): warp the texel grid by
  smooth value noise (`q + (vnoise(q*0.85)-0.5, vnoise(q*0.85+19.3,41.7)-0.5)*1.35`,
  cell id `cid = floor(w/1.35)`) into organic curved ~1.35 m patches, rotate each
  patch by 0/90/180/270 deg and add a texel-snapped per-cell offset. Both offsets
  are exact multiples of 1/64 m so every sample still lands on a texel centre
  (nearest stays nearest, no blended colours). Vertical triplanar rock faces keep
  their projection and only take the per-cell snapped offset.
- **`use_spoke_uv`** (`road`, outside the 18 m `inner_radius_m` cobble): pick the
  nearest of the 4 spoke axes `(1,0)`, `(0,1)`, `normalize(1,1)`, `normalize(1,-1)`
  from the texel direction, map `uv = (across, along)` so the ruts run ALONG the
  road, and add a texel-snapped phase shift on V per irregular ~1.8 m segment
  (`seg = floor(along*0.55 + (n-0.5)*1.4)`) so the rut pattern does not repeat
  every 1 m. `road_cobble` inside the radius stays on plain `world_pos.xz`.

Re-run: `GSHOT_FAST=1 tools/gshot tests/scenarios/town_m15_tiles.json
shots/m15_tiles_v2` (all 6 frames READ):

- `01_spawn_west_road` — the house pad is now an irregular patchwork of ~1.4 m
  lot_pad patches (curved boundaries, no straight grid lines anywhere); the grass
  band is mottled with no 1 m wallpaper; the foreground dirt road shows the ruts
  running ALONG the road with occasional phase steps at segment ends.
- `02_square_plaza_cobble` — plaza_flag keeps its straight running bond (plaza is
  detile-free on purpose); the north dirt spoke keeps ruts along its length; the
  cobble square inside the 18 m radius is unchanged plain-grid.
- `03_pond_edge` — the east-west dirt band now reads as parallel rut lines running
  left-right (was perpendicular railroad ties before); shore_mud and the grass
  strip are organic patches; the mud->water transition is unchanged.
- `04_motion_a/b/return` — same framing as before; ground stays locked to the world.

## Repeat / shimmer check (numbers)

Whole-frame mean per-channel diff (0-255 scale) and count of pixels differing by >16
(re-measured on the m15_tiles_v2 run):

| pair | mean | px>16 | read |
|---|---|---|---|
| 04_motion_a vs 04_motion_return | 0.0119 | 79 | texture fully stable on return: no drift, no shimmer accumulation; the 79 px are the angler's idle sway (round-1 numbers were 0.0115 / 76 — unchanged by detile) |
| 04_motion_a vs 04_motion_b | 3.7582 | 199862 | the 0.04 m camera+angler shift: high-frequency tile edges each contribute a hairline diff (slightly LOWER than round 1's 4.1495 / 223188 — the detile warp spreads the edges) |

The detile/spoke transforms only ever move sampling by whole texels (1/64 m
multiples) and are a pure function of world position, so they add no temporal
component: the return frame matches the first frame to the same noise floor as
before. The golden-area regression (`look_golden_stream/pond/hub` ->
`tools/frame-diff tests/golden/look shots/m15_golden2`) is FRAME-DIFF OK on all
four frames: the terrain_tile shader does not leak outside town.

## Draw calls

The terrain arrives as ONE MeshInstance3D carrying 7 surfaces, one ShaderMaterial
override each — 7 draw calls for the whole terrain, exactly as
`tests/test_town_tiles.gd::test_town_terrain_maps_seven_materials_in_one_draw_call_each`
asserts (the test runs headless and passes). Rock uses triplanar world-space
sampling (use_triplanar true), road mixes dirt_a/dirt_b patches with the road_cobble
inner radius (18 m around the world origin = the square), grass patches grass_b in.
# Occlusion bubble — town t5 look notes (m16-t5)

## What it is
Screen-space dithered cutout so buildings/trees/props never hide the angler.
Two shaders (`game/shaders/occlusion_cutout.gdshader`, `..._double.gdshader`
for cull-disabled materials) share the same fragment:

- Globals `player_world_pos` (vec3) and `occlusion_active` (float), set every
  frame by `AreaBase._update_occlusion_uniform()` (chest height: feet + 0.9 m).
- Only the perspective pass (`PROJECTION_MATRIX[3][3] < 0.5`) is cut; the ortho
  sun-shadow pass keeps full coverage, so shadows stay intact.
- A fragment behind the player (`frag_depth < player_depth - depth_margin_m`,
  0.35 m) inside a screen-space bubble is discarded with a 4x4 Bayer dither;
  the hole tightens toward the bubble centre so the silhouette reads without a
  hard ring.

## Bubble size (m17 bubble-size): ellipse in normalized screen space
The hole is now an ELLIPSE in normalized screen coordinates (x / screen width,
y / screen height — no `VIEWPORT_SIZE` aspect scaling, so it keeps its shape on
any aspect ratio):

```glsl
vec2 d_norm = (f_clip.xy / f_clip.w - p_clip.xy / p_clip.w) * 0.5;
float outer_r = sqrt(clamp(cutout_screen_fraction, 0.01, 0.95) / 3.14159265);
float inner_r = outer_r * clamp(cutout_core_ratio, 0.0, 0.99);
float dist = length(d_norm);
if (dist < outer_r) { /* Bayer-dithered discard, core < inner_r fully clear */ }
```

`pi * outer_r^2 = cutout_screen_fraction`: at 0.40 the hole covers 40 % of the
screen area (outer_r = 0.3568); the clear core is 60 % of the outer semi-axes.
All three sizes are data, not literals — `data/tuning.json`:

- `occlusion_screen_fraction`: 0.40
- `occlusion_core_ratio`: 0.60
- `occlusion_depth_margin_m`: 0.35

`AreaBase._wrap_occlusion_material()` reads them from `Game.tuning` at wrap
time and sets `cutout_screen_fraction` / `cutout_core_ratio` / `depth_margin_m`
on every wrapped material (BaseMaterial3D and fallback paths alike).

## Wiring
`AreaBase._wrap_occlusion_material()` swaps every StandardMaterial3D on lot
holders, GLB/tree/prop holders and box props for a ShaderMaterial carrying
albedo (colour + texture), alpha scissor, roughness, metallic and specular.
Terrain, water, the angler and NPCs are never wrapped. Materials are cached per
original so shared materials stay one pipeline. `apply_season_palette()` keeps
the leaf albedo in sync through the shader.

## What the frames show (gshot, all 5 opened)
- `town_t5_occlusion` 01_behind_fish_market (angler at -20.21, 0.35, -12.6):
  a wide elliptical dithered hole sits centred on the angler in the middle of
  the frame; the dark roof/wall of the fish market fills the corners around it
  and the far grass slope, while the angler stands fully readable inside the
  hole. The ellipse edge cuts cleanly across the wall — no rectangular clipping.
- 02_behind_museum (-11.14, 0.35, -27.8): the museum mass darkens the frame
  edges; the elliptical hole reveals the angler on the stone steps against the
  green bank, sprite fully readable, dither grain only along the hole rim.
- 03_in_front_solid (-20.21, 0.324, -2.11): control frame — nothing between
  camera and angler; the market stalls, awnings and crates are fully solid,
  no holes anywhere, shadow band under the stall unchanged.
- 04_corner_edge (-16.2, 0.35, -11.8, NE corner of the L12 fish market):
  the near corner wall (left/bottom of frame) is dithered away inside the wide
  ellipse and the angler on the stone slab reads through it; the hole boundary
  runs diagonally across the corner without clipping oddly at the screen edge,
  path and second building upper-right stay fully drawn.
- `stream2_t5_occlusion_tree` 01_behind_cedar_tree (-2.9, 2.4, -9.2): the
  cedars directly behind the angler are cut open by the bubble — trunk and
  inner foliage behind him are dithered away so he reads clearly, while the
  flanking tree silhouettes and misty canopy stay intact.
- Perf (`Town.perf_summary()` in the town scenario): `frame_ms` 1091.86 ms
  (GSHOT_FAST uncapped — CPU process time, not a gameplay number), 85 draw
  calls, 816 534 primitives — same primitive count as the un-wrapped build
  (zero added triangles; the cutout is fragment-side only).

## Lighting parity (fixed 2026-12-13)
The ~8 % darker sun-lit faces came from the light-model default: StandardMaterial3D
uses `diffuse_burley` + `specular_schlick_ggx`, while a custom spatial shader defaults
to `diffuse_lambert`. Both cutout shaders now declare
`render_mode ..., diffuse_burley, specular_schlick_ggx`, which brings them to exact
parity: `golden_hub_idle`, `golden_pond_idle`, `golden_stream_idle` and
`golden_stream_drift` all diff mean 0.000 / 0 px against the goldens with no
tolerance changes (`tools/frame-diff tests/golden/look`).
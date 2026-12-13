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
  default 0.35 m) inside a screen-space bubble (inner 0.11 / outer 0.20 of half
  height) is discarded with a 4x4 Bayer dither; the hole tightens toward the
  bubble centre so the silhouette reads without a hard ring.

## Wiring
`AreaBase._wrap_occlusion_material()` swaps every StandardMaterial3D on lot
holders, GLB/tree/prop holders and box props for a ShaderMaterial carrying
albedo (colour + texture), alpha scissor, roughness, metallic and specular.
Terrain, water, the angler and NPCs are never wrapped. Materials are cached per
original so shared materials stay one pipeline. `apply_season_palette()` keeps
the leaf albedo in sync through the shader.

## What the frames show (gshot, all opened)
- `town_t5_occlusion` (shots 01-03): behind the fish market and the museum the
  roofline/wall fragments around the angler get dithered holes and his sprite
  stays readable; shot 03 (in front, nothing between camera and angler) is a
  solid control frame with no holes. Shadows under the buildings unchanged.
- `stream2_t5_occlusion_tree`: cedars at (-2.9, 0, -9.2) show the bubble on the
  trunk/foliage behind the angler; canopy silhouette intact.
- Perf (`Town.perf_summary()` in the town scenario): 85 draw calls, 816 534
  primitives — same primitive count as the un-wrapped build (zero added
  triangles; the cutout is fragment-side only).

## Known rough edge (hub golden)
`golden_hub_idle.png` diffs mean 0.234 / 530 px (limit 0.05 / 500) with the
wrapped props: a minimal albedo+roughness ShaderMaterial renders sun-lit box
tops ~8 % darker than the identical StandardMaterial3D in this engine build
(engine-side parity gap, reproduced with cutout code removed). Untouched-baseline
hub renders match the golden (0.027 / 0 px), pond and stream goldens pass with
the wrap in place. Needs a tolerance bump or an engine-side fix — not solvable
inside the shader's uniform set.
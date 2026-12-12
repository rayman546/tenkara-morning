# Cedar tree bake-off (m10, 2026-12-11)

Three Gemini art directions for the cedar, built as ONE hero tree each, then compared in stream2 (Topher picks; the winner gets
3 variants and is placed along stream2's far tier). Concept sheet: `docs/models/trees/concept_sheet.jpg` (left to right:
1 HD-2D, 2 Cozy diorama, 3 Retro low-poly; the 1.75 m angler for scale).

Common to all three (blendkit category `foliage`, 3 review passes):
- Blender axes: +Z up, origin at the trunk base centre (Z = 0), the tree faces +Y.
- Flat-shaded chunky facets, nothing under ~3 cm (the camera sees ~32 px per metre from ~11 m at 31 deg pitch).
- Every part touches or overlaps its neighbour: no floating tiers, no gaps between trunk and tiers.
- In-game check: `tools/model-shot <glb> --area stream2 --snap --at "2.4,-1.2;-1.5,-13,30"` (one copy beside the angler
  on the gravel spit for scale, one on the far tier behind the cliff where the tree line will go).

Corrections to the Gemini specs (Claude): build in `assets-src/models/<name>/` (not ~/Games/blender-assets/work); preview in
stream2 not the old stream; the foliage preset caps materials at 3, so Option 2 raises it to 4 in its verify() call; texture
tiling is the `tile=` argument of `b.mat_tex` in the script. All textures already exist in the shared library.

| | Option 1 `cedar_tree_hd2d` | Option 2 `cedar_tree_cozy_diorama` | Option 3 `cedar_tree_retro_lowpoly` |
|---|---|---|---|
| Height / width | 6.4 m / 2.8 m | 5.2 m / 3.0 m | 7.0 m / 2.6 m |
| Tris | 1200-2200 | 600-1200 | 800-1500 |
| Materials | 3 (2 AI textures + 1 flat) | 4 flat colours | 3 (2 procedural textures + 1 flat) |
| Read | ragged drooping bough skirts, bare trunk gap, root buttresses, leaning tip | 4 puffy stacked cushions, stout trunk, moss collar | 6 crisp 12-point star tiers, straight hex trunk, 3 root spurs |

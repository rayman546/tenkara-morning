# Foreground props (m10c, 2026-12-12)

Three foreground framing models for stream2, specced by Gemini from Claude's prompts, built before m11 ("frame the shot")
places them. Each model has its Gemini spec (`<name>_gemini.md`) and a reference image (`<name>_ref.jpg`) in this folder:
READ both. Where this file and a Gemini spec disagree, THIS FILE WINS.

| | `bank_boulders_mossy` | `fern_clump` | `fallen_log_mossy` |
|---|---|---|---|
| blendkit category | `large_prop` (2 reviews) | `foliage` (3 reviews) | `large_prop` (2 reviews) |
| Size | 2.4 x 1.6 x 1.4 m | 0.9 x 0.9 x 0.7 m | 2.8 m long, 0.45 m trunk |
| Tris (brief check) | 150-1200 | 400-1500 | 300-1500 |
| Materials | 3 | 3 | 4 |
| Reference | 3 stepped boulders, moss caps, base stones | 6 serrated fronds + grass blades on a mound | broken root end, sawn end, moss blanket, 2 stubs, shelf mushrooms |

## Corrections to the Gemini specs (Claude)

- **Build folder:** `assets-src/models/<name>/` (not `assets/...` or a bare name). Install with `tools/model-install`.
- **Area:** stream2, not stream.
- **Camera:** on stream2 the camera sits 5 m up and 11 m back from the angler, aimed 2.4 m above his feet: it looks down only
  about 13 deg, NOT 31. It sees the SIDES of a foreground prop far more than its top. So the side silhouette and the side faces
  carry the read; moss must wrap over the top edges and down the sides a little, or it will not show at all.
- **Facing:** Blender +Y is the model's front; in the game the camera looks along Godot -Z, so a copy with rot_y 180 shows its
  front to the camera. The in-game checks below use rot 180.
- **Boulders: use `b.rock()`, not spheres.** `b.rock(name, size, at, mat, seed=, points=, rot=)` (new in blendkit 2026-12-12)
  makes a flat-faceted boulder whose box is exactly `size`. `b.sphere` has no `rot` and gives a beach ball.
- **Boulder texture:** NOT `tex_stream_cliff_rock` (it is a cobblestone pattern: it would paint small stones on each boulder).
  Use `boulder_granite` (soft grey mottle, made for this) at tile=1.0.
- **Cylinders:** with `rot=` on `b.cyl`, the rotation acts on a Z-up cylinder and REPLACES `axis`: rot=(0, 90, 0) lays it along
  X. The log spec's rotations are already written that way; pass axis="z" so it is explicit.
- **All rotations in DEGREES**: never math.radians.
- **Facets:** blendkit smooths faces that meet at under 40 deg; keep verts/seg at 8 or fewer. `b.rock` and `b.prism` are never smoothed.
- **Sinking:** parts may go below Z = 0 (the models sit on slopes); the origin stays at the ground centre, Z = 0.
- **In-game check:** `tools/model-shot` positions are RELATIVE to the angler's feet (+x right, +z toward the camera). Do NOT
  use `--snap` near the angler (it sinks models into the gravel spit). Placement in the frame corners is m11's job, not yours.

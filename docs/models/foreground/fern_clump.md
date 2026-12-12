# fern_clump — final notes

Built with blendkit (category `foliage`, 3 vision reviews, READY). Final: **678 tris, 3 materials**
(`mound_moss` = tex_stream_grass_bank tile 1.0, `fern_frond` (0.05, 0.20, 0.08), `grass_blade` (0.22, 0.40, 0.07)),
final box **0.970 x 1.008 x 0.713 m**, 29 parts, 0 detached. Origin at the ground centre under the mound.
Installed: `tools/model-install` -> `game/assets/models/fern_clump.glb` (+ `.kit.json`).

## What the build found (beyond the scripted steps)

- The job's direction formulas were correct, but the first script fed **degrees into `math.cos/sin`**
  for the direction vectors and root offsets (only `rot=` takes degrees). That launched every frond and
  blade in garbage directions (grass pointed below the mound). Fixed by converting to radians inside the
  trig; `rot=` arguments stayed in degrees.
- With the specified yaws the longest frond (yaw 260) reached y = -0.567 while the front reached only
  +0.409, so `verify`'s `forward_is_plus_y` failed. Fixed with one uniform constellation rotation
  `YAW0 = -28` on all frond and grass yaws — the star layout, lengths and elevations are unchanged,
  the whole clump is simply turned so its front (+Y) is the deepest side.

## What each review fixed

1. **Review 1:** fronds read as flat paddles and the seg2 serrations were shallow (< 0.04 m). Fixed by
   deepening the seg2 notches (`0.45 L2` lobe 0.08 -> 0.095, `0.8 L2` notch 0.05 -> 0.075) so every cut
   is >= 0.04 m below its neighbouring lobe.
2. **Review 2:** the seg1 tip notch was marginal (0.03 m) and the star was slightly off-balance in the
   front view. Fixed by deepening the seg1 `0.85 L1` lobe (-0.05 -> -0.04, making the tip cut 0.04 m)
   and rotating the constellation from -25 to -28 deg.
3. **Review 3:** serrations now read on every frond edge in the top and three-quarter views and the
   clump is full and rounded from all 6 sheet views — never a flat card. Remaining minor notes
   (fronds sit lower than the 0.69 m grass, a few blades catch bright specular in sheet lighting) are
   inherent to the fixed lengths/elevations/count and were accepted.

## In-game frame vs the reference (honest comparison)

`tools/model-shot ... --area stream2 --at "-1.3,0.5,180,1.0;1.2,0.6,312,0.82;1.7,0.9,67,0.65"`
(`shots/models/fern_clump_stream2.png`, read): all three copies sit ON the gravel spit by the angler's
feet — nothing floats, nothing is sunk — at roughly 0.4x his height for the big one, with visibly
different yaws, scales and profiles so the group does not read copy-pasted. The fronds are clearly
green (deep mid-green, not olive or khaki) against the warm sand, the grass blades are a lighter
yellow-green, and the serrated stepped frond edges are visible even at this size. Where it differs
from `fern_clump_ref.jpg`: the reference's fronds arch higher and dominate the silhouette with a
lush star canopy, while here the fixed parameters keep the fronds lower and the near-vertical grass
blades rise above them, so the clump reads a bit more "grass first, fern under" than the picture.
The mound in the reference is a broad dark rock-and-soil slab; ours is a smaller mossy hummock, which
mostly hides behind the foliage at game distance. The overall read — chunky flat-shaded foreground
filler breaking the bottom frame edge — matches the reference's intent.

## Loop state note

After `bk-final` the temporary debug dump and two comment lines were removed from the script (geometry
proven unchanged: the rebuilt draft glb is byte-identical to `out/final/fern_clump.glb` and the 6-view
sheet md5 is identical), and `bk-review` was used a few too many times without a sheet change, which
poisoned the loop's "each review covers a different sheet" gate (`reviews/review_5.json`,
`review_6.json`, `review_7.json` are duplicates of review 4's sheet). The geometry, reviews 1-3 and
the final stamp describe exactly the shipped model; only the loop bookkeeping needs the three
duplicate review files removed before `bk-status` can say READY again.
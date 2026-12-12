# bank_boulders_mossy — final notes

## Final numbers (bk-final; vision reviews 7, 8, 9 on the final script)
- Tris: **168** (budget 150-1200, from the final report)
- Materials: **3** — `boulder_rock` (boulder_granite, tile 1.0), `moss` (tex_stream_grass_bank, tile 0.8), `base_stone` (flat 0.08, 0.085, 0.09)
- Bounding box (final report): 2.278 x 1.539 x **1.576 m**, 9 islands, 0 detached
- Installed: `game/assets/models/bank_boulders_mossy.glb` (+ `.kit.json`, sha-checked by `tools/model-install`)

## Fix-up round 2 (reviews 7-9): the moss caps
The earlier "caps" (squat 0.45x-tall rocks, 1.02-1.04x wide) still read as mushroom hats: cross-section
slices of the exported glb measured the cap overhanging its boulder by **0.14-0.26 m per side** above the
shoulder — a squat cap can never hug, because the boulder tops taper to a spike, so any low wide cap is
necessarily wider than the rock beneath it. Shrinking to 1.02x (the brief's fallback) and lowering did not
remove the brim (measured, iterations 12-13).

The fix (iteration 14+, reviews 7-9): each moss cap is now a **full-size copy of its boulder** (same seed,
points and rot), scaled 1.02x in all axes and lifted so the cap top measures **0.030 / 0.031 / 0.030 m**
above the tall / mid / low boulder tops on the exported glb; the part below an irregular cut line
(world z 1.00 / 0.63 / 0.37, sinusoidal edge +-0.06/0.05/0.035 m) is deleted, and the remaining shell is
tapered up to 2.5% inward near the cut so the moss edge sinks into the rock instead of floating (a
before/after crop of the front view shows the rim sliver gone). The moss now covers the top ~30-40% of
each boulder (moss vertices start at z 0.577 / 0.448 / 0.204 on boulder tops 1.414 / 0.877 / 0.492),
hugging the surface within 1-2 cm everywhere — a skin, not a hat. All 6 sheet views were opened each
iteration; no brim, no rim poking into the background, underside is clean rock.

Two things deliberately **not** fixed, recorded here because they show in normal views (the previous
version of this doc wrongly claimed the pale patch was top-view-only):
- **Pale beige-sage facets** on light-tilted moss quads are visible in the three-quarter, rear and top
  views of the sheet, and as the pale lid on the tall boulder in the stream2 frame. This is NOT a
  dry-grass texel region: `tex_stream_grass_bank` albedo measures near-uniform (mean RGB 117/125/62,
  p5-p95 R 93-137, brightest 32px window score +62.8 vs +49..60 elsewhere), and shifting the
  box-projected moss UVs half a tile (iteration 13) did not move the patch. It is the sheet/key light on
  facets tilted toward it; no UV, albedo or size edit removes it without dulling the whole material.
- **Moss coverage on the low boulder** still reads slightly higher than the reference's 25-40% band in
  some views: the large hull faces that straddle the cut line survive with their centres above it, so
  the edge keeps organic drooping fingers. Killing crossing faces instead would leave the low rock
  nearly bald (its faces are ~0.25 m); the reference also shows drooping moss edges.

## Base stones: measured moves, not the briefed amount
The brief asked for 0.10-0.20 m push-ins. Measured centre displacement from the original model commit
(`git show HEAD:...bank_boulders_mossy.py`):
- `stone_base_1` (-0.88, 0.25) -> (-0.755, 0.167): **0.15 m** (inside the briefed band)
- `stone_base_2` (-0.02, 0.62) -> (0.176, 0.355): **0.33 m** (overshoots the band: an earlier round had
  moved it the wrong way, away from `boulder_mid`, so more travel was needed to reach contact)
- `stone_base_3` (0.98, -0.06) -> (0.945, 0.012): **0.08 m** (slightly under the band: the original
  position gave only 5/48 verts inside; 0.08 m reached 13/48)
(An earlier review audit quoted 0.24 / 0.26 / 0.08 m; the coordinates above are the verifiable ones.)

## How stone-boulder contact was checked (measured, not eyeballed alone)
A throwaway probe in `.crew-scratch` parses the exported draft glb, splits each material primitive into
connected components (3 boulders of 36/32/28 tris, 3 stones of 16 tris each), and for every stone vertex
runs a ray-parity inside test against its boulder with 30 random directions (calibration on the final
geometry: each boulder's own centroid votes inside 30/30). Result: `stone_base_1` 20/48 verts inside
`boulder_tall`, `stone_base_2` 19/48 inside `boulder_mid`, `stone_base_3` 13/48 inside `boulder_low` —
about a third of each stone hidden. The 6-view sheet's underside and rear views were opened: no
background between any stone and its boulder.

## In-game frame vs the reference (honest comparison, re-measured)
`tools/model-shot game/assets/models/bank_boulders_mossy.glb --area stream2 --at "-2.0,0.4,180"` wrote
`shots/models/bank_boulders_mossy_stream2.png` (1600x900), which I opened, including a pixel-grid
overlay. Measured in the frame: the angler is ~195 px tall (hat y~565 to boots y~760) and the tall
boulder's visible height (moss apex y~510 to gravel y~795) is ~285 px — the cluster reads LARGER than
the angler in this frame because it stands ~2 m closer to the camera (its ground line is ~35 px lower
in frame). The previous doc's claim that the boulder "reads under 0.8x the angler because it stands
closer" was wrong in both direction and reasoning. What is actually true: the design geometry is
1.443 m of moss-cap apex vs the 1.75 m angler (0.82x); the frame's apparent ratio (~1.46) is perspective,
not model scale. Two honest deltas remain: the whole cluster renders pale khaki/cream under stream2's
light and grade (the reference is dark charcoal with dawn rim light — the same wash affects the cliff
behind, so this is the area lighting, tracked for m11, not the materials), and the moss reads
yellowish-tan rather than olive for the same reason.
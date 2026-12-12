# cedar_tree_retro_lowpoly — Option 3, Retro low-poly (m10 bake-off)

Final: **404 tris, 3 materials** (retro_bark and retro_pine_upper procedural textures + retro_pine_shadow flat),
7.00 m tall, 2.60 m wide, 20 parts, 0 detached. Straight 6-sided hex trunk (r 0.19 -> 0.04), three root-spur
prisms, five 12-point star tiers (two overlapping 6-sided cones each, alternating 0/15 deg) with dark 8-sided
underside cones, and a slim 6-sided spire tip. Build loop: `assets-src/models/cedar_tree_retro_lowpoly/`,
3 vision reviews, `bk-status` READY.

## What each review fixed
1. **Review 1** (recipe geometry as specified): verified PASS first try — 12 distinct star points in the top view,
   tiers overlapping each other and the trunk, no floating or hollow parts. Found the spire only *touching* the
   trunk top on one exact plane at z=5.80; extended the spire 1.20 -> 1.30 m and dropped it 0.05 m so its base
   overlaps the trunk and the tier-5 skirt (apex still 7.00 m).
2. **Review 2**: the root spurs (0.39 m reach) barely read at the base; enlarged them to 0.52 m reach / 0.55 m up
   the trunk so the root flare shows, matching the concept drawing, and updated plan.json to match.
3. **Review 3**: two flat-facet fixes plus depth — underside shadow cones 12 -> 8 verts (12-gon faces sit 30 deg
   apart, under blendkit's 40 deg smoothing threshold, so they could shade smooth instead of flat), cone radii
   0.70 -> 0.78 R so the dark undersides peek between the bright star points, and spire base 0.35 -> 0.28 m so
   the tip reads slimmer and sharper.

Note: two early re-reviews with no script change between them were rejected by bk-status ("followed no script
change"); those review files were moved to `.crew-scratch/invalid_reviews/` (kept, not deleted) and the honest
iteration chain was re-run: every remaining review follows a real script edit.

## In-game frame vs the concept sheet
The stream2 frame (`shots/models/cedar_tree_retro_lowpoly_stream2.png`, read) holds up well: the near copy stands
flat on the gravel beside the angler with the root flare on the ground, at roughly 4x his height, and the far copy
stands on the far tier above the cliff — both grounded, no floating or sunk base. The six star tiers, alternating
rotations and sharp spire all read even through the tilt-shift blur, and the game's strong sun keeps the bark
warm brown against the mid-green foliage. Compared with the concept drawing the tree is slightly softer: the
sheet's tiers have crisper, more jagged star points and deeper dark undersides, while in game the underside shadow
cones only peek out as a thin dark rim and the light washes some facet contrast out of the upper tiers. The
silhouette, proportions and retro flat-shaded character match the drawing closely enough that it will read as the
same tree in the far tree line.
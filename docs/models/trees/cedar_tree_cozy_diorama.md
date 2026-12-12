# cedar_tree_cozy_diorama — Option 2, Cozy diorama

Final: **704 tris, 4 flat materials** (`diorama_bark`, `diorama_moss`, `diorama_pine_mid`,
`diorama_pine_sunlit`), 3.000 x 3.000 x 5.200 m, origin at the trunk base centre on the ground,
6 parts, 0 detached. Recipe: moss collar (lathe seg 7) + stout 7-sided leaning trunk + 4 puffy
stepped cushions (seg 8/8/7/6), worn with seed 4201.

## What each review fixed
1. **Review 1** (draft sheet): the tiers read as flat wide skirts instead of the puffy rounded
   cushions on the concept sheet, and the moss collar was barely visible. Fixed by rounding the
   rim: cushions bulge outward at the shoulder before stepping in; re-profiled within the same
   R/H envelope so height 5.20 m and width 3.00 m held (tris went 646 -> 530 -> 704 as rim and
   shoulder steps were added to stay inside the 600-1200 budget).
2. **Review 2**: the widest tier's underside still read as a flat disc in side views. Fixed with
   one more inward step under its rim (`R*0.78/H*0.42 -> R*0.62/H*0.48`), tapering the underside
   like the concept's puffy cushions; seg counts and envelope unchanged.
3. **Review 3**: silhouette now matched the concept (4 puffy tiers, stout trunk, moss collar);
   the dark facet cluster in the top view was the mid-green material, not a hole. No further
   changes; approved. `bk-status`: READY, 3 vision reviews.

## In-game frame vs the concept sheet
`tools/model-shot ... --area stream2 --snap --at "2.4,-1.2;-1.5,-13,30"` shows both copies
standing correctly: the near copy's moss collar sits on the gravel beside the angler (not
floating, not sunk) at roughly 3x his height as expected for 5.2 m against 1.75 m, and the far
copy stands on the lit far tier above the cliff. The silhouette is honest to the concept: four
stacked puffy cushions on a stout trunk with a visible collar. The honest difference is colour:
on the concept sheet the cushions are saturated mid-greens and the trunk is a warm mid-brown,
while in the game frame the strong morning sun (sun_energy 9.5) washes everything toward pale
cream-green with a strong bloom halo on the trunks, so the facets and the moss collar read
softer and lighter than the drawing. The faceted flat-shaded look survived intact — facets are
clearly visible on every tier — but a future pass could darken these albedos (or let Topher swap
the material colours) if the washed-out read bothers him in the scene.
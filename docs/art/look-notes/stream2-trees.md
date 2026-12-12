# stream2 tree line: cedars on the far tier (job "stream2 cedar tree line")

The hazy empty band above the cliff in stream2 now carries a line of `cedar_tree_hd2d.glb`
(6.4 m at scale 1.0, Topher's pick) so the diorama can get the dark tree band that
`ot2_102.jpg` uses for depth. Trees are `data/areas/stream2.json` `"trees"` records with
a `"model"` key; `area_base.gd` builds them from the glb (cached per path) inside a
`Tree_%d` holder snapped to `AreaGeo.ground_y()` — no code path for the old cone trees
changed.

**STATUS: the placement is in and tested, but the band does NOT read in the shipped
frames under the approved stream2 DOF. See "Density attempt" and the NEEDS line below —
Topher's call is needed before this job's done-criterion can be met.**

## Tree list (9 entries, all `res://game/assets/models/cedar_tree_hd2d.glb`)

All far tier (z -12.0 .. -13.8; there is no side-edge tree — the x = 15.5 entry is a
far-tier tree, not a side edge):

| # | x | z | scale | rot_y | gap to next (m) |
|---|-------|-------|-------|-------|-----------------|
| 0 | -16.0 | -13.6 | 1.20 | 15 | 2.5 |
| 1 | -13.5 | -12.4 | 1.28 | -40 | 4.5 |
| 2 | -9.0 | -13.7 | 1.30 | 75 | 2.75 |
| 3 | -6.25 | -12.2 | 1.22 | -110 | 4.0 |
| 4 | -2.25 | -13.5 | 1.25 | 130 | 5.0 |
| 5 | 2.75 | -12.5 | 1.21 | -15 | 4.25 |
| 6 | 7.0 | -13.8 | 1.27 | 55 | 4.0 |
| 7 | 11.0 | -12.3 | 1.23 | -75 | 4.5 |
| 8 | 15.5 | -13.4 | 1.26 | 165 | — |

Measured gaps: 2.5 / 4.5 / 2.75 / 4.0 / 5.0 / 4.25 / 4.0 / 4.5 — two tightened pairs
(2.5, 2.75), one opened gap (5.0, centre of frame), the rest 4.0-4.5. Pairs also
alternate z (back/front) so trunks overlap in depth. Scales 1.20-1.30, all distinct,
all rot_y distinct. (The first draft's side-edge tree at (15.75, 6.3) was removed:
close to the lens it blurred into one large dark blob over the right cliff face.)

## Density attempt vs the approved DOF — the band does not read

The shipped stream2 DOF (per `docs/art/look-notes/stream2-dof.md`, restored to its
approved values `dof_band_far_m 5.0 / dof_idle_band_far_m 12.0 / dof_far_transition 4.0`
after review) puts the far edge ~24 m from the lens with a 4 m ramp: the tree band at
27-30 m takes 75-100% far blur.

Following the review, I tried reading the band through density instead of DOF: a
clustered back row (pairs at 2.5/2.75 m gaps) at scales 1.20-1.30, rendered into
`shots/m10b/trees-3/` (scenario `tests/scenarios/look_stream2_trees.json`,
GSHOT_FAST=1). `ot2_102.jpg` was opened side-by-side with both frames:

- `trees_idle.png`: the top band is still featureless warm haze. No dark tree mass
  reads at any scale/density — the olive dawn-lit canopies have roughly the same
  luminance as the hazy sky behind them, and 75-100% bokeh scatter mixes them away.
  (A 2.5x contrast boost of the top band shows only faint colour variation, no
  silhouette; the ot2_102 reference instead has near-black tree masses that survive
  any blur because they are far darker than their background.)
- `trees_drift.png`: same — the band stays hazy; fly, line, cliff face, water and
  angler all read as in the approved dof frames.
- Earlier, with a DOF ramp widened to 12 m (rejected by review as out of brief), the
  same line at scales 0.8-1.25 read clearly as five trunks with olive canopies
  standing on the tier (`shots/m10b/trees-2/`, both frames opened then). So the
  placement and terrain snap are proven; only the DOF hides it.

Conclusion: with the approved DOF, no placement/scale/density change inside
z -14.3..-12.0 can make the band read. The options are Topher's:

1. Approve a DOF exception for stream2's tree band — smallest lever is
   `dof_far_transition` alone (4.0 -> ~10), which controls the 27-30 m tier while the
   two band edges stay at 5.0/12.0 and the cliff face keeps its sharp edge.
   (`docs/art/look-notes/stream2-dof.md` would need updating.)
2. Change the camera framing so the band sits closer/sharper (out of this job's scope).
3. Accept the band as haze and treat the trees as a background-only prop.

NEEDS: docs/art/look-notes/stream2-dof.md: Topher's call on a dof_far_transition
exception for the tree band — the density alternative was tried and does not read
(frames and boost above); the approved 4 m ramp erases 27-30 m trees completely.

## What still looks off

- The band does not read under the approved DOF (above) — the job's done-criterion is
  blocked on Topher's DOF call.
- With any DOF that lets them show: the camera clips the canopies (only the bottom
  ~40% of each 6.4 m cedar fits above the cliff line), and the needles read olive-drab
  against the warm dawn sky (known model look, noted for Topher).

## Checks run (after the review changes)

- `godot --headless --path . -s tests/run_tests.gd`: 232 passed, 0 failed (includes
  the four `test_area_trees.gd` tests).
- GOLDEN: `GSHOT_FAST=1` renders of stream/pond/hub into `shots/golden-check-3/`,
  `tools/frame-diff tests/golden/look shots/golden-check-3` -> FRAME-DIFF OK on all
  four golden frames; `tests/golden/look` and `data/areas/stream.json` untouched.
- Reviewer frames on this job were UNVERIFIED by the reviewer (no vision); the frames
  cited above (trees-2, trees-3, both boosts) were opened by this job.
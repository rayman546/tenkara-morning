# stream2 tree line: cedars on the first tier behind the cliff

The hazy empty band above the cliff in stream2 carries a line of `cedar_tree_hd2d.glb`
(6.4 m at scale 1.0, Topher's pick) so the diorama can get the dark tree band that
`ot2_102.jpg` uses for depth. Trees are `data/areas/stream2.json` `"trees"` records with
a `"model"` key; `area_base.gd` builds them from the glb (cached per path) inside a
`Tree_%d` holder snapped to `AreaGeo.ground_y()` — no code path for the old cone trees
changed.

**STATUS: the band reads. The ruling (job "tree-line-fix") was that the placement —
not the DOF — was the problem: the trees sat on the SECOND tier (world z -14.3..-12,
27-30 m from the lens), where only trunks showed at the top edge and the 4 m far ramp
dissolved them. The approved DOF (`dof_far_transition 4.0`, untouched) is kept; no
exception is requested (the old NEEDS line on `stream2-dof.md` is withdrawn).**

## Tree list (9 entries, all `res://game/assets/models/cedar_tree_hd2d.glb`)

The seven band trees stand on the FIRST tier — its top surface runs from the cliff lip
(z about -5, the water side) back to z about -8.6 at height ~2.4 m — in a near/far
alternation (-7.3 near / -8.4 far). x, scale and rot_y are unchanged from the review;
only z moved. The two edge trees (|x| >= 15) stay where the far-tier rule allows them.

| # | x | z | scale | rot_y | tier |
|---|-------|-------|-------|-------|------|
| 0 | -16.0 | -13.6 | 1.20 | 15 | side edge (\|x\| >= 15, second tier) |
| 1 | -13.5 | -8.4 | 1.28 | -40 | first tier, far |
| 2 | -9.0 | -7.3 | 1.30 | 75 | first tier, near |
| 3 | -6.25 | -8.4 | 1.22 | -110 | first tier, far |
| 4 | -2.25 | -7.3 | 1.25 | 130 | first tier, near |
| 5 | 2.75 | -8.4 | 1.21 | -15 | first tier, far |
| 6 | 7.0 | -7.3 | 1.27 | 55 | first tier, near |
| 7 | 11.0 | -8.4 | 1.23 | -75 | first tier, far |
| 8 | 15.5 | -13.4 | 1.26 | 165 | side edge (\|x\| >= 15, second tier) |

## Frames (job "tree-line-fix", GSHOT_FAST=1, `shots/m10b/fix-2/`)

First rendered at near -6.1 / far -8.3 (`shots/m10b/fix-1/`); the cliff face still
read fully, but the near row projected a touch high, so the near row moved to -7.3
and the far row to -8.4 (still the near/far alternation, still inside the -8.4..-6.0
band the test allows).

- `fix-2/trees_idle.png`: seven cedars stand on the first tier behind the cliff,
  trunks snapped to the tier surface (test-proven: y = `ground_y`), canopies fill the
  top band above the cliff line and read clearly as trees — slightly soft under the
  approved DOF, but no smear, no bare-trunk-only edge. The cliff face reads in full
  between the trunks; no tree covers the water, and the hazy band that used to be
  empty above the cliff is now a tree band. `ot2_102.jpg` was opened beside it: the
  dark mass above the waterline plays the same depth role.
- `fix-2/trees_drift.png`: after the cast to the Deep Pool, the fly and line read
  against the water, the angler is unobstructed, and the tree band is unchanged.

Known limit (measured, not stylistic): the cedar tips are cropped by the top edge.
The camera is fixed at (2.5, 5.25, 16.0), pitch -13.3 deg, vertical FOV 32 deg, so
the top of frame is only ~2.7 deg above horizontal; a 6.4 m x scale tree on the 2.4 m
tier has its tip ~12 deg up and would need to stand ~107 m away to fit whole — the
band is at 22-25 m. Roughly the top half of each cedar is in frame; that is as much
as this camera can show. (A headless probe projecting each `Tree_%d` base/top confirmed
it; bases land ~0.32 of frame height, tips ~0.30 of frame height ABOVE the top edge.)

## Checks run (after the move to -7.3 / -8.4)

- `godot --headless --path . -s tests/run_tests.gd`: 232 passed, 0 failed (includes
  the four `test_area_trees.gd` tests; the far-band rule is now z -8.4..-6.0 or
  |x| >= 15).
- GOLDEN: fresh-folder renders of stream/pond/hub, `tools/frame-diff tests/golden/look`
  -> OK on all golden frames; `tests/golden/look` and `data/areas/stream.json`
  untouched.
- `data/areas/stream2.json` `look.dof_far_transition` remains 4.0 (asserted).
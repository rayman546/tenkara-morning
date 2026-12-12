# cedar_tree_hd2d — Cedar Option 1 (HD-2D / Octopath)

Hero cedar built with blendkit (`assets-src/models/cedar_tree_hd2d/`, category `foliage`, 6 vision reviews, READY).

## Final numbers
- **Tris: 1456** (budget 1200-2200) — 49 parts, one mesh, one draw call per material.
- **Materials: 3** — `cedar_bark` (tex `cedar_bark_hd2d`, tile 2.0), `cedar_needles` (tex `cedar_needles_outer`, tile 1.5),
  `cedar_inner` (flat (0.11, 0.23, 0.16), rough 0.9) for the dark undersides.
- **Size: 2.98 x 2.87 x 6.40 m**; origin at trunk-base centre, +Y forward. Verify PASS, 0 detached islands.
  The forward-symmetry check is waived (`forward=False`): the tree is radially symmetric, blade jitter leaves a
  ~3 mm asymmetry, and a nudge would only fake the check.
- Parts: 4 root-flare buttresses (right triangles per the concept sheet, 0.40-0.45 m reach, 0.12 m thick), lofted
  wandering trunk (6 sections, r 0.21 -> 0.05, z 0 -> 5.30 so the spire at z 5.25 overlaps it — the recipe's z 5.2
  top left a detached gap), 3 branch stubs, 4 bough tiers (drooping 8-seg lathe skirt + dark inner cone + 8
  sawtooth blades each, tiers rotated 0/25/50/75 deg), 6-seg tilted crown spire.
- Stubs are built along their own axis: `cyl` assigns `rotation_euler` after the axis rotation, so a plain
  `rot=(0, droop, azim)` discards `axis="x"` and leaves the stub vertical inside the trunk. The stub is rotated
  -(90+droop) deg about X (pointing outward and 10-18 deg below horizontal) then Rz(azim); measured in the glb,
  the stubs reach 0.314 m from the trunk axis vs a 0.17 m bark radius.
- Blades: 9-point outline, 46 tris each, 10-18 deg droop (the brief's range), per-blade tip length 1.00-1.10 x R.
  Measured in the glb, every tier's blade tips clear the skirt rim: 1.533/1.268/1.012/0.700 m vs rims
  1.330/1.121/0.883/0.617 m.
- Wear: `wear(ob, 0.3, seed=4101, bottom_dirt=0.3, tint=(0.35, 0.30, 0.25))`.

## Review history (honest version)
An external review caught that reviews 1-3 as originally logged described fixes that were never in the script
("vary blade length per tier", "lengthen blade tips past the skirt rim" — the outline was uniform at 1.05 R the
whole time), so the review files were rewritten to state what actually changed and the loop was re-run.

1. **Review 1** (blades read as thin regular spokes; flares thin): deeper, alternating sawtooth notches on the
   blade outline (now 9 points — aesthetic, see the tri note below), root flares as quad outlines with an inner
   heel buried in the trunk.
2. **Review 2**: blade outline and tier phases touched up; no droop change.
3. **Review 3** (accepted): thin-face grey under sheet lighting, blade-tip gaps, regular-octagon top silhouette —
   inherent to the 8-blade/8-seg recipe and read as raggedness in-game.
4. **Review 4**: notch depths deepened (z -0.17...-0.21 -> -0.18...-0.27) so the sawtooth reads at game scale.
5. **Review 5**: real per-blade tip variation implemented — every blade gets a random 1.00-1.10 x R tip length.
6. **Review 6** (after the external review's measurements): the stubs were still vertical and fully buried
   (48 invisible tris — `cyl`'s `rot` replaces the axis rotation, see above) and the tier droop had been raised
   to 25-33 deg in an earlier fix, which shortened the horizontal reach (`1.05 R * cos(droop)`) and hung blades
   up to 0.7 m below the skirt instead of 0.2-0.35 m. Stubs rebuilt along their own axis and verified clear of
   the bark; droop restored to 10-18 deg with the deeper notches keeping the rims cleared; the `+12 mm` tier-0
   nudge that faked `forward_is_plus_y` is gone; flares restored to 0.12 m triangles.

## Tri-count note
The 9-point blade outline is aesthetic, not a budget necessity: the recipe's 7-point outline already yields
4*46 + 32*24 + 24 needles + 240 bark/inner = 1216 tris on its own, well inside the 1200-2200 band. Nothing in
this model is driven by the tri floor.

## Honest note: in-game frame vs the concept drawing
`shots/models/cedar_tree_hd2d_stream2.png` (re-taken after the fixes) shows the near tree standing on the gravel
spit beside the angler, base planted (not floating, not sunk), roughly 3.5-4x his height, with the far copy on
the far tier above the cliff — both placements correct, no stray geometry visible. The silhouette matches the
concept well: bare flaring trunk, four drooping ragged skirts, leaning spire. Where it falls short of the
drawing: the sheet's cedar is a denser, deeper blue-green with tight overlapping bough rows, while the game's
needle texture is an olive/yellow-green and the 45-deg blade spacing leaves visible gaps between tips, so the
rims read more "clawed" than the soft sawtooth of the drawing; the bark also comes out pinker and lighter than
the concept's warm brown. The overall shape, scale and droop are faithful; the palette is the texture library's,
not the drawing's.

Labels: **TESTED** — verify PASS (1456 tris, 3 mats, 0 detached), stub/blade-clearance numbers measured from the
glb, bk-status READY after 6 vision reviews, final glb installed (sha-checked), model-shot frame opened and
placements described above.
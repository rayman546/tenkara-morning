# Town M23: nature / shrine / wall orientation notes (2026-12-13, crew: tomato; rev 2 after review)

Installed `p_footbridge_walk` (blendkit scripted; p_footbridge_a/_b deliberately NOT installed) plus the
13 batch 4-5 props (`t_cedar_a/b`, `t_maple_a/b`, `t_willow_a/b`, `t_shrub_a/b`, `t_cattail_a`,
`p_cart_sacks_a/b`, `w_stone_wall_a`) and `b_shrine_hall` into `game/assets/models/`, then imported.

Shot commands (all in `--area town --snap`): the job's 2-up `--at "0,0,0,1.5;3.0,0,90,1.5"` for the five
models, plus — after review — **offset single copies** at `--at "3.0,0,<rot>,1.5"` for w_stone_wall_a (rot 0),
p_cart_sacks_a (rot 0) and b_shrine_hall (rot 0/90/180/270, and a scale-6 pass). The market stall in the
upper half of every frame belongs to the town scene itself, not the model. The original 2-up frames put the
rot-0 copy on top of the angler sprite; every rot-0 conclusion below therefore comes from the re-shot,
**unoccluded offset copy** (marked per model).

## Unit-size caveat (affects every number below)
The TRELLIS GLBs are **unit-height** (measured y-extent ≈ 0.6-1.0, centred on y=0, e.g. t_cedar_b
h=0.971, w_stone_wall_a h=0.580). Placement scale must be ≈ the manifest height in metres
(cedar 12, willow 8, shrine 4.5, wall 0.9) or the prop comes out angler-sized. At the shot's scale 1.5
everything renders ~1-1.5 m tall, which matches what the frames show.

## Axes (Godot: Y is up)
Measured GLB extents: w_stone_wall_a x[-0.17,0.13] y[-0.29,0.29] z[-0.50,0.50] → 0.29 (X, thickness)
× 0.58 (Y, height) × 1.00 (Z, length). b_shrine_hall ≈ 0.95 × 0.99 × 0.97. p_cart_sacks_a
x 0.71 × y 0.63 × z 1.00.

## Per-model observations

### b_shrine_hall  (building) — verified with four offset single copies (rot 0/90/180/270)
- **rot_y 0 / 180**: hip roof seen end-on — ridge runs along **Z**, near-pure-dark roof planes with the
  apex toward/away from camera; almost no cream detail visible from above.
- **rot_y 90 / 270**: ridge runs along **X**; the long facade faces the camera and shows the cream curved
  ridge beam plus cream corner posts over a dark wall/roof plane. (Rev-1 note had these two descriptions
  swapped; the cream ridge/posts belong to the rot 90/270 views, confirmed on the offset copies.)
- **Front rot_y: 90 (decorated facade toward camera)**, with an honest caveat: the GLB mesh is
  left-right symmetric — the SDXL source render (`v2/b_shrine_hall_px.png`, read) shows the entrance
  steps and red-brown wall on one long side, but the TRELLIS reconstruction dropped the steps, and no
  veranda asymmetry survives in the mesh or in any of the four engine views. So the *decorated* facade
  is verifiable and the *door* side is not distinguishable from this asset; place with rot_y 90 (or 270)
  so the cream ridge-beam facade faces the approach, and treat the choice as cosmetic.
- Flaws seen: very dark roof reads almost black in shadow; base slab present per manifest.

### w_stone_wall_a  (prop) — rot 0 re-read from the unoccluded offset copy
- GLB measures 0.29 × 0.58 × 1.00: at rot_y 0 the **long axis runs along Z** (toward/away from camera),
  thickness along X, height along Y. The offset rot-0 frame confirms the capstone row runs N-S; the
  earlier rot-0 copy sat behind the angler sprite and proved nothing on its own.
- **Front rot_y for a screen-facing (left-right) wall: 90** — kept; that reading came from the
  unoccluded rot-90 copy of the original 2-up frame and matches the offset rot-0 geometry.
- Flaws seen: pale rounded moss capstones read as a row of bushes from above (manifest agrees); stone
  block end hard to spot; base ground slab per manifest, hidden under the capstone row.
- Suggested sink at full 0.9 m scale: y_offset ≈ **-0.02 m** (wall is low; deep sink loses capstones).

### p_cart_sacks_a  (prop) — rot 0 re-read from the unoccluded offset copy
- At rot_y 0 the **shafts point toward the camera, i.e. the -Z side**; rot 90 turns them screen-left
  (west) — consistent with the original unoccluded rot-90 copy.
- Manifest-documented flaw, recorded not disputed: MANIFEST-batch4 lists "one wheel shredded to grey"
  for p_cart_sacks_a. In both frames the wheels are largely hidden behind the sack bed at this camera
  angle, so the frame neither confirms nor refutes it — carry the flaw forward as documented.
- The "sacks read as stacked firewood logs" line in that manifest belongs to **p_cart_sacks_b**
  ("use as a woodcutter cart"), not to _a; in the _a frames the load reads as pale sacks. Rev-1 wrongly
  asserted "wheels intact", which the manifest contradicts — corrected here.
- No ground slab flagged or obvious; no sink needed (≈ 0).

### t_cedar_b  (prop)
- Rotationally symmetric cone of tiers; rot is cosmetic.
- Dark root ground slab visible as a dark skirt at the base of both copies (matches the manifest flaw).
- Suggested sink at full 12 m scale: y_offset ≈ **-0.25 m** (-0.02 × height).
- Note: the dx=3 copy in the 2-up frame sits inside the town market's shadow band and renders dark teal;
  that is scene lighting, not a model flaw.

### t_willow_a  (prop)
- Both copies read as drooping curtains; a dark disc-shaped ground slab is visible under the crown on
  the rot 90 copy (and as a dark ring at the rot 0 base).
- Suggested sink at full 8 m scale: y_offset ≈ **-0.16 m** (-0.02 × height).
- Same shadow-band note as the cedar applies to its right-hand copy.

## General rule of thumb
For any of these with a dark ground slab (cedars, maples, willows, shrine, wall): sink by roughly
**-0.02 × placed height** (negative y_offset), then re-check from the game camera — the slab is thin,
over-sinking pops the roots/trunks out of the ground. Trees/shrubs are rotationally symmetric, so only
the cart, wall and shrine need the rot_y values above.

## Not shot / not changed
- `p_footbridge_walk`: installed with its `.kit.json` sockets (bridge_south_end / bridge_north_end /
  deck_centre); blendkit terrain-check was 30/30 before delivery, so no model-shot was run here.
- t_maple_a/b, t_shrub_a/b, t_cattail_a, p_cart_sacks_b, t_cedar_a, t_willow_b: installed but not in
  the job's shot list — orientation assumed same family as the shot siblings (TRELLIS output, front
  unverified).
- Nothing was repainted; all flaws above are recorded only.
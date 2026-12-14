# T3b — Cedar Town barrier placements in-game (crew, tomato)

Scenario: `tests/scenarios/town_t3b_barriers.json` on `res://game/scenes/town.tscn`,
run `GSHOT_FAST=1 tools/gshot ... shots/m21_fix` (frames in `shots/m21_fix/`, all four
opened and read). Rotations follow `town-t3b-barrier-orientations.md` plus the
reviewer's face fix: `h_notice_a`'s printed face is local +Z, so the notices use
rot_y 0 (N), 180 (S), -45 (NE), 225 (SE), 135 (SW), 45 (NW) — printed face toward the
plaza on all six. Fence/sawhorse span across the road; cart long-side across. Heights
come from `target_height_m` in `data/areas/town.json` (fence/sawhorse 1.2, cart 1.3,
notice 1.4), with the AreaBase prop path dropping each model's base onto the terrain.
The SE cart sits at [37.2, 0.3, 33.4], ~2.7 m from `reserved_SE` (limit 4.5), moved
out onto the NE grass so its handle/rail clears the sawhorses and notice sign.

## 01_barrier_north_fence (angler 0.0, 0.3, -48.2)
What I see: a dirt road runs away from the camera between two grass fields; a
log-and-rail split fence spans the road edge-on at roughly the angler's waist
height, flat on the road with its ends reaching the grass — no floating, no sinking.
The angler stands in front (south) of the fence centre, heavily blurred by the near
DoF band, with the pale glow/haze column in front of him. A notice board on two
posts stands on the grass at frame left, board face toward the plaza. A crate cart
is parked at an angle on the grass at frame right: crate box, dark bed and a spoked
wheel readable, and in the crop the handle shafts meet the cart bed/axle (no gap
here). HUD hint at the bottom: "Alpine Trail — not open yet (road crew
clearing the pass)". Clock 06:30. Flaws visible: the fence centre is partly hidden
behind the angler and the glow column; the bottom third of the frame is DoF-blurred.

## 02_barrier_south_fence (angler 0.0, 0.3, 48.2)
What I see: the same assembly mirrored on the south road. The angler stands on the
road just north of the fence line, so the fence, notice board and cart all sit SOUTH
of the angler — inside his camera-facing occlusion bubble — and are drawn dithered
(cut-out speckle) instead of solid; their orientation and grounding are therefore
read from the ground shadows: long morning shadows stretch from each prop toward the
camera across the road, and the fence's shadow runs straight across the full road
width, matching a span laid flat on the dirt with its ends on the grass. The notice
board's shadow shows its post feet on the grass at frame left; the cart's shadow at
frame right shows a box-plus-wheel footprint at an angle. The fence itself is
visible at the angler's feet as a rail line across the road, with the pale
lower-rail patch again reading as a bright band mid-fence. HUD hint: "Coast Road —
not open yet (supply cart parked ahead)". Flaws visible: the dithered props read as
"behind the bubble", not as solid art (an occlusion-cutout look, not a placement
error); the known fence white-patch; the cart handle's pale ghost arc still hangs
right of the crate with a real gap of bare grass (the detachment actually shows on
this frame; in 01 and 04 the handle shafts meet the bed/axle — a model-level flaw
visible only where noted).

## 03_barrier_ne_diagonal (angler 34.2, 0.3, -34.2)
What I see: the NE spoke recedes to the upper-left from the road junction. The
fence crosses the road diagonally: a rail panel with end posts spans from the grass
edge at frame left across most of the road, grounded, running behind the angler (he
stands just past its right end at the fence line); the right end post, rails and
its ground shadow are visible immediately right of the angler (confirmed in a zoom).
Left of the fence on the grass stands
the `h_notice_a` board with its white paper patches toward the plaza. The cart
(35.9, -33.5, ~1.7 m east / 0.7 m south of the angler) is south-east of the angler,
unreadable behind the near blur: it reads only as a dark blurred mass under the
`SignBoard_reserved_NE` post, a faint wheel ring at most. A pale board on a post
right of the road is the pre-existing `SignBoard_reserved_NE` box prop. HUD hint
at the bottom: "Northeast Trail — not open yet" (the trigger fires from this
position as intended). Flaws visible: the cart is illegible in the near-DoF band
from this spot; the bottom of the frame is heavily DoF-blurred and a dark
tree-shadow band crosses the road — scene look, not placement.

## 04_barrier_se_sawhorses (angler 34.6, 0.3, 36.2)
What I see: the SE spoke runs diagonally with the angler standing ~1.2 m from
`reserved_SE`, just south-west of the pair so he frames them instead of standing
between the camera and them. BOTH A-frame sawhorses read clearly side by side along
the road: white/pale A-frames with their cross rail, one on each side of the angler,
both grounded on the dirt and outside the occlusion bubble — the previous run's
"one clear A-frame + plank shards" reading is gone. The `h_notice_a` stands on the
road between the sawhorses and the cart, board and post frames visible, printed face
toward the plaza. The crate cart now sits clearly out on the grass at frame right
(the moved position): crate box with dark bed and spoked wheel fully readable, no
overlap with the sawhorses or the notice; in the crop the handle shafts meet the
bed/axle (no gap visible here). The pale sign on a post right of the angler is the
pre-existing `SignBoard_reserved_SE` box prop. HUD hint: "Southeast Trail — not
open yet". Flaws visible: sawhorses render pale/washed (the known atlas wash, not
repainted per job rules).

## Verdict and coverage
All six closed exits carry their assembly with correct orientation, scale
(~1.2/1.3/1.4 m via target_height_m) and grounding; notice printed faces point at
the plaza on all six (rot 0/180/-45/225/135/45). This gshot run opened and read the
four scenario frames above: N and S (both fence spans, both HUD hints), NE (fence
plus "Northeast Trail — not open yet" hint) and SE (both sawhorses side by side,
"Southeast Trail — not open yet" hint, moved cart clear). **`reserved_NW` and
`reserved_SW` are not in these frames: they are unit-tested for placement,
height and budget in `tests/test_town_barriers.gd` (TESTED by the suite: 275 passed,
0 failed) but UNVERIFIED in gshot frames here.** Golden frames unchanged
(stream/pond/hub frame-diff mean 0.000, 0 px on all four golden shots).
Cart-handle detachment: in frame 02 the gap is real (pale handle arc hanging right
of the crate with bare grass between); in 01 and 04 the opened frames/crops show the
handle shafts meeting the bed/axle, and in 03 the cart is too blurred to judge —
a model-level flaw recorded only where it shows, not a placement one.

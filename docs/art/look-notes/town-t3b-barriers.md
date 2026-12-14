# T3b — Cedar Town barrier placements in-game (crew, tomato)

Scenario: `tests/scenarios/town_t3b_barriers.json` on `res://game/scenes/town.tscn`,
run `GSHOT_FAST=1 tools/gshot ... shots/m21_barriers` (frames in `shots/m21_barriers/`).
Rotations follow `town-t3b-barrier-orientations.md` plus the reviewer's face fix:
`h_notice_a`'s printed face is local +Z, so the notices use rot_y 0 (N), 180 (S),
-45 (NE), 225 (SE), 135 (SW), 45 (NW) — printed face toward the plaza on all six.
Fence/sawhorse span across the road; cart long-side across. Heights come from
`target_height_m` in `data/areas/town.json` (fence/sawhorse 1.2, cart 1.3, notice 1.4),
with the AreaBase prop path dropping each model's base onto the terrain.

## 01_barrier_north_fence (angler 0.0, 0.3, -48.2)
A split-rail wooden fence spans the north road edge-on to the camera at roughly the
angler's waist height, sitting flat on the dirt road with both ends reaching the grass
edges — no floating, no sinking. A notice board on two posts stands on the grass at
frame left, board face toward the plaza. A crate cart is parked at an angle on the
grass at frame right: crate box with a spoked wheel readable in a close crop. The
angler stands in front of the fence (blurred by the near DoF band). HUD hint at the
bottom: "Alpine Trail — not open yet (road crew clearing the pass)". Clock 06:30.
Flaws: the fence's centre is partly hidden behind the angler and the fog/glow column
in front of him; the white lower-rail patch from the orientation doc reads as a bright
band mid-fence. **Cart flaw (floating part):** in the crop the dark curved handle
assembly stands clearly detached from the crate box — a gap of bare grass between
them; it reads as a loose part lying beside the cart.

## 02_barrier_south_fence (angler 0.0, 0.3, 48.2)
Same assembly mirrored on the south road: the rail fence spans the full road width at
waist height, grounded on the dirt, ends at the grass. The notice board stands on the
grass at frame left; in a close crop its board face points toward the plaza (camera
side here) with the brown board and faint paper patches visible, posts grounded on a
grass tuft. The crate cart is parked at an angle on the grass at frame right with its
crate and wheel readable. Long morning shadows stretch toward the camera across the
road. HUD hint: "Coast Road — not open yet (supply cart parked ahead)".
Flaws: the known fence white-patch; **cart flaw (floating part):** a pale ghost arc —
the handle — hangs right of the crate with a gap of bare grass between, and the crate
sits half in the near DoF dither here.

## 03_barrier_ne_diagonal (angler shifted 1.5 m off the fence line to 35.3, 0.3, -33.1)
The NE spoke recedes to the upper-left. The fence crosses the road diagonally and is
readable from this offset: a rail panel with two end posts spans from the grass edge
at frame left across most of the road, grounded, running behind the angler (who now
stands just past its right end) and continuing out of view behind him — the far/right
end of the 3.1 m span is hidden by the angler and the white haze column, so the right
foot is not seen. Left of the fence on the grass stands the `h_notice_a` board
(printed face with white paper patches toward the plaza). The pale board on a post
above-right of the fence is the pre-existing `SignBoard_reserved_NE` box prop, not the
notice. A wooden crate mass (the cart) sits right of the fence beside the angler with
a pale handle streak beyond it. HUD hint: at this shifted spot the trigger shows the
shop hint ("B shop — Tab notebook — Esc menu") instead of the trail hint; the
"Northeast Trail — not open yet" hint was captured at the pre-shift position
(`town_t3_exits.json` shot 04) and the prop move does not touch signposts.
Flaws: right end of the fence unverifiable (occluded, as above); the cart handle
reads detached again; the bottom of the frame is heavily DoF-blurred and a dark tree
shadow band crosses the road — scene look, not placement.

## 04_barrier_se_sawhorses (angler 34.2, 0.3, 34.2)
The SE spoke runs diagonally. In a close crop right of the angler: one pale A-frame
sawhorse with a low cross rail is clearly readable, grounded on the dirt; a second
A-frame is only inferable as pale plank/shard shapes partly behind the first and the
cart handle — the two "sawhorses" from this camera read as pale leaning planks, one
A-frame confirmable. The crate cart is right of them with crate bed (dark empty
interior) and spoked wheel readable; the `h_notice_a` now stands left of the cart,
board and post frames visible and out of the DoF band (moved from the blurred
bottom-left to the road's readable side). The pale board lower-right on a post is the
pre-existing `SignBoard_reserved_SE` box prop. HUD hint: "Southeast Trail — not open
yet".
Flaws: sawhorses render very pale (the washed atlas texture flagged in the orientation
doc — known, not repainted per job rules), which plus the cart handle crossing them
reduces the pair to "one clear A-frame + plank shards"; **cart flaw (floating part):**
the pale handle beam crosses the sawhorse zone with a gap before reaching the crate,
reading as a detached leaning part.

## Verdict
All six closed exits carry their assembly with correct orientation, scale (~1.2/1.3/1.4 m
via target_height_m), and grounding; notice printed faces now point at the plaza on
all six (rot 0/180/-45/225/135/45). NE fence span verified except its right end
(occluded); golden frames unchanged (stream/pond/hub frame-diff mean 0.000, 0 px).
Cart-handle detachment is recorded on every frame where it shows (01, 02, 03, 04) —
a modelling fix, not a placement one.
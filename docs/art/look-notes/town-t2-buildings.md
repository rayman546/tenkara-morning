# Town T2: building placement (town-buildings-place, 2026-12-13)

## What was placed

`data/areas/town.json` now carries a `lots` array (16 entries, L1..L15 + HOUSE) built from
`town_layout_v2.json` (positions, `angle_ccw` lot rotation, 9.9 x 9.2 m pads) with the door
sockets from `cedar_town_terrain.kit.json` (`door_<id>`, Blender axes converted to Godot
(x, z, -y) / (dx, -dz)). `AreaBase._build_lots()` (called from `_ready()` right after
`_build_props`) turns every lot into a `Lot_<id>` Node3D (y snapped to `AreaGeo.ground_y`,
which measures 0.4 m at all 16 pads) plus a `Door_<id>` Marker3D at the door socket, and
`_build_colliders` adds one rotated box collider per lot (78% of the pad footprint,
`rot_y` handled by the new rotated-box branch in `Angler.resolve_collisions`).

Model assignments (target height, `model_rot_y` so the front door faces its door socket,
per `town-t2-building-orientations.md`):

| lot | model | target h | model_rot_y | door faces |
|-----|-------|----------|-------------|------------|
| L12 | b_fish_market.glb | 5.5 | 0 | S (E-W road) |
| L4 | b_rod_shop.glb | 7.0 (y_offset -0.10) | 270 | S |
| L5 | b_line_shop.glb | 4.5 | 270 | S |
| L6 | b_fly_shop.glb | 5.0 | 315 | SW (SE diagonal) |
| L1 | b_house_a.glb | 6.0 | 270 | W |
| L3 | b_house_c.glb | 6.0 | 315 | SE |
| L7 | b_house_a.glb | 6.0 | 315 | SW |
| L8 | b_house_b.glb | 6.0 | 270 | W |
| L9 | b_house_c.glb | 6.0 | 180 | W |
| L11 | b_house_a.glb | 6.0 | 225 | NW |
| L15 | b_house_c.glb | 6.0 | 0 | E |
| HOUSE | b_house_b.glb | 6.0 | 0 | S |

Reserved gray-box lots (no model, `height_m` + `color`, dark-wood door marker on the face
toward the door): L2 inn_kitchen_later 6.5 m, L10 outfit_shop_later 5.0 m, L13
pet_store_later 5.0 m, L14 museum_later 6.5 m.

Triangle budget: terrain 118,078 + 12 modeled buildings (~8k tris each, b_rod_shop 9k)
= ~214k < 250k (test-measured, passes).

One implementation note: the cached GLB templates in `_build_lots` are freed after the
duplicates are made (the duplicates share the refcounted meshes/materials). Without this
the headless renderer leaks 7 mesh/material/texture RIDs at exit, which `tools/crew-check`
counts as failure lines.

## Frames (tests/scenarios/town_t2_verify.json, GSHOT_FAST=1, all four opened)

`shots/01_west_house_fish.png` (angler at -28.0, 0.3, 1.5): angler stands on the gray
E-W road; top-left HOUSE (b_house_b) with its barrel/porch grouping on the pad, top-right
L12 fish market with the open crate-counter storefront facing south toward the road, the
dark pond water filling the bottom of the frame. Buildings sit on their pads, no floating.

`shots/02_east_tackle_shops.png` (28.0, 0.3, 1.5): on the east road; top-left L4 rod shop
(wood + barrels) and top-right L5 line shop, both fronting south toward the road the
angler stands on, gray pads under both.

`shots/03_se_fly_shop.png` (16.0, 0.3, 14.5): the SE diagonal road runs NW-SE across the
frame (stitched green edge follows it); top-right L6 fly shop with its porch, posts and
shelf facing SW down the diagonal toward the angler — door toward its door socket. Base
on the pad with the stone step apron visible.

`shots/04_nw_reserved_museum.png` (-15.5, 0.3, -19.0): the reserved museum gray box
(6.5 m, gray-purple) fills the right of the frame, rotated 45 deg so its face runs
parallel to the NW diagonal road; the dark-wood door marker sits on the SW face toward
the road where the angler stands. Grounding and diagonal alignment confirmed.

Labels: **TESTED** — the four frames above were opened and read;
`TEST_ONLY=test_town_buildings.gd,test_area_town.gd,test_wade_contract.gd` = 11 passed,
0 failed; full suite 255 passed, 0 failed;
`tools/crew-check gshot tests/scenarios/town_t2_verify.json --fast --expect area_id:town`
= CREW-CHECK PASS with `area_id: town` in the verdict.
## v2: the 4 reserved-lot buildings installed (town-reserved-buildings, 2026-12-14)

Asset request 20261212-town-reserved-buildings is DELIVERED. `tools/model-install --external`
installed `b_inn_kitchen` (8000 tris), `b_outfit_shop` (6999), `b_pet_store` (7000) and
`b_museum` (9000) from `trellis-test/out/pixelified/v2/*_px.glb` (kind building, source
"SDXL + TRELLIS + pixelify"); all four have `.source.json` stamps. The four gray boxes in
`data/areas/town.json` (L2, L10, L13, L14) are replaced by the real models with
`target_height_m` 6.5 / 5.0 / 5.0 / 6.5 and `y_offset` -0.08 to tuck the thin base slab
under the 0.40 m pad; `height_m`/`color` keys removed.

### Front-door orientations (measured, `shots/t2_v2_orient/`, all frames opened)

The hub frames from `tools/model-shot --area hub` were too small/dark to read the porches,
so the identifications use hide_area gshot renders (`.crew-scratch/row_*.json`,
`shots/t2_v2_orient/b_*_row.png`): four copies per building at rotations 0/90/180/270 in
one lit row, plus face-on 3.2-scale close-ups (`b_inn_kitchen_0_180.png`,
`b_pet_store_0_180.png`). Convention as in `town-t2-building-orientations.md`: the camera
sees +Z at rot 0, -X at rot 90, -Z at rot 180, +X at rot 270; theta = bearing(target) -
bearing(front), S=0 SE=45 E=90 ... W=270 SW=315.

| building      | front at rot0 | evidence                                                                                          | lot | faces | model_rot_y |
|---------------|---------------|---------------------------------------------------------------------------------------------------|-----|-------|-------------|
| b_inn_kitchen | (0, 0, -1)    | r180 gable end: stone steps up to a dark doorway under a warm wood noren lintel, chunky stone chimney w/ exterior stair beside it; r0 is a blown-out veranda, r90 a long eave side with an arched niche | L2  | SE    | 225         |
| b_outfit_shop | (-1, 0, 0)    | r90: wide sage awning over the open display porch, central door, shelves of goods, crates/baskets at the entrance; r270 is the plain blank white wall the request warned about | L10 | NW    | 315         |
| b_pet_store   | (0, 0, +1)    | r0: small shingled-awning porch over the doorway with the woven baskets and wooden kennel boxes beside it (r180 is a wider open veranda, r90 the rounded teal-trimmed annex) | L13 | SW    | 315         |
| b_museum      | (+1, 0, 0)    | r270: full-width porch roof on posts, arched canopy, and the stepped entry porch with bright steps at the centre, two chimney towers flanking the slate roof; r180 is the plain stone-base back | L14 | SW    | 225         |

### Frames (tests/scenarios/town_t2_verify.json extended to 7 shots, GSHOT_FAST=1, all opened)

The original four shots only covered the museum among the new buildings, so
`05_ne_inn_kitchen`, `06_sw_outfit_shop` and `07_nw_pet_store` were added to the scenario.

`shots/t2_town_v2/01_west_house_fish.png` + `02_east_tackle_shops.png` + `03_se_fly_shop.png`:
unchanged from the v1 placement (houses, shops, pond all as before).

`shots/t2_town_v2/04_nw_reserved_museum.png` (-15.5, 0.3, -19.0): the real b_museum now
fills the right of the frame — white-plaster/dark-timber 2-storey on its stone base, the
timber entry porch with posts facing SW toward the angler and the NW diagonal road, base
slab tucked under the pad, rotated 45 deg parallel to the road.

`shots/t2_town_v2/05_ne_inn_kitchen.png` (16.0, 0.3, -17.0): the real b_inn_kitchen on L2,
in the town's dawn shadow (sun_energy 2.55); a brightened crop (`.crew-scratch/inn_shots/`)
shows the 2-storey dark-roofed inn with its stone foundation wall and the entrance steps
facing SE down the diagonal toward the road, on the pad, no float.

`shots/t2_town_v2/06_sw_outfit_shop.png` (-12.0, 0.3, 29.5): the real b_outfit_shop on L10
seen from the SE — the plain white +X wall with the crates, barrels and posts at its base
(its awning porch faces NW onto the plaza road, away from this camera, as measured); sits
on the gray pad.

`shots/t2_town_v2/07_nw_pet_store.png` (-20.5, 0.3, -26.0): the real b_pet_store on L13 —
half-timbered gable with the awning porch, woven baskets, barrels and kennel boxes facing
SW toward the road the angler stands on, rounded annex behind; on the pad.

Triangle budget: terrain 118,078 + 16 modelled buildings (7-9k tris each; the four v2
buildings add 30,999) = 245,073 tris (GLB accessor count, matching the test), under the
250,000 test budget (test passes).

Labels: **TESTED** — the seven frames above were opened and read;
`TEST_ONLY=test_town_buildings.gd,test_area_town.gd,test_wade_contract.gd` = 11 passed,
0 failed; full suite 255 passed, 0 failed.

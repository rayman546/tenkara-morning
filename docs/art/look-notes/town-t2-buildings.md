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
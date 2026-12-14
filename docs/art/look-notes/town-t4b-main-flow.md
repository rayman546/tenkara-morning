# Title -> Cedar Town main flow (m22-t4b) — frame notes

Scenario: `tests/scenarios/title_to_town_t4b.json` on `res://game/scenes/title.tscn`,
run with `GSHOT_FAST=1 tools/gshot ... shots/m22_main_flow`. Both frames opened and read.

## `shots/m22_main_flow/01_title_screen.png` — TESTED
Key-art title screen: a painted mountain river valley at dawn. A conifer forest frames
both sides; layered blue-grey mountains fade into haze in the background. A river runs
from the upper right down through the middle, with white-water rapids and a small cascade
over rocks in the center; big grey boulders line the banks. On the left bank a tenkara
angler in a wide-brimmed hat stands on a gravel bank mid-cast, its own line landing on a
fly mid-frame right. Warm golden light on the water and rocks. The words "Tenkara Morning"
in large cream serif letters with a brown outline sit across the upper middle. The long
line arcing across the top of the sky is title-logo decoration, not the painted angler's
cast: a rod drawn at the logo texture's left edge, its butt clipped at the frame edge,
curving to a fly beside "Morning". Two wooden buttons at the lower center: "New Game"
(focused, lighter) and "Quit"; the Continue button is hidden (no save).

## `shots/m22_main_flow/02_arrived_in_town.png` — TESTED
In-engine dawn view of Cedar Town. The angler sprite (straw hat, green shirt, waders)
stands on a brown dirt-and-cobble road running left-right across the lower half of the
frame, directly in front of the HOUSE building (a white-plaster house with dark timber
posts and a shallow plank roof with a thin red stripe along the eave) at the top of the
frame: under its awning there is a wooden shelf unit, a tan sack, a pale-yellow crate, a
green bucket/pot and grey stone blocks. The angler's rod points away from the camera, its
thin line crossing in front of the hat. The angler casts a long shadow to the left across
the road, matching the low dawn sun. Green grass fills the top corners; the foreground
below the road fades into soft brown blur (tilt-shift depth of field). HUD: top-left chip
"Idle · - · Sakusa Kebari" with a coin count of 0; top-right chips show flower/pond icons,
clock 06:30, 0/8, and "none"; a bottom banner reads "B sell fish · Tab notebook · Esc
menu" with a small ledger icon.

## Flow evidence
- `Game.state_summary()` after the Space press: `{"angler_pos":[-35.56,0.3,-0.9],"area_id":"town","fishing_state":"IDLE","frame":129,"hour":6.5,"scene":"Town","season_id":"spring","tension":0.25}` — `area_id: "town"` as required.
- Spawn `(-35.56, 0.3, -0.9)` is the `town.json` spawn, ~1 m in front of the HOUSE door
  at `(-35.56, -2.04)` on the west road (frame matches: angler facing the house).
- `tools/crew-check gshot ... --expect area_id:town` -> CREW-CHECK PASS.
- Golden diffs: all 4 frames mean 0.000 / 0 changed px (hub, pond, stream idle, stream drift).
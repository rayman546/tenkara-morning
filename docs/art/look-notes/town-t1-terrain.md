# Town T1 terrain — frame notes (crew `tomato`, gshot run shots/t1_town)

Scenario `tests/scenarios/town_t1_verify.json`, `GSHOT_FAST=1 tools/gshot ... shots/t1_town`,
scene `res://game/scenes/town.tscn`, area `town` (Cedar Town), spring 06:30 dawn look from
`data/areas/town.json`. All three frames opened and read.

## 01_town_spawn.png
Angler at the spawn (-35.56, 0.30, -0.90) on the west road: he stands on a wide, flat
tan-grey road plane that runs north (away from camera) to the horizon, bordered by green
grass on both sides and a darker treeline/grass band behind him (south). A long dawn shadow
stretches up-left (sun low in the SE), plus his own hat/rod shadow on the road. No HOUSE pad,
no pond in frame: the pond is to the south (behind the camera) and the buildings/props are
T2-T7, so an empty road + grass is the expected T1 result. The road surface reads slightly
washed-out flat grey in the mid-frame (mist band over it) but does not clip to white.
HUD/hint bar render normally; no black gaps or seams at the road edges.

## 02_town_square.png
Angler teleported to the central plaza (0, 0.3, 2.0): he stands on a large flat pale-grey
plaza surface filling most of the frame, with the spoke road visible as a lighter band running
off to the upper-right and a second faint diagonal edge upper-left; grass corners intrude at
all four image corners. The plaza is very flat and uniform — expected for T1 (no fountain,
stalls, lamps or buildings yet) — and, like frame 1, stays under the exposure ceiling (the
balanced dawn look's ground_dark_tone 0.68 / mist keep the road/plaza from overexposing; the
surface is light but still shows the shader's mottling in the grass and a soft fog gradient
toward the far edge). Long shadow up-left again. No render artifacts.

## 03_town_pond_wade.png
Angler moved to (-38.0, 4.5) in the town pond shallows. `Game.state_summary()` reports
`angler_pos [-38.0, -0.35, 4.5]`, i.e. ground -0.35 m under water level 0.0: he wades at
~0.35 m depth. Visible: the WadeRipples collar is a clear concentric ring right around his
boots at the waterline, boots/submerged legs below the teal water surface; the pond surface
fills the lower frame with scattered bright specular speckles; the near bank is a dirt band
with a grass edge above it, and further north another light strip (the far bank/road edge)
runs across the frame. Shadows still long and up-left. The pond reads as water (not a
transparent overlay on grass), the shoreline transition grass->dirt->water is clean, and the
submersion + ripple ring match the wading contract (0.35 m <= 0.55 m).

## Verdict
TESTED: terrain model, heightmap, pond wade and the scene all behave as the tests describe
(`tools/terrain-check` 148/148 PASS, targeted tests 7/7, full suite 251/0). Visually the town
is bare but correct at T1: flat dawn-lit roads/plaza without overexposure, a functioning
wading pose with ripples in the pond. Remaining visual work is the T2-T7 content (buildings,
props, NPCs, lanes), not a terrain problem.
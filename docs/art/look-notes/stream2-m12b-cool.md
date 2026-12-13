# stream2 m12b: cool the dawn — per-area sun/ambient/fog override + warm the spit locally

Job "stream2-cool-dawn" (pillar 3), rev 2 after reviewer findings. m11 fixed everything it could
around the season sun; its honest list item 1 was that the lit cliff faces stayed warm brown under
`data/seasons.json` spring `sun_color` [1.0, 0.72, 0.42]. `scene_look.gd` now reads
`sun_color` / `ambient_color` / `fog_color` from the area look dict (m11's NEEDS, landed), so this
job only touches `data/areas/stream2.json` ("look" dict); `data/look.json`, `data/seasons.json`,
every other area, and the approved DOF keys are untouched. Scenario and framing are unchanged from
m11 (`tests/scenarios/look_stream2_m11.json`, cast to the Deep Pool).

**Rev-2 history (reviewer round):** r-1..r-3 cooled the sun and raised `sun_energy` 2.4→3.0. The
cliff went cool slate (good; crop R−B +18 → −10) **but the spit's warmth collapsed with it**: sand
R−B fell from ~74–85 (m11) to ~30–44 and the PoolLight pool read as a faint smudge on pale beige
sand, not golden. The r-1..r-3 frames also lost the angler's warm anchor: sprite-region mean went
from warm (132,103,60) to near-neutral (136,133,110) — crisp but a pale grey-white figure. Rev-2
(r-4..r-7) warms the ground locally instead of more global sun energy; final == `shots/m12b/check`
== r-7.

## Key finding: the sand is NOT the ground shader

The reviewer's suggested levers (`ground_dirt_tint`, `ground_dry_lighten`, `ground_saturation`,
`ground_albedo_scale`, `ground_light_tone`) drive `ground_material()` — the **grass/bank** shader.
The spit, bed and cliff are terrain surfaces ("gravel"/"bed"/"rock") built with
`SceneLook.terrain_rock_material(kind)` (rock shader), tuned by the `<kind>_*` keys in the look
dict. Proof: r-4 changed ground_saturation 0.72→0.9, ground_dry_lighten 1.0→1.2 and added
ground_dirt_tint; the sand crops did not move **at all** (pool R138/G117/B94, identical to r-1's
138/117/94) while the grass band did change. So the sand's warmth levers are `gravel_*` keys —
EXCEPT `gravel_base_color`, which stays forbidden: `test_terrain_rock_material_gravel_color_matches_look_json`
compares it against data/look.json and `Game.load_area("stream2")` leaves stream2's look as the
static area override (m11 hit exactly this; the test is not mine to edit).
The ground keys below still matter for the cliff-top grass and the banks, and are kept because they
restore bank colour lost to the cool sun.

## Before -> after (every changed key, final r-7 vs the m11 final)

| key | m11 final | m12b final (r-7) | why / measured |
|---|---|---|---|
| sun_color | (absent; season spring [1.0, 0.72, 0.42] — strong orange) | [0.96, 0.88, 0.78] | the cool-dawn sun. Started [0.92, 0.88, 0.82] (r-1): the cliff went cool slate but the sand lost its warmth with it (pool R−B +44 vs m11's +74–85). Nudged R up / B down one notch at r-7: pool back to +51.5, sprite +30.5, cliff still negative (−4.8). Still far less saturated than the season orange (R−B ratio 0.18 vs 0.58) |
| ambient_color | (absent; season spring [0.15, 0.22, 0.44]) | [0.58, 0.70, 0.88] | brighter cool sky-fill; shade reads blue-slate, not near-black blue |
| fog_color | (absent; season spring [0.42, 0.5, 0.6]) | [0.64, 0.74, 0.84] | the haze behind the cedars lightens to cool dawn mist |
| sun_energy | 2.4 | 3.0 | the cool sun carries less energy than the saturated orange one; 2.4/2.6 (r-1/r-2) read flat. At 3.0 the grass band is natural olive and the angler crisp, no bloom. NOTE (rev-2): raising this alone brightened everything without restoring the spit's warmth — the warmth fix below is separate |
| ambient_energy | 0.28 | 0.22 | the blue-heavy ambient fill was washing B into the lit sand; −0.06 lets the warm pool read. Cliff shade stays deep and cool (it is already dark) |
| sprite_light_scale | 0.82 | 1.0 | maximum compensation for the angler's colour loss (sprite mean 136/133/110 → 157/151/126, R−B +21.6 → +30.5); no hat/shoulder bloom returned at 1.0 |
| ground_saturation | 0.72 | 0.9 | bank/grass colour back under the cooler sun (grass band, not sand) |
| ground_dry_lighten | 1.0 | 1.2 | dry tufts on the banks lift with the warmer dirt |
| ground_dirt_tint | (absent; global [0.34, 0.25, 0.17]) | [0.42, 0.30, 0.16] | warm ochre dirt patches on the grass/bank shader (does NOT touch the sand — see finding above) |
| gravel_albedo_scale | 0.75 | 0.95 | m11 dropped it to 1.0->0.75 to stop orange sand GLOWING under the orange season sun; with a cool sun the 0.75 just greyed the spit. 0.95 = bright sand, no glow (p90 checked by eye; no bloom) |
| gravel_light_tone | (absent; rock default 1.5) | 2.6 | the lit sand band (rock shader's `light` term, faintly warm vec3(1.04,1.0,0.93)) — the main local warmth lever: pool R138→175, R−B +44→+51.5 |

Untouched and deliberate: `cliff_base_color` [0.115,0.14,0.17], `cliff_albedo_scale` 0.85, moss
0.7/[0.18,0.30,0.22], `ground_light_tone` 1.1, `ground_albedo_scale` 1.05, `ground_highlight_amount`
0.4, `ground_dark_tone` 0.68, all mist keys, all DOF keys, vignette. `lights` and `props` are
outside this job's file list.

## Round log (every frame opened, beside ot2_102.jpg / ot1_02.jpg; crops measured with a .crew-scratch RGB probe)

- **r-1** (cool sun, sun_energy 2.4): cliff cool grey slate with mossy patches — warm brown gone;
  water cool blue-grey with sparkle both sides; angler crisp. Delta: frame flat/dim, spit pale
  beige/tan, pool a faint smudge (pool R−B +44.3, mid +11.5), sprite near-neutral (132/131/110).
- **r-2** (sun_energy 2.6): marginal lift; spit still pale beige. Not enough.
- **r-3** (sun_energy 3.0): grass band natural olive, spit slightly warmer but still pale
  beige/tan, pool not golden (pool +44.3 unchanged from r-1 in hue). This was the frame the first
  review judged: cool cliff good, warm/cool payoff NOT delivered.
- **r-4** (ground keys): sand crops pixel-identical to r-1 — the finding above; grass band warmer.
- **r-5** (gravel_albedo_scale 0.95, gravel_light_tone 1.8): sand brightens (pool R157, +45.5).
- **r-6** (ambient_energy 0.22, sprite 1.0, gravel_light_tone 2.2): pool +46.8, sprite (151/149/127).
- **r-7 = check** (sun [0.96,0.88,0.78], gravel_light_tone 2.6): kept. See below.

## Final frames (check == r-7 pixel-identical; opened beside the references)

- `m11_idle.png`: the cliff is a cool charcoal-slate face with dark strata and mossy patches
  (crop R−B −4.8, cooler than before at the strata line) under a muted olive cliff-top band; the
  water is cool blue-grey with sparkle on BOTH sides; the spit is a warm golden-tan sandbar with
  the PoolLight pool clearly warmer and brighter around the angler (pool crop R175/G151/B124,
  R−B +51.5 vs m11-era 74–85 and vs r-3's +44) — a visible warm pool against the cool cliff and
  water, though not as golden as the m11 orange-sun version; the angler carries warm colour again
  (sprite crop 157/151/126; orange hat/vest read), crisp, no bloom; long cool shadow falls right;
  boulder cluster lower-left, ferns lower-right in the vignette; cool grey mist behind the cedars.
- `m11_drift.png`: rod bent, line reads clearly over the blue water, orange fly at the rod tip
  unmistakable; framing and grade identical to idle.

## What STILL differs from the reference (honest list)

1. The pool is warm golden-tan, not the deep gold of ot2_102's lit spit: pool R−B recovered
   +44 → +51.5 but the m11 era measured +74–85 because the SEASON sun itself was orange
   (R−B ratio 0.58). Under a genuinely cool sun the sand albedo (gravel_base_color, frozen by
   test_terrain_rock_material_gravel_color_matches_look_json) caps the ratio; the remaining gap
   lives in the `lights` array (pool energy/range/colour — outside this job's file list). Pushing
   `gravel_light_tone` past 2.6 starts washing the sand toward beige-white.
2. The sprite is warm-anchored again but its mean (157/151/126) is still less saturated than the
   m11 orange-sun frame (132/103/60): R−B +30.5 vs +72. The cool sun is the cause; sprite_light_scale
   is already at its 1.0 ceiling.
3. The cliff moss reads a touch green under the ambient fill vs ot2_102's grey-charcoal-with-a-hint-
   of-green; one notch less `cliff_moss_amount` would close it, but 0.7 is an m11-reviewed value.
4. The warm haze behind the cedars is now cool grey mist — closer to ot1_02's fog, still a stripe,
   not a bank. The boulder/fern corners are unchanged m11 masses, not crisp rim-lit foreground.

## Checks run (final state == r-7, from the repo root)

- `godot --headless --path . -s tests/run_tests.gd`: **240 passed, 0 failed** (no SCRIPT ERROR;
  the exit-RID-leak ERROR lines are the usual headless teardown noise).
- `GSHOT_FAST=1 tools/gshot tests/scenarios/look_stream2_m11.json shots/m12b/check`: m11_idle.png
  + m11_drift.png written, no WARN/TIMEOUT, pixel-identical to r-7. (The command's `rm -rf`
  prefixes are guard-blocked for crew agents; gshot writes in place.)
- Golden: stream/pond/hub re-rendered into `shots/m12b/golden` +
  `tools/frame-diff tests/golden/look shots/m12b/golden`: **FRAME-DIFF OK, changed px 0, all 4
  frames** — the overrides are area-scoped, nothing else moved.
- Briefed python range check on the look block: exit 0 (sun_color 3 channels, b = 0.78 >= 0.65).
- Crop probe (`.crew-scratch/rgb.py`, mean RGB of fixed boxes on m11_idle.png, 1600x900):
  pool_left 175/151/124 (+51.5), sand_mid 95/90/75 (+20.0), spit_far 158/139/117 (+40.7),
  sprite 157/151/126 (+30.5), cliff 64/67/69 (−4.8).
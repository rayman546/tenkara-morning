# stream2 m11: grade the shot — fix the beige wash, frame the corners, warm pools, mist

Job "stream2-look-grade" (pillar 3). All tuning lives in `data/areas/stream2.json`
("look"/"props"/"lights"); `data/look.json`, `stream.json`, `pond.json`, `hub.json` untouched;
the approved DOF keys (`dof_band_far_m` 5.0, `dof_idle_band_far_m` 12.0, `dof_far_transition` 4.0)
are intact. Scenario `tests/scenarios/look_stream2_m11.json` (`m11_idle` / `m11_drift`, cast to
the Deep Pool). Reviewer rounds: r-1..r-5 (first pass, judged NOT converged), then r-6..r-9
after the review; final frames are `shots/m11/r-10` == `shots/m11/check` (r-10 = r-9 minus one
key, see gravel_base_color below).

Prop placement is measured, not guessed: a gshot eval probe (`.crew-scratch/probe_proj.json`,
`Camera3D.unproject_position` in the live stream2 scene, viewport 1600x900) showed the r-1..r-5
boulders at x px <= -108 (off-frame left; the "clipped slab" the reviewer saw was the terrain
edge) and gave the final picks: boulder (-2.3, 6.1) -> ~(100, 800) lower-left corner mass,
ferns (5.6, 6.2)/(6.6, 6.0)/(5.2, 5.9) -> ~(1250, 800)/(1390, 790)/(1220, 775) lower-right.

## Before -> after (every changed key, final state vs the m10b baseline)

### "look"

| key | before | after | why / measured |
|---|---|---|---|
| ground_saturation | 0.2 | 0.72 | bank colour back instead of khaki |
| sun_energy | 9.5 | 2.4 | killed the white bloom wash; 2.4 (not 3.2) because the season sun [1.0,0.72,0.42] keeps re-warming the frame at higher energy |
| glow_intensity | 2.0 | 0.65 | halos gone; less smear over the horizon |
| glow_bloom | 0.14 | 0.06 | no bloom over the cliff |
| ambient_energy | 0.1 | 0.28 | cool ambient ([0.72,0.78,0.90]) balances the warm sun in shade |
| sprite_light_scale | 0.5 | 0.82 | angler crisp, no shoulder/head bloom (with the spit light moved off his head, r-8/r-9) |
| vignette_strength | 1.1 | 0.75 | moody corners, ferns readable inside them |
| vignette_softness | 0.74 | 0.75 | explicit, inside the briefed band |
| cliff_albedo_scale | 1.5 | 0.85 | cliff no longer glows |
| cliff_base_color | [0.29,0.27,0.235] | [0.115,0.14,0.17] | cool blue-grey dawn stone; crop mean fell 112/82/43 (r-1 band) -> 49/40/31 (r-9 cliff face) |
| cliff_light_tone | 1.35 | 1.0 | toned the bright warm strata band |
| cliff_moss_amount | 0.5 (global) | 0.7 | mossy cool patches on the face, like ot2_102's cliff |
| cliff_moss_tint | [0.26,0.36,0.15] (global) | [0.18,0.30,0.22] | cooler, less yellow moss |
| gravel_albedo_scale | 1.0 | 0.75 | spit stopped glowing orange sand. A per-area gravel_base_color [0.30,0.315,0.33] was tried in r-9 but had to be dropped: `Game.load_area("stream2")` in test_area_stream2 leaves the stream2 look as SceneLook's static area override, and test_terrain_materials then compares terrain_rock_material("gravel") against data/look.json's gravel_base_color (tests are not mine to edit) |
| ground_light_tone | 2.9 | 1.1 | tamed the glowing grass band on the cliff top |
| ground_albedo_scale | 2.4 | 1.05 | the cliff-top band was the global 2.4 albedo under the warm sun |
| ground_highlight_amount | 1.0 | 0.4 | less hot tip specular |
| ground_dry_lighten | 1.2 | 1.0 | removed the dry yellow cast |
| ground_dark_tone | 0.74 | 0.68 | deeper cool shade in grass |
| mist_density | 0.32 | 0.12 | the old 0.38 was a flat grey SHEET: one mist slab sits at the average water level (0.275), so it stood 0.8 m over the right water (level 0.0) but only 0.3 m over the left (level 0.55) — a grey right half with a seam at the riffle. Thin cool mist fixes it; water measures blue both sides (r-8: L 55/73/78, R 56/65/65) |
| mist_emission_energy | 0.18 | 0.05 | no self-glow sheet |
| mist_color | [0.9,0.87,0.82] | [0.75,0.80,0.85] | cool dawn haze, not warm fog |
| mist_height_m / mist_below_m | 0.35 / 0.5 | 0.35 / 0.3 | shallower slab, hugging the water |
| mist_edge_fade / mist_margin_m | 0.6 / 2.0 | 0.85 / 5.0 | soft box edges, hidden under the banks |

### "props" (positions from the measured projections above; all `solid: false`)

| prop | before | after |
|---|---|---|
| boulder 1 | [-3.2, 5.4] s0.9 (then -4.6, 6.6 — both off-frame left) | [-2.3, 6.1] s1.05 r15 |
| boulder 2 | [-2.0, 4.8] s0.68 | [-1.6, 5.9] s0.6 r-55 |
| fern 1 | [5.6, 5.0] s0.85 | [5.6, 6.2] s1.15 r30 |
| fern 2 | [6.8, 5.8] s0.7 | [6.6, 6.0] s0.8 r-25 |
| fern 3 | [-3.5, 6.0] s0.65 | [5.2, 5.9] s0.65 r110 |

### "lights" (shadowless by code; water shader does not read omni lights, so no pool sits on open water)

| pool | before | after |
|---|---|---|
| spit | [2.5,2.6,4.5] e2.5 r7.5 | [0.8,2.0,5.8] e2.6 r5.5 [1.0,0.76,0.45] — moved LEFT of the angler: at [2.5,2.2,5.3] (r-6) it sat 0.3 m over his head and the hat bloomed white |
| cliff seam | [-2.5,2.8,-1.5] e2.5 r7.5 | [-9.0,2.4,-3.8] e2.4 r6.0 — on the actual Cliff Seam lane |
| right bank | (none; r-6..r-7 had one at [5.0,1.6,-0.6] over Deep Pool water — no glint possible, the water shader ignores omni lights) | [9.0,1.5,6.5] e1.8 r5.0 — warm pool on the gravel drop-off bank under the right fern corner |

### "trees": untouched (tree-line-fix list; both tree tests pass).

## Final frames (r-10 == check; opened beside ot2_102.jpg / ot1_02.jpg)

- `m11_idle.png`: water reads blue-grey with sun sparkle on BOTH sides (no grey sheet, no seam);
  the cliff is a dark brown-grey face with cool mossy patches, darker than the waterline shadow,
  and the cliff-top grass band is a muted olive (no lime glow); the angler stands crisp, no head
  or shoulder bloom, in a warm pool left-of-centre on cool gravel; a dark boulder cluster with
  moss reads at the bottom-LEFT frame edge (its left third clipped by the corner, intentional
  framing mass); fern/grass clumps read bottom-RIGHT with a warm bank pool; cedars fill the top
  band; a soft warm haze remains low behind the tree trunks.
- `m11_drift.png`: line and orange fly read clearly over blue water; mist does not veil them;
  framing and grade unchanged from idle.

## What STILL differs from the reference (honest list)

1. The cliff and grass are still WARM brown/olive, not cool dawn stone: `scene_look.gd` takes
   the sun colour from the season (`data/seasons.json`, spring [1.0,0.72,0.42] — a strong orange)
   and there is no per-area look key for sun colour. I pushed the cliff albedo cool
   ([0.115,0.14,0.17]) and mossy, but under that sun the lit faces stay warm. Fully cooling the
   cliff needs a code change (per-area sun_colour override), see the NEEDS line below.
2. A low warm haze stripe still sits behind the cedar trunks (the season sun + far-bank grass
   under DOF + glow). Weaker than m10b, not gone.
3. The mist is now a subtle cool haze, not the ot1_02 fog BANK: the single mist slab over the
   combined water box cannot thicken on one side without the grey-sheet problem returning.
4. The bottom-left boulder cluster is half-clipped by the frame edge and reads dark (moss caps
   barely visible at this vignette); it frames, but it is not the crisp charcoal-with-rim-light
   of ot2_102's foreground rocks.
5. The bottom-right ferns read as a lit tuft + grass blades in the vignette, not a bold blurred
   foreground shape like ot1_02's bushes (no foreground strip key exists for stream2).

## Checks run (final state, from the repo root)

- `godot --headless --path . -s tests/run_tests.gd`: **238 passed, 0 failed** (no SCRIPT ERROR).
- `GSHOT_FAST=1 tools/gshot tests/scenarios/look_stream2_m11.json shots/m11/check`: m11_idle.png
  + m11_drift.png written, no WARN/TIMEOUT (the command's `rm -rf` prefix is guard-blocked;
  gshot overwrites in place).
- Golden: stream/pond/hub re-rendered into `shots/m11/golden` + `tools/frame-diff
  tests/golden/look shots/m11/golden`: **FRAME-DIFF OK, 0 changed px, all 4 frames**.
- Briefed python range check on the look block: exit 0.
- Note: `cliff_face` crop mean went 112/82/43-class wash (r-1) -> 49/40/31 (r-10); the residual
  R>G>B is the season sun colour, see NEEDS.

NEEDS: game/scripts/world/scene_look.gd: add an optional per-area "sun_color" (and "ambient_color"/"fog_color") override read from the area look dict in build_environment(), so stream2 (and any dawn area) can cool the season sun without editing data/seasons.json, which every area shares.
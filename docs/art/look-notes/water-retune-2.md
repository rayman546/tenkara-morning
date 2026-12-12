# Water retune 2: sky reflection as unlit emission (2026-12-12, m9b)

m9 left the water a flat saturated sky-blue and the m9b value-only probe proved
values alone cannot reach the Octopath target (docs/art/look-notes/water-retune.md,
"Limits" section): in `game/shaders/water.gdshader` the sky reflection was mixed
into ALBEDO (`col = mix(base, sky_color.rgb, fres * refl); ALBEDO = col`), so the
warm dawn light and mist LIGHTED the reflection like paint. A teal albedo
rendered khaki-olive and nothing rendered dark: real water reflects without
being lit.

## The shader change (game/shaders/water.gdshader)

- ALBEDO is now the base only (deep/shallow pattern, pond darkening as before),
  no sky mix.
- The reflection moved to EMISSION, unlit:
  `vec3 refl_col = sky_color.rgb * fres * refl;` then
  `EMISSION = refl_col + sun_color.rgb * sparkle * glitter_strength * sunward * 2.0;`
  (the old `col += sun_color...sparkle` albedo line is gone; glitter lives in
  EMISSION only, and EMISSION keeps the old 2.0 factor so sparkle brightness is
  unchanged).
- New broad warm sun sheen under the sparkles, also emission:
  `EMISSION += sun_color.rgb * pow(max(dot(R, normalize(sun_direction)), 0.0), sun_band_exponent) * sun_band_strength * (0.6 + 0.4 * twinkle);`
  with new uniforms `sun_band_strength` (default 0.0) and
  `sun_band_exponent` (default 6.0).
- SceneLook.water_material() passes the two from new look.json keys
  `water_sun_band_strength` / `water_sun_band_exponent`.
- tests/test_look_water.gd: new test asserts both keys exist in look.json and
  that both parameters reach the stream and pond materials (non-null before
  comparing).

## Values (data/look.json): before (m9/rev 2) -> after

The starting values below came from the job brief; the final column is what
5 tuning rounds (all rendered, all frames opened) settled on.

| key | before | start | final | why |
|---|---|---|---|---|
| water_deep_color | [0.002, 0.008, 0.140] | [0.010, 0.040, 0.052] | [0.008, 0.048, 0.058] | dark teal albedo; green raised over rounds 4-5 so the lit base reads teal, not khaki (G >= 0.6 x B holds) |
| water_shallow_color | [0.004, 0.016, 0.180] | [0.025, 0.085, 0.10] | [0.020, 0.100, 0.115] | same, brighter teal for the drift pattern |
| water_sky_color | [0.0, 0.35, 1.0] | [0.30, 0.42, 0.48] | [0.22, 0.46, 0.55] | the reflection is emission now, so its colour survives the warm light; shifted green-teal in round 5 to pull the top-down stream band cooler |
| water_reflect_strength | 1.0 | 0.5 | 1.0 | emission reflection cannot wash the water out, so it goes back to full; it only adds unlit sky colour |
| water_fresnel_power | 0.5 | 3.0 | 0.75 | 0.5 made everything uniformly pale; 3.0 left the top-down stream bands unlit and khaki; 0.75 keeps far/near variation with a strong teal sheen everywhere |
| water_pattern_blend | 1.0 | 0.4 | 0.4 | the deep/shallow pattern modulates a fraction of the range instead of washing the surface |
| water_specular | 0.0 | 0.15 | 0.15 | small tight sheen back; harmless now that the sky is not in the albedo |
| water_roughness_stream | 0.5 | 0.25 | 0.25 | tighter specular response, matches the smoother start values |
| water_roughness_pond | 0.45 | 0.22 | 0.22 | same for still water |
| water_pond_darken | 0.0 | 0.4 | 0.4 | the pond gets its darker, deeper base back |
| water_pond_reflect_scale | 0.8 | 0.6 | 1.0 | the still pond takes the full unlit sky sheen; round 3 showed 0.6 left the pond brown |
| water_glitter_strength | 3.0 | 2.6 | 2.6 | slightly softer: emission now also carries the reflection |
| water_glitter_threshold | 0.86 | 0.86 | 0.86 | unchanged |
| water_sun_band_strength | (new) | 0.25 | 0.25 | broad warm band toward the sun, under the sparkles |
| water_sun_band_exponent | (new) | 6.0 | 6.0 | band width |

Unchanged: glitter_scale 42, glitter_bands 1.0, glitter_aspect 2.5, shimmer 2.2,
flow 0.3, water_sun_color, water_sun_glint_exponent 3.0.

## Tuning rounds (5 of 8 allowed; all frames of every round opened)

- Round 1 (start values): stream2 pool dark navy-teal and clearly darker than
  the sand bank; but the golden stream and pond bands rendered dark WARM brown
  (the lit albedo still dominated the weak fresnel^3 x 0.5 reflection).
- Round 2 (reflect 0.9, fresnel 2.0, pond 0.85): stream2 slightly bluer; golden
  stream band still brown.
- Round 3 (reflect 1.0, fresnel 1.5, sky [0.28,0.46,0.52], pond 1.0): the pond
  turned slate-teal for the first time; stream band still warm.
- Round 4 (greener albedos, fresnel 1.0): measured the golden stream band at
  (132,133,98), B-R -34 far / -4 near — still R-dominant: the warm mist floor
  beats the emission.
- Round 5 (sky [0.22,0.46,0.55], fresnel 0.75): FINAL. Stream band (131,135,104)
  far / (100,106,107) B-R +7 near; the mid/near water is cooler than the grass
  and darker (lum 105 vs grass 126-132). Stopped here: the remaining warm far
  horizon band matches the reference's own bright far shimmer band (ot2_102).

## What each final frame shows (all opened, shots/m9b/w-5)

- water_stream2 (idle): the deep pool reads as blue-teal water, clearly darker
  than the sand bank; sparkle cells cover it in patches; the far side carries a
  pale sky sheen; no flat sky-blue wash anywhere.
- water_stream2_drift: cast line and orange fly legible over the teal water;
  the glitter sits between fly and far bank; tree shadow still crosses the pool.
- golden_stream_idle: the stream band is cool grey-teal between the two banks,
  clearly the coolest surface in frame; boulders and the aim ring read against
  it; a warm sheen gathers toward the horizon under the sparkles.
- golden_stream_drift: cast line and fly easy to see against the teal water;
  water still much darker and cooler than the grass banks.
- golden_pond_idle: still dark slate-teal water with lily pads; the far edge
  takes a paler sheen; clearly darker than the surrounding grass.

## What is still off

- The far (horizon) third of the golden stream band measures B-R -27 and lum
  ~132, i.e. still warm: mostly the warm mist volume and bloom bleeding over
  the waterline, which are not water_* keys. It reads as the reference's bright
  far glitter band, but a cooler mist would make it fully navy.
- The top-down stream band is cooler grey than the saturated navy of ot2_102;
  pushing it further means a brighter sky emission, which starts to pale the
  grazing-angle stream2 pool. Trade-off left for Topher's eye.
- Sparkle coverage is fairly even across the surface; the reference clumps its
  glints more. glitter_bands/threshold are already at their tuned values.

Label: TESTED (226/0 unit tests including the new sun-band test; 5 tuning
rounds rendered with every frame opened; three goldens replaced, full suite +
frame-diff run: all four golden frames OK).
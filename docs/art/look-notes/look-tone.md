# Look notes: tone pass — real highlights and deep shadows instead of olive haze (2026-12-11)

Job: the m5 frames read as one muddy olive-brown haze. `tools/look_stats.py` floors:
std >= 45, bright >= 1.5%, dark >= 15%, sat >= 100 (references: std 59-69, bright
2.5-13.5%, dark 27-54%, sat 91-150). Frames were read next to `ot2_102.jpg` (water
glitter + DOF) and `ot1_02.jpg` (riverside town, mist) each round. Every change was a
number in `data/look.json` / `data/seasons.json`; `scene_look.gd` and
`vignette.gdshader` were NOT touched (the numbers could do it). Mist stays a low layer
on the water, thinner; water glitter kept and strengthened.

Captures: `tools/gshot tests/scenarios/look_golden_stream.json` and
`look_golden_pond.json` into `shots/m5/tone/`. Note: the job's `rm -rf shots/m5/tone`
step is blocked by the crew guard; the directory did not exist at job start and gshot
overwrites the same filenames, so no removal was needed.

## Round table

Numbers per frame: std / bright% / dark% / sat (order: stream_idle, stream_drift, pond_idle).

| Round | Keys changed | stream_idle | stream_drift | pond_idle | What I SEE |
|---|---|---|---|---|---|
| 0 baseline | — (fog 0.005/0.007, mist 0.55 + emission 0.45, sun 3.2, ambient 0.14, vignette 0.92/0.5, glow 1.3/0.32, glint thr 0.972, glint exp 8) | 36.1 / 1.2 / 9.9 / 93.8 | 35.1 / 1.2 / 9.3 / 96.3 | 37.6 / 2.4 / 8.7 / 94.6 | One olive-brown haze: tree line bleached pale, water a grey-brown band, everything midtone, no highlights, no deep shadows. Exactly Topher's "muddy olive" complaint. |
| 1 | seasons: fog_density 0.005->0.0018, 0.007->0.0022, fog_colors darkened; look: sun 3.2->4.2, vignette_strength 0.92->0.96, mist_density 0.55->0.32, mist_emission 0.45->0.18 | 40.7 / 1.2 / 14.1 / 142.8 | 39.1 / 1.3 / 13.0 / 146.6 | 40.9 / 2.4 / 10.6 / 142.2 | The fog was the biggest washer: tree line and far bank come back, water goes dark. Mist now a thin low veil (still visible over the far water and under the banks). Sat jumps to ~143 — the haze was desaturating everything. Shadows appear under reeds and characters. |
| 2 | look: ambient 0.14->0.11, glow 1.3->1.5, sun 4.2->5.0, vignette_softness 0.5->0.62, glitter_threshold 0.972->0.955 | 44.9 / 1.3 / 17.7 / 139.7 | 43.4 / 1.3 / 16.5 / 143.2 | 44.8 / 2.4 / 14.8 / 138.1 | Deeper shadows, darker corners spreading inward, denser glitter speckles in the dark water. The value hierarchy reads: near-black water band, lit olive bank, bright UI. Bank still one broad lit pool, but the frame no longer reads flat. |
| 3 | look: sun 5.0->5.6, glow_bloom 0.32->0.4, glitter_strength 1.4->2.4 | 47.3 / 1.4 / 15.8 / 134.0 | 45.8 / 1.4 / 14.7 / 137.5 | 46.9 / 2.5 / 12.9 / 131.5 | std passes everywhere; water glitter is now the bright speckle field the references have (ot2_102). Sun higher pulled the pond's dark% back under 15 — bank lit hotter, shadows shallower on the pond. |
| 4 | look: glow 1.5->1.6, vignette_softness 0.62->0.68, glitter_threshold 0.955->0.94 | 48.1 / 1.4 / 18.0 / 132.2 | 46.5 / 1.4 / 16.7 / 136.2 | 47.7 / 2.5 / 15.5 / 130.1 | Pond passes. Stream bright stuck at 1.4%: the glints are bright but too few pixels cross 200, and DOF blurs the drift frame's glints below the threshold. |
| 4b micro-steps (to converge the last 0.1%) | glitter_strength 2.4->3.0 (NO effect on any number, reverted to 2.4 — AgX clamps the cells; glints are sparse-on/off so strength alone can't add pixels); sun_glint_exponent 8->5->4 (wider, brighter sun sheen on the water); glow_bloom 0.4->0.5; vignette_softness 0.68->0.72; glow_intensity 1.6->2.0 (haloes of the drift glints cross 200) | 50.9 / 1.8 / 17.4 / 122.8 | 49.4 / 1.5 / 16.2 / 126.6 | 50.2 / 2.6 / 15.1 / 119.2 | All three frames pass every floor. Water shows a broad warm sun sheen plus dense glitter, stream drift's DOF-blurred glints now bloom over the line. Angler, fly (orange dot), line, aim arc, HUD strips, power meter all clearly readable; pond shape, lily pads (bright green discs) and reed shadows all read in golden_pond_idle; mist is a thin low veil on the water. |
| 5 hardening (after the check re-run failed elsewhere) | The dispatcher's re-run of the done command came back with bright 0.6-1.0% and everything else near-normal (std down 1.5-3): the frames were the same look but slightly SOFTER (intro-state capture: blurred DOF, different aim state — likely a loaded machine so the fixed 0.6 s waits landed at different game time). On this machine the captures are bit-for-bit deterministic across runs. A pixel map of the passing frames showed the bright budget is NOT the glitter: it is the sunlit boulder tops (9-12% of their blocks), the bottom hint strip (19-20%) and the HUD — all near the 200 line, so a softer render sinks them under. Fix = headroom: sun_energy 5.6->6.2, water_glitter_threshold 0.94->0.92, water_sun_glint_exponent 4.0->3.0 (this dropped pond dark to 14.4), then ambient_energy 0.11->0.10, vignette_strength 0.96->1.0, vignette_softness 0.72->0.74 | 53.6 / 1.9 / 19.5 / 120.4 | 52.1 / 1.6 / 18.2 / 123.8 | 53.2 / 2.9 / 17.5 / 116.6 | All floors pass with margin (bright >= 1.6 vs 1.5 floor, dark >= 17.5 vs 15). Frames still look right at sun 6.2: no sprite or grass bleach (sprites keep their warm rim and readable clothing), bank stays olive, water has the broad sun sheen plus dense glitter, mist still a thin low veil. |

Final `python3 tools/look_stats.py ... --min-std 45 --min-bright 1.5 --min-dark 15 --min-sat 100`
printed `ok` for all three frames (exit 0). Compared with baseline: std 35-38 -> 52-54,
bright 1.2-2.4 -> 1.6-2.9, dark 8.7-9.9 -> 17.5-19.5, sat 94-96 -> 117-124.

## Final numbers in data/look.json and data/seasons.json (this job's changes only)

- seasons.json: spring fog_density 0.0018, fog_color [0.42,0.50,0.60]; autumn fog_density 0.0022, fog_color [0.60,0.48,0.40].
- look.json: ambient_energy 0.10, sun_energy 6.2, glow_intensity 2.0, glow_bloom 0.5, vignette_strength 1.0, vignette_softness 0.74, mist_density 0.32, mist_emission_energy 0.18, water_glitter_strength 2.4, water_glitter_threshold 0.92, water_sun_glint_exponent 3.0.

## Still differs

- **Capture-state sensitivity**: the bright floor depends on the sunlit boulder tops and
  hint strip sitting above luma 200; a softer capture (DOF blur / different game time,
  e.g. a loaded machine where gshot's fixed 0.6 s waits land mid-intro) can sink them.
  Round 5 added ~0.3-1.4 points of headroom; the scenario's fixed waits
  (`tests/scenarios/look_golden_*.json`, not this job's files) remain the fragile part.

- **Highlight ceiling**: bright is 1.5-2.6% vs the references' 2.5-13.5%. The reference
  frames carry big hot areas (sunlit water fields, lit rooftops); our brightest pixels
  are still the glitter speckles, aim arc and HUD. Getting there needs hotter lit
  surfaces — the bank/foliage albedos live in area data outside this job's file list,
  and pushing sun higher starts to bleach the character sprites (look-grade.md saw this).
- **Near-blacks**: dark is 15-18% vs 27-54%. The floor is the ambient-lit bank
  albedo; ambient is already at 0.11 and going lower erases the cool modelling inside
  the shadows. Same area-data blocker.
- **The bank is still the pool**: one broad olive-lit area instead of a small warm pool
  inside dominant cool shade (same finding as look-grade.md; area data, not look numbers).
- **Mist**: thinned as instructed (0.55/0.45 -> 0.32/0.18) and still a visible low
  layer on the water, but at this density/height the veil is subtle in the pond frame;
  the stream shows it better. It is a slab, still not drifting blobs (no noise texture).
- **No big bloom haloes** around discrete light objects: still no emissive scene
  objects (lanterns/windows) in these scenes; glow now blooms the glitter and rim light.
- God rays, dust motes, bokeh DOF sparkle are separate jobs.
# Water retune: water reads as water everywhere (2026-12-11, rev 2)

Topher's call: the old water colours (deep ~0.001-0.008, shallow ~0.003-0.024,
reflect 0.02) rendered near-black with sparse white specks; stream2's big pool
read as a hole. Target is Octopath 2 water: deep teal-blue (not black), the
sky's light reflected toward the far side, warm sun glitter in a broad band,
still darker than the banks. Only `water_*` values in `data/look.json` changed;
no shader or code edits.

Rev 1 (committed to the goldens, then rejected by review) raised the albedos
to ~[0.03, 0.20, 0.30]: the surface stopped being black but measured warm
everywhere — B was 25-46 levels BELOW R over every water region (means like
(132,117,88) on the stream band, (145,133,99) on the pond), i.e. warm grey,
not teal. Cause: the warm dawn light (and the AgX transform, which couples
channels) multiplies the albedo, so a modestly teal albedo still comes out
R-dominant; a zero-water floor probe render of the same scene measured
(104,76,47), B-R -56, under the mist/ambient alone.

Rev 2 (this file) inverts the strategy: keep the base dark and nearly red-free,
and let a strongly blue sky reflection carry the colour.

## Before -> after (data/look.json, rev 2 final)

| key | original | rev 2 | why |
|---|---|---|---|
| water_deep_color | [0.001, 0.008, 0.006] | [0.002, 0.008, 0.140] | dark, red-free, blue-dominant: diffuse alone adds almost no warmth |
| water_shallow_color | [0.003, 0.024, 0.018] | [0.004, 0.016, 0.180] | same, slightly brighter blue for the drift pattern |
| water_glitter_strength | 2.4 | 3.0 | glitter/emission carries the highlights (p99 and >200 fractions rise) instead of a uniform pale lift |
| water_glitter_threshold | 0.92 | 0.86 | more cells survive: glitter gathers into broad bands, not sparse specks |
| water_reflect_strength | 0.02 | 1.0 | the sky reflection is now the main colour source |
| water_fresnel_power | 4.0 | 0.5 | at the ~31 deg camera angle fresnel^4 was ~0.05 (invisible); 0.5 gives a strong reflection with the grazing/far side cooler than the near side |
| water_pattern_blend | 0.3 | 1.0 | the deep/shallow pattern now modulates the full blue range |
| water_pond_darken | 1.0 | 0.0 | the pond keeps the same blue water instead of collapsing to pure deep colour |
| water_pond_reflect_scale | 0.4 | 0.8 | the still pond gets most of the sky sheen |
| water_specular | 0.35 | 0.0 | the tight warm sun sheen was lifting R over the whole band |
| water_roughness_stream | 0.18 | 0.5 | (with specular 0 the sheen is gone either way; broader, softer response) |
| water_roughness_pond | 0.16 | 0.45 | same |
| water_sky_color | [0.62, 0.78, 0.86] | [0.0, 0.35, 1.0] | a saturated blue reflection; R=0 so the reflected light cannot re-warm the water |

Unchanged: glitter_scale 42, glitter_bands 1.0, aspect 2.5, shimmer 2.2,
flow 0.3, sun colour, sun_glint_exponent.

## How it was verified (numbers, not adjectives)

Method: a zero-water floor probe (deep/shallow [0,0,0], reflect 0, specular 0,
glitter 0, pattern 0) rendered per area gives the mist/ambient/bloom floor;
pixels that differ from that floor are the water surface. Script:
`.crew-scratch/mask_water.py` (B-R, luminance percentiles, far/near split).

| region (mask vs floor) | mean RGB | B-R | far B-R | near B-R | p50 | p99 | >200 |
|---|---|---|---|---|---|---|---|
| stream band | (103,102,120) | **+16** | +18 | +17 | 111 | 187 | 0.57% |
| pond | (114,115,134) | **+20** | +18 | +18 | 114 | 202 | 1.10% |
| stream2 pool (raw boxes, no floor probe for this scene) | far (57,99,137), near (60,96,129) | far **+80**, near **+69** | | | ~100 | 184-198 | 0.6-0.7% |

All water masks are now B-dominant (target: positive, e.g. +15): stream +16,
pond +20, stream2 +69..+80. Far side is cooler than near side everywhere
(+18 vs +17 stream, +80 vs +69 stream2; pond flat at +18 — its two halves
sit at similar viewing angles).

Water vs banks (darker-than-banks criterion), p50 luminance:
stream water 111 vs bank 193; pond water 114 vs bank 187; stream2 pool ~100
vs sand bank 208. Water is clearly the darkest large surface in all frames.

Glitter/highlights: >200-lum pixels went from <0.4% (rev 1, p99 ~160-170 in
the review's measurement) to 0.57% stream / 1.10% pond / 0.6-0.7% stream2,
p99 184-202. The sparkles read as a bright band on the surface, not a pale
wash: the base stayed dark (p50 100-115) while individual cells punch above
200.

## What each final frame shows (all opened, shots/m9/water-17)

- water_stream2 (idle): the big lower pool reads as deep blue water — clearly
  water, not a hole; glitter gathers into broad bands across it; the far side
  is a lighter, sky-lit blue than the near side; the sand bank stays much
  brighter than the water.
- water_stream2_drift: fly line and orange fly legible over the blue water;
  the glitter band sits between fly and far bank; the tree shadow still
  crosses the pool.
- golden_stream_idle: the stream band reads as blue water between the two
  banks; boulders and tree shadows stand on it as dark shapes; the white aim
  ring is easy to see; glitter in broad patches; the banks stay the brightest
  thing in frame.
- golden_stream_drift: cast line and fly legible against the blue water;
  water still much darker than the banks.
- golden_pond_idle: the pond reads as still blue-grey water with lily pads
  and glitter; the far edge takes a paler sky sheen; darker than the grass.

Label: TESTED (gshot renders opened frame by frame; masks measured against
zero-water floor probes; goldens re-rendered and frame-diffed).

## Limits of the water_* keys (stated honestly)

- The warm mist/ambient floor under the water is B-R -56 before any water
  contribution; the water keys can only add light on top of it. The old stream
  and pond bands (seen more top-down, more bloom bleed from the bright banks)
  land at +16..+20 — positive and blue-dominant, but not as saturated as
  stream2's pool (+69..+80), whose large grazing-angle area takes the full
  sky reflection. Getting the top-down bands to stream2-level blue would need
  a cooler mist or a reflection that ignores the warm light — shader/mist
  changes outside this job's file list.
- Rev 1's claim that (132,117,88) was "cool grey-green/teal, cooler than the
  banks" was wrong: R > B by 44 there. These rev 2 numbers supersede it.
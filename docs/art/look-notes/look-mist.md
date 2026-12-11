# Look notes: dawn mist over the water (trait 4)

Reference: Octopath Traveler frames `ot1_04.jpg`, `ot1_09.jpg`, `ot1_10.jpg`.
Captures: `shots/m5/look-mist/` (golden_stream_idle, golden_stream_drift,
golden_pond_idle). A/B probes (same run, world frozen between shots so the
camera and fly cannot move): `.crew-scratch/drift_on.png` vs `drift_off.png`,
`pond_on.png` vs `pond_off.png`, and a real rise capture `stream_rise.png`.

Mist = one `FogVolume` ("WaterMist", FogMaterial) per area, built by
`SceneLook.build_mist()`, called from the single `AreaBase._build_water_mist()`
so every area that builds a water box gets one (whatever `water_shape` is);
volumetric fog is enabled on the WorldEnvironment; all numbers in
`data/look.json` (`mist_density`, `mist_height_m`, `mist_color`,
`mist_margin_m`, `mist_below_m`, `mist_emission_energy`, `mist_edge_fade`,
`mist_height_falloff`, `volumetric_fog_density`, `volumetric_fog_albedo`,
`volumetric_fog_emission_energy`).

## Mist thickness
- Reference: very thin — houses, rocks and cliffs behind the mist stay clearly
  visible through it; it only veils them, never hides them (ot1_04, ot1_10).
- Pass 1 (density 0.06, no emission): a heavy pale mass over the pond; the far
  water was barely legible through it.
- Pass 2 (density 0.16, no emission): measured only an ~8% veil (max pixel
  delta 20/255) — too faint to see at all.
- Pass 3 (final, density 0.55 + emission 0.45): same-camera A/B (pond, frozen
  world): far-water band mean delta 17.8/255, max 110/255 — a strong visible
  veil, roughly double pass 2's mean. It does NOT wash the water out: the
  band's luminance std falls only 19.9 → 13.3, its 5th percentile stays at
  95/255, and in the frame the dark water body, the waterline glint and the
  lily-pad dots all still read as shapes under the haze. The stream shows the
  same veil over the far water with the seams and boulders visible through it.

## Height
- Reference: mist hugs the ground/water, a low band that fades well below the
  rooftops and treetops.
- Pass 1: I first read a tall pale "dome" behind the angler as mist; a
  density-0 probe showed the identical silhouette, so the dome is the pond's
  own far water mesh + glint, NOT the mist. The mist itself only added a haze
  band over the water — pass 1's real height problem was that its haze was too
  dense, not too tall.
- Pass 3 (final): the mist is a slab from surface−0.5 m (`mist_below_m`) to
  surface+0.35 m (`mist_height_m`), thinned toward the top by FogMaterial
  `height_falloff` 0.8. In the frames it stays below the angler's chest and
  the signpost boards; it does not climb the far bank.

## Edge softness
- Reference: soft, feathered gradients — mist fades into rock and sky with no
  visible boundary (ot1_04 right edge, ot1_09 foreground).
- Pass 1: the volume's box edge showed as a hard-ish boundary over the pond.
- Pass 3 (final): FogMaterial `edge_fade` 0.6 dissolves the side edges plus a
  2 m `mist_margin_m` hides the box border under the banks. In the A/B and
  golden frames I see no rectangular boundary; the haze fades smoothly into
  the bank and the dark water.

## Colour
- Reference: neutral warm white, slightly cream where sunlit, never blue-grey.
- Pass 1: cool blue-grey [0.82, 0.86, 0.9] — read as cold steam.
- Pass 3 (final): warm neutral [0.9, 0.87, 0.82] with 0.45 self-emission
  (folded into FogMaterial.emission, which has no energy scalar) so it glows
  softly against the dark dawn water. It reads as warm morning haze; the
  stream frames lean slightly brown where the low sun tints it.

## Fly / line / rise rings through the mist
- Reference: gameplay elements always read clearly over the mist.
- The fly and line DO sit inside the slab (surface+0.03 m vs slab top
  surface+0.35 m), so this was measured, not assumed. Same-camera A/B on the
  drift frame, world frozen between shots: the fly's orange peak is
  essentially unchanged by the mist ((205,139,102) on vs (212,135,92) off) and
  the line strip keeps its brightness (mean ~179 vs ~176); fly-vs-adjacent-
  water luminance contrast halves (18.2 → 9.8) because the mist lifts the
  background, but the fly stays the most saturated, brightest dot in its
  neighbourhood and the cropped A/B images show it and the line reading
  clearly. No slab change needed.
- Rise ring — TESTED: scratch scenario cast + `Fishing.trigger_rise()`
  (`stream_rise.png`, state "RISING"): the white torus ring is plainly visible
  on the water at the fly, brighter than the mist around it, with the HUD
  showing "Rise! Strike!".
- Pond idle has no line, and the pond's far bank stays readable through the
  haze in `pond_on.png`.

## Still differs
- The overall scene is much darker than the Octopath references (night-like
  dawn grade, heavy vignette), so the mist reads as pale smoke on black rather
  than the references' bright cream-on-green. That is the area grade, not the
  mist; fixing it belongs to the lighting/grade job, not this one.
- The reference mist drifts in soft blobs between layers; ours is one uniform
  slab (FogMaterial has density_texture but this repo has no noise source for
  it yet), so it lacks the lumpy, animated character of the reference.
- The stream mist is more subtle than the pond's because the stream camera
  looks more down onto the water, shortening the ray path through the slab.
- The pond's far water edge keeps its own bright glint rim (water shader);
  the mist softens it but does not remove it.
- With mist on, fly-vs-water contrast is halved versus mist off (measured
  above): readable, but a future darker water grade would need the mist
  re-tuned or it will start to eat the fly.

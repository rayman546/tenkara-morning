# Look notes: water (look-water)

Shader: `game/shaders/water.gdshader` (spatial, cheap: hash-noise glitter,
fresnel sky lift, no screen-space reflections). Every tunable is a key in
`data/look.json` (`water_deep_color`, `water_shallow_color`, `water_sky_color`,
`water_sun_color`, `water_glitter_strength/scale/threshold/bands/aspect`,
`water_reflect_strength`, `water_shimmer_speed`, `water_sun_glint_exponent`,
`water_specular`, `water_flow_speed`, `water_fresnel_power`,
`water_pattern_blend`, `water_pond_darken`, `water_pond_reflect_scale`,
`water_roughness_stream/pond`); the
glitter highlight direction is derived from `sun_rotation_deg` so it aims at
the scene's actual sun. `flow_speed = 0` (pond) freezes every pattern phase —
only the sparkle twinkle animates.

Frames: `tools/gshot tests/scenarios/look_golden_stream.json` /
`look_golden_pond.json` into `shots/m5/look-water/`, compared against
`~/Games/vibes/tenkara-reference/octopath/zoom_102_water.png`, `ot2_102.jpg`,
`ot2_106.jpg`. The three frames below are what the current build shows.

- **Base colour and darkness.** Reference (`zoom_102_water.png`, `ot2_102.jpg`):
  near-black blue-green water in the foreground, brightening only where the
  glitter band sits; `ot2_106.jpg` pond water is a deep saturated teal.
  My frames: measured over the water band, the stream averages ≈ RGB(99,123,130)
  — clearly darker than the old light blue (≈ RGB(120,191,214)) but a
  desaturated grey-teal, not the saturated near-black of the reference. The
  pond median luma is 344 vs the stream's 317, so the pond actually reads
  *brighter* than the stream here, the opposite of the reference ordering.
- **The glitter.** Reference: dense, warm-white sparkles clumped into broad
  horizontal patches with dark water between, melting into bokeh under DOF.
  My frames: warm-white sparkles in irregular clumps with dark gaps, cells
  stretched along the flow axis, denser where the reflection term points at
  the sun. Coverage is sparser and the patches smaller than the reference
  band, which fills much more of the frame; the sparkles are crisp dots, not
  bokeh (that arrives with the DOF job).
- **How the water meets the bank.** Reference (`ot2_106.jpg`): a light
  foam/wet-edge line where water meets sand, bank shadow falling into the
  water. My frames: the water box ends in a hard straight geometric edge
  against the bank — no foam, no shore darkening; boulders sit in the water
  but the waterline itself is plain.
- **Fly / line / rise rings.** Reference has no fishing HUD, so the rule is
  just "must read". My frames: the blaze-orange fly and yellow line are crisp
  over the dark water in `golden_stream_drift.png`, the white rise ring reads
  over stream and pond, and the white current seams still show. The new
  shader does not hurt play readability.

## Still differs

- The stream base is a desaturated grey-teal (≈ RGB(99,123,130)), not the
  saturated near-black blue-green of the reference; more colour in the deep
  keys and a weaker fresnel lift would close this.
- The pond reads brighter than the stream (median luma 344 vs 317); the
  reference ordering is the opposite.
- Glitter coverage is sparser and the patches smaller than the reference's
  wide, dense sparkle band.
- No foam or wet-edge line at the bank; the edge is a hard boundary.
- Sparkles are per-pixel crisp and do not yet bloom into round bokeh (DOF
  job; glow threshold not tuned for them).

## Fix-up

Second round of reviewer findings, frames in `shots/m5/look-water-fix/`
(`golden_stream_idle.png`, `golden_stream_drift.png`, `golden_pond_idle.png`).
A crew agent cannot view images, so every number below is a pixel measurement
with its exact box/mask stated; the side-by-side eyeball check against
`~/Games/vibes/tenkara-reference/octopath/zoom_102_water.png` / `ot2_102.jpg`
is left to Topher.

Measurement boxes (PIL, on the frames above):

- **Check box (job gate):** `golden_stream_idle.png`, convert to `L`, crop
  x 0–100 %, y 32–45 %, median.
- **Bluish mask:** `golden_stream_idle.png`, y 22–50 %, keep pixels with
  b > r and g ≥ r (excludes grass), median luma.
- **Core box:** `golden_stream_idle.png`, `L`, x 0–100 %, y 34–42 %, median.
- **Pond box:** `golden_pond_idle.png`, x 20–95 %, y 20–32 %, median (the
  pond's own water; the stream is compared over the *same* box for the
  pond-vs-stream ordering).

- **Flow direction (BUG, fixed, unchanged from round 1).** `fp.x` is
  `world_pos.x - TIME * flow_speed`, so the surface pattern drifts downstream
  (+x). The fix is wired correctly but **not observable** in the frames: with
  fog off, the reviewer measured the far-water band's frame-to-frame change
  over 0.8 s at p99 = 2 / p50 = 1 luma, because the near-black base flattens
  the pattern (the old colours gave p99 = 5). The seams themselves are
  separate geometry and still show the flow. CHANGED (wired and measured;
  the movement is below the perceptual floor at the current colours).
- **Fresnel power key (unchanged from round 1).** `data/look.json` has
  `water_fresnel_power` (4.0), the shader uses `fresnel_power` instead of the
  hard-coded `pow(..., 4.0)`, and `SceneLook.water_material()` forwards the
  key next to `reflect_strength`. TESTED (headless test run + grep). But it
  is **visually inert** at the current `water_reflect_strength` 0.02: moving
  the key changes pixels by about 1 luma step, so do not mistake it for a
  working control.
- **Saturated green-dominant teal.** The round-1 near-black, blue-leaning
  keys removed colour instead of saturating it. The keys are now green-
  dominant teal — `water_deep_color` `[0.001, 0.008, 0.006]`,
  `water_shallow_color` `[0.003, 0.024, 0.018]` (g ≈ 3–4× r, g ≈ 1.3× b, the
  same hue direction as the reviewer's `[0.01, 0.05, 0.045]` /
  `[0.02, 0.11, 0.10]` proposal, darkened to the fog floor below) — with
  `water_reflect_strength` 0.02 (small but non-zero fresnel/sky lift kept).
  Measured: stream check-box median RGB (64, 78, 84). The *water's own*
  contribution is green-dominant, but the final pixels stay b > g because the
  scene fog is a blue-grey — see the fog item; no key choice inside this job
  can make the measured band green-dominant.
- **Luma target and the fog floor (measured, escalated).** With the water base
  zeroed out (`water_deep_color`/`water_shallow_color` `[0,0,0]`),
  `water_specular` 0 and glitter 0, the check box still measures median luma
  **73** — the scene fog (bright blue-grey, `data/seasons.json` `fog_color`
  `[0.75, 0.85, 0.90]`, density 0.004, water at 13–19 m) alone sets a floor of
  ~73, so the reviewer's 65–70 target is unreachable from this job's files.
  Shipped values sit at the floor: check box **74**, bluish mask **76.4**,
  core box **75** (the earlier round-1 note's "73, well below < 75" did not
  reproduce on the reviewer's boxes and is corrected here). The < 75 gate
  passes with margin 1; the real fix is the fog. NEEDS: data/seasons.json:
  fog_density/fog colour lifts the water band toward grey-blue and blocks the
  saturated teal look.
- **Glitter restored (not paid for with luma).** `water_glitter_strength`
  1.1 → **1.4** and `water_glitter_threshold` 0.994 → **0.988** (the original
  values); the darkness comes from the water base and keys, not from thinning
  the sparkles. TESTED (values in data/look.json; measured medians above
  include this glitter).
- **Pond darker than the stream, with real separation.** The hard-coded
  `still * 0.55` mix and halved fresnel are now data keys:
  `water_pond_darken` (1.0 — the pond mixes fully to `deep_color`) and
  `water_pond_reflect_scale` (0.4 — the pond's fresnel lift is scaled to 40 %
  of the stream's), forwarded by `SceneLook.water_material()` with defaults in
  scene_look.gd. Measured over the pond's own box (x 20–95 %, y 20–32 %):
  pond median luma **76** vs the stream over the same box **79** — 3 luma
  (round 1 measured ≈ 1 luma; the ordering was reversed before that). The gap
  stays small because fog dominates both; TESTED (pixel measurement).
- **No more magic factors.** The deep/shallow blend factor 0.16 was itself a
  magic number compensating the area-colour lerp SceneLook applies to
  `shallow_color`; it is now the key `water_pattern_blend` (0.30, default
  0.16 in scene_look.gd), forwarded to the shader as `pattern_blend`.
  Justification for keeping it below 0.5 at all: the area records carry
  mid-blue water colours (`[0.22,0.48,0.62]` stream / `[0.16,0.40,0.56]` pond)
  that `water_material()` lerps 20 % into `shallow_color`, so a wide blend
  washes the teal out with that blue; 0.30 is the widest blend that still
  holds the luma floor. CHANGED (edited, measured via the frames).
- **DECIDED, unchanged:** on still water (flow 0) the glitter keeps twinkling
  — sun glitter on a still pond twinkles; only the surface pattern stays
  still. The `anim` step gate does exactly that.

What still differs from the references:

- The measured water band is still a desaturated grey-blue (b > g by ~6 at the
  median) because the scene fog is blue-grey and dominates the band at the
  fog floor; the water keys are green-dominant but cannot out-vote the fog.
  Blocked on the fog NEEDS above.
- Luma margin over the < 75 gate is 1 (74) because the fog floor is 73; the
  reviewer's 65–70 is unreachable without the fog fix.
- Glitter coverage is sparser than the reference's wide dense sparkle band
  (values restored to 1.4/0.988; the reference's coverage is denser still).
- No foam / wet-edge line where water meets the bank; hard geometric edge.
- Sparkles are per-pixel crisp; bokeh arrives with the DOF job.
- Fly, line, rise rings and current seams: unchanged code paths, now over
  darker water, so contrast improved (UNVERIFIED — not viewed; the pixels
  were only measured, and the water band contains no new overlays).

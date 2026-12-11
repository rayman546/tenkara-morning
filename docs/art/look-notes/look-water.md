# Look notes: water (look-water)

Shader: `game/shaders/water.gdshader` (spatial, cheap: hash-noise glitter,
fresnel sky lift, no screen-space reflections). Every tunable is a key in
`data/look.json` (`water_deep_color`, `water_shallow_color`, `water_sky_color`,
`water_sun_color`, `water_glitter_strength/scale/threshold/bands/aspect`,
`water_reflect_strength`, `water_shimmer_speed`, `water_sun_glint_exponent`,
`water_specular`, `water_flow_speed`, `water_roughness_stream/pond`); the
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
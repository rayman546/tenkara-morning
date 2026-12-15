# HD-2D look target: what Octopath actually does

Topher, 2026-12-10: **real HD-2D, heavy lean into the Octopath look.** This replaces the "restrained
post-processing" line in ENVIRONMENT.md §3 where the two disagree.

Studied 30 screenshots (Octopath Traveler 1 and 2, press/gallery shots). They are kept **outside the
public repo** at `~/Games/vibes/tenkara-reference/octopath/` (copyright): `sheet_0..4.jpg` are contact
sheets, `zoom_*.png` are close crops. Best single references: `ot1_02` (riverside town, mist), `ot1_04`
(stone village, fog banks), `ot2_102` (water glitter + DOF), `ot2_106` (beach, long sprite shadows),
`ot2_107` (jungle village, god rays), `ot2_098` (forest light shafts).

## What makes it read as Octopath (in order of how much it matters)

1. **A diorama seen through a macro lens.** Very heavy tilt-shift depth of field: only a thin band
   around the characters is sharp; foreground objects (bushes, roofs, rocks) are huge blurry shapes in
   front of the lens, and the background melts. Our DOF at 0.12 is invisible by comparison.
   *Fishing rule:* the sharp band follows the **fly / aim point**, so rises stay readable; everything
   else blurs. Settings toggle stays.
2. **Low-key lighting: pools of light in darkness.** Most frames are 50-70% dark. Warm point lights
   (lanterns, torches, windows, low sun) carve the scene; shadows are deep and cool. Strong vignette
   crushes the corners nearly to black. It is never evenly lit.
3. **Sprites are lit and cast shadows.** Characters pick up warm rim/side light from nearby lights and
   throw long soft shadows across the ground (`ot2_106`, `zoom_ot1_02`). This is the "2D thing really
   standing in a 3D world" trick. Ours already have `shaded` + `cast_shadow` on; what is missing is the
   look of it (normal maps / a QuadMesh shader, and a low sun so shadows are long).
4. **Air you can see.** Volumetric god rays through trees and windows, fog banks lying in valleys and
   over water (`ot1_04`, `ot1_09`, `ot1_10`), drifting dust motes / snow / embers. For us: dawn mist on
   the water, light shafts through the canopy, pollen and midges in the sun. This *is* "Morning".
5. **Bloom and a filmic grade.** Light sources bloom hard, highlights glow; colours are rich and warm
   against cool shadows; blacks are crushed. Contrast is high, saturation is selective (lights saturated,
   shadows near-neutral).
6. **Pixel-textured 3D geometry.** Buildings, rocks, cliffs and ground are real 3D models wearing
   pixel-art textures (bricks, cobbles, shingles drawn as pixels). Grass and foliage are clumps of cards
   with pixel textures. Nothing is a flat-coloured primitive.
7. **Water is NOT pixel art.** It is realistic shader water: dark, reflective, covered in tiny bright
   specular glints that the DOF turns into bokeh sparkle (`zoom_102_water.png`). This is the cheapest
   big win for a fishing game: a dark water shader + sun glitter + DOF.
8. **Camera:** high angle (~30-45° down), long lens / narrow FOV, so the scene looks like a miniature.
   Scenes end in darkness or fog rather than a visible map edge. (Matches ENVIRONMENT.md §2's FOV ~26.)
9. **Characters are small on screen** (~1/10 of screen height) and **chibi (2.5-3 heads tall)**.
   Note: angler v2 is ~7 heads, realistic. That is a deliberate departure, not an Octopath trait; it is
   fine, but it means our characters will read larger and more detailed than Octopath's.

## What this changes in ENVIRONMENT.md

| ENVIRONMENT.md said | Now |
|---|---|
| DOF blur <= 0.10, restrained | Heavy tilt-shift, focus band locked on the fly/aim point; toggle in Settings |
| Light vignette | Strong vignette |
| Glow 0.25-0.40 | Glow higher on light sources (tune by eye, start ~0.6 with HDR threshold) |
| "Clarity beats filters" | Clarity of the **fly and rises** beats filters; everything else may go soft |
| Water: flow map + surface shader | Same, plus dark reflective base + sun-glitter speculars (bokeh under DOF) |

Unchanged: 64 px/m, AgX, low warm dawn sun, FogVolume mist over the water, one StreamField flow map,
Blender geometry replacing primitives.

## Who builds it
Topher, 2026-12-10: **the crew may try the look work**, because Qwen4 can see: the
`strata-qwen4-256k-vision` unit on Tomato gives it a picture reader at no decode cost (images verified
2026-12-07). The loop for a look job: write the shader / light / grade change, capture gshot frames,
then **look at its own frames next to the reference frames** and say what still differs, before the
checks run. The rules that keep this honest:
- Vision jobs run on **tomato only** (`"worker": "tomato"`, with the vision unit running); msi has no
  picture reader.
- The brief names the reference frame(s) to match and the specific traits from the list above, so
  "does it look right" becomes a list of things to compare, not a vibe.
- The checks still must pass, and every look milestone ends with **Topher looking at the frames**
  before anything merges to main. A model that can see can still be wrong about taste, and vision
  models agree with leading questions: briefs ask "describe what differs from the reference", never
  "does this look like Octopath?".
- If two attempts don't converge, the job goes to a premium model or to Topher, not a third reroll.

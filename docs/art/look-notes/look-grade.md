# Look grade notes: AgX, glow, vignette, low warm dawn sun

Capture: `tools/gshot tests/scenarios/look_golden_stream.json` and
`look_golden_pond.json` into `shots/m5/look-grade/` (every run in this pass
completed with SHOT lines and no WARN/TIMEOUT). References: `ot1_02.jpg`
(riverside town), `ot2_106.jpg` (beach, long sprite shadows), `ot2_107.jpg`
(jungle village, god rays). Traits 2 and 5 of `docs/archive/art/hd2d-look-target.md`
(low-key pools of light; bloom + filmic grade, warm lights against cool
shadows). All tuning lives in `data/look.json` and `data/seasons.json`.

## Measured pixel stats (luma, 4px sampling; corner = mean of 60x60 boxes)

| frame | p5 | median | p95 | corner mean / min |
|---|---|---|---|---|
| mine golden_stream_idle (final) | 21 | 84 | 136 | 32 / 9 |
| mine golden_stream_drift (final) | 21 | 81 | 134 | 32 / 9 |
| mine golden_pond_idle (final) | 28 | 99 | 171 | 32 / 9 |
| ref ot1_02 | 4 | 66 | 192 | 47 / 0 |
| ref ot2_106 | 8 | 70 | 202 | 31 / 0 |
| ref ot2_107 | 4 | 45 | 229 | 107 / 0 |

Intermediate passes (kept because they show the direction the numbers moved):
ambient 0.24 / sun 2.3 / vignette 0.8,0.45 -> p5 27-35, p95 118-164, corner
36-40 / 18; ambient 0.17 / sun 2.8 / vignette 0.92,0.5 -> p5 20-26, p95
128-169, corner 32 / 8; final adds sun 3.2, ambient 0.14, glow bloom 0.32.

## Iteration history

- **Review 1** (agx, glow 0.9/0.15, "vignette" 0.55/0.5, sun 18 deg, ambient
  0.42): the shipped vignette shader's distance term peaked at ~0.05 corner
  alpha - the vignette was functionally absent (corner luma 80-113). Rebuilt.
- **Review 2** (ambient 0.30, sun 2.3 @ 14 deg, glow 1.1/0.22): long shadows
  appeared; value structure still flat.
- **Review 3**: vignette distance term rebuilt so `d` normalises 0 -> 1
  exactly to the screen corners (aspect-corrected via a viewport-driven
  uniform) with `smoothstep(1.0-softness, 1.0, d) * strength`; the mapping
  now matches the comment (larger softness spreads the falloff further toward
  the centre).
- **Review 4 (this pass)**: from the review-3 frames the gaps were no
  near-blacks (p5 27-35), capped highlights (p95 118-164) and corners
  stopping at 18. Tuned look.json only: ambient_energy 0.24 -> 0.17, sun
  2.3 -> 2.8, vignette 0.8/0.45 -> 0.92/0.5, glow 1.1/0.22 -> 1.3/0.3;
  seasons.json spring ambient cooler+dimmer [0.15, 0.22, 0.44], spring sun
  warmer [1.0, 0.72, 0.42] (autumn likewise [1.0, 0.70, 0.40] sun,
  [0.24, 0.26, 0.46] ambient). Corners crushed to 8-9, shadows went deep
  and cool.
- **Review 5 (final)**: last two notches - sun 2.8 -> 3.2, ambient 0.17 ->
  0.14, glow bloom 0.3 -> 0.32. Medians rose 76-90 -> 81-99 (lit surfaces
  are now genuinely lit pools, not midtone), p95 134-171. Diminishing
  returns: p5 barely moved because the floor is the bank albedo lit by
  ambient, and the bank/foliage albedos live in area data outside this
  job's files. Stopped here.

## Trait lines (written from the frames I opened and the pixels above)

**Overall brightness and contrast.**
Reference: p5 4-8 (real near-blacks), p95 192-229 (hot lit surfaces),
medians 45-70 - dark frames with bright pools.
Frame: p5 21-28, p95 134-171, medians 81-99. I see a mid-dark frame now:
the water band reads near-black, the bank is a lit olive-green pool, the
tree line at the top fades into darkness, and the vignette pulls the bottom
corners under. The value structure finally has a hierarchy (dark water,
lit bank, bright UI), but the frame is still a step lighter and flatter at
the hot end than the references.

**Shadow length and colour.**
Reference: `ot2_106` characters throw shadows several body lengths across
the sand with a cool-grey soft falloff; `ot1_02` roofs throw long shade over
cobbles into near-black.
Frame: at 14 deg elevation the reeds, signpost, chair and both characters
throw long streaks across the bank - in the pond frame the reed shadows
cross a third of the bank and the signpost shadow reaches halfway to the
aim circle. Shadow colour is now a deep desaturated blue-grey (cool ambient
[0.15, 0.22, 0.44] at 0.14 energy over a warm sun), and the shadow interiors
sit clearly darker than the surrounding lit grass. Length reads; the shade
bottoms out around luma ~20 rather than the references' 0-8.

**Warm vs cool balance.**
Reference: warm saturated pools (sand, roofs, windows) against blue-teal
shade and water; the temperature split carries the frame.
Frame: the split is now visible. Warm: boulder tops catch a tan-orange
glow, the angler's hat and shoulders and the signpost are warm orange,
the drift frame's fly and rod arc are warm orange against everything else.
Cool: the stream/pond water is near-black with a cold cast, shadows are
blue-grey, the top tree-line band is cool green. What differs: the bank is
still one broad olive-green lit area rather than a small warm pool inside
dominant cool shade - our "pool of light" is most of the screen.

**Vignette strength.**
Reference: corners reach luma 0 (`ot2_107`'s canopy frames the village;
`ot2_106`'s bottom corners are black foliage).
Frame: the vignette is unmistakable - the bottom corners measure 10-11
mean and the very corners hit 9, the top corners stay at 48-58 because the
bright sky/tree band is underneath. It reads as a strong lens vignette and
never as a grey box. The bottom corners are close to the references; the
top corners cannot get there because the scene content there is bright.

**Bloom on bright spots.**
Reference: bright objects bleed into their surroundings (window glow, sunlit
sails; glints bloom into bokeh).
Frame: the white aim arc and the water glitter carry small haloes - in the
drift frame the glitter speckles sit in a slightly milky dark water, and the
lit boulder tops glow softly. Glow at 1.3 intensity / 0.32 bloom makes the
glints and the angler's rim visible but there is no big bleed: no neighbourhood
around a glint is dramatically brighter than the glint itself. The missing
ingredient is still real emissive light sources (lanterns, windows) in the
scene, which no file in this job owns.

**HUD readability.** All three captures contain the HUD (top-left status
strip, top-right clock/coin/insect panels, bottom hint strip) and all of it
reads at full brightness - the vignette CanvasLayer sits at layer 0, under
the HUD CanvasLayers (default layer 1). OK.

**Play readability.** Fly: bright orange dot, clear on the dark water in the
drift frame. Line: white/orange arc legible against bank and water. Aim
circle and rise ring: white, the brightest thing in frame apart from the
HUD. OK.

## Still differs

- **Highlight ceiling**: p95 134-171 vs the references' 192-229. The lit
  bank tops out as a lit midtone pool, not a hot pool; pushing sun_energy
  higher bleaches the character sprites and the grass to flat yellow.
- **No near-blacks**: p5 21-28 vs 4-8. The floor is the ambient-lit bank
  albedo; the bank/foliage albedos and any scene-side black levels live in
  area data outside this job's file list, and dropping ambient further
  starts to erase the cool modelling inside the shadows.
- **Top corners cannot reach 0**: the vignette reaches 9-11 at the bottom
  corners but the top corners sit at 48-58 under the bright sky/tree band;
  the references vignette over darker content there.
- **No big bloom haloes**: glints and lit tops carry tight haloes only;
  the references bloom whole bright objects. Needs emissive scene objects
  (lanterns, windows), outside this job's files.
- **The bank is the pool**: one broad olive-lit area instead of a small warm
  pool inside dominant shade; fixing this means darker bank/foliage albedos
  (area data) or a scene-local light, not look.json numbers.
- God rays, mist shafts and bokeh-DOF glints are separate jobs; the flat
  fog here reads as haze next to `ot2_107`.
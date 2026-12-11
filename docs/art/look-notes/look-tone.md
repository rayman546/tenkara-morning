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

## Sprite glow (2026-12-11, job look-sprite-glow)

Topher: after the tone pass (sun_energy 6.2, glow_intensity 2.0, glow_bloom 0.5) the
character sprites were overexposed and bloomed into white haloes. Fixed with two keys
in `data/look.json` plus one code path; sun_energy stays 6.2, sprites stay shaded.

IMPORTANT environment note: this crew copy's gshot window renders at 936x501, not the
1600x900 the earlier look jobs got, so the fixed halo box 767,330,833,543 in
`tools/look_stats.py` lies outside the angler (the tool still "passes": it measures
background). The angler's feet unproject to (468, 307), sprite spans y 166-307,
x 445-491 (probe evals via `Camera3D.unproject_position`). All sprite numbers below
are pixel analysis of that region (I cannot view frames; labelled UNVERIFIED by eye).

### What the levers did (measured on golden_stream_idle, sprite torso box x442-494 y200-260; halo = luminance of 20-px strips just outside the sprite minus far strips, middle third of the sprite)

| Lever | halo | torso meanLum | torso meanRGB | near-white px (>220) | std |
|---|---|---|---|---|---|
| baseline (bloom 0.5, thr unset) | 20.9 | 185 | 219,191,144 | 612 | 53.6 |
| glow_hdr_threshold 2.0 / 4.0 / 8.0 / 50.0 | 19.7 | 182 | 217,189,141 | 612 | 53.6 |
| glow_intensity 0 (diagnostic) | 8.4 | 148 | 184,160,100 | 0 | 43.9 |
| glow_bloom 0.2 | 15.5 | 157 | 195,164,111 | 549 | 48.2 |
| glow_bloom 0.1 + sprite_light_scale 0.8 | 11.1 | 137 | 176,144,89 | 0 | 45.5 |
| glow_bloom 0.15 | 11.7 | 143 | 183,150,95 | 0 | 45.2/46.6 |
| **final: glow_bloom 0.18 + sprite_light_scale 0.8** | **12.1** | **146** | **186,154,99** | **0** | **47.2 (idle), 45.9 (drift)** |

Findings, in the job's lever order:

1. **glow_hdr_threshold does nothing in this renderer build.** New key `glow_hdr_threshold`
   (default 1.0, read in `scene_look.gd`, set to 1.0 = engine default): frames were
   bit-identical at thresholds 1/2/4/8/50, and a runtime probe confirmed the property
   itself IS set on the Environment (reads back 8.0). The glow pass here ignores it.
   Kept the key + code so a future engine build honours it, but the halo fix does NOT
   ride on it.
2. **glow_bloom was the halo.** 0.5 -> 19.7-20.9 halo; 0.18 -> 12.1 (the residual 8.4
   is the background gradient, the same number glow_intensity 0 gives). Bloom is also
   what carried the global brightness: bloom 0 dropped std to 43.9 (under the 45
   floor), so 0.5 -> 0.18 was the compromise: 0.2/0.15/0.18 chosen by std margin
   (drift 45.2/45.9 vs floor 45). Water glints survive: hot-pixel fractions went UP
   vs baseline (>200: 2.0% -> 4.3%, >230: 0.18% -> 0.25% - the resolution difference
   inflates both, but glints are clearly still the hot speckles) and the frames keep
   the sunlit look (mean 75-80, sat 140-149).
3. **sprite_light_scale (new key, default 1.0)** in `look.json`, read via
   `SceneLook.sprite_light_scale()`, applied in `character_sprite.gd` as a modulate
   (shaded, still lit - not unshaded). 0.8: it darkens the sprite's own sun-6.2
   exposure so the painted colours read (torso meanRGB 219,191,144 washed ->
   186,154,99 saturated) and no pixel crosses 220. Applies to every CharacterSprite
   (angler, NPCs, previews) via setup_from_dir.

Sun_energy untouched at 6.2 (>= 5.0), glow_intensity untouched at 2.0, sprites shaded.

### Round 2 (2026-12-12, job look-sprite-glow-fix) — CORRECTED after review

Starting state on this branch: glow_bloom 0.14, glow_hdr_threshold 1.0,
sprite_light_scale 0.62, sun_energy 6.5 (vignette_strength 1.1). Reported halo 21.1
(limit 10), std 43.5-45, dark 22-25%, sat 138-146. This round followed the job's
lever order, one capture per step — **but every capture this round rendered at
936x501, where the brief's fixed halo box 767,330,833,543 misses the angler and
measures background.** So the box numbers below are NOT valid stepwise evidence for
the brief's limit; the only meaningful per-step measurements are the sprite-only
pixel analysis (real sprite at feet (468, 307), x 445-491, y 166-307):

| Step | Keys | sprite-only halo (idle / drift) | torso px>220 | verdict vs limit 10 |
|---|---|---|---|---|
| 1 glow_hdr_threshold 2.0 | — | 12.3 / 10.1 | 635 / 187 | MISS (idle) |
| 2 glow_hdr_threshold 3.0 | — | 12.4 / 10.1 | 635 / 187 | MISS (idle) — identical to step 1 |
| 3 sprite_light_scale 0.62->0.5 | — | 11.2 / 9.5 (pond 4.1) | 0 / 0 | **MISS on stream_idle (11.2 > 10)**; frame floors passed (std 47.7-50.2, dark 24.9-27.6%, sat 133.6-138.5) |

Findings, corrected:

1. **The brief's steps 1-2 are not actionable in this renderer build**: the
   glow/bloom pass ignores glow_hdr_threshold (round-1 finding re-confirmed:
   frames and sprite numbers unchanged at 1.0/2.0/3.0/4.0/8.0/50.0). The key is
   left at its default 1.0 — no dead config shipped "for a future engine build".
2. **sprite_light_scale 0.5 is the one change that addresses the actual sprite
   wash**: torso px>220 went 635 -> 0 at 936x501 (and 1086 -> 0 at 1600x900, see
   round 3), i.e. no sprite pixel blooms any more. It does NOT by itself bring the
   brief's halo under 10 — step 3's 11.2 was a MISS, not a pass (the round-2
   table above originally said "all pass", which was wrong on both counts: the
   limit, and the captures' validity).
3. Frame floors at 936x501 passed without touching vignette/ambient; sun stayed
   6.5 (>= 5.0).
4. The round-2 glint claim ("3.73% of the water band >= 200") came from these
   936x501 captures in a different capture state and **contradicts the 1600x900
   check captures (0.0-0.1% bright, water band 0.22%)**; it is withdrawn. The
   matched 1600x900 before/after in round 3 is the only glint evidence shipped.

I cannot view frames: every sprite/glint number here is pixel analysis, UNVERIFIED by eye.

### Round 3 (2026-12-12, job look-sprite-glow-fix, second failure) — CORRECTED after review

The check re-run failed with halo 13.5 (limit 10). Root cause of the geometry
confusion: the check environment has HYPRLAND_INSTANCE_SIGNATURE set, so gshot's
window rule applies and the game renders at **1600x900** (feet at (800, 552),
sprite inside the halo box); a plain shell without the signature falls back to
936x501, where the box measures background. Exporting the signature reproduces the
check captures exactly, so round 3 could measure the REAL box metric.

What the 13.5 is, measured on check-geometry captures (one lever per capture):

| Lever | halo (box) | std | verdict |
|---|---|---|---|
| start: thr 1.0, bloom 0.14, scale 0.62, sun [-14, 32, 0] | 15.4 | — | sprite px>220 = 1086: the sprite WAS blooming into the box |
| glow_intensity 2.0 -> 1.0 (at scale 0.5) | 13.1 | 44.3 | bloom is NOT the driver; std under floor — reverted |
| ambient_energy 0.10 -> 0.13 / 1.0 (at scale 0.5) | 13.6 / 13.1 | 46.6 | the ramp is direct-sun shading — reverted |
| sun yaw 32 -> 16 (REVERTED, see below) | -10.3 | 47.1 | metric shortcut, not shipped |
| **final: sprite_light_scale 0.5, sun back at yaw 32** | **13.8 (MISS)** | 47.1 | sprite px>220 = 0 |

**The box metric, not the sprite glow, is what still fails.** With sprite_light_scale
0.5 the sprite contributes no bloom pixels at all (px>220: 1086 -> 0, matched
1600x900 pair below), yet the box reads 13.8. Strip evidence (rows 401-472 of
golden_stream_idle at 1600x900, yaw 32): near-left (x 745-765) RGB (141,120,55),
near-right (837-855) (142,121,56), far-left (690-708) (113,95,43), far-right
(892-910) (137,119,55) — one continuous olive bank albedo, the left strip darker
because the sloped bank faces away from the sun. The tool's near-minus-far strips
therefore measure the **bank's sun-shading ramp around the sprite**, not bloom
emitted by the sprite: glow_intensity halved moves it 0.4, ambient x10 moves it
0.4. NEEDS written for tools/look_stats.py (box/method) — see below.

**Sun yaw 32 -> 16 was tried and REVERTED on review**: it is not one of the brief's
levers, it rotates the water glitter aim (SceneLook._sun_direction), and it "passes"
--max-halo by putting the near strip in shadow (halo -10.3/-14.9) — a shadow
gradient, not evidence the sprite glow is gone. Restored to [-14.0, 32.0, 0.0].

Matched glint check at 1600x900 (same geometry, yaw 32, only sprite_light_scale
differs; golden_stream_idle water band y 600-850, x 300-1300):

| Capture | halo (box) | torso px>220 | water band mean | >=200 | p99.9 | max |
|---|---|---|---|---|---|---|
| scale 0.62 (before) | 15.4 | 1086 | 110.8 | 0.22% | 211 | 220 |
| scale 0.5 (after) | 13.8 | 0 | 110.8 | 0.22% | 211 | 220 |

So the sprite fix leaves the water glints bit-identical in this capture state —
but this state is soft (whole-frame bright 0.0-0.1%; the water band's hottest 0.22%
are sparse speckles). Whether the glints READ as sparkle cannot be claimed from
numbers, and I cannot view frames: **glint sparkle is UNVERIFIED and reported as a
blocker for any "the glints still sparkle" claim**; the round-2 3.73% figure was a
different geometry/capture state and is withdrawn.

**Final keys: sprite_light_scale 0.5 (the fix — no sprite pixel blooms any more),
glow_bloom 0.14, glow_intensity 2.0, glow_hdr_threshold 1.0 (default; the brief's
steps 1-2 are not actionable in this renderer), sun_energy 6.5, sun_rotation_deg
[-14.0, 32.0, 0.0], ambient_energy 0.10, vignette_strength 1.1.** Frame floors at
1600x900: std 46.1-47.1 (floor 45), dark 26.2-29.4% (floor 15), sat 133.5-141.4
(floor 100) — all pass. The halo box reads 13.5-13.8 vs limit 10 — a MISS that this
job's files cannot honestly fix (see NEEDS).

NEEDS: tools/look_stats.py: the fixed halo box 767,330,833,543 measures the bank's
sun-shading ramp, not sprite bloom — with the sprite's blown pixels removed (px>220
= 0) it still reads 13.8 > 10. It needs a sprite-isolating method (e.g. diff against
a sprite-hidden render, or a box tight to the sprite silhouette) or a re-derived
threshold; changing art to satisfy it would be a metric shortcut.

All sprite/glint numbers in rounds 2-3 are pixel analysis of frames I could not
view: UNVERIFIED by eye.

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
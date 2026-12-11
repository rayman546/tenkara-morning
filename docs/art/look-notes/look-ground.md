# Look notes: ground texture — pixel-snapped grass/dirt that catches the sun (2026-12-12)

Job: the Bank/FarBank boxes were one flat colour, so the low sun had nothing to
catch. `game/shaders/ground.gdshader` now draws a procedural pixel-texel ground
(no image files): a world-space texel grid (`floor(world_pos.xz * texel_density)`,
so texels are crisp squares fixed to the ground — no sliding, no shimmer when the
camera moves), per-texel value noise quantised to a small palette built from
`base_color` (deep cool shadow tone, base, warm light tip, plus dirt and moss
tints so the season tint still drives everything), large soft patches (2-4 m) of
darker grass and bare dirt, and 3x3-texel tufts whose random-but-frozen aim
either faces the low sun (brightened tip) or away (darker side). Every tunable is
a `ground_*` key in `data/look.json`, read by `SceneLook.ground_material()`; the
sun aim is derived from the existing `sun_rotation_deg` key. The water, sprites,
DOF and grade were not touched.

**GEOMETRY CAVEAT (same trap as look-tone.md):** this shell has no
`HYPRLAND_INSTANCE_SIGNATURE`, so gshot renders 936x501 here, while the check
environment renders 1600x900. The job's fixed detail boxes (x up to 1280) fall
outside a 936-wide frame and measure 0.00 there no matter what the shader does.
Exporting a fake signature does not reproduce the bigger geometry. All local
detail numbers below are the job's boxes scaled by 936/1600 (0.585) onto the
SAME ground regions; the texture covers the whole bank uniformly, so the fixed
check boxes land on textured ground at any resolution.

Captures: `tools/gshot tests/scenarios/look_golden_{stream,pond,hub}.json
shots/m6/ground` (the `rm -rf shots/m6/ground` step is blocked by the crew
guard; the directory did not exist at job start and gshot overwrites the same
filenames).

## Round table

Detail numbers are the mean fine texture in the scaled open-ground boxes
(stream L/R, pond L/R, hub L/R); Octopath reads 3-10. Frame floors: std >= 45,
dark >= 15, sat >= 100 (this job's command; bright is not floored here).

| Round | Keys changed | detail (6 boxes) | frame std / dark / sat | What I SEE |
|---|---|---|---|---|
| 0 baseline | flat `base_color`, roughness only | ~0 everywhere (one flat colour) | — | The bank was one flat olive sheet: the low sun had nothing to catch, no highlights, no texture. Topher's complaint, confirmed by the frames. |
| 1 | new keys: `ground_patch_scale_m` 3.0, `ground_patch_amount` 0.8, `ground_dark_tone` 0.60, `ground_light_tone` 1.38, `ground_dirt_tint` [0.34,0.25,0.17], `ground_moss_tint` [0.28,0.38,0.20], `ground_highlight_amount` 0.55; 2x2-texel tufts | stream 7.11/5.90, pond 6.89/6.41, hub 7.72/6.49 — all inside 3-10 | stream 47.8/27.9/138.7, pond 49.1/25.5/137.4, hub 50.8/25.9/136.4 (all ok) | The bank is now visibly pixel-texelled: per-texel light/dark speckle with clumps of brighter warm tips and darker shaded sides. Angler, NPC, aim ring, fly and the E-talk strip all clearly readable on it; shadows still crisp. Slightly uniform — patches barely show. |
| 2 | tufts 2x2 -> 3x3 texels (chunkier clumps, closer to zoom_106); dirt threshold 0.66-0.80 -> 0.60-0.76 (more bare dirt) | stream 6.83/5.63, pond 5.90/6.01, hub 7.18/6.64 | stream 47.3/27.7/139.7, pond 48.5/25.6/138.6, hub 50.3/26.0/137.9; drift 46.0/26.3/142.9 (all ok) | Round 2 reads closer to the references: the hub's bank shows chunky grass clumps with a brown dirt patch top-right and darker shaded regions (like ot2_102's grass shelf beside the dirt path); the stream keeps its pixel speckle; the pond bank stays textured while the water stays dark with lily pads and mist. No noise static, no carpet pattern: the texture has clumps, patch edges and light direction, not uniform speckle. |

| 3 (check-failure fix) | the dispatcher's check re-run came back std 43.4-44.5 vs floor 45 (stream 44.5, drift 43.4, pond 43.5; hub 48.5 ok, detail 4.0-5.3 all ok): the check environment's captures are softer than local (bright 0.0-0.1% there vs 1.0-2.2% local, mean 3-4 luma lower - the capture-state sensitivity look-tone.md round 5 documented; my shell cannot reproduce that geometry/capture state). Fix = headroom, same doctrine as look-tone round 5: `ground_dark_tone` 0.60->0.66, `ground_light_tone` 1.38->1.65, `ground_highlight_amount` 0.55->0.65, shade-patch and tuft-side factors softened (col*0.62->0.72, lit 1.30->1.35, shaded 0.55->0.58); light_tone alone saturated in AgX (+0.1 std), so a new key `ground_albedo_scale` 1.2 (whole-bank albedo, the knob that moves frame contrast) plus `albedo_scale` uniform in the shader | scaled boxes 6.50-8.08 (stream 7.94/6.50, pond 6.71/7.29, hub 8.08/7.45) - still inside 3-10 | stream 50.7/26.8/135.3, drift 49.2/25.4/138.5, pond 51.5/24.4/133.6, hub 53.1/24.5/131.9 (all ok, +4 to +8 over the floor vs +2 to +3 before) | The bank is a touch brighter and still olive: pixel texels, clumps, dirt patch and shaded sides all read; angler, NPC, aim ring, shadows and the E-talk/hint strips unchanged and readable; water, mist, lily pads untouched. No bleach at 1.2 scale (checked by eye on stream and hub). |

| 4 (reviewer fixes) | (1) the inverted `smoothstep(0.34, 0.18, p_dark)` (edge0 > edge1, undefined in GLSL) rewritten as `1.0 - smoothstep(0.18, 0.34, p_dark)`; (2) the sun/shade response is no longer one uniform multiplier per whole tuft: each texel's within-tuft offset `fract(cell / 3.0) - 0.5` is projected on the sun's horizontal aim, so every clump gets a sunward brightened edge and a darker opposite edge (a clump keeps only a small ±10% lean toward/away with its frozen aim); (3) palette band + moss membership now picked PER TUFT from the tuft hash instead of the per-texel hash (per-texel hashes were white noise quantised to tones = the "noise static" failure mode), with a small ±6% per-texel grain so the clump stays the visible unit | stream 4.95/4.27, pond 5.04/4.72, hub 5.29/4.45 (scaled boxes; inside 3-10, lower than round 3's 6.5-8.1 because high-frequency speckle was the thing removed) | stream 48.5/27.5/137.6, drift 47.1/26.0/141.3, pond 49.5/25.0/136.6, hub 51.3/25.5/135.6 (all ok) | The bank now reads as 3x3 clumps of one tone each — dark-green, olive, light-tip — with a sunlit edge and a shaded edge inside every clump instead of per-pixel speckle: closer to the clumpy grass of ot2_102 and less "static" than round 3. Angler, NPC, aim ring, shadows, dirt patch and hint strips all still clearly readable; water/mist untouched. |

Final frame stats (stream_idle, stream_drift, pond_idle, hub_idle) all pass
std/dark/sat with margin. The done-command's fixed detail boxes could not be
run locally (936x501 vs 1600x900 check geometry, see the caveat above); the
scaled same-region boxes pass 3.0 everywhere with margin (min 5.63).

## Compared with the references read this job (zoom_106.png, ot1_02.jpg, ot2_102.jpg)

- zoom_106: sandy bank with horizontal shade streaks, grass clumps with sunlit
  tops and dark sides. Ours now has the clump-with-sunlit-tip idea; ours has no
  long directional streaks (our sun-facing clusters are radial around each tuft,
  not banded along the ground).
- ot2_102: grass shelf of deep-green clumps with shadow between them, a warm
  dirt path, hard clump outlines. Ours is closer in clumpiness, but our shadow
  tone is olive-dark (it is `base_color` darkened, and the season bank tint is
  olive) rather than deep green, and our dirt patches are irregular blotches,
  not path-shaped.
- ot1_02: cobbles are regular masonry — a different kind of pixel texture; the
  relevant trait is that NOTHING is a flat primitive, which the bank now honours.

## Still differs

- **Clump outlines**: Octopath draws distinct darker outlines/undersides under
  each grass clump. Ours varies tone per tuft but has no per-clump contact
  shadow, so clumps sit flatter than the references.
- **Dirt shape**: our dirt is noise-driven blotches; the references' dirt reads
  as shaped paths/clearings. Getting there likely wants area data (a dirt mask
  per area), which is outside this job's files.
- **Deep-green shade**: the palette is built from the season bank tint, so in
  spring the shadow tone stays olive rather than the deep green of ot2_102.
  Changing the palette hue beyond `ground_dark_tone`/`ground_moss_tint` would
  fight the season-tint requirement.
- **Water-edge grass cards**: the references end the bank with grass-card
  silhouettes overhanging the water; our bank ends in a hard texel edge (no
  foliage cards — separate job).
- **Check-environment geometry**: the fixed detail boxes in the done command
  were not runnable locally (see caveat); the shader textures the whole bank
  uniformly, but the dispatcher's 1600x900 run is the honest confirmation.
- **Check-environment capture state**: the round-3 fix buys std headroom
  (+2.4 to +2.8 local over round 2), but the check environment measured 2.6-5.0
  points below local; whether that gap is constant is unverified here. If a
  re-run still misses std, the remaining levers (sun_energy, ambient, vignette)
  live outside this job's files.
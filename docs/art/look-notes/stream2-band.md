# stream2 neon-green band on the cliff tops: diagnosis and per-area fix

Job band. In stream2's idle and drift frames a bright neon-green band ran along the
top of the cliff tiers, under the sky (visible in both `band_idle` and `band_drift`
from `tests/scenarios/look_stream2_band.json`). Nothing in the Octopath references
glows like that. Fixed with ONE new key in the per-area `look` dict of
`data/areas/stream2.json`; `data/look.json`, shaders and scripts untouched.

## Cause

The band is the terrain model's own **grass surface** on the cliff tiers
(`stream_area_01_terrain.glb`). `AreaBase._apply_terrain_materials` swaps every
surface named "grass" for `SceneLook.ground_material()`. That surface is painted
with a highly saturated spring-green palette (bank_color [0.30, 0.52, 0.22] at
albedo_scale 2.4) and lit by sun_energy 9.5, so it renders as neon HDR green; the
glow/bloom pass then smears it and the far DOF ramp (top tier ~27-30 m, inside the
`dof_far_transition` ramp) spreads it into a glowing band under the sky. It is
cause (1) and (2) from the brief at once: bloom amplifies a source that is itself
too saturated.

## Experiments (one override at a time, each render in a fresh `shots/m9b/band-<n>/`)

Baseline: `shots/m9b/band-0/`. The pixel quoted below is the idle frame at
(600, 261), inside the band. Caveat: blade sparkle animates between runs, so
single pixels carry run-to-run noise (a few tens of levels); only the trends are
evidence.

| Run | Override(s) | Band pixel (600,261) | Result |
|---|---|---|---|
| band-0 | none (baseline) | (213, 211, 145) | Neon-yellow band, wide bloom halo above it. |
| band-1 | `glow_intensity 0.0` | (203, 203, 129) | The wide halo dies, but the bright line stays: bloom amplifies, the source is the problem too. |
| band-2 | `ground_highlight_amount 0.0` (glow back to defaults) | (225, 225, 170) | No effect (the pixel reads slightly BRIGHTER than baseline - sparkle noise). The blade highlight is not the driver. |
| band-3 | `glow_bloom 0.0` | (204, 205, 132) | Same as glow 0: the line stays. Bloom reduction alone cannot remove it. |
| band-4 | `ground_light_tone 1.5` (from 2.9) | (193, 192, 113) | Essentially no change. The lit-tip palette only affects 36% of blades; at 27 m the DOF blur averages the surface to its saturated mid tone, which light_tone does not touch. |
| band-5 | `glow_bloom 0.0` + `ground_albedo_scale 0.1` | (142, 108, 56) | Band gone from this pixel, but the albedo hammer darkens every grass surface in the area, and glow 0 flattens the whole frame. Too blunt. |
| band-6/7/8 | `ground_albedo_scale` 1.2 / 0.6 / 0.8 (+ band-8 also `glow_bloom 0.06`) | (197, 189, 117) / (184, 168, 96) / (180, 170, 92) | A stubborn, flat response: albedo 2.4 -> 0.6 (4x less surface light) only dropped the pixel 213 -> 184 and a green line remained. Albedo darkening is not the right lever either. |
| band-9 | `ground_albedo_scale 0.1`, default glow | (169, 131, 75) | NOT "gone": merely dark. The line turns to a dim warm-brown smear rather than neutralising, and it still costs the whole area's grass palette its brightness. Rejected. |
| band-10 | `ground_saturation 0.35` + `glow_bloom 0.06` | (224, 205, 161) | Band becomes a warm beige haze; the bloom key turned out to be unnecessary (next row). |
| band-11 | `ground_saturation 0.35` alone | (226, 208, 165) | Same warm haze as band-10 with one key. But on the side-by-side crops a faint green cast remained on the left half, and the bright band pixels still averaged G-B 48.0 (baseline 63.8) - better, not clean. |
| band-12 | `ground_saturation 0.0` (control) | - | Confirms the key's scope: the top band loses ALL green, while the visible foreground bank is untouched (see "Scope" below). |
| band-13 | **`ground_saturation 0.2` alone** | (229, 208, 170) | Band reads as warm sunlit haze; zero green-dominant pixels in both frames (metric below). **Chosen.** |

Side-by-side crops of band-0 vs band-11 vs band-13 (`.crew-scratch/cmp/sheet.png`,
`sheet2.png`, opened): before, a saturated green band with white speckles; at 0.35
the neon is mostly gone but a faint green cast lingers on the left; at 0.2 the tier
reads as sun-warmed haze with faint speckles - the Octopath "scene ends in fog"
trait, not a glow.

Note on the brief's preferred lever: `glow_hdr_threshold` was tried in earlier jobs
(`look-tone.md` rounds 1-2) and does nothing in this renderer build (frames identical
at 1/2/4/8/50), so the fix rides on the ground palette instead. `glow_bloom` alone
(band-3) could not remove the band, so it stays at the global 0.14.

## What "removed" means here (by eye and by count)

Metric: pixels in the band rows (y 230-300, full width) that are green-dominant
(G > B + 30 and G >= R - 10 - i.e. green beats blue hard and is not just warm light):

- baseline band-0: **16 680** such pixels (idle);
- band-11 (`ground_saturation 0.35`): 31 - a residual cast, visible in the crops;
- band-13 (`ground_saturation 0.2`): **0** in idle and **0** in drift.

The mean G-B over bright band pixels stays around 45 even at 0.2, but that residual
is warm yellow light, not green: at (600,261) band-13 is (229, 208, 170) with
R > G, matching the warm sky and sand around it. By eye, in both band-13 frames the
cliff tops read as a hazy sunlit tier with no neon line and no green halo.

## Scope of `ground_saturation 0.2` (what it desaturates, honestly)

In the model (`assets-src/models/stream_area_01_terrain/stream_area_01_terrain.py`)
the "grass" material `G` covers the **foreground lip prism**, the **trail terrace
cap** (`trail_cap`), the **tier 1 cap** and the five **tier 2 caps** - every one of
those surfaces is desaturated in this area, not just the visible tier tops.

What that does to the rendered frame (measured, band-0 vs band-12 at saturation 0.0):

- the top band region (rows 230-300) changes 42% of sampled pixels - the intended fix;
- the visible foreground bank (rows 560-840) is UNCHANGED: means identical to
  0.1 levels, 0.1% of sampled pixels differ. That bank is the gravel spit
  (material `V`, rock shader), not grass, so it keeps its warm sand tone;
- the dark foreground strip at the very bottom rows (~840-900, the lip seen edge-on
  in shadow) does shift (18% of sampled pixels differ) - it is the lip grass - but
  it is near-black shade either way and stays warm-dark;
- the water (rows 300-560) is unchanged: 0% of sampled pixels differ.

So the foreground still reads warm: the only surfaces the key touches that are
visible in this framing are the band being fixed and the shadowed bottom strip.

## The fix

`data/areas/stream2.json`, `look` dict gains one key:

```json
"ground_saturation": 0.2
```

`ground.gdshader` mixes the final colour back towards full saturation with this key
("the saturation comes back here instead of via more light"); 0.2 keeps enough
colour for the tier to read as sunlit vegetation while dropping its chroma below
the neon line, so neither the bloom pass nor the DOF smear has anything green to
amplify.

## Step 5: full suite and golden check (run after the final edit)

- Full suite: `godot --headless --path . -s tests/run_tests.gd` printed
  `228 passed, 0 failed`, no SCRIPT ERROR.
- Golden check: the guard blocked `rm -rf shots/m9b/golden`, so the three areas
  were re-rendered into the existing folder, which contained exactly the four
  expected PNGs (nothing stale). `tools/frame-diff tests/golden/look shots/m9b/golden`:
  `FRAME-DIFF OK` on all four frames, mean 0.000, 0 changed pixels - and the
  rendered frames are byte-identical to both the `tests/golden/look` references and
  the earlier fresh-folder run in `shots/m9b/golden-final` (`cmp` clean on all
  four). The old areas are unchanged.

## Frame notes (band-13, both frames opened)

- `band_idle.png`: the cliff tops now read as a soft warm haze meeting the sky; the
  layered cliff faces stay crisp and readable; water glints stay crisp; the sand
  bank keeps its warm tone.
- `band_drift.png`: focus on the fly over the deep pool; same warm hazy tier line,
  no neon, no green cast; the cliff 4 m behind the fly still reads as layered stone.

Untouched: `data/look.json`, all shaders, all scripts, every other field of
`stream2.json`, and the other areas (golden check above).
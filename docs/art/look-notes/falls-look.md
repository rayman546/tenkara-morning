# Look notes: Stairstep Falls reads as water, not striped curtains

Job: falls-look. The three falls in `cascade_steps` (area_base.gd `_build_falls`,
`_streak_texture`, `_fall_material`, `_add_fall_foam`) used to read as pale
striped curtains with a hard straight hem. Rework: pool-water teal body
(slightly lighter than the pool rects), ~30% broken white streaks of uneven
width/length (seamless vertically so the 1.2 m/s downward scroll loops),
denser white near the lip and the bottom, a thin bright lip line, an uneven
hem hidden under an irregular ~0.5 m foam patch with gaps. 64 px/m nearest
textures, LIT inline shaders (night darkens them). No existing shader changed.

Captures: `tools/two-view cascade_steps 0 5.8` before (`cascade_steps_*.png`)
and after (`after_cascade_steps_*.png`), plus one after at `--hour 22`
(`night_cascade_steps_*.png`), all in `shots/falls-look/`. Frame exposure
sanity via `tools/look_stats.py`: before mean 48.6, after mean 48.9, night
mean 16.1; rock-region tone boxes identical before/after (mean 17/49, p90
32/96), so the A/B is exposure-fair.

## What I saw, before (08:00, walk/mid/fishing all opened)

- All three drops are pale blue-white curtains: full-height vertical stripes
  of one uniform width running top to bottom, no breaks, no length variation.
- The sheet body is pale blue, clearly a different hue from the pool teal it
  lands in; the falls do not read as the same water.
- The bottom of each sheet ends in a hard straight hem; the old foam strip is
  a pale band with straight edges, not foam.
- No lip line; the top of each sheet just stops at the rect edge.

## What I saw, after (08:00, walk/mid/fishing all opened)

- The sheet body is now the pool teal (slightly lighter than the pool rects),
  so each fall reads as the same water the pools hold.
- White streaks are broken: uneven column widths (1-5 px) and lengths
  (36-104 px of a 128 px tile), wrapping the tile seam, so no stripe runs the
  full height; measured white share of the generated texture 0.323
  (test bound 0.2-0.4), body mean r 0.13 (teal, not the old 0.50 pale blue).
- A thin bright line caps the top of each sheet (the lip), and the white is
  denser right at the lip and at the bottom of the drop (shader density
  boost), which is what reads as churn.
- The hem is no longer a straight line: the bottom row is jittered +-3 cm per
  column, and an irregular foam patch (0.34-0.5 m deep per column, random
  cells skipped) sits on the water in front of it; from this camera the patch
  reads as a chunky white foam band with an uneven, gapped edge hiding the
  hem. At 640 px wide the foam still reads slightly banded from a distance;
  the gaps show at the patch edges, not in its middle.
- Honest limit: the streaks are still vertical columns (that is the design);
  at this camera distance the "uneven width/length" reads as texture grain
  rather than distinct rivulets.

## What I saw, after at 22:00 (walk/mid/fishing all opened)

- The scene is night-dark (frame mean 16.1 vs 48.9 by day) and the falls
  darken with it: teal sheets stay legible but dim, streaks go grey-white,
  the foam band goes pale grey. The lit inline shaders behave like every
  other surface; nothing about the falls stays unshaded-bright.

## Process note (honest)

- The first "after" capture batch rendered at the wrong exposure (frame mean
  89.5, rocks cream) — a two-view/gshot run race with a leftover hung headless
  godot from a failed probe; the night batch and a clean re-run of the same
  command (mean 48.9, rock tone boxes identical to before) are what is saved
  here. Before/after comparisons above use the clean frames.
- `TEST_ONLY=tests/test_cascade_falls.gd` : 5 passed, 0 failed; full suite
  789 passed, 0 failed, no SCRIPT ERROR. New test
  `test_streak_texture_white_share` was red before the change by construction
  (old texture: white share ~0.44 with the light columns counted, body r 0.50).
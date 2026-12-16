# Living-world clock: day/night look note (stream2, dawn/midday/dusk/night)

Scenario `tests/scenarios/living_world_day_night.json`, one `GSHOT_FAST=1 tools/gshot` run into
`~/Games/vibes/tenkara-reference/review/2026-12-15-living-world-day-night/`. Scene
`res://game/scenes/stream2.tscn`. Clock paused first (eval `Clock.set("paused", true)` — bare
assignment evals fail in the gshot Expression parser, `set()` works), then `hour` set per frame
(6.0 / 12.0 / 18.0 / 0.0) with a 0.5 s wait so `area_base._refresh_daylight()` re-blends
`data/daylight.json` onto the live scene. Per frame the run evals `Sun.light_energy`,
`WorldEnvironment.environment.ambient_light_energy`, `Sun.light_color` and
`environment.ambient_light_color`: energies 2.550/0.220 (dawn and midday, both keyframes carry
multiplier 1.0), 0.918/0.132 (dusk, 0.36×), 0.1275/0.077 (night, 0.05×/0.35×); sun colours
(0.983, 0.758, 0.530) dawn vs (0.90, 0.88, 0.84) midday vs (1.008, 0.634, 0.403) dusk vs
(0.495, 0.546, 0.739) night, ambient (0.607, 0.603, 0.718) / (0.58, 0.70, 0.88) /
(0.522, 0.56, 0.748) / (0.261, 0.385, 0.836) — the energy multipliers and colour tints are both
verified numerically via eval; what each tint looks like on screen is judged visually below.
Exit code 0, no WARN/TIMEOUT, no SCRIPT ERROR (only the usual renderer leak-at-exit ERROR lines
gshot always prints). Every frame was opened with the image tool.

## Frames (one line each)

- **01_dawn (hour 6.0, HUD 06:00 sun icon):** mist bands hang over the far bank and a faint pale
  glow sits on the horizon behind the treeline; sky is grey-blue, water grey-teal with glitter
  specks, and the whole frame carries a subtle warm cast (bank sand reads the more orange/tan of
  the day pair) with the angler clearly lit.
- **02_midday (hour 12.0, HUD 12:00 sun icon):** the same mist bands and horizon glow are still
  there — midday is not cleaner or mist-free — and differs from dawn mainly by a cooler/bluer
  tint (bank sand a step less orange, sun colour near-neutral per the eval), otherwise the same
  composition and readability.
- **03_dusk (hour 18.0, HUD 18:00):** everything drops and warms — murky dark grey-brown sky,
  thin warm horizon band, far-bank trunks glowing rust-amber, deeper blue-teal water, angler
  still readable under a warm key.
- **04_night (hour 0.0, HUD 00:00 moon icon):** deep blue-grey sky, treeline nearly black under a
  faint blue haze, water and bank still readable, angler visible in a warm light pool, aim arc
  and line crisp white — night is fishable, not too dark.

## Rough edges

- **WaterMist never clears:** `area_base._build_water_mist` builds the mist volume regardless of
  hour, so dawn's hazy bands and horizon glow are still fully present at midday; there is no
  mist-free daytime frame.
- **Dawn warmth is subtle:** at hour 6.0 the warm keyframe tints the frame only slightly — dawn
  vs midday is a warm-vs-cool tint step, not a brightness or atmosphere step.
- **Dusk reads overcast, not golden:** the 0.36 energy multiplier pulls the warm tint down faster
  than the colour can push it up; a touch more energy or a stronger tint would sell it.
- **Night glitter too busy:** water sparkle stays near-midday brightness (reads like bright moon
  sparkle) and the white aim arc is the brightest thing in frame; the near bank is brighter than
  the water, inverting the day's light logic. A small pale blob sits against the upper-left
  treeline (cloud/moon sprite?); HUD stays readable in all four frames.
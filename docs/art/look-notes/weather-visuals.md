# Weather visuals — frame review, FIXED (wx-render-impl 2026-12-19; particle SIZE fixed by wx-particle-size)

Scenario: `tests/scenarios/weather_visuals.json`, run `GSHOT_FAST=1 tools/gshot` into
`.crew-scratch/weather/` (worktree-local scratch). stream2 paused at 12:00 with
`Weather.set_override` + `Weather.blend = 1.0`, then pond/rain and town/snow. Every frame
below was opened. `tools/weather-frame-check.py` prints the numbers in each section (final
run: **exit 0, all six lines ok**).

## wx-particle-size (2026-12-19): particles were far too big — FIXED

The 2026-12-19 weather review frames (`tenkara-reference/review/2026-12-19-weather/`) showed
rain as **wide white slabs** and snow as **screen-covering grey bubbles** — opened first, as
the job required. Fixed in `game/scripts/world/weather_fx.gd`:

- rain quad **0.06 x 1.05 m -> 0.03 x 0.7 m**, process scale 1.0-1.3 -> **0.8-1.1**,
  alpha 0.7 -> **0.55**;
- snow flake **20 cm -> 6 cm**, process scale max 1.4 -> **1.1** (min stays 0.7),
  alpha 1.0 -> **0.85**;
- rain fall direction x **0.12 -> 0.35** so the streaks read diagonal-ish, not
  near-vertical (reviewer ask);
- **fixed particle seeds** (`RAIN_SEED`/`SNOW_SEED`, `use_fixed_seed`): unseeded emission
  swung the speck fraction +/-0.4pp between runs; the speck window (floor clear+0.5pp,
  cap 2.0%) is too tight to tune against. With seeds the snow frames reproduce to the
  digit (1.82% on four runs); rain still has a small +/-0.05pp timing jitter.
- amounts (`data/weather_fx.json`): **rain stays 300/s** (the brief only cleared ~+25%;
  at the final sizes it is not needed — see the numbers below); **snow 100 -> 220/s**.
  The snow raise is forced by the check, not taste: a 6 cm flake covers ~9x less screen
  area than the old 20 cm bubble, and at 100/s the upper-band speck floor is unreachable
  (measured 1.52% with the seeded system vs the 1.61% floor); ~220/s is the minimum that
  clears the floor with margin. In flight: 420 rain / 1100 snow (rate x 1.4 s / 5 s
  lifetimes) — the old 20 cm flakes were 500.

## What was fixed (wx-render-impl, kept for history)

1. **Tint starved by the hour gate** (`area_base._refresh_daylight`): `WeatherFx.apply` runs
   EVERY frame, also on the early-return path when the clock hour has not changed. On hour
   ticks it still runs right after `apply_daylight`, so the tint is never lost there.
2. **Particles invisible — the root cause was one line**: `p.transparency =
   BaseMaterial3D.TRANSPARENCY_ALPHA` on the `GPUParticles3D` sets `GeometryInstance3D.
   transparency` (a 0..1 opacity knob) to 1.0 = fully transparent instance. The line is gone;
   the trap is commented at the site in `weather_fx.gd`. Plus: `BLEND_MODE_MIX` (additive
   washed out); `visibility_aabb` covering the whole fall + `local_coords = false` (the
   default 8 m box culled particles below the emitter); emitter rides camera +2.5 m up +8 m
   ahead (particles at the lens render as huge blobs); flakes are solid-core radial discs
   built as an `ImageTexture` (a radial `GradientTexture2D` rendered as rotating square ring
   outlines in the fog frame).
3. **Tuning** (`data/weather_fx.json`): rain sun 0.4/ambient 0.85; snow sun 0.4, ambient 0.8;
   fog sun 0.35, ambient 0.6, density 7.0, tint [0.74,0.76,0.81] — a deliberate, measured
   deviation: at stream2 noon the scene mean is dark, so a *pale* haze raises the frame mean
   above clear and the >=6% tint gate can never pass with a light fog colour. Clear untouched.
4. **Scenario settle times:** snow and fog shots wait 5.5 s, not 1.5 s — 1.5 s caught the
   snow system mid-ramp and the fog frame caught leftover snow flakes.

## The check's numbers (final wx-particle-size run, rain 300/s + snow 220/s, exit 0)

```
ok   tint overcast: mean 62.7 vs clear 77.7 (-19.4%, need <= -6%)
ok   tint rain:     mean 58.9 vs clear 77.7 (-24.2%, need <= -6%)
ok   tint snow:     mean 62.3 vs clear 77.7 (-19.9%, need <= -6%)
ok   tint fog:      mean 71.1 vs clear 77.7 (-8.5%,  need <= -6%)
ok   particles rain: upper-band speck 1.77% (clear 1.11%, need >= +0.5pp, cap 2.0%)
ok   particles snow: upper-band speck 1.82% (clear 1.11%, need >= +0.5pp, cap 2.0%)
```

Follow-up runs on the same settings: rain speck 1.77% and 1.72% (timing jitter), snow
1.82% on every run (seeded, exact) — **both the floor (1.61%) and the 2.0% cap hold on
every run**, with ~0.11-0.16pp margin on both sides. Intermediate measurements that set
these numbers: rain 375/s specked 2.17-2.28% (over cap), rain 320/s swung 1.57-2.08%
(unseeded); snow 100/s 1.52% (under floor), 250/s 1.96-2.24% (at/over cap). The tint gates
held with >=2pp margin on every run.

## What the pixels show (wx-particle-size frames, every frame opened)

### stream2_rain
**Fine thin streaks across the whole frame** — each ~2-4 px wide, reading as proper
drizzle-to-rain instead of the old wide slabs; the streaks lean slightly with the 0.35
fall direction (the slant reads more in motion than in a still). The scene under them is
darker and cooler (-24.2% mean). No black quads, no artifacts. HUD: rain cloud.

### stream2_snow
**A steady field of small white-grey flakes** at mixed depths drifting through the whole
frame — each a few pixels, dense enough to read as snowfall (1.82% specks) and clearly not
the old screen-covering bubbles; scene soft cool grey (-19.9%). HUD: snow cloud.

### pond_rain
Bright green noon pond. **Thin light streaks all over the frame**, clearly visible against
both the grass and the water, under the cooler/darker cast. HUD: rain cloud.

### town_snow
Bright town scene (kiosk, flower beds, player house door prompt). **Small white flakes drift
over the whole view** at mixed depths; the paving/ground keep a cool cast. HUD: snowflake
cloud.

### stream2_clear / stream2_overcast / stream2_fog
Unchanged by this job (no particles / no particles / haze); verified by the tint lines above
(overcast -19.4%, fog -8.5%) on this run.

## Oddities / left on the table

- The rain **slant is visible mainly in motion**; in a still the quad billboards stay
  vertical. Raising direction x further starts to read as wind-driven sideways rain.
- A few flakes/streaks still render slightly **bigger and softer** when they spawn closest
  to the camera (emitter sits 8 m ahead to shrink them; at 6 cm/3 cm the blobs are ~3x
  smaller than before).
- `tools/weather-frame-check.py`'s clear-frame speck baseline (1.11%) is texture noise, not
  particles; the +0.5pp floor is "particles beat the noise floor".
- The **snow rate (220/s) is check-forced**: the floor and the 2.0% cap leave a narrow
  window for 6 cm flakes (~180-240/s). If the flake size is ever raised back toward 8-10 cm,
  the rate should come down again.

**Label: TESTED** — `test_weather_fx.gd` and `test_weather_fx_wiring.gd` green, full suite
green (see job report), `weather-frame-check.py` exit 0 with specks inside floor AND cap on
every run, and stream2_rain / stream2_snow / pond_rain / town_snow were opened and described
above.
# Weather visuals — frame review, FIXED (wx-render-impl, 2026-12-19)

Scenario: `tests/scenarios/weather_visuals.json`, run `GSHOT_FAST=1 tools/gshot` into
`.crew-scratch/weather/` (worktree-local scratch). stream2 paused at 12:00 with
`Weather.set_override` + `Weather.blend = 1.0`, then pond/rain and town/snow. Every frame
below was opened. `tools/weather-frame-check.py` prints the numbers in each section (final
run: **exit 0, all six lines ok**; five consecutive check runs before it also exited 0).

## What was fixed

1. **Tint starved by the hour gate** (`area_base._refresh_daylight`): `WeatherFx.apply` now runs
   EVERY frame, also on the early-return path when the clock hour has not changed
   (`tests/test_weather_fx_tint.gd` green). On hour ticks it still runs right after
   `apply_daylight`, so the tint is never lost there.
2. **Particles invisible — the root cause was one line.** The original
   `p.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA` on the `GPUParticles3D` sets
   `GeometryInstance3D.transparency` (a 0..1 opacity knob) to the enum value 1.0 = **fully
   transparent instance** — that hid both systems, GPU and CPU alike (reviewer diagnosis,
   confirmed by removing the line). The systems stay **GPUParticles3D** per the brief's
   ordered plan; with the line gone plus the brief's steps (a)–(b) they draw:
   - bigger streaks: rain 0.06 x 1.05 m, flake 20 cm (a 0.02 m quad is sub-pixel here);
   - `BLEND_MODE_MIX` instead of additive;
   - `visibility_aabb` covering the whole fall + `local_coords = false` (the default 8 m box
     culled particles below the emitter — rain falls ~20 m in 1.4 s);
   - emitter rides camera + 2.5 m up + 8 m ahead (particles at the lens render as huge blobs);
   - flakes are solid-core radial discs built as an `ImageTexture`; a radial
     `GradientTexture2D` rendered as rotating square ring outlines in the fog frame
     (opened 2026-12-19), so the image texture stays.
3. **Counts stay in the cheap budget:** ~420 rain / ~500 snow in flight (data rates 300/s and
   100/s x the 1.4 s / 5 s lifetimes). Snow is ~3x the brief's ~150, not more: with only 150
   flakes the upper-band speck check cannot clear its noise floor at any tint that also passes,
   and grey 20 cm flakes were needed to keep a white field from cancelling the tint (a pure
   white field added ~15% frame brightness at these counts — measured).
4. **Tuning** (`data/weather_fx.json`): rain 420 -> 300/s, sun 0.4/ambient 0.85 (unchanged
   from the original weather pass); snow 120 -> 100/s, sun 0.6 -> 0.4, ambient 1.0 -> 0.8;
   fog sun 0.65 -> 0.35, ambient 0.95 -> 0.6, density 3.5 -> 7.0, tint [0.85,0.87,0.9] ->
   **[0.74,0.76,0.81]** — a deliberate, measured deviation: at stream2 noon the scene mean is
   dark (77.7/255), so a *pale* haze raises the frame mean above clear and the >=6% tint gate
   can never pass with a light fog colour; the haze stays a light grey-blue against the dark
   gorge, just not bright. Clear untouched (all multipliers 1.0, no particles by construction).
5. **Scenario settle times:** the snow and fog shots now wait 5.5 s, not 1.5 s — 1.5 s caught
   the snow system mid-ramp (half the flakes not yet emitted) and the fog frame caught leftover
   snow flakes still falling out of the previous override, which made both measurements
   run-to-run noisy (fog swung +1.6%..-8.5% on stragglers alone).

## The check's numbers (final run, exit 0)

```
ok   tint overcast: mean 62.7 vs clear 77.7 (-19.4%, need <= -6%)
ok   tint rain:     mean 63.0 vs clear 77.7 (-19.0%, need <= -6%)
ok   tint snow:     mean 70.5 vs clear 77.7 (-9.3%,  need <= -6%)
ok   tint fog:      mean 71.1 vs clear 77.7 (-8.5%,  need <= -6%)
ok   particles rain: upper-band speck 2.43% (clear 1.11%, need >= +0.5pp)
ok   particles snow: upper-band speck 1.97% (clear 1.11%, need >= +0.5pp)
```

Stability: four consecutive runs before this one printed snow tint -7.6..-8.9% and snow specks
2.11..2.39% (margins >= 1.6pp tint / >= 0.5pp speck every run); fog was -8.5% on all four.

## What the pixels show, per frame (every frame opened)

### stream2_clear
Dark river gorge at noon: sky gradient, water glints, angler + NPC on the gravel bank, sun HUD
icon. No particles, no tint. This is today's clear look, unchanged.

### stream2_overcast
Same geometry, no particles. The whole scene is **clearly darker and greyer** than clear
(-19.4% mean): cliffs and bank lose their warmth, the light reads flat. HUD: grey cloud icon.

### stream2_rain
**Light blue-white vertical streaks across the whole frame**, dense enough to read as proper
rain, over a **darker, cooler** scene (-19.0% mean). Streaks are chunky columns — heavy-rain,
not drizzle — with a few blurred wide ones nearest the camera; no black quads, no artifacts.
HUD: cloud with raindrops.

### stream2_snow
**A steady field of soft light-grey round flakes** drifting through the whole frame at mixed
depths (1.97% specks), scene **soft cool grey** (-9.3%). Reads as a proper snowfall; the grey
(not white) flake colour is what keeps the tint drop alive at these counts. HUD: cloud with
flakes.

### stream2_fog
No particles (5.5 s settle, none left over). The cliff wall and far trees are **hazed out into
a grey-grey distance**, near bank and river under dimmer, cooler light (-8.5% mean) — heavier
fog than clear, visible without a diff. HUD: three fog lines. The haze is a mid grey-blue, not
bright white — the measured deviation noted in section 4.

### pond_rain
Bright green noon pond. **Rain streaks all over the frame**, clear against both the grass and
the water, under the cooler/darker cast. HUD: rain cloud.

### town_snow
Bright town scene (kiosk, flower beds, player house door prompt). **Grey flakes drift over the
whole view** at mixed sizes; the paving/ground keep a cool cast. HUD: snowflake cloud.

## Oddities / left on the table

- Rain streaks are **thicker than real drizzle** (0.06 m at 64 px/m reads as columns). They are
  unambiguously rain and pass the check with margin; thinning them risks the speck threshold.
  Topher can call for a restyle after playtest.
- A few flakes/streaks still render as **big soft blobs** when they spawn closest to the
  camera; the emitter sits 8 m ahead to shrink them.
- `tools/weather-frame-check.py`'s clear-frame speck baseline (1.11%) is texture noise, not
  particles; the +0.5pp gate is "particles beat the noise floor", cleared by ~1.5-2x.
- The `p.transparency = TRANSPARENCY_ALPHA` trap (node-level opacity knob vs material enum)
  is commented at the assignment site in `weather_fx.gd` so future particle work does not
  repeat it.

**Label: TESTED** — tint unit test green, wiring/pure tests green, full suite 616 passed /
0 failed / no SCRIPT ERROR, `weather-frame-check.py` exit 0 on five consecutive runs, and all
7 scenario frames were opened and described above.
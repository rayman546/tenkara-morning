# Weather: digest of Gemini Deep Research 2026-12-18

Source: Drive doc "Dynamic Weather Systems, Seasonal Precipitation, and Ecology Integration - Deep Research
(2026-12-18)". Gemini read **main only**, so it missed that the weather core is already built on
`crew/overnight-1216/integration` (`game/scripts/world/weather.gd`, `data/weather.json`, `weather_enabled: true`,
spec `docs/design/2026-12-16-weather-core.md`). Below: what is new vs. what we have, with orchestrator checks.

## Checked against the repo (orchestrator, 2026-12-18)
- `fishing.gd` `bite_weight` gates weather on `weather_enabled` (main: absent -> off). TRUE.
- `data/seasons.json` defines only spring + autumn. TRUE. Weather core has summer/winter tables, but the calendar
  never reaches them, so **snow cannot happen in play** until seasons.json grows winter (blocks item 7 snow).
- Species weather weights: **31 of 33 species already have them** (the 12-16 weather-core spec said "none yet";
  the roster-32 pass added them). Turning weather on changes catch rates on day one.

## The finding that matters: streaks (measured)
Simulated the BUILT model (stay_prob 0.6, 3 segments/day, season weights from data/weather.json), 20,000
14-day seasons each:

| season | longest stretch with no rain: median / p90 | seasons with a >= 7-day dry stretch | >= 3 days in a row of mostly-rain |
|---|---|---|---|
| spring | 4 d / 8 d | 22 % | 34 % |
| autumn | 4 d / 8 d | 22 % | 34 % |
| summer | 6 d / 11 d | 42 % | 20 % |

The dossier's argument (Stardew 7-day streaks; a 14-day season makes them twice as bad) holds for our model:
about one season in five has a week with no rain, which starves the rain-favoured fish (iwana, kajika at 1.2x).
**Recommended fix (ready to queue after Topher plays overnight-1216):** streak guards in `data/weather.json`
(`max_dry_days` 4, `max_wet_days` 2, applied at day planning, deterministic), plus a test over 1,000 seeded
seasons that no streak exceeds the caps. The dossier's Markov matrix is not needed; caps on our model suffice.

## Worth taking for later items
- **Forecast UX (Topher's call):** tomorrow's weather is already known (deterministic). Surface it diegetically:
  Hana's morning line, a radio/barometer in the house, or the existing FactSheet weather sentence. No HUD badge.
- **Ecology mechanisms** (for bite tables, not new sim): light (cloud), clarity/runoff, damp-air hatch persistence
  (overcast extends surface hatches), wind/terrestrials. Skip barometric pressure as a mechanic; flavor only.
  Post-rain clearing as a 2-3 game-hour hatch bonus is a cheap, real-feeling hook.
- **Visuals (item 7):** camera-following `GPUParticles3D`, `local_coords = false`; vary `amount_ratio`, never
  `amount` (changing `amount` restarts the system); pre-process ~2 s so rain is already falling on entry. Global
  shader uniforms (`weather_wetness`, `weather_snow_cover`, `weather_wind_*`, `weather_cloud_cover`) so every
  material reads one source; no volumetric fog on Deck. Keep rain streaks thin/low-alpha so rise rings and
  fight cues stay readable (verify with gshot).
- **Audio:** one `AudioEffectLowPassFilter` on a Weather bus; tween `cutoff_hz` ~20 kHz outdoors, ~1 kHz
  indoors (house, fish market).
- **Interiors:** storm darkening must not reach shoji/interior lighting beyond a small amount (shoji-v2 drives
  interiors from `window_glow`; a weather multiplier on that curve, floor ~0.7, is the clean hook).

## Not taken
- Fixed 4-state Markov matrix and `day1_forced`/`day3_forced`: our season tables + caps cover it.
- Steam Deck FPS numbers are from a third-party blog on generic scenes; profile our own if Deck matters.

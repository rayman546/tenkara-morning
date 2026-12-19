# Weather streak caps (STAGED 2026-12-18: queue only after Topher plays overnight-1216 and says yes)

Why: `research/weather.md`. Under the built weather core (`crew/overnight-1216/integration`), 22 % of spring/autumn
seasons have a 7-day stretch with no rain and 34 % a 3-day run of mostly-rain days; in a 14-day season that starves
or floods the weather-favoured fish (31 of 33 species carry weather weights).

## Rule (applied in `Weather._plan_day`, after the three segments are drawn; deterministic: depends only on the
already-planned previous days, which `forecast()` plans in order)
- Data: `data/weather.json` gains `"streaks": {"max_dry_days": 4, "max_wet_days": 2, "wet_ids": ["rain"]}`.
  A day is **dry** if none of its segments is in `wet_ids`; **wet** if 2+ of its segments are.
- If the previous `max_dry_days` days were all dry and this day is dry: set its **day** segment (index 1) to the
  first id in `wet_ids` that the season table weights above 0. If none (a season without rain), leave it.
- Else if the previous `max_wet_days` days were all wet and this day is wet: every wet segment of this day becomes
  `overcast`.
- The previous-segment chain continues from the (possibly edited) evening segment.
- Snow is not in `wet_ids` by default: snowy runs build snow cover and are wanted (DESIGN: snow melts over 1-2 days).
  Topher may add it.

## Measured (orchestrator Python model of the same rule, 20,000 seasons each)
Longest dry run 14 d -> 4 d, longest wet run 12 d -> 2 d. Long-run shares move at most 3 points (spring rain
27 % -> 25 %, overcast 27 % -> 30 %; summer unchanged within 1 point).

## Tests (crew, failing first, `tests/test_weather_streaks.gd`)
For 1,000 seeds x each season with rain: plan 14 days via `forecast`; no dry run > 4, no wet run > 2. Same seed ->
identical plan (twice, and after `set_seed` round trip). A season with `wet_ids` weight 0 never gets a forced wet day.
Caps read from data (a fixture with max_dry 2 caps at 2). Existing `test_weather_core.gd` stays green (its persistence
statistic tolerance may need the observed-rate formula; do not loosen it beyond +-0.08 without orchestrator OK).

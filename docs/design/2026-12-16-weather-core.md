# Weather core: backbone (2026-12-16, overnight)

Status: planned queue item 6 ("Weather system", Topher-approved order). Topher 2026-12-16 night: "look
ahead and build backbones for other features". This is the **logic backbone only**: no rain/snow visuals,
no HUD icon (both are look work for Topher's eyes, item 7). Rules from DESIGN → Living world (weather is a
fishing input; snow follows weather, not the calendar). Spec by Claude; every number is a starting value
in data.

## Model

- New autoload **`Weather`** (`game/scripts/world/weather.gd`), data `data/weather.json`.
- Weathers: `clear`, `overcast`, `rain`, `fog`, `snow` (snow only where the season table allows it).
- **Day plan:** each game day has 3 segments (dawn 5–11, day 11–17, evening 17–5). Each segment's weather
  is drawn from a per-season table with a **persistence** bias (`stay_prob` 0.6: with that probability keep the previous
  segment's weather, otherwise draw from the FULL season table, which may repeat it; clarified 2026-12-18).
  The season table is therefore the long-run frequency of each weather, and the observed stay rate is
  `stay_prob + (1 - stay_prob) * Σ w_i²` (higher than 0.6), not 0.6 itself. Deterministic: seeded from the save's world seed + day index, so the same save
  replays the same weather and tests can pin it.
  - Starting tables (weights): spring clear 4 / overcast 3 / rain 3 / fog 1; summer clear 6 / overcast 2 /
    rain 2 / fog 0.5; autumn clear 3 / overcast 3 / rain 3 / fog 2; winter clear 3 / overcast 3 /
    snow 3 / fog 1.
- **Transitions:** `Weather.current` changes at segment boundaries; `Weather.blend` (0–1) eases over
  20 game minutes for future visuals. Signal `weather_changed(old_id, new_id)`.
- **Snow cover:** `Weather.snow_cover` 0–1 builds `snow_build_per_hour` 0.08 while it snows, melts with a
  half-life of `snow_melt_half_life_days` 0.75 game days otherwise (DESIGN: melts over 1–2 days).
  Computed in game time (`Clock`), so sleeping or idling advances it.
- API: `Weather.current_id() -> String`, `Weather.forecast(day: int) -> Array[String]` (3 segments),
  `Weather.snow_cover`, `Weather.set_override(id)` (debug/tests; `""` clears), `to_dict()/from_dict()` for
  Save.

## Wiring

- **Fishing:** `bite_weight(..., weather_id)` already multiplies the species' `bite.weather` weight when
  tuning `weather_enabled` is true. Pass `Weather.current_id()` at every call site and set
  `weather_enabled: true`. Species tables carry no weather weights yet, so catch rates do not change
  until they are added (bite tables are a separate pass).
- **Save:** Save stores/restores Weather state (version bump only if Save has a schema version).
- **NPCs:** FactSheet gains a weather fact: "Weather today: rain this morning, overcast this afternoon,
  clear tonight." (from `forecast(today)`, segment names dawn→"this morning", day→"this afternoon",
  evening→"tonight"; merge equal neighbours: "Rain all day.").
- **Debug:** `Game.state_summary()` includes `weather` and `snow_cover`.

## Tests (crew, tests first)

Deterministic forecast for a fixed seed; persistence statistically near `stay_prob + (1 - stay_prob) * Σ w_i²` (season weights normalised) over 400 segments
(±0.08); no snow outside the seasons that allow it; season table frequencies within tolerance over 2000
draws; snow cover builds while snowing, melts toward 0 with the half-life (±5 %), never < 0 or > 1;
override wins and clears; save round-trip restores the same current weather and snow cover;
`bite_weight` uses the weather weight when a species lists one (fixture species) and ignores it otherwise;
FactSheet weather sentence for a fixed forecast, including the merged "all day" form.

---

# NPC polish (two approved fixes from planned item 9)

1. **Mirror Pond → Circumference Pond** in every player-facing string that means the live pond
   (`notebook_panel.gd` record line, `end_screen.gd`, `factsheet.gd` best-setup fact, `data/npc/*.json`
   lines, test fixtures that assert those strings). Keep internal ids (`pond`, area ids) unchanged; the
   shelved Mirror Pond area itself is not renamed.
2. **Dot's hot-water miss** (truth suite 2/108): Dot answers "I don't know" to "Where's the hot water?".
   Make the hot-water fact (the same one Wren's sheet carries, see `npc_client._hot_water_reply`) part of
   Dot's FactSheet, so the model and the offline reply both answer truthfully.

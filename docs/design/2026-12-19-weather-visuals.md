# Weather visuals (spec 2026-12-19; Topher 2026-12-18 evening: "pretty soon", HIGH PRIORITY)

Why: the weather core (`game/scripts/world/weather.gd`, autoload `Weather`) plans rain, snow, fog, overcast and
clear per day, but nothing renders it. Topher played a whole in-game year and saw none. This adds rendering only.
It must not change any bite, forecast, clock or save logic.

## What Topher sees
- **Rain:** falling streaks in front of the camera, light blue-white, a little slant, plus a darker, cooler scene.
- **Snow:** slow, drifting flakes, plus a soft cool-grey scene. (Ground snow cover from `Weather.snow_cover` is a
  LATER pass: not in this spec.)
- **Overcast:** no particles; sun dimmer and greyer, ambient a little flatter.
- **Fog:** no particles; heavier, paler distance fog and a slightly dimmer sun.
- **Clear:** exactly today's look (golden frames and `test_scene_look.gd` stay unchanged).
- **HUD:** a small weather icon in the top-right bar next to the time icon, matching `Weather.current_id()`.
- Transitions ease with `Weather.blend` (0..1, 20 game minutes): particle amount and tints fade, never pop.
- **Interiors:** nothing (no particles, no tint, no HUD change). Weather is outdoors only.

## Data: `data/weather_fx.json` (new; every number is a starting value, tunable here without code)
```json
{
  "default": {"sun_mul": 1.0, "ambient_mul": 1.0, "sun_tint": [1,1,1], "ambient_tint": [1,1,1],
              "fog_density_mul": 1.0, "fog_tint": [1,1,1], "rain_per_s": 0, "snow_per_s": 0},
  "weathers": {
    "clear":    {},
    "overcast": {"sun_mul": 0.55, "ambient_mul": 0.9, "sun_tint": [0.85,0.88,0.95], "ambient_tint": [0.9,0.93,1.0]},
    "rain":     {"sun_mul": 0.4, "ambient_mul": 0.85, "sun_tint": [0.75,0.82,0.95], "ambient_tint": [0.82,0.88,1.0],
                 "fog_density_mul": 1.6, "fog_tint": [0.8,0.86,0.95], "rain_per_s": 420},
    "snow":     {"sun_mul": 0.6, "ambient_mul": 1.0, "sun_tint": [0.9,0.93,1.0], "ambient_tint": [0.92,0.95,1.0],
                 "fog_density_mul": 1.4, "fog_tint": [0.9,0.93,1.0], "snow_per_s": 120},
    "fog":      {"sun_mul": 0.65, "ambient_mul": 0.95, "sun_tint": [0.95,0.95,0.98], "fog_density_mul": 3.5,
                 "fog_tint": [0.88,0.9,0.93]}
  },
  "icons": {"clear": "res://game/assets/ui/icon_weather_clear.png", "overcast": "res://game/assets/ui/icon_weather_overcast.png",
            "rain": "res://game/assets/ui/icon_weather_rain.png", "snow": "res://game/assets/ui/icon_weather_snow.png",
            "fog": "res://game/assets/ui/icon_weather_fog.png"}
}
```
Missing keys fall back to `default`. Unknown weather id behaves like `clear`.

## Code
1. **`game/scripts/world/weather_fx.gd`** (`class_name WeatherFx`, `extends Node3D`). Static, pure, headless-testable:
   - `static func params_for(id: String) -> Dictionary` (merged with `default`, reads `data/weather_fx.json`).
   - `static func blended_params(from_id: String, to_id: String, blend: float) -> Dictionary` (numbers lerp, colours
     lerp; `blend` clamped 0..1). While `Weather.blend < 1` the previous id is needed: `Weather` already exposes
     `weather_changed(old_id, new_id)`; WeatherFx remembers the old id from that signal.
   - `static func icon_path_for(id: String) -> String`.
   - Node behaviour: builds one `GPUParticles3D` for rain and one for snow as children, follows the active camera
     (positioned above and slightly ahead of the camera so the player sees a falling volume, ~14 m wide, 9 m tall,
     8 m deep), `emitting` and `amount_ratio` driven by the blended `rain_per_s` / `snow_per_s`. Rain: stretched
     billboard streak, slant, fast fall. Snow: small round flake, slow fall with sideways drift. Particles use
     unshaded additive-ish materials so they read at low resolution and never go black at night.
   - `func apply(look: SceneLook) -> void`: calls `look.apply_weather(blended_params)` each frame the weather or
     blend changes.
2. **`SceneLook.apply_weather(p: Dictionary)`** (`scene_look.gd`): called AFTER `apply_daylight`; multiplies the
   already daylight-tinted `sun.light_energy`, `sun.light_color`, ambient energy/colour and the fog density/colour
   by the params. No-op without `env`/`sun` (interiors). Because `apply_daylight` re-runs every frame and rebuilds
   from base values, weather must be re-applied right after it every frame (so it does not accumulate).
3. **`area_base.gd`:** exterior areas only, create the `WeatherFx` node next to the environment and call its
   `apply` from the same place that calls `_look.apply_daylight`. Interiors skip it entirely.
4. **HUD:** `fishing_hud.gd/.tscn` gets `WeatherIcon` (`TextureRect`, same style as `TimeIcon`) after `TimeIcon`; its
   texture follows `WeatherFx.icon_path_for(Weather.current_id())`, updated when the id changes (not every frame).
5. **Icons:** 5 small pixel icons `game/assets/ui/icon_weather_{clear,overcast,rain,snow,fog}.png`, RGBA, about
   36 x 32 like `icon_moon.png` (38x39) and `icon_sunrise.png` (45x32); same flat, warm, outlined style (open the
   existing icons first). Generated by a script `art/gen_weather_icons.py` (PIL) so they can be redone; run
   `godot --headless --path . --import` afterwards so the `.import` files exist.

## Tests (crew, failing first)
`tests/test_weather_fx.gd`, pure logic only (no rendering):
- `params_for("rain")` has `rain_per_s > 0` and `snow_per_s == 0`; snow the reverse; clear has both 0 and all
  multipliers 1.0; unknown id == clear; missing keys fall back to `default`.
- `blended_params("clear","rain",0.5)` is the midpoint of each number; blend 0 == from, 1 == to, clamped.
- `icon_path_for` returns an existing file for each of the 5 ids (`ResourceLoader.exists`).
- `SceneLook.apply_weather` on a built environment: rain lowers `sun.light_energy` below the clear value and raises
  `env.fog_density`; applying `clear` restores the exact daylight values (no accumulation after 100 calls).
- No-op on a SceneLook with no environment (does not error).
- `Weather.set_override("rain")` then the exterior stream2 scene has a `WeatherFx` node whose rain particles are
  emitting and snow are not; an interior scene has no `WeatherFx` node.
- HUD: after `set_override("snow")` the HUD `WeatherIcon.texture` is the snow icon.

## Look check (not a test): `tests/scenarios/weather_visuals.json`
stream2 (exterior) at 12:00 paused, one shot per override: clear, overcast, rain, snow, fog; then pond rain and the
town snow. Frames saved to `tenkara-reference/review/2026-12-19-weather/` for Topher. The orchestrator opens each.

## Out of scope (later)
Ground snow cover tint (`Weather.snow_cover`), rain ripples on water, thunder, weather sounds, wet-sprite darkening,
NPC weather talk (that is NPC life content). Frame review decides the strengths before any merge.

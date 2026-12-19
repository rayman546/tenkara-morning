# Crew report: weather-visuals

Run 2026-12-19T00:50:03.696 to 2026-12-19T14:24:09.370 (13h34). merged 8, superseded 4.
Tokens (in/out) by worker: tomato 1,344,392/566,237.

## Jobs

- **fx-tests** merged | tomato | attempts 1 | 11m | review APPROVE | tests/test_weather_fx.gd, tests/test_weather_fx_wiring.gd
- **fx-icons** superseded | tomato | attempts 1 | 7m | files art/gen_weather_icons.py, game/assets/ui/icon_weather_clear.png, game/assets/ui/icon_weather_clear.png.import, game/assets/ui/icon_weather_fog.png, game/assets/ui/icon_weather_fog.png.import, game/assets/ui/icon_weather_overcast.png, game/assets/ui/icon_weather_overcast.png.import, game/assets/ui/icon_weather_rain.png, game/assets/ui/icon_weather_rain.png.import, game/assets/ui/icon_weather_snow.png, game/assets/ui/icon_weather_snow.png.import
  - review: CHANGES by cloud
  ```
  superseded by fx-icons-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/weather-visuals/fx-icons/tomato-1797663448
- **fx-core** superseded | tomato | attempts 1 | 9m | files data/weather_fx.json, game/scripts/world/scene_look.gd, game/scripts/world/weather_fx.gd, game/scripts/world/weather_fx.gd.uid
  - review: CHANGES by cloud
  ```
  superseded by fx-core-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/weather-visuals/fx-core/tomato-1797698694
- **fx-wire** superseded | tomato | attempts 1 | 9m | files -
  - NEEDS: game/scripts/world/weather_fx.gd: `p.mesh = _make_streak_mesh(...)` (line 217) fails at runtime on this engine build — `QuadMesh` cannot be assigned to `GPUParticles3D.mesh` (probe: "Invalid assignment of property or key 'mesh' with value of type 'QuadMesh' on a base object of type 'GPUParticles3D'", QuadMesh IS-A Mesh confirmed). This aborts `_make_particles` (returns null) and `_build_particles`'s `add_child(_rain/_snow)` errors with "rp_child is null", so WeatherFx never gets its Rain/Snow children; it makes every exterior-area test fail (188 SCRIPT ERRORs, 84 test failures in the full suite) the moment AreaBase instantiates WeatherFx. Fix inside weather_fx.gd (e.g. build the particle mesh in a way this build accepts) and align the particle child names with the wiring test's pinned API ("Rain"/"Snow" — my area_base change renames "RainFX"/"SnowFX" defensively, but fixing names at the source is cleaner).
  ```
  superseded by fx-wire-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/weather-visuals/fx-wire/tomato-1797699451
- **fx-frames** merged | tomato | attempts 1 | 8m | review APPROVE | docs/art/look-notes/weather-visuals.md, tests/scenarios/weather_visuals.json
- **fx-icons-fix** merged | tomato | attempts 1 | 9m | review APPROVE | art/gen_weather_icons.py, game/assets/ui/icon_weather_clear.png, game/assets/ui/icon_weather_overcast.png, game/assets/ui/icon_weather_rain.png, game/assets/ui/icon_weather_snow.png
- **fx-core-fix** merged | tomato | attempts 1 | 1m | review APPROVE | game/scripts/world/weather_fx.gd
- **fx-wire-fix** merged | tomato | attempts 1 | 5m | review APPROVE | game/scripts/area_base.gd, game/scripts/world/weather_fx.gd, tests/test_weather_fx_wiring.gd
- **wx-tint-tests** merged | tomato | attempts 1 | 3m | review APPROVE | tests/test_weather_fx_tint.gd
- **wx-render-impl** merged | tomato | attempts 2 | 46m | review APPROVE | data/weather_fx.json, docs/art/look-notes/weather-visuals.md, game/scripts/area_base.gd, game/scripts/world/weather_fx.gd, tests/scenarios/weather_visuals.json
- **wx-particle-size** superseded | tomato | attempts 1 | 25m | files data/weather_fx.json, docs/art/look-notes/weather-visuals.md, game/scripts/world/weather_fx.gd
  - review: CHANGES by cloud
  ```
  superseded by wx-particle-size-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/weather-visuals/wx-particle-size/tomato-1797709665
- **wx-particle-size-fix** merged | tomato | attempts 1 | 3m | review APPROVE | data/weather_fx.json, docs/art/look-notes/weather-visuals.md, game/scripts/world/weather_fx.gd

## Needs orchestrator

- nothing

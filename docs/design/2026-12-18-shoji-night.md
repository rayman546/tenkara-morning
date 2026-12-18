# Shoji windows follow the clock (2026-12-18, REVISED 09:45)

Problem (r3 frames, 2026-12-17): inside the player house at night the shoji windows and the room look like midday.

**Real cause (orchestrator, 09:45; the first version of this spec blamed hm_shoji emission, which is wrong):**
interiors have no sun (`_build_interior_environment` sets `_sun = null`), so `_refresh_daylight` returns early and
nothing inside follows the clock. The two window lights (`window_e`, `window_r2` in data/areas/player_house.json:
cool white, energy 1.4) shine all night at full strength, and the interior ambient (0.55) is constant. The shoji
surfaces are wall_shell, so they use the occlusion ShaderMaterial (no emission at all) — that must NOT change: the
occlusion bubble has to keep cutting through them (tests/test_player_house.gd guards it).

## Rule
- `data/daylight.json` gets a `window_glow` block shaped exactly like `pool_light` (hour -> multiplier, same blend,
  wraps at 24 h): `{"4.5": 0.05, "6.0": 0.6, "8.0": 1.0, "17.0": 1.0, "18.5": 0.4, "20.0": 0.05}`.
- `SceneLook.window_glow_at(hour)` mirrors `pool_light_at` (same loader, same blend).
- Interiors follow the clock every frame (the same per-frame path exteriors use; it must not early-return in
  interiors). With g = window_glow_at(hour):
  - every light whose id starts with `window` : energy = its data energy * g
  - interior ambient energy = data ambient_energy * (0.35 + 0.65 * g)
  - every wall_shell surface whose source material was `hm_shoji` (the occlusion ShaderMaterial twin; make it
    unique per surface first): shader param `albedo_color` = its build-time albedo * (0.45 + 0.55 * g) (rgb only,
    alpha unchanged). Its material stays the occlusion ShaderMaterial.
  - other lights (irori, lamps, lanterns) unchanged: they are what lights the room at night.
- Exterior areas: untouched. At g = 1 (daytime) every value equals today's.
- Supersedes `tests/test_living_world_look.gd::test_05_interior_keeps_flat_environment` (a 2026-12-15 crew guard, no
  design source): an interior still builds no sun and never follows the EXTERIOR daylight curve, but its window
  lights, ambient and shoji now follow `window_glow`. Update test_05 to assert exactly that; nothing else in that file.

## Tests (GDScript, `tests/test_shoji_night.gd`)
- `window_glow_at`: 12 -> 1.0, 2 -> 0.05, 6 -> 0.6, 19 -> 0.4 + (0.05 - 0.4) * (0.5 / 1.5), 25 (wraps to 1) -> 0.05.
- Player house built at hour 2 vs 12: window_e / window_r2 energy at 2 = 0.05 x the hour-12 value, hour-12 value =
  the data energy (1.4); irori_fire energy equal at both; ambient at 2 = 0.55 * (0.35 + 0.65 * 0.05); a shoji
  surface's albedo_color rgb at 2 = its hour-12 rgb * (0.45 + 0.55 * 0.05) (+-0.01); the shoji surface material is
  still a ShaderMaterial at both hours.
- Changing Clock.hour after the area is built updates those values on the next frame (the per-frame path runs).

## Frames (look change: stays on integration until Topher plays)
Player house at 02:00, 06:00, 12:00, 19:00, same camera.

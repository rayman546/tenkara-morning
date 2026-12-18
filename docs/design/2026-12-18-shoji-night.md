# Shoji windows follow the clock (2026-12-18)

Problem (r3 frames, 2026-12-17): inside the player house at night the shoji panels glow like midday. The
house glb's `hm_shoji` material has a fixed emission ("treat as the window glow", player-house handoff), and
nothing in the game changes it with the hour.

## Rule
- `data/daylight.json` gets a `window_glow` block shaped exactly like `pool_light` (hour -> multiplier,
  blended the same way, wraps at 24 h):
  `{"4.5": 0.05, "6.0": 0.6, "8.0": 1.0, "17.0": 1.0, "18.5": 0.4, "20.0": 0.05}`
  (night is a faint moonlit paper, never fully black; day is today's look unchanged).
- `SceneLook.window_glow_at(hour)` mirrors `pool_light_at` (same loader, same blend).
- In interior areas, every surface material named `hm_shoji` gets its emission energy multiplier set to
  `base * window_glow_at(hour)`, where `base` is the glb's own value read once at build. Updated from the same
  per-frame `_refresh_daylight` path that drives the sun (so it also follows sleep/time skips). Each mesh's
  material is made unique first, so one instance does not change the shared resource.
- Exterior areas: untouched.

## Tests (GDScript, `tests/test_shoji_night.gd`)
- `window_glow_at`: 12:00 -> 1.0, 2:00 -> 0.05, 6.0 -> 0.6, blend between frames, wrap past midnight.
- Build the player house area at hour 2 and at hour 12: the shoji material's emission multiplier at 2 is at most
  0.1 x its value at 12, and at 12 equals the glb's base value.

## Frames (look change: stays on integration until Topher plays)
Player house at 02:00, 06:00, 12:00, 19:00, same camera.

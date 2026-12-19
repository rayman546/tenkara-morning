# Weather visuals — frame review (2026-12-19 spec)

Scenario: `tests/scenarios/weather_visuals.json`, run `GSHOT_FAST=1 tools/gshot` into
`.crew-scratch/weather/` (frames are worktree-local scratch; not copied anywhere).
stream2 paused at 12:00 with `Weather.set_override` + `Weather.blend = 1.0` and 1.5 s settle per
weather; then pond/rain and town/snow. Every frame below was opened. EVAL confirmed
`Weather.current_id()` and `Weather.blend == 1.0` before each shot.

## What the pixels show, per frame

### stream2_clear (`.crew-scratch/weather/stream2_clear.png`)
Dark river scene, noon sky gradient, water glints, angler + NPC on the bank. No particles.
HUD weather slot (between season flower and the clock) shows a **sun** icon. Correct.

### stream2_overcast
Pixel-diff vs clear: only the HUD icon region and animated water shimmer differ (~31.8k scene px,
all sub-threshold shimmer around the river + the icon). Mean scene brightness identical to clear
(58.1/255 in both). **No greyer, flatter light — overcast is invisible apart from the icon.**
HUD icon: **white/grey cloud**. Correct.

### stream2_rain
Same as overcast diff: only icon + water shimmer. **No rain streaks anywhere in frame.**
No darkening/cooling of the scene. HUD icon: **cloud with blue raindrops**. Correct.
Runtime probes (not part of the scenario, extra gshot runs): `WeatherFx/Rain.emitting == true`,
`amount_ratio == 1.0`, emitter positioned at camera + 2 m up + 3 m ahead — yet even forcing
`amount = 5000`, `restart()` and enlarging the streak quads to 1.5 × 3 m produced **zero visible
particles** in the shot.

### stream2_snow
Icon + shimmer diff only. **No flakes.** No cool-grey tint. Mean brightness identical (58.1).
HUD icon: **cloud with snowflakes** (three small plus-marks). Correct.

### stream2_fog
Icon + shimmer diff only. `env.fog_density` readback 0.00288 unchanged from clear.
**No heavier/paler distance fog** — the scene's normal haze is identical to clear.
HUD icon: **three horizontal fog lines**. Correct.

### pond_rain
Bright green noon pond. HUD icon: **rain cloud**. Correct. World looks exactly like an unmodulated
pond scene: **no streaks, no darkening**. An extra probe with the clock UNPAUSED (hour drifted to
12:04, so `_refresh_daylight` re-ran) also showed no streaks and `Sun.light_energy` 3.77 with no
visible dim vs the bright pond.

### town_snow
Bright town scene, kiosk and flower beds. HUD icon: **cloud with snowflakes**. Correct.
**No flakes, no tint change.**

## Verdict on the spec's acceptance list

- **Rain streaks:** NOT VISIBLE in any frame (stream2, pond, and forced-amount probes).
- **Snow flakes:** NOT VISIBLE in any frame.
- **Overcast / fog / rain / snow scene darkening:** NOT VISIBLE — mean scene brightness in stream2
  is 58.1/255 for all five weathers; the only pixel change is the HUD icon and water animation.
- **HUD icons:** all five icons exist, are legible pixel art in the top-right bar next to the time,
  and match `Weather.current_id()` in every frame (sun / cloud / cloud+raindrops / cloud+flakes /
  fog lines). This part works.
- **Glitches:** none seen — no particles in wrong places, no banding, no black squares, no UI
  breakage. (Absence of particles is itself the anomaly.)

## Suspected causes (for whoever fixes it — not fixed here)

1. **Particles never render** despite `emitting == true` on the right node: suspect the unshaded
   additive `StandardMaterial3D` + `vertex_color_use_as_albedo` on a bare `QuadMesh` draw pass
   (no colour data supplied) renders black/invisible, or the draw pass isn't built. Needs a
   minimal in-engine repro; outside this job's file list.
2. **Tint starved while the clock is paused:** `area_base._refresh_daylight()` early-returns when
   the hour hasn't changed, and it is the only caller of `WeatherFx.apply()` — so with the clock
   paused (as this spec's look-check does) the SceneLook tint/fog never re-applies after an
   override. `Sun.light_energy` stayed 1.02 across clear→rain. The unpaused probe showed the sun
   value does change, so this gate is at least part of the paused-clock story.

**Label: CHANGED-ONLY review — TESTED for what was observed (all 7 frames + 3 probe frames opened);
rain/snow/tint rendering is FAILED by these frames, HUD icons PASS.**
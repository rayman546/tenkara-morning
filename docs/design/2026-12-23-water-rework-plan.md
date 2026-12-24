# Water Rework Implementation Plan

> **For agentic workers:** Executed by the local Qwen4 crew (`tomato` + `msi`) via `crew/queue/water-rework/`. Orchestrator directs jobs, reviews frames, and merges — never writes game code.

**Goal:** Replace Tenkara Morning's flat, opaque, moonless water with an Octopath-style layered hybrid water shader: dual `pond`/`stream` wave normals, reverse-Z depth gradient & shoreline foam, shallow caustics, decoupled analytical sun/moon, and custom rippled SSR for player/plants/piers/lanterns that damps smoothly in the ~50° fishing view so fish shadows stay readable.

**Architecture:** One transparent spatial shader (`game/shaders/water.gdshader`, `blend_mix, depth_draw_never`) driven by `data/look.json`, `data/daylight.json`, `SceneLook.water_material()` / `apply_daylight()`, and a `fishing_view_mix` uniform from `area_base.gd`. Built incrementally: data → seamless tiles → opaque normals + moon → reverse-Z depth + foam + caustics → custom rippled SSR + view damping → visual proof on `reed_marsh` + `stream2` → all-waters check & tuning.

**Tech Stack:** Godot 4.7.2 Forward+ / Vulkan / AgX, GDScript (typed), GLSL spatial shader, Python (PIL/numpy) seamless tile generator.

**Spec:** `docs/design/2026-12-23-water-rework-design.md`

## Global Constraints
- Godot 4.7.2 Forward+ / AgX pre-tonemap Glow (`glow_intensity: 2.0`, `glow_bloom: 0.14`, `glow_hdr_threshold: 1.0`).
- Reverse-Z depth (`1.0` near, `0.0` far): pass raw depth directly to `INV_PROJECTION_MATRIX` (no `* 2.0 - 1.0` remap).
- All sky, sun, moon, and SSR reflections stay in `EMISSION` (never `ALBEDO`).
- Never derive `moon_direction` from `sun_path`; `test_sun_path.gd` must stay green.
- Core moon disc `EMISSION` capped around `0.75–1.15` (cool silver-blue `[0.72, 0.84, 1.0]`).
- Keep `fish_shadows` readable in both low walking and ~50° overhead fishing views (shadows sit at `wy + 0.01`).
- Zero extra scene render passes; keep `ssr_enabled` toggle (default `true`).
- All existing headless tests pass with 0 `SCRIPT ERROR` / shader compile errors.

## Review Focus
1. `daylight.json` `sun_path` jumps between `20.5` and `20.75` — `moon_direction` and `moon_glow` must remain smooth and continuous across midnight wrap (`23.9 → 0.1`).
2. `flow_speed == 0.0` (pond) vs `> 0.0` (stream) must yield visibly distinct normal strength, motion, SSR clarity, and moon disc vs shimmer column.
3. Reverse-Z depth reconstruction under `blend_mix, depth_draw_never` must not warp foreground wading legs or self-mask water.
4. `fishing_view_mix` going from `0.0 → 1.0` must damp SSR and peak foam smoothly without NaN or hard popping.
5. `ssr_enabled = false` must cleanly bypass the ray-march loop while preserving normals, depth, foam, caustics, and analytical sun/moon.

---

### Task 1: Decoupled Moon Data & Curve (`crew/queue/water-rework/01-moon-data.json`)
- **Files:** `data/daylight.json`, `game/scripts/world/scene_look.gd`, `tests/test_moon_glow.gd`
- **Produces:** `SceneLook.moon_glow_at(hour: float) -> float`, `SceneLook.moon_direction() -> Vector3`
- Test curve continuity across `0.0`, `5.0`, `6.0`, `12.0`, `18.5`, `19.5`, `20.5`, `20.75`, `23.9` and confirm `test_sun_path.gd` stays green.

### Task 2: Seamless Water Texture Generator (`crew/queue/water-rework/02-water-tiles.json`)
- **Files:** `tools/make_water_tiles.py`, `game/assets/textures/water/wave_normal.png`, `game/assets/textures/water/caustic_foam.png`, `tools/tests/test_make_water_tiles.py`
- **Produces:** Two seamless tiling `256×256` PNG textures with unit tests verifying wrap-edge continuity.

### Task 3: Opaque Wave Normals & Analytical Sun/Moon (`crew/queue/water-rework/03-water-shader-normals-moon.json`)
- **Files:** `game/shaders/water.gdshader`, `game/scripts/world/scene_look.gd`, `data/look.json`, `tests/test_water_rework.gd`
- **Consumes:** Task 1 (`moon_glow_at`, `moon_direction`), Task 2 (`wave_normal.png`)
- Keep `cull_back` opaque in this step; add dual-scrolling normals (`pond` vs `stream` presets), decoupled moon disc + shimmer column in `EMISSION` with AgX glow cap, and wire `apply_daylight()`.

### Task 4: Reverse-Z Depth Gradient, Shoreline Foam & Shallow Caustics (`crew/queue/water-rework/04-water-depth-foam-caustics.json`)
- **Files:** `game/shaders/water.gdshader`, `data/look.json`, `tests/test_water_rework.gd`
- **Consumes:** Task 2 (`caustic_foam.png`), Task 3 shader
- Switch to `render_mode blend_mix, depth_draw_never, cull_back;`; add reverse-Z view-space depth reconstruction, shallow-to-deep color ramp, lacy shoreline/object foam collar, soft bank alpha feather (`< 0.08 m`), and night-attenuated shallow caustics.

### Task 5: Custom Rippled SSR & Two-View Fishing Damping (`crew/queue/water-rework/05-water-ssr-and-view-mix.json`)
- **Files:** `game/shaders/water.gdshader`, `game/scripts/area_base.gd`, `data/look.json`, `tests/test_water_rework.gd`
- **Consumes:** Task 4 shader
- Add capped view-space ray-marched SSR (`hint_screen_texture` + `hint_depth_texture`, 16–24 steps + binary refine, thickness tolerance, screen-edge fade, ripple perturbation, `ssr_enabled` toggle) and `fishing_view_mix` uniform pushed from `area_base.gd`.

### Task 6: Visual Proof — Heron Reach & `stream2` (`crew/queue/water-rework/06-water-proof-frames.json`)
- **Files:** `docs/art/look-notes/water-rework.md`
- **Consumes:** Task 5
- Capture `tools/gshot` and `tools/two-view` frames for `reed_marsh` (Heron Reach) and `stream2` at `08:00`, `17:00`, `00:00` (both views + `ssr_enabled=false` comparison). Record honest look notes, wading check, fish-shadow readability, and frame timing.

### Task 7: All-Waters Check & Tuning (`crew/queue/water-rework/07-water-all-zones-check.json`)
- **Files:** `data/look.json`, `docs/art/look-notes/water-rework.md`
- **Consumes:** Task 6
- Check `circumference_pond`, `cascade_steps`, and `terraced_pool` (including `zone_gates.py` where applicable), apply minimal data-only tuning in `data/look.json` if needed, and verify the full test suite passes.

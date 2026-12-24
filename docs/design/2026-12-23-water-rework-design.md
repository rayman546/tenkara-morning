# Water Rework Design — Octopath-Style Rippled Reflections, Flow, Depth & Fish Shadows

**Date:** 2026-12-23  
**Status:** Draft design awaiting Topher's approval (before `writing-plans` / crew queue)  
**Target repo:** `/home/tomato/Games/vibes/tenkara-morning` (Godot 4.7.2 Forward+, Vulkan, AgX)  
**Research anchor:** Google Drive *Stylized HD-2D Water Shader Rework in Godot 4.7* (2026-12-22) + live repo audit (2026-12-23) + Octopath Traveler II reference shots (`tenkara-reference/octopath/{ot2_102.jpg, ot2_106.jpg, ot1_02.jpg}`).

---

## 1. Intent & Why

Right now, Tenkara Morning's water (`game/shaders/water.gdshader`) reads as flat, static, and un-watery: it is opaque, uses a constant up normal `vec3(0.0, 1.0, 0.0)`, has only a single `sun_direction` vector, and multiplies every `EMISSION` term by `daylight_mul`, which dims night water into a flat dark slab with no moon reflection.

Topher wants water that:
- **Looks genuinely watery and alive** (crests, troughs, flow, depth, shoreline foam) like the Octopath Traveler II references.
- **Shows Octopath-style rippled reflections** of sun, moon, **and** nearby world elements (angler sprite, plants, piers, lanterns, banks).
- **Reads differently on calm ponds vs. fast streams.**
- **Preserves fish shadow readability** in both the low walking view and the ~50° overhead fishing view (a requirement added after the 2026-12-22 Drive research doc).

---

## 2. Goals, Non-Goals & Anti-Goals

### Goals
1. **Surface relief & flow:** Layered scrolling wave normals produce real crest/trough light response rather than flat sparkles on a plane.
2. **Depth & shoreline grounding:** Shallow-to-deep color gradient revealing submerged beds/rocks near banks, plus animated broken foam collars hugging banks, boulders, and pier posts.
3. **Octopath-style rippled reflections:**
   - **Analytical sun & moon** (decoupled from `sun_path` and `daylight_mul` so the moon reflects cleanly even when off-screen and never snaps at `20:30–20:45`).
   - **Custom rippled SSR** for on-screen player, plants, piers, lanterns, and banks.
4. **Two distinct surface modes (`pond` vs. `stream`):** Driven from `data/look.json` and `SceneLook.water_material(color, kind)` (calm, steadier rippled reflections and gentle shore rings on ponds; directional stretched flow, livelier wave relief, foam streaks, and broken reflections on streams).
5. **Fish-shadow coexistence:** Dark fish shadows remain clearly readable from both the low walking view and the ~50° overhead fishing view.
6. **Zero bloom blowout at night:** Respect Godot 4.6+ pre-tonemap Glow under AgX (`glow_intensity: 2.0`, `glow_bloom: 0.14`, `glow_hdr_threshold: 1.0`).

### Non-Goals
- Full-mirror glass reflections (Topher chose soft, rippled Octopath-style reflections).
- Waterfall crest geometry, god rays, or plunge-pool `FogVolume` mist (covered separately by the 2026-12-23 atmosphere/falls dossier).
- Changing fish shadow spawning, scaring, or bite mechanics.
- Rewriting `area_base.gd` fishing/camera logic beyond passing view-mix and daylight/moon uniforms.

### Anti-Goals (failures even if technically working)
- Reflections or heavy foam drowning out fish shadows while fishing.
- Double-scene rendering tanks FPS on zones already over the 1M primitive budget (`1.14M–2.12M`).
- Reverse-Z artifacts (foreground warping, wading angler duplication, depth self-masking).
- Milky, blown-out white moon blobs under AgX pre-tonemap Glow.

---

## 3. Constraints (Verified Against Live Repo)

- **Engine:** Godot 4.7.2 Forward+ / Vulkan, AgX tonemapping, reverse-Z depth (`1.0` near, `0.0` far).
- **Angler sprite depth write:** `game/scripts/character_sprite.gd:48` already uses `alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD`, so the angler writes cleanly to depth.
- **Fish shadows placement:** `game/scripts/area_base.gd:4596` places fish shadow meshes at `wy + 0.01` above the water height, with `albedo_color.a = 0.7 * night`. Because water uses `depth_draw_never`, shadows stay rendered above the water plane without occlusion bugs.
- **Existing architecture to reuse:**
  - `SceneLook.water_material(color, kind)` already accepts `"pond"` vs `"stream"`.
  - `SceneLook.apply_daylight(hour)` already iterates `water_mats` every frame.
  - `data/daylight.json` contains `sun_path` keyframes that intentionally jump between `20.5` and `20.75` (`[10, 270] → [15, 110]`). Do **not** bind `moon_direction` to `sun_path`.
  - `test_sun_path` `test_08` (no shadow whip) must stay green.
- **Godot limitations:**
  - Built-in Godot 4.6 SSR skips transparent surfaces (cannot be used directly if water reads depth for shallow beds/foam).
  - `Camera3D` has no built-in oblique near-clipping plane (`godot-proposals #501`).
- **Primitive budget:** Proof zones currently draw `1.14M–2.12M` primitives at spawn. Water solution must add near-zero geometry and zero extra scene render passes.
- **Art/verification rule:** Both views (low walking + ~50° fishing) must be captured and reviewed via `tools/two-view` and `tools/gshot` on both calm and flowing water.
- **Crew build rule:** All game code, shader code, and Godot tests are written by the local Qwen4 crew (`tomato` + `msi`), directed by orchestrator job queues.

---

## 4. Approaches Considered

| Approach | Summary | Trade-offs | Decision |
|---|---|---|---|
| **A. Layered Hybrid Shader (Custom Rippled SSR + Analytical Sun/Moon + Reverse-Z Depth Foam/Flow)** | Single transparent spatial shader (`blend_mix, depth_draw_never`) with scrolling normal maps, depth gradient & foam, decoupled analytical moon/sun, and a lightweight ray-marched SSR pass reading `hint_screen_texture` + `hint_depth_texture`. | **Pros:** Zero extra scene render passes; handles multi-tier water elevations (Stairstep Falls, Cloudstep Pool) automatically; reflects real animated angler sprite, plants, piers, lanterns; keeps off-screen moon crisp; dials down smoothly in overhead fishing view. **Cons:** Off-screen geometry above viewport fades out at screen edges; SSR step count must be capped for GPU/Steam Deck. | **PICKED (Topher 2026-12-23)** |
| **B. Half/Quarter-Res Planar Mirror `SubViewport`** | Mirrored camera under water plane rendered to texture, distorted by wave normals, plus analytical sun/moon + depth foam. | **Pros:** Captures tall off-screen trees/cliffs cleanly. **Cons:** Renders entire 3D world twice (painful at `1.14M–2.12M` prims); no oblique clip plane (`#501`), so underwater bed bleeds unless every opaque shader adds custom clipping; multi-tier falls require multiple mirror cameras. | Rejected |
| **C. Built-in Godot 4.6 SSR on Opaque Water** | Keep water opaque to use engine SSR. | **Pros:** Zero custom ray-march code. **Cons:** Loses depth-based shallow bed visibility and breaks the transparent liquid feel needed for Tenkara Morning. | Rejected |

---

## 5. Detailed Design (Approach A)

### 5.1 Render Mode & Depth Safety
- Switch `game/shaders/water.gdshader` to `render_mode blend_mix, depth_draw_never, cull_back;`.
- Reverse-Z depth reconstruction using raw depth (NO `* 2.0 - 1.0` remap):
  ```glsl
  float raw_depth = texture(depth_tex, SCREEN_UV).r;
  vec4 view_pos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
  view_pos.xyz /= view_pos.w;
  float water_depth = max((-view_pos.z) - (-VERTEX.z), 0.0);
  ```
- Keep **all** sky, sun, moon, and SSR reflections inside `EMISSION` (preserving the existing `water-retune-2.md` rule so warm dusk light never turns reflections khaki/olive).

### 5.2 Dual-Preset Surface Behavior (`pond` vs. `stream`)
Driven via `data/look.json` defaults and per-kind parameters in `SceneLook.water_material(color, kind)`:
- **Calm Pond (`kind == "pond"`, e.g., Circumference Pond, Heron Reach):**
  - Low wave amplitude, isotropic dual-scrolling gentle ripples (`pond_normal_strength`), slower drift or twinkle-only breathing.
  - Clearer, steadier rippled SSR (`pond_ssr_strength` higher than stream) and rounder moon disc.
  - Gentle concentric/broken shoreline foam collar around banks and pier pilings.
  - Shallow-to-deep ramp tuned around `depth_range ≈ 1.2–1.8 m`.
- **Fast Stream (`kind == "stream"`, e.g., `stream2`, Stairstep Falls, Cloudstep Pool channels):**
  - Stronger directional downstream-stretched normals (`stream_normal_strength`, `flow_speed`), visible crest/trough light relief.
  - Broken streak foam and eddy collars tighter around rocks and banks.
  - Lower/more fragmented SSR (`stream_ssr_strength`) and broken moon shimmer column instead of a crisp disc.

### 5.3 Layered Wave Normals & Shallow Caustics
- Use a single small **seamless** tiling normal/noise texture (e.g., `256×256` or `512×512`, `seamless = true` — or two cheap baked seamless textures generated once by a Python/tool script, avoiding heavy nested 3×3 Voronoi loops per fragment).
- Blend two offset scrolling taps oriented along the flow direction (on streams) or slowly counter-drifting (on ponds).
- Add subtle shallow-water caustics masked by `1.0 - smoothstep(0.0, caustic_depth, water_depth)` and attenuated at night.

### 5.4 Shoreline & Object Foam
- Depth-based edge band (`foam_width ≈ 0.12–0.22 m` on ponds, slightly wider/broken on streams) modulated by scrolling noise so collars look organic and lacy like `ot2_106.jpg` and `ot1_02.jpg`, never a hard white outline.
- Alpha/opacity gently softens at `water_depth < 0.08 m` so water laps softly into banks instead of cutting a razor line.

### 5.5 Decoupled Sun & Moon Reflections
- Add a **`moon_glow` curve** and **fixed/gently drifting `moon_direction`** in `data/daylight.json` (0.0 daytime, ramping 18:30–19:30, full night 19:30–05:00, off 06:00). Never derive `moon_direction` from `sun_path`.
- `SceneLook.apply_daylight(hour)` pushes `daylight_mul`, `moon_glow`, `moon_direction`, and `sun_direction` into every registered `water_mats` material.
- Moon reflection renders:
  - **Disc** (stronger on ponds, broken on streams) + **horizontal shimmer column** broken by wave normals.
  - **AgX glow cap:** Core moon disc `EMISSION` kept around `0.75–1.15` (cool silver-blue `[0.72, 0.84, 1.0]`), with only sparse shimmer tips crossing `1.15–1.45` so pre-tonemap Glow (`glow_intensity: 2.0`) creates delicate glints, never a milky blob.

### 5.6 Custom Rippled SSR (Player, Plants, Piers, Lanterns, Banks)
- Ray-march in view space from the water fragment along `reflect(view_dir, view_normal)` using `hint_depth_texture` and `hint_screen_texture`:
  - Small fixed step budget (e.g., `16–24` coarse steps + optional `2–4` binary refine steps) with a **thickness tolerance** and **jitter** to keep cost low.
  - **Screen-edge fade:** Smooth fadeout near viewport borders (top/left/right) so clipped objects never hard-pop.
  - **Ripple perturbation:** Perturb the hit UV gently using the wave normal (`ssr_ripple_strength`) so reflections feel unmistakably Octopath-rippled.
  - **Soft darkening & Fresnel:** Blend SSR by Fresnel and a tunable `ssr_tint` / `ssr_strength` so reflections stay moody and painterly, never mirror-bright.
  - **Reverse-Z foreground safety:** Compare hit depths in view space (`-pos.z`) to avoid reverse-Z comparison flips or wading-sprite duplication bugs.
  - **Two-view fishing damping:** Add a uniform `fishing_view_mix` (0.0 in low walking view, 1.0 in ~50° overhead fishing view) driven by `area_base.gd`. Smoothly scale SSR strength down (e.g., `mix(1.0, 0.35, fishing_view_mix)`) and slightly tone down peak foam brightness as the camera swings overhead so dark fish shadows remain effortless to read.
  - **Quality toggle:** Expose `ssr_enabled` (default `true`) so low-end/Steam Deck players or A/B comparisons can disable ray-marching cleanly while keeping normals, depth, foam, and analytical sun/moon.

### 5.7 Files Expected to Change
- `data/daylight.json` — add `moon_glow` curve and `moon_direction` (independent of `sun_path`).
- `data/look.json` — add `water_*` tunables for pond/stream normals, depth, foam, caustics, moon, and SSR.
- `game/assets/textures/water/` — seamless tiling wave normal & caustic/foam noise tiles (generated by a small reproducible tool script).
- `game/shaders/water.gdshader` — core rework (Approach A).
- `game/scripts/world/scene_look.gd` — push `moon_glow`, `moon_direction`, `sun_direction`, and new pond/stream uniforms in `water_material()` / `apply_daylight()`.
- `game/scripts/area_base.gd` — push `fishing_view_mix` from the two-view camera blend (no changes to fishing rules).
- `tests/` — unit tests for `moon_glow` curve, `SceneLook.water_material` pond vs. stream uniforms, `daylight_mul` / `moon_glow` decoupling, `test_sun_path` compatibility, and shader compile check.

---

## 6. Phased Rollout & Verification

Prove on **one calm zone + one flowing zone** first before expanding tuning across all waters:
1. **Data + decoupling:** `moon_glow` + `moon_direction` in `data/daylight.json` and `SceneLook`, tested headless (`test_sun_path` stays green).
2. **Seamless tile + opaque wave normals + analytical sun/moon:** Immediate visual jump (kills flat look + fixes midnight moon) with zero transparency risk.
3. **Reverse-Z depth gradient + shoreline foam + shallow caustics:** Switch to `blend_mix, depth_draw_never`; capture `gshot` + `two-view` frames on **Heron Reach** (`reed_marsh`) and **`stream2`** checking wading angler & fish shadows.
4. **Custom rippled SSR + `fishing_view_mix` damping:** Add ray-marched SSR for player, plants, piers, lanterns, and banks; compare side-by-side `08:00`, `17:00`, `00:00` in both low walking view and ~50° fishing view.
5. **Tune & verify all waters:** Verify `circumference_pond`, `reed_marsh` (Heron Reach), `stream2`, `cascade_steps` (Stairstep Falls), and `terraced_pool` (Cloudstep Pool), including `zone_gates.py` metrics and frame timing.

### Verification Criteria
- Headless Godot test suite stays all-green (no `SCRIPT ERROR` / shader compile errors).
- Visual review sheets (`tools/gshot` + `tools/two-view`) show:
  - Distinct pond vs. stream motion and relief.
  - Visible moon disc (pond) / shimmer column (stream) at `00:00` with no blown-out milky halo.
  - Rippled reflections of angler, reeds/plants, pier, and lanterns in the low walking view.
  - Clearly readable dark fish shadows on Heron Reach at `08:00`, `17:00`, and `00:00` in the ~50° fishing view.
  - Clean wading interaction around the angler's legs (no doubled/warped foreground artifacts).

---

## 7. Left to the Builder (Crew Calls)
- Exact seamless noise/normal generation algorithm (Python script outputting PNGs with seamless wrapping).
- Exact SSR step count / binary refinement / jitter constants balancing reflection crispness and GPU time on RX 6700 XT + integrated GPUs.
- Exact `depth_range`, `foam_width`, `ssr_ripple_strength`, and `fishing_view_mix` damping numeric defaults (within the ranges above), to be tuned visually against captured `gshot` / `two-view` frames.
- Whether `water_materials` stores a tiny helper or per-uniform dict for clean hot-updates inside `SceneLook`.

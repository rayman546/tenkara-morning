# Octopath Proof Zone Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking. This repo's crew (Qwen4 workers, `crew run`) takes the tasks marked CREW; Claude does the tasks marked CLAUDE.

**Goal:** Build one new standalone zone, "Terraced Pool", that closes the five Octopath look gaps, and stop at a comparison sheet plus `look_stats` numbers.

**Architecture:** A headless-Blender kit builds one stepped terrace/island/bridge mesh (`.glb`), baked to a height grid with `tools/terrain-bake` so walking and water work unchanged. Ground and rock use new 64 px/m nearest tiles through the existing triplanar terrain tiles. Dressing and framing use the existing card/foreground systems, tuned through the area's `look` block.

**Tech Stack:** Blender 5.3 headless, Godot 4.7.2 GDScript, Python 3 + numpy tools, `tools/gshot`, `tools/look_stats.py`, `tools/look_compare.py`, `crew`.

**Spec:** `docs/superpowers/specs/2026-12-21-octopath-proof-zone-design.md`

## Global Constraints

- 64 px/m; ground tiles 64x64 px; nearest filter; lossless import. (Not 32.)
- Angler 1.8 m; camera per DESIGN.md; draw calls <= ~450.
- Existing areas (`stream2`, `circumference_pond`, `town`, house, market) and `main` are not changed by this plan. Work only on branch `look-proof/terraced-pool`.
- Never commit anything from `../tenkara-reference/`. Frames for Topher go to `tenkara-reference/review/`.
- Every run uses a private `XDG_DATA_HOME` (gshot forces one). Never touch the real save.
- Do not touch `ph_radio_*`, `crew/queue/ph-radios/`, `data/areas/player_house.json`.
- Crew jobs: tests first; red-test jobs use `test -f <file>` + `review: false`; frames saved under `./shots/<job>/` in the worktree.
- Sun: `look.sun_rotation_deg` only (no new key). Starting value `[-30, 28, 0]`.
- 08:00 clear frame is calibrated to the Octopath `look_stats` band; 17:00 stays a warmer, moodier frame and is NOT forced to 08:00's brightness targets.

## Review Focus

- Zone loads in a fresh scene via `gshot` with no other area loaded (no hidden dependency on stream2 data).
- Walkable tops stay reachable: stairs and bridge connect bank, island and far terrace (walk test).
- Every walkable top is dressed: no bare cell larger than 2x2 m (dressing density test).
- Dressing never blocks the walk path or sits on water.
- Changing `sun_rotation_deg` for the zone changes no other area's look (existing look tests stay green).

## File Structure

- `tools/terraced_pool/build_zone.py` (+ `tools/terraced-pool` wrapper): Blender kit -> GLB.
- `tools/terraced_pool/make_tiles.py`: seeded 64x64 tile generator.
- `tools/terraced_pool/place_dressing.py`: seeded dressing placement -> area JSON block.
- `tools/texel-check`, `tools/texel_check.py`: reusable texel-density CLI.
- `tools/tests/test_texel_check.py`, `test_make_tiles.py`, `test_place_dressing.py`.
- `game/assets/models/terraced_pool_terrain.glb` (+ `.kit.json`), `data/areas/terraced_pool.json`, `data/areas/terraced_pool_height.json`, `game/scenes/terraced_pool.tscn`.
- `tests/test_terraced_pool.gd`: load, walk, dressing, bounds.
- `tests/scenarios/terraced_pool_0800.json`, `_1700.json`, `_night.json`.

### Task 1: Diagnostic render (CLAUDE) — DONE 2026-12-21

- [x] Render stream2 at 08:00 clear: A as-is, B bright cliff albedo, C new sun only. Result: B lights the wall and shows relief; C stays dark. **Cause = cliff albedo/material, not sun angle.** The zone therefore sets cliff colours explicitly and uses the new tiles; sun `[-30,28,0]` is for shadow shape and 17:00, not for the cliff fix.

### Task 2: `tools/texel-check` (CREW, tests first)

**Files:** Create `tools/texel_check.py`, `tools/texel-check`; Test `tools/tests/test_texel_check.py`.

**Interfaces:** Produces `texel_density(glb_path: str) -> list[dict]` (per primitive: `{"name", "texels_per_m": float, "world_area_m2": float}`) and CLI `tools/texel-check <glb> [--ppm 64] [--tol 0.35]` exiting 1 when any primitive with area > 0.5 m2 is outside `ppm*(1±tol)`.

- [ ] Step 1: write `test_density_on_synthetic_quad`: a 2 m x 2 m quad with a 128x128 texture over UV 0..1 gives 64 texels/m (assert within 1%), and a 256x256 one gives 128; `test_cli_exit_codes`: 64 -> 0, 128 with `--ppm 64` -> 1.
- [ ] Step 2: run `python3 -m unittest tools.tests.test_texel_check`; expect FAIL (module missing).
- [ ] Step 3: implement with numpy over glTF accessors (reuse `tools/part_prep` glb reader); density = texture_width / (world edge length / uv edge length), area-weighted per primitive.
- [ ] Step 4: tests pass; commit `feat: texel-check CLI`.

### Task 3: Tile generator (CREW, tests first)

**Files:** Create `tools/terraced_pool/make_tiles.py`; Test `tools/tests/test_make_tiles.py`.

**Interfaces:** Produces `make_tile(kind: str, seed: int) -> PIL.Image` for kind in `stone_course, cobble_path, grass_top, shore_dirt, moss_stone`; each 64x64 RGBA, <= 16 colours, tileable.

- [ ] Step 1: tests: size 64x64; `len(colors) <= 16`; wrap-around edge difference < the mean interior neighbour difference x 1.5 (tileable); same seed twice is byte-identical; `stone_course` has luminance std >= 0.12 (high contrast mortar lines).
- [ ] Step 2: run, expect FAIL.
- [ ] Step 3: implement seeded generators (stone: offset brick courses with mortar line, per-block tone jitter, top-left highlight pixels; grass: 3-tone speckle with tufts; cobble: Voronoi cells with dark joints).
- [ ] Step 4: tests pass. Step 5: write PNGs to `game/assets/tiles/` and install with `tools/tile-install`; commit.

### Task 4: Blender zone kit (CLAUDE)

**Files:** Create `tools/terraced_pool/build_zone.py`, `tools/terraced-pool`; Output `game/assets/models/terraced_pool_terrain.glb`, `.kit.json`.

**Interfaces:** Produces the zone mesh: bounds x -16..16, z -14..10, water level 0.0, terraces at y 0.55 (bank), 1.10 (mid), 1.65 (far), island centred (0, 0.3, -4), plank footbridge from bank to island (reuse `p_footbridge_walk.glb` if it fits), stone stairs far side; materials named `grass`, `rock`, `shore`, `bed` (tile names the area JSON maps).

- [ ] Step 1: write the script generating blocks with 0.1-0.2 m course relief, overhang offsets, jagged lip edge vertices (seeded), one water bend; apply transforms; export GLB explicitly.
- [ ] Step 2: run `tools/terraced-pool`, then `tools/model-shot` each module in game lighting (frames to `shots/`), open and check for visible relief and no z-fighting.
- [ ] Step 3: `tools/texel-check` on the GLB must pass at 64 ppm.
- [ ] Step 4: commit.

### Task 5: Area wiring + bake (CREW, tests first)

**Files:** Create `data/areas/terraced_pool.json`, `game/scenes/terraced_pool.tscn`, `data/areas/terraced_pool_height.json`; Test `tests/test_terraced_pool.gd`.

- [ ] Step 1: write the test: scene instantiates; `AreaGeo.has_terrain()`; the spawn height equals the bank height +-0.05; a path of waypoints bank -> bridge -> island -> bridge end -> stairs -> far terrace is walkable at every 0.25 m step (reuse the walk-test helper in `tests/test_stream2_return_walk.gd`); water rect depth > 0.3 m under the bridge.
- [ ] Step 2: run `test -f tests/test_terraced_pool.gd` red check, then implement the JSON (copy `circumference_pond.json` structure; `look.sun_rotation_deg [-30,28,0]`; cliff_base_color `[0.5,0.48,0.44]`, `cliff_light_tone 1.35`, `cliff_albedo_scale 1.5` as the proven starting point; no signposts; one `trail_lantern.glb` prop with a `lantern_` light id) and bake with `tools/terrain-bake` + `tools/terrain-check`.
- [ ] Step 3: `tools/run-tests` for the new test passes; commit.

### Task 6: Dressing (CREW, tests first)

**Files:** Create `tools/terraced_pool/place_dressing.py`; Test `tools/tests/test_place_dressing.py`; Modify `data/areas/terraced_pool.json` (props/foliage block).

**Interfaces:** Produces `place(height_json: dict, seed: int) -> list[dict]` of cards `{model, pos, rot_y, scale}`.

- [ ] Step 1: tests: no card in water or on a walk waypoint; every 2x2 m walkable cell has >= 3 cards (no bare cells); lip-fringe cards sit within 0.3 m of a lip edge; same seed is deterministic.
- [ ] Step 2-4: implement, write block into the area JSON, run tests; commit.

### Task 7: Composition and atmosphere (CREW tuning, then CLAUDE judges)

**Files:** Modify `data/areas/terraced_pool.json` `look` + `foreground`.

- [ ] Step 1: add the foreground foliage strip (fern/bush cards, both lower corners), mist and light-shaft look keys, vignette; extend `tests/test_terraced_pool.gd` with a foreground-present assertion.
- [ ] Step 2: render 08:00 clear with gshot; run `tools/look_stats.py` on it and on the Octopath references; tune `look` until the 08:00 frame is inside the reference band (bright%, std, detail, p90). 17:00 is checked only for "not clipped, not flat" (`--min-std`, `--max-bright`).
- [ ] Step 3: commit.

### Task 8: Frames, stats and sheet (CLAUDE)

- [ ] Step 1: `tools/gshot tests/scenarios/terraced_pool_0800.json` (and 1700, night) with private data dir; open every frame and describe what is seen.
- [ ] Step 2: `python3 tools/look_stats.py` on new 08:00, `stream2_clear_0800.png`, and the Octopath target; `python3 tools/look_compare.py --stats out.png new_0800.png stream2_clear_0800.png artstyle_ot2_1971650_sunlit_steps.jpg`.
- [ ] Step 3: copy frames, sheet and numbers to `tenkara-reference/review/2026-12-22-terraced-pool/`; write the result into `MASTER.md`; **stop for Topher's judgement before anything touches the real areas.**

### Task 9: Overnight extension, only if the proof passes (CLAUDE + CREW)

**Pass bar (objective):** 08:00 frame inside the Octopath `look_stats` band; `texel-check` passes; the new zone's tests and the full suite are green; and my own side-by-side read says the gaps are visibly closed. If any fails, stop here and report.

- [ ] On separate branches off `origin/main` (never `main`): `look-proof/apply-stream2`, then `look-proof/apply-pond`, then `look-proof/apply-town`. Per branch: re-sculpt terrain with the same kit approach, re-bake (`terrain-bake`, `terrain-check`), keep all existing walk/return tests green, add dressing and foreground, and render clear 08:00 / 17:00 frames for review. Keep each area's own spawn, water rects and signposts working.
- [ ] Never merge; put frames in `tenkara-reference/review/` and leave a morning summary in `MASTER.md` and the chat.

## Self-review

- Spec coverage: form (T4), sun/contrast (T1, T5, T7), texel (T2, T3, T4), lip and dressing (T3, T6), composition (T7), deliverable (T8). The 17:00 note and `texel-check` request are in Global Constraints and T2. Overnight extension is T9.
- Types: `texel_density`, `make_tile`, `place` named once and used consistently.
- Proportion: kept to signatures, test assertions and the spec's exact values.

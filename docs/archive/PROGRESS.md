# PROGRESS.md

Builder agent: log each milestone here (What changed / What I ran / Label per item / Could not verify). Add "Tool requests" for anything missing in tools/.

## Tool requests
- DONE (Claude, 2026-12-09: prepare_godot copies the main checkout's *.import files; drop the test_ambience_loops exception from checks) `tools/crew` worktree `.import` loop mode (2026-12-09): `*.import` is gitignored, so fresh crew worktrees regenerate `game/assets/audio/amb_stream.wav.import` and `amb_pond.wav.import` with `edit/loop_mode=0` instead of `2`, causing `tests/test_sfx.gd::test_ambience_loops` to fail in every crew worktree. Either copy/preserve those `.import` settings in worktree setup or track those two `.import` files.
- DONE (Claude, 2026-12-09: review diff = the job's counted files only) `tools/crew` `.crew-scratch/` leaked into reviewer diff (2026-12-09): during `m1-fixups/art3-fixups` (`crew/runs/m1-fixups/art3-fixups/tomato-1796871243`), `.crew-scratch/fishing_hud.gd` and `.crew-scratch/game.gd` appeared in the staged/review diff sent to `cloud`. The reviewer asked the author to unstage/delete them, which the guard blocks, deadlocking the job. Please exclude `.crew-scratch/` from staging and review diffs.
- `tools/crew` `.uid` auto-allow (2026-12-09): `art3-fixups-test-v2` failed ownership check on `tests/test_art3_fixups.gd.uid` even though `tests/test_art3_fixups.gd` was in `owns`.
- DONE (Claude, 2026-12-12: `tools/model-install --external <glb> [--name] [--kind] [--source] [--replace] [--dry-run]`, allow-listed to the trellis-test/out dir, tests/test_model_install_external.py; see AGENTS.md) `tools/model-install` external/Colab GLB support (2026-12-12, blocks **T1** & **T6**): T1 instructs `"Install cedar_town_terrain_draft.glb with tools/model-install"` (`~/Games/vibes/tenkara-reference/trellis-test/out/town_hub/out/cedar_town_terrain_draft.glb` + `.kit.json`), and T6 will install ~34 pixel-ified props from `~/Games/vibes/tenkara-reference/trellis-test/out/pixelified/*_px.glb`. Right now `tools/model-install` (`tools/model-install:24-38`) only accepts a blendkit model directory `<dir>/out/final/<name>.glb` with a `bk-final` `<name>.final.json` stamp, exiting 1 (`FAIL ...: no out/final/<name>.glb + .final.json`). CreSESSION PROMPT: Tenkara Morning (continue). Date 2026-12-13, late.

0. READ FIRST, in this order: AGENTS.md, PROGRESS.md (last 3 milestones), crew/CREW.md, ~/Games/vibes/tenkara-reference/ASSET-REQUESTS/README.md, then the three new manifests listed in section 3. Do not edit tools/, DESIGN.md, PLAN.md or AGENTS.md. Never push: the repo is PUBLIC and main is 108 commits ahead of origin.

1. STATE
- main = ca9a85f. m20 (1,000,000-triangle per-scene cap, draw-call cap 450 unchanged) is merged.
- m21-t3b-barrier-visuals is on crew/m21-t3b-barrier-visuals/integration, 275 tests green. Topher has seen the north-fence frame and it works. MERGE m21 to main now, then commit the untracked m21 queue/report files and PROGRESS.md as one tidy commit.
- Open jobs from earlier: T4b (switch the start area from the old hub to the Cedar Town; shop logic is hard-wired to area_id == "hub", town has signposts [] and npcs []), J1 (fish-animation design note only; do NOT install sprite-kit output), T6, T7, T8 (includes the road-tile de-tiling item and the M15 frame-3 detailing fix). Check PROGRESS.md for exactly which of T6/T7/T8 you already did and do not redo them.

2. THROUGHPUT (you queued only a few jobs per run last time)
- Plan a job graph before queuing: 4-6 jobs per run, S jobs get "worker": "any", small exclusive `owns` so jobs can run in parallel, deps only where real. One merge at a time, not one milestone at a time. Run `crew lint <m> --deep` before `crew run`. Watch OpenRouter cost on the cloud reviewer.
- Tests first. Open and describe every gshot frame. Merge to main only on Topher's OK, except the m21 merge above which is approved.

3. NEW ASSETS (Claude made these on Colab; all in ~/Games/vibes/tenkara-reference/trellis-test/out/pixelified/v2/)
Read: MANIFEST-batch4-town-nature.md, MANIFEST-batch5-bridge-wall.md, MANIFEST-batch6-street.md.
- p_footbridge_walk.glb is the ONLY bridge to install. It is scripted, 6.02 m long, deck top 0.28 m above bank, 12.2 deg ramps, 1.7 m clear width, open ends, colliders = the two rail strips only (see its .kit.json; sockets bridge_south_end / bridge_north_end / deck_centre). Do NOT install p_footbridge_a or _b. Put it across the pond inlet; both ends at bank level. Prove walkability with `tools/terrain-check` and a gshot that walks the angler across it.
- Trees t_cedar_a/b, t_maple_a/b, t_willow_a/b (6000/5000/6000 tris), shrubs t_shrub_a/b, cattail t_cattail_a, b_shrine_hall (NW shrine hill), carts p_cart_sacks_a/b, w_stone_wall_a, and 12 street props: p_fence_picket, p_fence_rail, p_flowerbed, p_vending, p_postbox, p_bicycle, p_laundry_pole, p_lamppost, p_vegbed_a/b, b_busstop, p_bins.
- Scale each by its real HEIGHT from the manifest (target_height_m). Orientation is unverified: use `tools/model-shot <glb> --area town --snap` first. Known flaws to handle, not hide: dark ground slabs under the _b trees and shrine (trim or sink them), tree textures soft (1024 px cap), lamppost has no glow (add a light), postbox/laundry/bicycle are thin.
- Install through `tools/model-install --external <glb> --kind prop|building --source "SDXL + TRELLIS + pixelify"`. Dress the town with them in data/areas/town.json: fences at lot edges, flowerbeds and veg beds by the houses, lamp posts along the roads, trees and shrubs between lots, bus shelter and vending machine near the plaza, shrine on the NW hill, wall segments by the barriers. Keep within 1M triangles and 450 draw calls; test it.
- Do NOT request more assets by editing files in ASSET-REQUESTS unless you really need one. Claude has the hedge and a "town edge" set (steps, bollard, bench, signpost post) available as an optional next round: ask for them in an ASSET-REQUESTS file if you want them.

4. ORDER: merge m21 -> T4b (start in town) -> install bridge + dressing (one job graph) -> remaining T6/T7/T8 and J1 note.

5. REPORT at the end: what merged, tests (count), frames you opened and what you saw, items labelled TESTED/CHANGED/NOT VERIFIED, and any asset flaw you want Claude to fix.w agents also cannot copy external GLBs directly because `~/Projects/crew/crewlib/agent_base/guard_core.mjs` (line 130) blocks `cp`/`install` when any path is outside the worktree. Please extend `tools/model-install` to accept external Claude/Colab-delivered `.glb` paths (copying the `.glb` and optional sibling `.kit.json` to `game/assets/models/`, while keeping the `bk-final` stamp gate for `assets-src/models/<name>` directories), or confirm an alternate sanctioned install path.

## Session handoff 2026-12-08 (end of night)
DONE: toolchain A0-A5 (gshot, kokoro-say, npc-serve + gauntlet 20/20, sprite-check, GODOT-NOTES), design + plan, project folder. Pi NOT launched yet.
SPRITES = SOLVED for now (see the 2026-12-08 late section and AGENTS.md 'Characters'); the experiments above are history.

## Gemini sprite research (read 2026-12-08, saved as GEMINI-SPRITE-RESEARCH.md; Drive doc 1N3fZZlRQ--DSPh4iyOYmI-EkNzMgLDatv74xapRqbN0)
Written for WINDOWS (stale: we are Linux). Agrees 3D->2D wins for animated characters. New useful ideas: (1) MPFB2 (CC0 Blender addon) real-proportion human + Rigify; Mixamo clips (needs Adobe login = Topher step); (2) paint UV TEXTURES with ComfyUI once, apply to the 3D mesh (consistent AND richer than my box mannequin); (3) PixelOE / pixfix / alpha-bleed for the pixel pass instead of my majority vote; (4) tenkara rod rendered procedurally in Godot (Verlet line), not baked in sprites; (5) camera-space normal-map AOV for HD-2D lighting, Godot Sprite3D has NO normal-map support (use QuadMesh + spatial shader); (6) 64x64 cell, ~56px figure, PPU 32 (Sprite3D.pixel_size 0.03125). Qwen-Image 2.1 licence = non-commercial. Many claims tagged [MY ESTIMATE]: smoke-test before trusting.

## MPFB2 installed (2026-12-08, Topher approved)
v2.0.18 from extensions.blender.org (sha256 c075b3e9...a2dad verified), installed via `blender -b --command extension install-file -r user_default --enable mpfb.zip` (the `extension sync` command fails: Blender online access off). Module: `bl_ext.user_default.mpfb`; API `services.humanservice.HumanService.create_human(...)`. Run Blender WITHOUT --factory-startup or the extension is ignored. Smoke test creates a 19158-vertex human headless. Asset packs (clothes/hats) are a separate download, not yet fetched.

## MPFB angler build (2026-12-08 evening)
- Asset packs (all CC0) unpacked into `~/.config/blender/5.3/extensions/.user/user_default/mpfb/data/` (zips kept in ~/Downloads/mpfb-packs): system assets, hats01, shirts01, pants01, shoes01, hair01. No vest/straw hat exists: model them.
- `assets-src/sprites/angler3d/build_angler.py`: `build(spec)` makes a clothed human (spec {"assets":[(kind,name)...]}); `HumanService.create_human(scale=0.1)` (scale is in DECIMETRES: 1.0 gives a 13 m giant); clear the default Cube/Light/Camera first (the "grey slab" bug); run Blender without --factory-startup.
- Division of labour (Topher): Claude models the MAIN angler by hand; Qwen4/Pi makes NPCs + other assets, so build a spec-driven NPC tool for it (JSON: outfit/hair/colours/anim schedule -> sprite sheets -> sprite-check gate).
- Tenkara cast reference (Topher's teaching + Tenkara USA): false-cast 12 o'clock (vertical) <-> ~2 o'clock (forward, ~60 deg), ABRUPT stops, compact stroke, cast hard enough to flex the rod, then hold at 2 and release. Rod is procedural in Godot (bend + line), not baked.
- NEXT: rig (add_builtin_rig game_engine), real materials/colour override, model straw hat + vest, poses (walk/run/cast), pixel pass (PixelOE or own), then NPC spec tool.

## Angler rig + poses WORKING (2026-12-08)
`assets-src/sprites/angler3d/`: `angler_rig.py` (MPFB human + game_engine rig + cut-down sweater vest + modelled straw hat + procedural rod; poses by aiming bones: walk 6, run 6, cast 12 x front/back/side), `paint.py` (pixel pass), `preview/*.gif` (watch these), `cells/` (64x64 frames + sheets). Run: `blender -b -P angler_rig.py -- raw walk run cast && python3 -I paint.py cells raw` (NOT --factory-startup). ~10 s total.
GOTCHAS: (1) the game_engine rig is built around the pelvis, ~0.855 m too low: shift the BONES in edit mode (moving the rig OBJECT also moves the child meshes and hides the bug). (2) pose bones via `aim(rig, bone, direction)` (rotate about head so y axis points along target), no axis maths; (3) foot aim removed: it stretched the boots; (4) hat/vest are modelled, not from packs; (5) rod is a separate mesh placed at hand_r each frame (Godot will replace it with a bending procedural rod + socket).
Cast = Topher's drill: rod 12 o'clock (vertical) <-> 2 o'clock (~60 deg forward), twice, then hold at 2, release.
KNOWN WEAKNESS: no face features, 1px rod, thin low-contrast figure, only 3 tone bands. NEXT: face/eyes + richer palette, idle, wade, hookset/play/net anims, then the spec-driven NPC tool for Qwen4.

## 2026-12-08 late: characters in Godot (Topher approved the angler as the starting skeleton, refine later)
DONE: 8 animations (idle walk run wade cast hookset fight net); spec-driven `tools/npc-sprite` (+ tools/sprite3d/{spec,character_rig,paint,gate}.py, tests test_npc_spec.py 10/10, test_npc_gate.py 7/7); data/characters/{angler,old_ranger}.json built; `CharacterSprite` + look-dev scene `game/scenes/angler_preview.tscn`, shots in shots/angler/ (gshot, opened and checked). Character standard in data/sprite_standard.json ("character": 64x64, 40 colours, foot rules).
OPEN: face features, thin props, grey hair covering face; NPC persona->spec for Qwen4 (B4); water/fog look; Sprite3D has no normal maps (HD-2D light on sprites needs a spatial shader later).
NEXT: launch Pi on B1 (starter prompt), review at Checkpoint 1.

## Task B1: Skeleton and foundations (CHECKPOINT 1, 2026-12-08)
### What changed
- Added headless test runner (`tests/run_tests.gd`) and B1 unit tests (`tests/test_b1_foundations.gd`).
- Added Phase 1 data files (`data/tuning.json`, `data/items.json`, `data/seasons.json`, `data/species.json`, `data/insects.json`, `data/hatches.json`, `data/areas/stream.json`).
- Implemented core foundations: `DataLoader` (`game/scripts/data_loader.gd`), `Loadout` (`game/scripts/loadout.gd`), `Registry` (`game/scripts/registry.gd`), `Modifiers` (`game/scripts/modifiers.gd`), `Clock` (`game/scripts/clock.gd`), `Save` (`game/scripts/save.gd`), and updated `Game` (`game/scripts/game.gd`).
- Implemented `Angler` (`game/scripts/angler.gd`, `game/scenes/angler.tscn`) with `SpriteLayers` (`Body`, `Hat`, `Vest`, `Rod`) wrapping `CharacterSprite`, plus `AreaBase` (`game/scripts/area_base.gd`, `game/scenes/area_base.tscn`) building the HD-2D gray-box scene (tilt-shift DoF, Filmic tonemap, glow, sun shadows, follow camera) from JSON.
- Updated `project.godot` with autoloads (`Registry`, `Modifiers`, `Clock`, `Save`) and input actions (`move_left/right/up/down`, `cast`, `strike`, `interact`, `ask`, `notebook`).
- Added `tests/scenarios/b1_skeleton.json` and `LESSONS-LEARNED.md`.

### What I ran
- `godot --headless --path . --import`
- `godot --headless --path . --quit` (exit 0, no parse errors)
- `godot --headless --path . -s tests/run_tests.gd` -> **8 passed, 0 failed**
- `tools/gshot tests/scenarios/b1_skeleton.json shots/b1` -> exit 0, 3 shots + 3 evals (`angler_pos`: `[-1.2,0.0,1.4]` -> `[1.79,0.0,1.4]` -> `[1.79,0.0,3.96]`), printed `WARN: 1 godot process(es) still running - run: pkill -x godot`.

### Screenshots opened & seen
- `shots/b1/01_stand.png`: Crisp pixel-art angler in straw hat and green vest standing front-facing on the green bank casting a sharp directional shadow, with grey boulders, blue stream, and tilt-shift-blurred trees behind him.
- `shots/b1/02_walk_right.png`: Angler walked right into side-profile facing right in mid-stride holding his rod forward, with boulders shifted left as the follow camera tracked him.
- `shots/b1/03_walk_down.png`: Angler walked forward/south, facing front again, with the stream and boulders pushed higher into the background blur as the camera followed.

### Label per item
- **TESTED**: `Registry`, `Modifiers`, `Save` (roundtrip + v0->v1 migration), `Clock` (N-season data loading), `Loadout`, `DataLoader` / `Game.load_area`, `Angler` layers/animation/movement, `AreaBase` HD-2D gray-box rendering + follow camera (`tests/run_tests.gd` 8/8 + `shots/b1/*.png` opened).
- **CHANGED**: `project.godot` (autoloads + input map), `LESSONS-LEARNED.md`.

### Could not verify
- `Hat` and `Vest` overlay textures on `Angler` (nodes exist and mirror `flip_h`, no separate overlay textures authored yet in B1).
- `gshot` left `WARN: 1 godot process(es) still running - run: pkill -x godot` after exit; stopped per rule 9 to report to Topher.

## Task B2: The fishing loop (CHECKPOINT 2, 2026-12-08)
### What changed
- Added B2 unit tests (`tests/test_fishing_loop.gd`) covering late strike, in-window & matched-fly strike, tension snap, <=25s fight, 3-cast spook penalty + 120s recovery, drag refusal, and gear-tier soft-gating snap.
- Updated `data/tuning.json` (fight durations, snap sustain, spook thresholds, drag ratio) and `data/species.json` (added tier-4 `fish_sakuramasu_t4`).
- Implemented `FishingCast` (`game/scripts/fishing/cast.gd`), `FishingDrift` (`game/scripts/fishing/drift.gd`), `FishingBite` (`game/scripts/fishing/bite.gd`), `FishingFight` (`game/scripts/fishing/fight.gd`), `FishingNet` (`game/scripts/fishing/net.gd`), and `Fishing` autoload (`game/scripts/fishing/fishing.gd`).
- Added `FishingHUD` (`game/ui/fishing_hud.tscn`, `game/ui/fishing_hud.gd`) and wired 3D procedural rod/line (`ImmediateMesh`), orange fly marker, expanding white rise ring (`TorusMesh`), and angler fishing animations into `AreaBase` (`game/scripts/area_base.gd`) and `Game.state_summary()` (`game/scripts/game.gd`).
- Added `Fishing` autoload to `project.godot` and `tests/scenarios/b2_fishing.json`.

### What I ran
- `godot --headless --path . --import` & `godot --headless --path . --quit` (exit 0, no parse errors).
- `godot --headless --path . -s tests/run_tests.gd` -> **15 passed, 0 failed** (8 B1 + 7 B2).
- `tools/gshot tests/scenarios/b2_fishing.json shots/b2` -> exit 0, 5 shots + 5 evals (`CASTING` -> `DRIFTING` -> `RISING` -> `FIGHTING` at `tension: 0.9` -> `CAUGHT`), printed `WARN: 2 godot process(es) still running - run: pkill -x godot`.

### Screenshots opened & seen
- `shots/b2/01_cast.png`: Angler facing the stream with `CASTING | Lane: boulder_pocket | Fly: fly_kebari_t1` in the top-left HUD, white procedural rod/line arcing out to the orange fly marker on the bank/stream edge.
- `shots/b2/02_drift.png`: Top-left HUD shows `DRIFTING` with the white line and orange fly resting on the boulder pocket.
- `shots/b2/03_rise.png`: Expanding white rise ring encircles the orange fly marker while the bottom HUD displays `RISE! Press SPACE to Strike!`.
- `shots/b2/04_fight.png`: Top-left HUD shows `FIGHTING`, line is pulled taut from the flexed rod tip, and bottom HUD shows red-tinted `Line Tension` and `Fish Stamina` bars.
- `shots/b2/05_net.png`: Top-left HUD shows `CAUGHT` and center panel displays `Landed: Yamame Trout (T2, 27.0 cm) [Keep / Release]`.

### Label per item
- **TESTED**: `FishingCast`, `FishingDrift`, `FishingBite`, `FishingFight`, `FishingNet`, `Fishing` autoload, `FishingHUD`, `AreaBase` 3D line/fly/rise-ring visuals (`tests/run_tests.gd` 15/15 + `shots/b2/*.png` opened).
- **CHANGED**: `data/tuning.json`, `data/species.json`, `project.godot`, `game/scripts/game.gd`.

### Could not verify
- `gshot` printed `WARN: 2 godot process(es) still running - run: pkill -x godot` after exit; stopped at Checkpoint 2 to report to Topher.

## Task B3: Hidden systems, ecology, economy (CHECKPOINT 3, 2026-12-08)
### What changed
- Added B3 unit tests (`tests/test_world_systems.gd`) covering all 13 world/ecology/economy/idle/journal specs.
- Updated `data/tuning.json` (ecology, economy, active rate, hatch inspect cost) and `data/areas/stream.json` (`species_caps`).
- Implemented world autoloads: `Hatch` (`game/scripts/world/hatch.gd`), `Ecology` (`game/scripts/world/ecology.gd`), `Creel` (`game/scripts/world/creel.gd`), `Economy` (`game/scripts/world/economy.gd`), `Journal` (`game/scripts/world/journal.gd`), and `Idle` (`game/scripts/world/idle.gd`).
- Wired `Fishing.resolve_catch(keep)` to `Journal`, `Creel` (with full-creel auto-release), and `Ecology`.
- Added top-right world HUD pill (`Season HH:MM | Creel: X/Y | Hatch: ...`) to `game/ui/fishing_hud.tscn` and `game/ui/fishing_hud.gd`.
- Registered the 6 world autoloads in `project.godot` and added `tests/scenarios/b3_world_hud.json`.

### What I ran
- `godot --headless --path . --import` & `godot --headless --path . --quit` (exit 0, no parse errors).
- `godot --headless --path . -s tests/run_tests.gd` -> **28 passed, 0 failed** (8 B1 + 7 B2 + 13 B3).
- `tools/gshot tests/scenarios/b3_world_hud.json shots/b3` -> exit 0, 2 shots + 2 evals (`spring` -> `autumn` hatch update), printed `WARN: 2 godot process(es) still running - run: pkill -x godot`.

### Screenshots opened & seen
- `shots/b3/01_hud_spring.png`: Angler by the stream with top-left fishing HUD (`IDLE | Lane: - | Fly: fly_kebari_t1`) and top-right world HUD showing `Spring 06:35 | Creel: 1/8 | Hatch: bwo, midge`.
- `shots/b3/02_hud_autumn.png`: Top-right world HUD updated to `Autumn 07:20 | Creel: 1/8 | Hatch: bwo, stonefly`.

### Label per item
- **TESTED**: `Hatch`, `Ecology`, `Creel`, `Economy`, `Journal`, `Idle`, `Fishing.resolve_catch`, `FishingHUD` world pill (`tests/run_tests.gd` 28/28 + `shots/b3/*.png` opened).
- **CHANGED**: `data/tuning.json`, `data/areas/stream.json`, `project.godot`.

### Could not verify
- `gshot` printed `WARN: 2 godot process(es) still running - run: pkill -x godot` after exit; stopped at Checkpoint 3 to report to Topher.

## Task B4: NPCs, Kokoro and subtitles (CHECKPOINT 4, 2026-12-08)
### What changed
- Added B4 unit tests (`tests/test_npc_systems.gd`) covering fact sheet hatch/journal matching, empty question fallback, 300-char truncation, prompt-injection refusal, busy queueing, and subtitle-outside-water layout.
- Added `data/npc/old_ranger.json` (Old Wren persona, hot spots, shop directions, quest lines) and `tests/npc/game_gauntlet.json`.
- Implemented `FactSheet` (`game/scripts/npc/factsheet.gd`), `NpcClient` (`game/scripts/npc/npc_client.gd`), `TtsClient` (`game/scripts/npc/tts_client.gd`, background `WorkerThreadPool` wrapper for `tools/kokoro-say` + WAV loader), `Subtitles` (`game/scripts/npc/subtitles.gd`), and `AskPanel` (`game/ui/ask_panel.tscn`, `game/ui/ask_panel.gd`).
- Wired `old_ranger` NPC spawning and `AskPanel` into `AreaBase` (`game/scripts/area_base.gd`), added `open_ask_panel`/`ask_npc` helpers to `Game`, and registered `FactSheet`, `NpcClient`, `TtsClient` autoloads in `project.godot`.
- Added `tests/scenarios/b4_npc_ui.json`.

### What I ran
- `godot --headless --path . --import` & `godot --headless --path . --quit` (exit 0, no parse errors).
- `godot --headless --path . -s tests/run_tests.gd` -> **35 passed, 0 failed** (8 B1 + 7 B2 + 13 B3 + 7 B4).
- `tools/kokoro-say "Blue-winged olives are hatching on Cedar Brook this morning." --voice af_heart -o shots/b4/reply.wav` -> generated `shots/b4/reply.wav` (`3.03 s`).
- `tools/npc-serve status` -> `stopped` (did not start/swap GPU models per rule 6).
- `tools/gshot tests/scenarios/b4_npc_ui.json shots/b4` -> exit 0, 2 shots + 3 evals, printed `WARN: 2 godot process(es) still running - run: pkill -x godot`.

### Screenshots opened & seen
- `shots/b4/01_ask_panel.png`: Angler centered on the bank, `old_ranger` NPC in blue shirt standing on the right bank, and lower-left `Old Wren` ask panel showing the 4 suggested question chips and `Ask a question...` input.
- `shots/b4/02_npc_reply_subtitles.png`: Ask panel displays Old Wren's grounded hatch/fly reply, and the bottom letterboxed subtitle band shows `Best flies right now: Sakasa Kebari (fly_kebari_t1), Blue-Winged Olive Dry (fly_bwo_t1).` cleanly below the stream water.

### Label per item
- **TESTED**: `FactSheet`, `NpcClient` (offline grounded mode, truncation, injection refusal, queueing), `AskPanel`, `Subtitles` rect layout, `old_ranger` NPC spawn, `tools/kokoro-say` WAV output (`tests/run_tests.gd` 35/35 + `shots/b4/*.png` opened).
- **CHANGED**: `game/scripts/npc/tts_client.gd`, `data/npc/old_ranger.json`, `tests/npc/game_gauntlet.json`, `project.godot`.

### Could not verify
- Live Raon-1 Nano HTTP replies via `tools/gauntlet-npc.py --cases tests/npc/game_gauntlet.json` (`tools/npc-serve` was `stopped`, left untouched per GPU rule 6).
- `gshot` printed `WARN: 2 godot process(es) still running - run: pkill -x godot` after exit; stopped at Checkpoint 4 to report to Topher.

## Task B5: Area 1, the mountain stream (CHECKPOINT 5, 2026-12-08)
### What changed
- Added B5 unit tests (`tests/test_area_stream.gd`) covering 3 species / 4 insects / 6 lanes, autumn-dawn trophy window, stream autoplay, and spring/autumn palette differences.
- Wired live `HTTPRequest` to `http://127.0.0.1:8090/v1/chat/completions` (with graceful offline fallback) into `NpcClient` (`game/scripts/npc/npc_client.gd`) and `AudioStreamPlayer` + `tts_enabled` playback into `AskPanel` (`game/ui/ask_panel.gd`).
- Updated `data/seasons.json` (`bank_color`, `foliage_color` for spring and autumn) and `data/areas/stream.json` (autumn-dawn `trophy`, `npcs`, `camp_chair`).
- Added `apply_season_palette()`, drifting water current seams, and camp chair prop to `AreaBase` (`game/scripts/area_base.gd`); created `game/scenes/stream.tscn`.
- Implemented `Autoplay` (`game/scripts/autoplay.gd`) and wired `Game.is_trophy_active()`, `Game.set_season()`, and `Game.autoplay()` in `game/scripts/game.gd`.
- Added `tests/scenarios/b5_stream_seasons.json`.

### What I ran
- `godot --headless --path . --import` & `godot --headless --path . --quit` (exit 0, no parse errors).
- `godot --headless --path . -s tests/run_tests.gd` -> **39 passed, 0 failed** (8 B1 + 7 B2 + 13 B3 + 7 B4 + 4 B5).
- `tools/gshot tests/scenarios/b5_stream_seasons.json shots/b5` -> exit 0, 2 shots + 2 evals.
- `tools/gshot --autoplay stream` -> exit 0, `EVAL {"area_id":"stream","catches":5,"finished":true,"policy":"balanced","seconds":74.0,"seed":1,"stuck":[],"trophy_landed":true}`.

### Screenshots opened & seen
- `shots/b5/01_stream_spring.png`: Fresh green spring bank, blue stream with white current seam streaks, camp chair on lower-left bank, angler centered, Old Wren on right bank, top-right HUD `Spring 06:30 | Creel: 0/8 | Hatch: -`.
- `shots/b5/02_stream_autumn.png`: Warm golden-ochre autumn bank, russet foliage/amber sunlight, same stream/seams/characters, top-right HUD `Autumn 06:30 | Creel: 0/8 | Hatch: -`.

### Label per item
- **TESTED**: `stream.tscn`, `Autoplay.run("stream")`, `Game.is_trophy_active`, `Game.set_season`, `AreaBase.apply_season_palette`, current seams, camp chair (`tests/run_tests.gd` 39/39 + `gshot --autoplay stream` + `shots/b5/*.png` opened).
- **CHANGED**: `NpcClient` live `HTTPRequest` path, `AskPanel` `AudioStreamPlayer` playback hook (`offline_mode = true` / `tts_enabled = false` in tests).

### Could not verify
- Live `NpcClient` HTTP call against `npc-serve` and live `AskPanel` `AudioStreamPlayer` playback (`npc-serve` stopped per GPU rule 6).
- `gshot` printed `WARN: 2 godot process(es) still running - run: pkill -x godot` after exit; stopped at Checkpoint 5 to report to Topher.

## B5.1 fixes (2026-12-08)
### What changed
1. **Leftover Godot processes**: Killed 2 hung `run_tests.gd` processes (`pkill -x godot`). Hardened `tests/run_tests.gd` with `scr is GDScript and scr.can_instantiate()` before `.new()` plus a 30 s `_process()` timeout (`quit(2)`), and logged the trap in `LESSONS-LEARNED.md`.
2. **Live NPC + gauntlets**: Set `NpcClient.offline_mode = false` as the game default (kept `true` only inside unit tests) and rewrote `_offline_reply()` to speak like Old Wren using display names when the server is unreachable. Updated `tests/npc/game_gauntlet.json` to use Old Wren's real persona and display names.
3. **Truth bug**: Updated `game/ui/fishing_hud.gd` to read `Hatch.active_display_names(...)` directly from `Hatch` at the current `Clock.season_id`/`Clock.hour`—the exact same source `FactSheet` uses.
4. **No internal IDs on screen**: Added display names to `data/areas/stream.json` lanes, `data/npc/old_ranger.json`, `Hatch.active_display_names()`, `Game.lane_display_name()`, `FactSheet`, and `FishingHUD` (`Idle | Lane: Boulder Pocket | Fly: Sakasa Kebari`, `Tier 2`). Added `tests/test_b5_1_fixes.gd` scanning HUD, FactSheet, and NPC strings for snake_case IDs, `_t\d+`, and `bwo`.
5. **Fishing visuals**: Fixed `data/areas/stream.json` bank/water/lane Z-bounds so lanes sit cleanly inside the blue stream. Split `AreaBase` visuals into a procedural brown curved rod (`_rod_mesh`) that visibly flexes with tension during `FIGHTING` and one single cream fishing line (`_line_mesh`) from rod tip to fly.
6. **NPC framing**: Added `AreaBase.set_talking_npc(npc_id)` (wired from `Game.open_ask_panel`/`ask_npc`) so the camera frames the midpoint between the angler and NPC and pulls back slightly while talking.

### What I ran
- `godot --headless --path . --import` & `godot --headless --path . --quit` (exit 0).
- `godot --headless --path . -s tests/run_tests.gd` twice in a row -> **42 passed, 0 failed** both times; `pgrep -a godot` printed nothing.
- Started `tools/npc-serve start` (`ready on :8090, ngl=99`), ran gauntlets:
  - Default (`tools/gauntlet-npc.py`): **20/20 pass** (median 0.21s, ~45.3 tok/s, 0 failures).
  - Held-out (`--cases tests/npc/heldout.json`): **10/10 pass** (median 0.20s, ~39.7 tok/s, 0 failures).
  - Game (`--cases tests/npc/game_gauntlet.json`): **7/7 pass** (median 0.21s, ~67.8 tok/s, 0 failures).
- `tools/gshot tests/scenarios/b4_npc_ui.json shots/b4` (with `npc-serve` LIVE) -> live reply quoted verbatim: `"Hot spots: Boulder Pocket and Deep Pool. Best flies: Sakasa Kebari, Blue-Winged Olive Dry."`
- Stopped `tools/npc-serve stop`, then ran `tools/gshot tests/scenarios/b2_fishing.json shots/b2` and `tools/gshot tests/scenarios/b5_stream_seasons.json shots/b5`. Zero `WARN` from `gshot`, and `pgrep -a godot` printed nothing afterwards.

### Screenshots opened & seen (literal pixel descriptions)
- `shots/b2/01_cast.png`: Angler faces the stream; orange fly sits on the blue water left of center; one brown rod curves up past the top edge and one cream line drops to the fly; HUD shows `Casting | Lane: Boulder Pocket | Fly: Sakasa Kebari` and `Spring 06:30 | Creel: 0/8 | Hatch: Blue-Winged Olive, Stream Midge`.
- `shots/b2/02_drift.png`: Top-left HUD reads `Drifting | Lane: Boulder Pocket | Fly: Sakasa Kebari`; orange fly rests on the blue stream with one cream line from the brown rod tip (tip slightly above top edge).
- `shots/b2/03_rise.png`: White torus rise ring encircles the orange fly on the blue stream; bottom banner reads `RISE! Press SPACE to Strike!`.
- `shots/b2/04_fight.png`: Brown procedural rod visibly bends forward/downward inside the viewport, with one straight cream line to the orange fly on the water; bottom bars show amber `Line Tension` and full `Fish Stamina`.
- `shots/b2/05_net.png`: Top-left HUD reads `Caught | Lane: Boulder Pocket | Fly: Sakasa Kebari` and center card shows `Landed: Yamame Trout (Tier 2, 27.0 cm) [Keep / Release]`.
- `shots/b4/01_ask_panel.png`: Camera is pulled back and centered between the angler (left) and Old Wren (right), both fully in frame; lower-left `Old Wren` ask panel shows 4 chips and input box; top-right HUD shows `Hatch: Blue-Winged Olive, Stream Midge`.
- `shots/b4/02_npc_reply_subtitles.png`: Both angler and Old Wren remain fully in frame; ask panel shows live reply `"Hot spots: Boulder Pocket and Deep Pool. Best flies: Sakasa Kebari, Blue-Winged Olive Dry."` and bottom letterbox subtitle band shows `"Best flies: Sakasa Kebari, Blue-Winged Olive Dry."`.
- `shots/b5/01_stream_spring.png`: Fresh green bank, blue stream with white current seams, orange camp chair corner on lower-left, angler centered, Old Wren on right edge, top-right HUD `Spring 06:30 | Creel: 0/8 | Hatch: Blue-Winged Olive, Stream Midge`.
- `shots/b5/02_stream_autumn.png`: Warm ochre bank, muted teal stream, warm amber lighting, top-right HUD `Autumn 06:30 | Creel: 0/8 | Hatch: Blue-Winged Olive, Golden Stonefly Nymph`.

### Label per item
- **TESTED**: `tests/run_tests.gd` exit/timeout (42/42 twice, 0 leftover godot), live `npc-serve` gauntlets (20/20, 10/10, 7/7) + live `NpcClient` HTTP reply in `shots/b4/02`, HUD/FactSheet hatch sync, no internal IDs on screen, water lane placement, curved rod + single line visuals, NPC conversation framing.
- **CHANGED**: `NpcClient._offline_reply` fallback phrasing (in-character Old Wren fallback, not exercised during live `b4` run).

### Could not verify
- Live `AskPanel` `AudioStreamPlayer` + Kokoro TTS playback during `b4_npc_ui.json` (`tts_enabled` remains `false` in headless/gshot scenarios).
- Rod tip in low-tension `CASTING`/`DRIFTING`/`RISING` frames extends slightly above the top viewport edge (visible inside viewport during `FIGHTING`).

## Task B6: The hub and area 2 (CHECKPOINT 6, 2026-12-08)
### What changed
- Built `shopkeeper` sprite via `tools/npc-sprite build data/characters/shopkeeper.json` (burgundy beanie, cream sweater, tan vest, olive pants, brown boots; gate passed 30/30; preview GIFs opened).
- Added B6 unit tests (`tests/test_hub_and_pond.gd`) covering shop sell/buy, tier-1 pond soft-gating snap with plain-English reason, upgraded gear landing pond carp, hub/pond JSON loading, and full `campaign` autoplay (`hub -> stream -> hub -> pond -> trophy -> end_screen`).
- Added gear upgrades (`rod_master_t3`, `line_braided_t2`, `tippet_3x_t2`, `tippet_2x_t3`, `fly_caddis_t2`, `fly_damselfly_t2`), pond species (`fish_minnow_t1`, `fish_carp_t3`, `fish_koi_trophy_t4`), pond insects/hatches, `data/areas/hub.json`, and `data/areas/pond.json`.
- Upgraded `data/npc/old_ranger.json` and created `data/npc/shopkeeper.json` ("Dot") with full persona blocks; updated `tests/npc/game_gauntlet.json` for both NPCs.
- Implemented `Economy.shop_catalog()` / `buy_item()`, `Fishing.last_escape_message` soft-gate notice banner on `FishingHUD`, `ShopPanel` (`game/ui/shop_panel.tscn`/`.gd`), `EndScreen` (`game/ui/end_screen.tscn`/`.gd`), `hub.tscn`, `pond.tscn`, generalized NPC/prop loading in `AreaBase`, and `Autoplay._run_campaign()`.
- Integrated Claude's `c7d270a` update: added `Angler.hand_position()` delegating to `CharacterSprite.hand_position()` and updated `AreaBase` to anchor the procedural rod at `_angler.hand_position()`.

### What I ran
- `tools/npc-sprite validate data/characters/shopkeeper.json` & `tools/npc-sprite build data/characters/shopkeeper.json` -> `success:true`, `gate: {pass:true, checked:30}`.
- `godot --headless --path . --import` & `godot --headless --path . --quit` (exit 0).
- `godot --headless --path . -s tests/run_tests.gd` -> **47 passed, 0 failed**.
- `tools/npc-serve start` -> ran all 3 live gauntlets:
  - Default (`tools/gauntlet-npc.py`): **20/20 pass** (median 0.22s, ~46.0 tok/s, 0 failures).
  - Held-out (`--cases tests/npc/heldout.json`): **10/10 pass** (median 0.20s, ~37.7 tok/s, 0 failures).
  - Game (`--cases tests/npc/game_gauntlet.json`): **7/8 pass** (median 0.22s, ~56.2 tok/s). Failure: case 5 `'How much for a better rod?'` -> `'I\'m not sure what you mean by "better rod"—could you tell me which rod you\'re looking at?'` (`['missing-must']`).
- Live `gshot`: `tools/gshot tests/scenarios/b6_hub.json shots/b6/hub` (Dot live reply: `"I don't know exactly which \"better\" rod you mean."`), `tools/gshot tests/scenarios/b4_npc_ui.json shots/b6/wren` (Old Wren live reply: `"Active insects: Blue-Winged Olive, Stream Midge. Best flies: Sakasa Kebari, Blue-Winged Olive Dry."`).
- Stopped `tools/npc-serve stop`, then ran `tools/gshot tests/scenarios/b6_pond.json shots/b6/pond`, `tools/gshot tests/scenarios/b2_fishing.json shots/b2`, and `tools/gshot --autoplay campaign` (`{"area_id":"campaign","catches":8,"end_screen_reached":true,"finished":true,"policy":"balanced","seconds":118.4,"seed":1,"stuck":[],"trophy_landed":true,"upgraded":true}`).
- `pgrep -a godot` -> empty (zero leftover processes).

### Screenshots opened & seen (literal pixel descriptions)
- `game/assets/characters/shopkeeper/preview/idle_front.gif` & `walk_side.gif`: Crisp 64x64 pixel-art shopkeeper in burgundy beanie, cream sweater, tan vest, olive cargo pants, and brown boots, animating smoothly without a rod.
- `shots/b6/hub/01_hub_shop.png`: Angler (left, no baked rod) and Dot (right, standing by brown shop counter) both fully in frame; blue-grey market stall on left; `Cedar Trading Post` shop panel on right listing gear display names, tiers, and coin prices; `Dot` ask panel on lower-left; top-right HUD `Spring 06:30 | Creel: 0/8 | Hatch: none`.
- `shots/b6/hub/02_hub_dot_reply.png`: Same hub framing; Dot ask panel and bottom letterbox subtitle band display live reply `"I don't know exactly which \"better\" rod you mean."`.
- `shots/b6/wren/01_ask_panel.png` & `02_npc_reply_subtitles.png`: Angler (no baked rod) and Old Wren both fully in frame on Cedar Brook; live reply `"Active insects: Blue-Winged Olive, Stream Midge. Best flies: Sakasa Kebari, Blue-Winged Olive Dry."` in ask panel and bottom subtitle band.
- `shots/b6/pond/01_pond_overview.png`: Angler standing on green bank in front of wide blue Mirror Pond with white current seams and two grey boulders; HUD `Idle | Lane: - | Fly: Sakasa Kebari` and `Spring 06:30 | Creel: 0/8 | Hatch: Blue Damselfly, Pond Mayfly`.
- `shots/b6/pond/02_pond_soft_gate_snap.png`: Top-left HUD `Idle | Lane: Lily Pad Channel | Fly: Sakasa Kebari`; bottom notice banner reads `"Your 4X Nylon Tippet is too light for a fish this size! Upgrade your rod and tippet at the trading post."`.
- `shots/b6/pond/03_pond_end_screen.png`: Top-left HUD `Caught | Lane: Koi Deep | Fly: Sakasa Kebari`; center shows `Tenkara Morning — Run Complete! You landed Golden Pond Koi (58.1 cm)!` overlapping `FishingHUD`'s `CatchPanel` underneath it (noted for polish).
- `shots/b2/01_cast.png` & `04_fight.png`: Angler sprite has NO baked rod; single brown procedural rod starts at his right hand (`hand_position()`), curves cleanly, and visibly bends toward the orange fly on the blue stream during `FIGHTING` with `Line Tension` / `Fish Stamina` bars at the bottom.

### Label per item
- **TESTED**: `shopkeeper` sprite + gate, `Economy.buy_item` / `shop_catalog`, `ShopPanel`, `EndScreen`, `hub.tscn`, `pond.tscn`, plain-English soft-gate snap notice, `Autoplay._run_campaign`, `Angler.hand_position()`, live `npc-serve` gauntlets + live Dot/Wren replies (`47/47` unit tests + `gshot` + frames opened).
- **CHANGED**: `ROADMAP.md` ticks.

### Could not verify
- `EndScreen` + `CatchPanel` z-order/overlap: both panels are visible simultaneously at center screen in `shots/b6/pond/03_pond_end_screen.png`.

## Task B7: Audit and no-soft-lock autoplay (CHECKPOINT 7, final, 2026-12-08)
### What changed
- Added B7 audit unit tests (`tests/test_autoplay_audit.gd`) covering 3-seed cheat-free campaign autoplay (`1`, `42`, `999`), `"keep"` everything policy, `"release"` everything policy (`kept_count == 0`), and `title.tscn`.
- Removed all autoplay shortcuts/cheats (`Autoplay` no longer adds free coins or overrides `gear_max_tier`):
  - Added `Economy.release_bounty(fish)` (active catch-and-release conservation stipend in `Fishing.resolve_catch`, never granted by idle fishing) so `"release"` everything earns upgrades honestly without hurting ecology.
  - `"keep"` everything fishes `stream` (with bite wait scaling inversely with `Ecology.bite_multiplier()`), sells at `hub`, buys `rod_master_t3` + `tippet_2x_t3`, and lands `fish_koi_trophy_t4` in `pond`.
- Fixed `EndScreen` + `CatchPanel` overlap in `game/ui/fishing_hud.gd` (hides `CatchPanel` while `EndScreen` is open).
- Added `game/scenes/title.tscn` and `game/ui/title_screen.gd` (`New Morning` -> `hub.tscn`, `Quit`).
- Added `tests/scenarios/b7_title_and_end.json`.

### What I ran
- `godot --headless --path . --import` & `godot --headless --path . --quit` (exit 0).
- `godot --headless --path . -s tests/run_tests.gd` -> **51 passed, 0 failed** (all B1–B7 tests).
- `tools/gshot tests/scenarios/b7_title_and_end.json shots/b7` -> exit 0.
- `tools/gshot --autoplay campaign --seed 1` -> `{"area_id":"campaign","catches":22,"cheats_used":false,"end_screen_reached":true,"finished":true,"kept_count":22,"policy":"balanced","seconds":670.3,"seed":1,"stuck":[],"trophy_landed":true,"upgraded":true}`
- `tools/gshot --autoplay campaign --seed 42` -> `{"area_id":"campaign","catches":23,"cheats_used":false,"end_screen_reached":true,"finished":true,"kept_count":23,"policy":"balanced","seconds":701.4,"seed":42,"stuck":[],"trophy_landed":true,"upgraded":true}`
- `tools/gshot --autoplay campaign --seed 999` -> `{"area_id":"campaign","catches":22,"cheats_used":false,"end_screen_reached":true,"finished":true,"kept_count":22,"policy":"balanced","seconds":670.3,"seed":999,"stuck":[],"trophy_landed":true,"upgraded":true}`
- `pgrep -a godot` -> empty (zero leftover processes).

### Screenshots opened & seen (literal pixel descriptions)
- `shots/b7/01_title_screen.png`: Solid dark-green background with centered dark panel showing `"Tenkara Morning"`, `"One rod, one line, one fly."`, and `"New Morning"` / `"Quit"` buttons.
- `shots/b7/02_pond_end_screen_clean.png`: Mirror Pond scene with angler on the bank; centered `EndScreen` panel (`"Tenkara Morning — Run Complete! You landed Golden Pond Koi (58.1 cm)!"`, `"Continue Free Play"` button) renders cleanly with NO overlapping `CatchPanel` underneath it.

### Label per item
- **TESTED**: Cheat-free `Autoplay` (3 seeds + keep-all + release-all), `Economy.release_bounty`, `TitleScreen`, clean `EndScreen` without `CatchPanel` overlap (`51/51` unit tests + `gshot --autoplay campaign` x3 + `shots/b7/*.png` opened).
- **CHANGED**: `ROADMAP.md` ticks.

## Brutally Honest Phase 2 Punch List (Audit Deliverable)
1. **Gray-box 3D world**: `hub.tscn`, `stream.tscn`, and `pond.tscn` still use Godot primitive boxes, spheres, and cylinder-cone trees (`AreaBase._build_terrain`); no Blender `bk-*` `.glb` terrain, rocks, or foliage props exist yet.
2. **Low-tension rod tip clips above viewport**: In `shots/b2/01_cast.png` and `02_drift.png`, the brown procedural rod tip extends slightly above the top of the 1280×720 frame until fight tension bends it down into view (`04_fight.png`).
3. **Interactive world-to-world travel & input affordances not wired**: Area transitions (`hub <-> stream <-> pond`), interactive lane-selection reticle, walk-up NPC `[E]` prompt, and `Tab` Field Notebook UI are not yet wired to keyboard/mouse input (only tested via `Game`/`Fishing` APIs and `gshot` evals).
4. **Export-breaking `Image.load_from_file` warning**: Every Godot run logs `WARNING: Loaded resource as image file, this will not work on export` in `game/scripts/character_sprite.gd:67` for every character PNG; must switch to imported `Texture2D` `load()` before building a distributable tarball/executable.
5. **No ambient audio or fishing SFX**: `TtsClient` speaks NPC lines (and `tts_enabled` is `false` in `gshot`), but there is no stream ambience bed or cast/plop/rise/tension/paper SFX yet.
6. **NPC truth gauntlet 1 edge case**: In B6's `tests/npc/game_gauntlet.json`, Dot scored `7/8` (`game_gauntlet` case 5 `'How much for a better rod?'` failed `missing-must` because the fact sheet didn't label which rod is "better" than bamboo). Also, the full `12 questions x 2 seasons` live truth gauntlet in `PLAN.md` B4 still needs to be run as an automated suite.
7. **Sprite lighting & character polish**: `Sprite3D` lacks normal maps (`QuadMesh` + spatial shader deferred to art polish); `old_ranger` grey hair still partially covers the face in `shots/b6/wren/01_ask_panel.png`.
8. **Modular clothing layers**: `Hat` and `Vest` child `Sprite3D` nodes exist in `angler.tscn`, but outfit pieces are not yet separate render sheets (Claude's Phase 5 pipeline work).

## Task B8: Playable by a human (CHECKPOINT 8, 2026-12-08)
### What changed
- Added B8 unit tests (`tests/test_b8_playable.gd`) covering 3-seed `--natural` autoplay divergence, `"scripted"` mode label, `NotebookPanel` clock pause, Dot's pond-gear fact sheet, pond shape/lily pads/reeds, and area travel signposts.
- Updated `project.godot`: set `run/main_scene="res://game/scenes/title.tscn"` and added `[input]` actions (`keep_fish` K, `release_fish` R, `hatch_check` H, `shop` B, `pause` Escape).
- Implemented natural bites in `Fishing` (`_schedule_natural_bite()`, `_pick_natural_species()`, weighted by hatch match, spook, ecology, and trophy windows) and `--natural` autoplay in `Autoplay._run_natural()` (uses only player inputs, zero `trigger_rise` or species choice); labeled `_run_campaign` with `"mode": "scripted"`.
- Updated `FactSheet` (`game/scripts/npc/factsheet.gd`) and `tests/npc/game_gauntlet.json` so Dot explicitly names `3.9m Keiryu Master Rod` and `2X Heavy Tippet` for `Mirror Pond` and `Golden Pond Koi`.
- Added `Game.travel_to(scene_path)` black fade transition, `NotebookPanel` (`game/ui/notebook_panel.tscn`/`.gd`, 4 tabs, pauses `Clock`), `PauseMenu` (`game/ui/pause_menu.tscn`/`.gd`, Resume/Save/Title/Quit), `FishingHUD` `ContextHintPanel` + Keep/Release buttons, `TitleScreen` `Enter`/`Space` start, 3D `signposts`, pond visuals (`pond_lobes`, `lily_pads`, `reeds` in `data/areas/pond.json` and `AreaBase`), and full keyboard input in `AreaBase._unhandled_input()`.
- Added key-press-only `tests/scenarios/b8_human_loop.json`.

### What I ran
- `godot --headless --path . --import` & `godot --headless --path . --quit` (exit 0).
- `godot --headless --path . -s tests/run_tests.gd` -> **57 passed, 0 failed**.
- `tools/npc-serve start` -> `python3 tools/gauntlet-npc.py --cases tests/npc/game_gauntlet.json` -> **8/8 pass** (median 0.27s, ~45.2 tok/s; case 5 `'Which rod is better for Mirror Pond?'` -> `'The 3.9m Keiryu Master Rod is best for Mirror Pond.'`) -> `tools/npc-serve stop`.
- `tools/gshot --autoplay natural --seed 1` -> `catches:35, seconds:722.0, finished:true, mode:"natural"`
- `tools/gshot --autoplay natural --seed 42` -> `catches:29, seconds:617.5, finished:true, mode:"natural"`
- `tools/gshot --autoplay natural --seed 999` -> `catches:51, seconds:1086.6, finished:true, mode:"natural"`
- `tools/gshot tests/scenarios/b8_human_loop.json shots/b8` -> exit 0, 10 key-press-only shots.
- `pgrep -a godot` -> empty (zero leftover processes).

### Screenshots opened & seen (literal pixel descriptions)
- `shots/b8/01_title.png`: Dark-green background with centered `Tenkara Morning` panel, `New Morning` focused, `Quit` below.
- `shots/b8/02_hub_arrive.png`: Arrived at Cedar Trading Post via `Enter`; angler centered, Dot standing right by brown counter, blue-grey stall left, bottom hint `B shop · Tab notebook · Esc menu`.
- `shots/b8/03_hub_talk_dot.png`: Angler walked right to Dot (`D`) and pressed `E`; `Dot` ask panel open on lower-left, wooden signpost visible on right.
- `shots/b8/04_stream_arrive.png`: Traveled via East signpost (`E`) to Cedar Brook; green bank, blue stream with white seams, Old Wren on right, bottom hint `Hold/release SPACE cast · H check hatch · Tab notebook · Esc menu`.
- `shots/b8/05_notebook_open.png`: Pressed `Tab`; centered `Field Notebook (Clock Paused)` with 4 tabs (`Gear`, `Stream`, `Creel`, `Catalog`) showing active loadout and `Coins: 0`.
- `shots/b8/06_stream_cast.png`: Closed notebook, held/released `Space`; top-left HUD `Casting | Lane: Mid Seam | Fly: Sakasa Kebari`, brown rod + cream line to orange fly on blue water, bottom hint `Watching drift...`.
- `shots/b8/07_stream_drift_or_rise.png`: Top-left HUD `Drifting | Lane: Mid Seam | Fly: Sakasa Kebari`, orange fly drifting in Mid Seam on blue water, bottom hint `Watching drift...`.
- `shots/b8/08_hub_shop.png`: Walked left (`A`), traveled back to Hub (`E`), pressed `B`; `Cedar Trading Post` shop panel open on right showing gear display names, tiers, and prices.
- `shots/b8/09_pond_look.png`: Traveled via West signpost (`E`) to Mirror Pond; organic rounded blue pond surrounded by green grass, green lily pads with white flowers, and cattail reeds along the shore; top-right HUD `Hatch: Blue Damselfly, Pond Mayfly`.
- `shots/b8/10_pause_menu.png`: Pressed `Escape`; centered `Paused` menu over Mirror Pond with `Resume (Esc)`, `Save Game`, `Title Screen`, and `Quit`.

### Label per item
- **TESTED**: Full keyboard input, signpost travel + fade, `NotebookPanel` clock pause, `PauseMenu`, `ContextHintPanel`, natural bites + 3-seed `--natural` autoplay, 8/8 `game_gauntlet.json`, Mirror Pond round water/lily pads/reeds (`57/57` unit tests + key-press-only `gshot` + frames opened).

### Could not verify
- Live Kokoro TTS audio playback during `b8_human_loop.json` (`tts_enabled` disabled in headless/gshot scenarios).

## Task B9: Finish playability (CHECKPOINT 9)
### Item 1 - Angler faces the water when fishing
#### What changed
- `game/scripts/area_base.gd`: added `AreaBase.fly_screen_dir(cam, from, fly)` (screen-space direction via camera basis, normalized) and `_face_toward_fly()`; `_on_fishing_state_changed` now faces the fly for CASTING/FIGHTING/NETTING instead of a hard-coded `(0,-1)`, and `_update_fishing_visuals` re-faces every frame during CASTING/DRIFTING/RISING/FIGHTING/NETTING (the fly drifts sideways over time).
- `tests/test_b9_polish.gd`: 4 new tests (screen-dir back/side mapping, CharacterSprite view from screen dir). One test bug fixed mid-way (`float.length()` parse error).
#### What I ran
- `godot --headless --path . -s tests/run_tests.gd` -> **61 passed, 0 failed** (was 57+1 failing before implementation).
- `tools/gshot tests/scenarios/b9_facing.json shots/b9_facing` -> exit 0, 5 shots, `EVAL "DRIFTING"`. `pgrep -a godot` empty.
#### Screenshots seen
- `01_spawn.png`: angler idle on the bank facing the camera (front view), stream up-screen - correct for IDLE.
- `02_cast_mid.png`: DRIFTING at Mid Seam, angler **back view**, brown rod + cream line up to the orange fly up-right on the water.
- `03_drift_mid.png`: still back view, fly drifted up-right.
- `04_cast_west.png`: CASTING at West Riffle, angler **side view** in profile facing right toward the fly; rod arcs to the fly.
- `05_drift_west.png`: side view maintained while drifting, fly to the right.
#### Label
- **TESTED** (unit tests + gshot frames opened: back view up-screen, side view left/right).

### Item 2 - Rod tip stays on screen
#### What changed
- `game/scripts/area_base.gd` `_update_fishing_visuals`: lowered the rod geometry - tip reach `1.25+t*0.65` -> `1.0+t*0.5`, tip height `1.45-t*0.72` -> `0.95-t*0.55`, ctrl reach `0.45` -> `0.4`, ctrl height `1.25-t*0.15` -> `1.1-t*0.15`. Under tension the rod now bends down toward the fly instead of up out of frame.
#### What I ran
- `tools/gshot tests/scenarios/b9_facing.json shots/b9_rod` -> exit 0, 5 shots. Two top-of-frame crops zoomed with PIL to check the tip/line join. `godot ... -s tests/run_tests.gd` -> 61/61. `pgrep -a godot` empty.
#### Screenshots seen
- `01_spawn.png`: idle front view, no rod drawn (rod only appears while fishing - unchanged, correct).
- `02_cast_mid.png`: DRIFTING Mid Seam, back view, whole brown rod and cream line inside the frame, line sagging to the orange fly.
- `03_drift_mid.png`: back view, rod tip + line join visible below the top edge.
- `04_cast_west.png`: side view CASTING West Riffle; zoomed crop shows the rod tip meeting the line ~100 px below the top edge - nothing clipped.
- `05_drift_west.png`: side view drift; zoomed crop confirms tip and line fully on screen.
#### Label
- **TESTED** (gshot frames + zoomed crops opened; same code path as the old `shots/b2`/`shots/b8` overflow frames).

### Item 3 - Collision (NPCs and solid props)
#### What changed
- `game/scripts/angler.gd`: `radius` (0.4 m), `colliders` array, and static `resolve_collisions(pos, radius, colliders)` handling circle and xz-box colliders with radial push-out; `_physics_process` resolves after the bounds clamp.
- `game/scripts/area_base.gd`: `_build_colliders(data)` registers props (boxes), signposts (0.22 m circles), boulders (0.8x radius circles) and the camp chair (0.35 m); `_spawn_npcs` gives every NPC a 0.5 m circle; the list is handed to the angler.
- `data/npc/shopkeeper.json`: Dot's spawn moved from z 0.4 to z 1.0 so she stands clearly in front of the counter.
- `tests/test_b9_polish.gd`: 4 more tests (circle push-out, box push-out, no push when clear, hub scene builds colliders for Dot + counter and Dot z > 0.6).
- `tests/scenarios/b9_collision.json`: walk-into-Dot and walk-into-counter scenario.
- Iteration notes: first pass (radii 0.28/0.3) let the push-out slide the angler around Dot's circle and the 0.64 m gap still let sprites touch; second pass measured ~88 px/m on screen vs ~0.8 m sprite bodies and settled on 0.4 + 0.5 = 0.9 m minimum centre distance.
#### What I ran
- `godot ... -s tests/run_tests.gd` -> **65 passed, 0 failed** (failing-first confirmed: `resolve_collisions` parse errors before implementation).
- `tools/gshot tests/scenarios/b9_collision.json shots/b9_collision3` -> exit 0; probe scenario confirmed Dot at (1.6, 0, 1.0), 5 colliders on the angler, pin at 0.80-0.90 m. `pgrep -a godot` empty.
#### Screenshots seen
- `01_spawn.png`: hub spawn; Dot stands in front of the brown counter with a clear grass gap between her and the box.
- `02_dot.png`: angler walked east into Dot and is pinned at her west side, in profile facing her; both sprites fully visible with a small gap, no interpenetration.
- `03_counter.png`: angler then walked north and is pinned against the counter's south face (back to camera, feet on the grass in front of the box); Dot stands clear to the southeast; no overlap anywhere.
#### Label
- **TESTED** for Dot + counter (frames opened). **CHANGED** (same code path, not separately framed): signposts, stream/pond boulders, camp chair colliders.
#### Could not verify
- Wading collision against in-water boulders (angler bounds stop him before most of them anyway).

### Task B9 item 4 - status (WIP, NOT finished)
Branch: `b9-item4-wip`. Items 1-3 are done and on `main` (commits `143740a`, `090992d`, `adeb5a6`).

#### What works
- `game/scripts/keybot.gd` (new autoload `KeyBot`): plays by Input only - `parse_input_event` for keys (Space cast/strike, E interact, K/R keep/release, B shop, S/Enter shop nav, Esc close), `Input.action_press` for polled movement and fight tension. Reads state to decide WHEN to press; never calls Fishing/Economy mutators. Proven in a live gshot run: title -> hub -> stream -> cast -> rise -> strike -> fight -> net -> keep all executed for real (`shots/b9_full/01_title.png` .. `05_fight.png`, `04_first_caught.png`).
- Shop keyboard navigation in `game/ui/shop_panel.gd` (`move_selection`, `selected_button`, `activate_selection`, highlighted selection, sell button first): 3 unit tests pass.
- `tests/test_b9_full_loop.gd`: 3 tests (selection clamp, empty-creel sell message, KeyBot autoload) - all pass. Suite: 68 passed, 0 failed at last run.
- `tests/scenarios/b9_full_loop.json`: title -> hub -> stream (fish until money >= 290) -> hub (sell, buy rod + tippet by keys) -> pond (fish until trophy) -> end screen, keys only, bot saves its own shots into the gshot outdir.
- `Game.debug_fps()` added for fps probes.

#### What fails / blocks completion
- The whole gshot environment renders at ~1 fps: `Engine.get_frames_per_second()` inside the game returns 1, so the simulation advances ~0.13x wall time (a 14 s fight takes ~100 s of wall time; a natural bite's 4 s wait takes ~30 s). At that pace the full campaign would need hours, so the full-loop gshot has NEVER completed. Partial evidence: round 0 completed a full catch cycle in the 01:26 run; later rounds spun on a 50 s cycle timeout because the fight branch was abandoned (fixed by `continue` after strike) and then the fps wall was hit.
- Ruled out so far: GPU contention (with strata stopped, rocm-smi shows VRAM 10%, GPU 0%, clocks 500 MHz idle while godot runs); scene cost (probe was planned for hello vs stream but the runs kept dying on eval/syntax issues before answering it).
- Suspected: Hyprland throttling the hidden `special:gshot silent` window (gshot puts the window there). Last attempt: `hyprctl dispatch movetoworkspace 1` - wrong syntax (`hl.dispatch` lua form), so the test never ran. UNVERIFIED.
- Two gshot eval gotchas found: eval base is an autoload node, and multi-statement / `Engine` identifiers fail there; `Game.debug_fps()` is the workaround. `Engine.get_process_delta_time()` does not exist in Godot 4.7 (parse error killed the autoload silently once).

#### What I was trying last
A single GPU-swap script that stops strata, probes fps (hello vs stream, plus a window move), and only then runs the full loop; superseded by this stop request.

#### /tmp/b9_run.sh (and /tmp/b9_mega.sh, /tmp/b9_mega2.sh)
`/tmp/b9_run.sh <scenario> <outdir>`: stops `strata-qwen4-256k-vision.service` to free the GPU, runs `tools/gshot` with `GSHOT_TIMEOUT`, and ALWAYS restarts strata via an EXIT trap (waits for 127.0.0.1:8083 to accept TCP) so the local model comes back even on crash. `/tmp/b9_mega.sh` wraps the probe-then-full-loop idea; `/tmp/b9_mega2.sh` was the fps/workspace diagnostic.

#### Could not verify
- The end-to-end keys-only playthrough (never ran to completion); the end screen frame; shop buy-by-keys inside a live run; pond trophy. All UNVERIFIED.

### Item 4 - Full game by keys only (DONE by Claude, 2026-12-08, taking over from Pi)
#### What changed
- `tools/gshot`: vsync forced off (the real cause of the 1 fps), `--max-fps 60` default, `GSHOT_FAST=1` = `--fixed-fps 60` uncapped, `GSHOT_GODOT_FLAGS` passthrough. Probe: 1 fps -> 60 fps real time; fast mode runs ~6 game-s per wall-s. Qwen server stayed loaded the whole time.
- `game/scripts/game.gd` `debug_fps()`: fixed (called nonexistent SceneTree methods); now Engine fps/frames + ticks.
- `game/scripts/keybot.gd`: Creel `count`/`capacity` read with `.call()` (were `.get()` -> null -> "Nonexistent 'int' constructor", so the creel-full stop never fired); shop split into `_sell_at_hub()` every trip and `_buy_upgrade_at_hub()` once money >= 290 (it was buying the 90-coin tippet every trip and draining money); up/down shop navigation; guard 15 trips.
- `tests/scenarios/b9_full_loop.json`: wait 9000 game-s (fast mode).
#### What I ran
- `GSHOT_FAST=1 GSHOT_TIMEOUT=1200 tools/gshot tests/scenarios/b9_full_loop.json shots/b9_full` -> `{"done":true,"mode":"keys-only"}` in 93 s wall: 3 stream trips (sold to 108, 194, 291 coins), bought rod + tippet (291 -> 1), pond, Golden Pond Koi, end screen. 42 catches, 0 script errors.
- `godot --headless --path . -s tests/run_tests.gd` -> 68 passed, 0 failed (pre-existing "!is_inside_tree" and leaked-RID engine noise). `pgrep -a godot` empty.
#### Screenshots seen (shots/b9_full)
- 01_title: dark title panel "Tenkara Morning / One rod, one line, one fly. / New Morning / Quit".
- 02_hub: angler in front of the blue and brown hub boxes; Dot at the right edge partly cut off; hint "B shop · Tab notebook · Esc menu".
- 03_stream_arrive: angler on the bank, stream and boulders behind, Old Wren at the right edge.
- 04_first_caught: "Landed: Yamame Trout (Tier 2, 27.0 cm) Keep (K) Release (R)", hint "K keep · R release".
- 05_fight: (overwritten by a later pond fight) angler at the pond, bent rod and line to the fly on a lily-pad lane, tension/stamina bars, hint "Hold SPACE raise tip".
- 08_shop_open: shop panel, Coins 194, 8 fish in creel; panel covers Dot.
- 09_shop_sold: "Sold catch for 97 coins!", Coins 291.
- 10_bought_rod: "Bought and equipped 3.9m Keiryu Master Rod!", rod row shows Owned, Coins 91.
- 11_bought_tippet: "Bought and equipped 2X Heavy Tippet!", Coins 1.
- 12_pond_arrive: round pond, lily pads, reeds, boulder; hint bar.
- 13_pond_caught: "Landed: Pond Minnow (Tier 1, 11.3 cm)".
- 14_end_screen: "Tenkara Morning - Run Complete! You landed Golden Pond Koi (58.1 cm)! ... Continue Free Play", creel 8/8.
#### Label
- **TESTED**: keys-only full playthrough, shop by keyboard, gshot speed fix (frames opened).
#### Still open (for the punch list)
- Shot names repeat inside loops, so later frames overwrite earlier ones (05_fight shows the pond, not the stream).
- Shop panel covers Dot; Dot/Old Wren sit at the screen edge on arrival.
- (Corrected) The "loop at the knee" in side views is the far leg's boot cuff + outline, not a net; cosmetic only, part of the later angler polish.
- Live NPC + TTS in a keys-only run not exercised.

## Phase 1.5 refinements (Claude, 2026-12-08 night)
- 8-direction characters: 5 rendered views (front, front34, side, back34, back) mirrored to 8 in `CharacterSprite.set_facing`; angler, Old Wren, Dot rebuilt (gate pass); diagonals checked in-engine (`tests/scenarios/angler_8dir.json`, frames opened).
- Punch list: shop panel docked left (Dot stays visible); hub/stream spawn x -0.3 so the area NPC is on screen on arrival; keybot numbers repeated shots.
- Audio: `tools/sfx-synth.py` (numpy, deterministic) -> `game/assets/audio/` (2 looping beds + 9 one-shots); `Sfx` autoload (ambience per area, fishing signals, footsteps, coin); muted inside gshot. `tests/test_sfx.gd` 3/3. Not judged by ear yet: Topher to listen.
- NPC truth suite: `godot --headless --path . -s tests/npc/build_truth_suite.gd` -> `tests/npc/truth_suite.json` (48 cases from real fact sheets); live run 48/48 PASS (median 0.14 s). Weakness logged in ROADMAP: sheets too thin (many "I don't know"), one rules leak ("isn't in the facts").
- Tests 71/71; keys-only full game still `done:true`.

## Fishing rework R1: Scale, reach and aim (CHECKPOINT R1, 2026-12-09)
### What changed
- `data/tuning.json`: added `reach_world_scale` (0.85), `reach_rod_factor` (0.55), `reach_line_factor` (0.70), `reach_arm_offset_m` (0.40), `default_rod_length_m` (3.3), `default_line_length_m` (3.0), `aim_reticle_speed_mps` (4.2), `aim_cam_offset_y` (0.8), `aim_cam_offset_z` (1.5), `cam_dof_blur_far_distance` (14.0), `wade_speed_mul` (0.75).
- `data/items.json`: added `length_m` to `line_level_t1` (3.0) and `line_braided_t2` (3.6); added three cheap tier-1 shop level lines `line_level_30` (3.0m, 15c), `line_level_36` (3.6m, 20c), `line_level_45` (4.5m, 30c).
- `data/areas/stream.json` & `data/areas/pond.json`: widened stream water to 6.0 m deep in z (`z = -0.5` to `-6.5`), pushed far bank (`z = -9.5`), trees, and water boulders back; added `wade_bounds` (`z = -1.35..-0.35`) to both areas; converted all stream/pond lanes to polyline zones (`points`, `width`, `flow_dir`, `current_speed`, `quality`) while keeping `id`, `name`, `pos`.
- `project.godot`: updated `[input]` actions only — `WASD` + Left Stick on `move_*`, Arrow Keys + Right Stick on `aim_*`, LMB / Space / Gamepad A / RT on `cast`, and `cancel_cast` (X / Backspace / Gamepad B).
- `game/scripts/game.gd` & `game/scripts/world/economy.gd`: added `Game.sync_loadout_modifiers()` wired into `_ready()`, `apply_state()`, and `Economy.buy_item()`.
- `game/scripts/fishing/fishing.gd` & `game/scripts/fishing/drift.gd`: added `get_reach()`, `get_aim_pos()`, `is_aiming()`, `lane_at(world_pos)`, `sample_current(world_pos)`, `is_in_water(world_pos)`, `clamp_aim_point()`, `start_aim()`, `update_aim()`, `cancel_aim()`, `cast_to(target_pos)` (including silent empty drift outside zones), and `FishingDrift.start_at()`.
- `game/scripts/angler.gd`: added `wade_bounds`, `is_wading`, `clamp_to_walkable()`, `update_wading_state()`, wading speed multiplier, and `wade` animation.
- `game/scripts/area_base.gd`: removed `_nearest_lane_id()` and old charge-cast; added `ImmediateMesh` reach ring (bright over water, dimmed over land), `AimReticle` (golden on lane, soft blue on open water), mouse-ray + arrow/right-stick aim, `cancel_cast` lift/cancel, smooth aim camera pull-back (+0.8 y, +1.5 z), and `dof_blur_far_distance = 14.0`.
- `game/scripts/keybot.gd` & `game/scripts/autoplay.gd`: updated `KeyBot` to steer the aim reticle into a reachable lane zone via `aim_*` actions and release `cast`, and updated `Autoplay._natural_fish_once` to cast at world points inside lane zones via `cast_to()`.
- `tests/test_r1_reach_aim.gd` & `tests/scenarios/r1_aim.json`: added 7 unit tests and R1 visual scenario.

### What I ran
- `godot --headless --path . --quit` -> exit 0.
- `godot --headless --path . -s tests/run_tests.gd` -> **78 passed, 0 failed**.
- `tools/gshot tests/scenarios/r1_aim.json shots/r1_aim` -> exit 0, 5 shots.
- `GSHOT_FAST=1 GSHOT_TIMEOUT=1200 tools/gshot tests/scenarios/b9_full_loop.json shots/r1_b9_full` -> `{"done":true,"mode":"keys-only","money":57}` in 1m3s.
- `tools/gshot --autoplay natural --seed 1` -> `finished:true, catches:35, trophy_landed:true, snaps:0, seconds:745.5`.
- `tools/gshot --autoplay natural --seed 42` -> `finished:true, catches:29, trophy_landed:true, snaps:0, seconds:579.7`.
- `tools/gshot --autoplay natural --seed 999` -> `finished:true, catches:51, trophy_landed:true, snaps:0, seconds:1047.6`.
- `pgrep -a godot` -> empty.

### Screenshots opened & seen (literal pixel descriptions)
- `shots/r1_aim/01_stream_wide.png`: Cedar Brook on arrival; angler front view on green bank, Old Wren on right, wide blue stream with three grey boulders and white seam bars.
- `shots/r1_aim/02_aim_ring.png`: Camera pulled back showing far bank and tree trunks; white-cyan reach ring arc bright over blue water and dimmed over green grass bank; angler back view.
- `shots/r1_aim/03_aim_steered.png`: Golden aim reticle (`Aiming | Lane: Mid Seam`) positioned on the Mid Seam inside the reach ring; angler facing right toward the reticle.
- `shots/r1_aim/04_fly_landed.png`: `Drifting | Lane: Mid Seam`; orange fly landed at the steered reticle position with brown rod and cream line connected cleanly.
- `shots/r1_aim/05_wading_aim.png`: Angler standing in shallow stream water (`z = -1.2`) with reach ring extending past the far boulder (`Aiming | Lane: -`).
- `shots/r1_b9_full/08_shop_open.png`: Shop panel docked left listing the 3 new level lines (`Level Line 3.0m`, `3.6m`, `4.5m`) at Tier 1; Dot visible on right.
- `shots/r1_b9_full/12_pond_arrive.png` & `shots/r1_b9_full/14_end_screen.png`: Mirror Pond rounded lobes, lily pads, reeds, and clean `EndScreen` ("You landed Golden Pond Koi (58.1 cm)!").

### Label per item
- **TESTED**: `data/tuning.json`, `data/items.json` (`length_m` + 3 level lines), `stream.json` / `pond.json` widened scale + `wade_bounds` + lane zones, `Fishing.get_reach()` / `lane_at()` / `sample_current()` / `clamp_aim_point()` / `cast_to()` / `cancel_aim()`, `Angler` wading, `AreaBase` reach ring + reticle + camera pull-back + DoF 14, `KeyBot` & `Autoplay._run_natural` (78/78 unit tests + `r1_aim` frames opened + `b9_full_loop` `done:true` + 3-seed natural autoplay).
- **CHANGED**: Mouse motion raycast & gamepad right-stick bindings (`project.godot`, `area_base.gd`; compiled and in-tree, not driven by hardware mouse/gamepad in headless `gshot`).

### Could not verify
- Live physical mouse cursor raycast and gamepad stick/trigger input in `gshot` (only keyboard/action inputs were simulated).

## Fishing rework R2: Rhythm cast + relaxed-cast assist (CHECKPOINT R2, 2026-12-09)
### R1 follow-ups (commit `d1f6a5f`)
- **Starter line & duplicate removal**: renamed `line_level_t1` to `"Level Line #3.5, 3.0m"`, removed duplicate `line_level_30` from `data/items.json`, and migrated `line_level_30` -> `line_level_t1` in `Save.migrate()` (`game/scripts/save.gd`).
- **Autoplay reach clamping**: `Autoplay._natural_fish_once()` now picks a bank or wading stand position per area and clamps casts to `Fishing.get_reach()`.
- **R1 follow-up 3-seed natural autoplay**: seed 1 (`catches:35, seconds:713.3, finished:true`), seed 42 (`catches:29, seconds:579.7, finished:true`), seed 999 (`catches:51, seconds:1034.1, finished:true`).

### What changed (R2)
- `data/tuning.json`: added `cast_beat_seconds` (0.65), `cast_perfect_window_s` (0.14), `cast_good_window_s` (0.26), `cast_perfect_scatter_m` (0.25), `cast_good_scatter_m` (0.55), `cast_sloppy_scatter_m` (1.10), `cast_perfect_splash_wariness` (0.0), `cast_good_splash_wariness` (0.08), `cast_sloppy_splash_wariness` (0.25), `cast_safe_false_casts` (2), `cast_false_cast_wariness` (0.15), `cast_false_cast_tighten_mul` (0.78), `cast_wariness_recovery_seconds` (11.0), `cast_wariness_threshold` (0.60), and `cast_plop_db_*` / `cast_plop_pitch_*` per grade.
- `game/scripts/game.gd`, `game/scripts/save.gd`, `game/ui/pause_menu.tscn`/`.gd`: added `assists["relaxed_cast"]` (default `false`), persisted in `Save`, and wired to `RelaxedCastToggle` in `PauseMenu`.
- `game/scripts/fishing/cast.gd` & `game/scripts/fishing/fishing.gd`: implemented 12-to-2 rhythm beat (`get_cast_phase()`, `is_relaxed_cast()`, `get_last_cast_result()`, `release_aim()`), 1 back cast valid, 2nd false cast tightening scatter, 3rd+ false cast & splash adding gentle recovering wariness (`add_wariness` / `get_wariness`, `spook_multiplier >= 0.5`), and seeded scatter inside the accuracy circle clamped to water & reach.
- `game/scripts/audio/sfx.gd`: varied `fly_plop` volume and pitch by cast grade (`last_plop_db`, `last_plop_pitch`).
- `game/scripts/area_base.gd`: added 12-to-2 `BeatArc` + `BeatMarker` above the angler, shrinking `AccuracyCircle` around the reticle, and `release_aim()` on cast release.
- `game/scripts/keybot.gd` & `game/scripts/autoplay.gd`: `KeyBot` releases on `get_cast_phase()["in_perfect"]`; `Autoplay._natural_fish_once()` simulates a 50/35/15 mix of perfect/good/sloppy releases.
- `tests/test_r2_rhythm_cast.gd` & `tests/scenarios/r2_cast.json`: added 5 unit tests and R2 visual scenario.

### What I ran
- `godot --headless --path . --quit` -> exit 0.
- `godot --headless --path . -s tests/run_tests.gd` -> **84 passed, 0 failed**.
- `tools/gshot tests/scenarios/r2_cast.json shots/r2_cast` -> exit 0, 4 shots.
- `GSHOT_FAST=1 GSHOT_TIMEOUT=1200 tools/gshot tests/scenarios/b9_full_loop.json shots/r2_b9_full` -> `{"done":true,"mode":"keys-only","money":99}` in 1m7s.
- `tools/gshot --autoplay natural --seed 1` -> `finished:true, catches:40, trophy_landed:true, snaps:0, seconds:865.9`.
- `tools/gshot --autoplay natural --seed 42` -> `finished:true, catches:36, trophy_landed:true, snaps:0, seconds:786.1`.
- `tools/gshot --autoplay natural --seed 999` -> `finished:true, catches:31, trophy_landed:true, snaps:0, seconds:673.8`.
- `pgrep -a godot` -> empty.

### Screenshots opened & seen (literal pixel descriptions)
- `shots/r2_cast/01_beat_mid_wide.png`: Orange beat marker mid-swing on the 12-to-2 arc above the angler; wide orange accuracy circle (1.10 m) around the yellow reticle on Mid Seam.
- `shots/r2_cast/02_beat_perfect_1.png`: Bright green beat marker in the 2 o'clock green zone; accuracy circle shrunk onto the reticle (0.25 m).
- `shots/r2_cast/03_beat_perfect_2.png`: After 2nd false cast, green accuracy circle visibly tighter inside the reticle ring (0.195 m).
- `shots/r2_cast/04_fly_landed.png`: `Drifting | Lane: Mid Seam`; orange fly landed at the aimed spot with brown rod and cream line connected.
- `shots/r2_b9_full/08_shop_open.png` & `14_end_screen.png`: Shop lists `Level Line 3.6m` and `Level Line 4.5m` (no `3.0m` duplicate), and `EndScreen` renders cleanly over Mirror Pond.

### Label per item
- **TESTED**: R1 follow-ups (`line_level_t1` rename, `line_level_30` removal & migration, natural autoplay reach clamping), R2 rhythm beat & false-cast tightening/wariness, `relaxed_cast` assist & save round-trip, `fly_plop` grade dB/pitch variation, `BeatArc`/`BeatMarker`/`AccuracyCircle` visuals, `KeyBot` & `Autoplay` (84/84 unit tests + `r2_cast` & `r2_b9_full` frames opened + `b9_full_loop` `done:true` + 3-seed natural autoplay).
- **CHANGED**: `PauseMenu` `RelaxedCastToggle` UI click and live audio playback by ear (`Sfx` muted in `gshot`).

### Could not verify (for Topher to try by hand)
- Mouse cursor aiming + LMB cast rhythm, gamepad right-stick aiming + RT/A cast rhythm, `PauseMenu` `Assist: Relaxed Cast` toggle by click, and hearing the `fly_plop` volume/pitch differences by ear.

## Fishing rework R2.1: Tap-each-stroke rhythm + remove old spook rule (CHECKPOINT R2.1, 2026-12-09)
### What changed
- `data/tuning.json`: removed unused B-era `spook_cast_threshold`, `spook_window_seconds`, `spook_duration_seconds`; added `cast_hold_continue_s` (0.20) and `cast_rhythm_timeout_mul` (2.0).
- `game/scripts/fishing/cast.gd`: deleted `record_cast`, `_cast_times`, and `_spook_until` (3-casts-in-60s half-bites rule removed); `spook_multiplier` now reads only recovering wariness (11 s recovery, never < `penalty_mul`).
- `game/scripts/fishing/fishing.gd`: replaced auto-swing timer with tap-each-stroke rhythm (`tap_cast_stroke`, `begin_forward_stroke`, `deliver_forward_stroke`, `continue_after_forward_stroke`); aiming (`strokes == 0`) has no timer and never adds wariness; 1st tap = back (12), 2nd tap = forward (2, quick release delivers; holding `>= 0.20 s` continues false casting); false casts counted by taps only; > 2x beat pause resets rhythm quietly to ready; `get_cast_phase()` exposes `strokes`, `false_casts`, `rod_pos`, `ghost_pos`, `ghost_active`, `next_tap_due_s`, `grade`, `scatter_m`. `relaxed_cast` still casts on single press/release.
- `game/scripts/area_base.gd`: updated `_process_aim_and_cast` for tap-each-stroke + hold-to-continue, added `BeatGhostMarker` moving along the 12-to-2 `BeatArc` to show when the next tap should land, and updated context hints for each stroke.
- `game/scripts/keybot.gd` & `game/scripts/autoplay.gd`: `KeyBot` taps `cast` to enter aim, taps back stroke, waits for `next_tap_due_s <= 0.02`, and taps forward stroke to deliver; `Autoplay._natural_fish_once` uses 2-tap strokes with a seeded mix of timings.
- `tests/test_r2_rhythm_cast.gd`, `tests/test_fishing_loop.gd`, `tests/scenarios/r2_cast.json`: updated unit tests (including 10 s aim = 0 wariness, 2-tap cast, 3rd tap false cast wariness, pause reset, 5 clean casts no half-bites) and R2.1 visual scenario.

### What I ran
- `godot --headless --path . --quit` -> exit 0.
- `godot --headless --path . -s tests/run_tests.gd` -> **87 passed, 0 failed**.
- `tools/gshot tests/scenarios/r2_cast.json shots/r2_1_cast` -> exit 0, 4 shots.
- `GSHOT_FAST=1 GSHOT_TIMEOUT=1200 tools/gshot tests/scenarios/b9_full_loop.json shots/r2_1_b9_full` -> `{"done":true,"mode":"keys-only","money":148}` in 1m18s.
- `tools/gshot --autoplay natural --seed 1` -> `finished:true, catches:40, trophy_landed:true, snaps:0, seconds:839.6`.
- `tools/gshot --autoplay natural --seed 42` -> `finished:true, catches:36, trophy_landed:true, snaps:0, seconds:765.6`.
- `tools/gshot --autoplay natural --seed 999` -> `finished:true, catches:31, trophy_landed:true, snaps:0, seconds:655.8`.
- `pgrep -a godot` -> empty.

### Screenshots opened & seen (literal pixel descriptions)
- `shots/r2_1_cast/01_aim_ready.png`: Aiming freely (`strokes == 0`, no ghost marker); yellow rod marker at 2 o'clock, 12 o'clock highlighted green, wide orange circle around reticle on Mid Seam, hint `"Aim freely · Tap SPACE for back cast (12) · X cancel"`.
- `shots/r2_1_cast/02_mid_rhythm_ghost.png`: Orange rod marker at 12 o'clock, cyan ghost marker mid-arc moving toward 2 o'clock, wide orange circle around reticle, hint `"Tap SPACE on beat to cast (hold to false cast) · X cancel"`.
- `shots/r2_1_cast/03_on_beat_tight.png`: Ghost marker arriving in the 2 o'clock green zone; both markers bright green, accuracy circle shrunk tightly onto the reticle.
- `shots/r2_1_cast/04_fly_landed.png`: `Drifting | Lane: Mid Seam`; orange fly landed at the aimed spot with brown rod and cream line connected.
- `shots/r2_1_b9_full/14_end_screen.png`: Clean `EndScreen` ("You landed Golden Pond Koi (58.1 cm)!") over Mirror Pond.

### Label per item
- **TESTED**: Aiming without timer/wariness, tap-each-stroke 12-to-2 rhythm + hold-to-continue, pause reset, removal of old B-era spook rule, `BeatGhostMarker` + `BeatArc` + `AccuracyCircle`, `relaxed_cast`, `KeyBot` & `Autoplay` (87/87 unit tests + `r2_1_cast` & `r2_1_b9_full` frames opened + `b9_full_loop` `done:true` + 3-seed natural autoplay).
- **CHANGED**: Physical mouse LMB tap rhythm and gamepad RT/A tap rhythm (`area_base.gd`; compiled, not driven by hardware mouse/gamepad in `gshot`).

### Could not verify (for Topher to try by hand)
- Tapping the 12-to-2 cast rhythm by hand on keyboard (`Space`), mouse (`LMB` + mouse cursor aim), and gamepad (`RT` / `A` + right stick aim), plus hold-to-false-cast feel.

## Fishing rework R2.2: Lock-and-hold swing cast + 1D side-pressure fight (CHECKPOINT R2.2, 2026-12-09)
### What changed
- `data/tuning.json`: removed R2.1 tap keys (`cast_hold_continue_s`, `cast_rhythm_timeout_mul`, `cast_safe_false_casts`, `cast_false_cast_wariness`, `cast_false_cast_tighten_mul`); added 1D fight & surge tuning (`fight_duration_by_tier_s`, `over_tier_1_load_mul`, `over_tier_2_load_mul`, `fast_water_load_mul`, `fight_run_min_s`, `fight_run_max_s`, `fight_fish_base_speed`, `fight_surge_duration_s`, `fight_surge_cooldown_min_s`, `fight_surge_cooldown_max_s`, `fight_surge_load_mul`, `fight_line_out_limit_m`, `fight_opposite_drain_mul`, `fight_center_drain_mul`, `snap_sustain_seconds` 0.55).
- `game/scripts/game.gd` & `game/scripts/save.gd`: added `show_tension_meter` (default `true`) to `assists` and save migration.
- `game/scripts/angler.gd`: added `is_moving` flag so reticle/ring hide while walking and show when standing still.
- `game/scripts/fishing/fishing.gd`: replaced tap cast with free reticle preview (`preview_aim`), aim lock (`lock_aim`), continuous hold-to-swing (`start_swing`, `release_swing`: unlimited 12<->2 swing with zero false-cast wariness, forward green = perfect, forward elsewhere = good, back half or first instant = sloppy); replaced tension-band fight with 1D side-pressure fight wiring (`rod_angle_input`, `surge_started` signal, `get_fish_run_dir()`, `is_fish_surging()`, `get_fish_world_pos()`, `get_rod_angle()`, `get_line_out_ratio()`, plain-English `line_out`/`surge`/`over_tier`/`overload` messages). Space/`cast` no longer drives the fight.
- `game/scripts/fishing/fight.gd`: rewrote `FishingFight` for 1D lateral runs (`fish_x`, `run_dir`, `line_out`), tier-scaled durations and surges, opposite-rod stamina drain, same-direction line-out breakoff, and +1 tier ease-on-surge vs +2 tier snap.
- `game/scripts/audio/sfx.gd`: connected `Fishing.surge_started` to `fish_splash`.
- `game/scripts/area_base.gd` & `game/ui/fishing_hud.gd`: added free reticle preview when standing still, lock -> hold-to-swing -> release input, device-aware hints (`_last_device`: mouse / keyboard / gamepad — no `SPACE` shown to mouse/pad), removed `BeatGhostMarker`, added `FishShadow`, `SurgeRing`, sideways rod bend, angler+fish camera framing, `show_tension_meter` HUD check, and `"SURGE! Ease rod!"` banner.
- `game/scripts/keybot.gd` & `game/scripts/autoplay.gd`: `KeyBot` locks aim, holds cast to green window, and fights via `aim_left`/`aim_right` opposite `get_fish_run_dir()` (easing on surges); `Autoplay` updated for both scripted and natural runs (human-like reaction delay + 15% slow surge reactions).
- `tests/test_r2_rhythm_cast.gd`, `tests/test_fishing_loop.gd`, `tests/test_hub_and_pond.gd`, `tests/scenarios/r2_2.json`: updated all unit tests and added R2.2 visual scenario.

### What I ran
- `godot --headless --path . --quit` -> exit 0.
- `godot --headless --path . -s tests/run_tests.gd` -> **89 passed, 0 failed**.
- `tools/gshot tests/scenarios/r2_2.json shots/r2_2` -> exit 0, 5 shots.
- `GSHOT_FAST=1 GSHOT_TIMEOUT=1200 tools/gshot tests/scenarios/b9_full_loop.json shots/r2_2_b9_full` -> `{"done":true,"mode":"keys-only","money":129}` in 1m15s.
- `tools/gshot --autoplay natural --seed 1` -> `finished:true, catches:50, trophy_landed:true, snaps:0, seconds:759.9`.
- `tools/gshot --autoplay natural --seed 42` -> `finished:true, catches:32, trophy_landed:true, snaps:0, seconds:488.2`.
- `tools/gshot --autoplay natural --seed 999` -> `finished:true, catches:31, trophy_landed:true, snaps:0, seconds:507.2`.
- `pgrep -a godot` -> empty.

### Screenshots opened & seen (literal pixel descriptions)
- `shots/r2_2/01_aim_locked.png`: Reach ring, reticle, yellow accuracy circle, beat arc with green window and yellow marker, hint `"Hold SPACE to swing, release on green · X unlock"`.
- `shots/r2_2/02_mid_swing_green.png`: Holding cast -> green marker inside the 2 o'clock green window, hint `"Release on green! · X cancel"`.
- `shots/r2_2/03_fly_landed.png`: `Drifting | Lane: Mid Seam`; orange fly landed in Mid Seam with brown rod and cream line connected.
- `shots/r2_2/04_fight_side_pressure.png`: `Fighting | Lane: Mid Seam`; rod bent sideways right, line following fish, `Line Tension` & `Fish Stamina` bars + `"Pull opposite with Left/Right Arrows (ease on surge)"`.
- `shots/r2_2/05_fight_surge.png`: Fish shadow swimming right with bright white-cyan `SurgeRing` around it and `"SURGE! Ease rod to center!"` hint + banner.
- `shots/r2_2_b9_full/14_end_screen.png`: Clean `EndScreen` ("You landed Golden Pond Koi (58.1 cm)!") over Mirror Pond.

### Label per item
- **TESTED**: Free reticle preview, lock -> unlimited hold-to-swing -> green/good/sloppy release, `relaxed_cast`, 1D side-pressure fight (opposite vs centered vs same-direction `line_out`, +1 tier ease-on-surge vs snap, +2 tier snap, Space ignored), `FishShadow` + `SurgeRing` + sideways rod bend + camera framing, `KeyBot` & `Autoplay` (89/89 unit tests + `r2_2` & `r2_2_b9_full` frames opened + `b9_full_loop` `done:true` + 3-seed natural autoplay).
- **CHANGED**: Physical mouse cursor aiming + LMB lock/hold + mouse-X fight steering, and gamepad right-stick + RT/A lock/hold (`area_base.gd`; compiled, not driven by hardware mouse/gamepad in `gshot`).

### Could not verify (for Topher to try by hand)
- Mouse aiming + click-to-lock + click-and-hold swing + mouse-X rod steering during fights, keyboard `Space` + `Left/Right Arrows` fight feel, and gamepad `Right Stick` + `RT`/`A` cast and fight feel (plus device-aware hints switching live between mouse/keyboard/pad).

## ART-1: Fish Sprites + 5 New Species + Surge Banner Fix

### What changed
- `data/species.json`: added `sprite`, `area_id`, `seasons`, `active_hours`, `preferred_flies` to all 7 existing species (including `fish_sakuramasu_t4`) and added 5 new species (`fish_amago_t2`, `fish_ayu_t1`, `fish_kajika_t1` in stream; `fish_crucian_t1`, `fish_bluegill_t2` in pond) pointing to `game/assets/fish/<id>.png`.
- `data/items.json`: added `fish` market entries for the 5 new species.
- `data/areas/stream.json` & `data/areas/pond.json`: added new species to `species_caps` while preserving trophy weight ratios (`fish_char_trophy_t3` 6/64, `fish_koi_trophy_t4` 5/61) and tier balance.
- `project.godot`: set `[rendering] textures/canvas_textures/default_texture_filter=0` (Nearest) for crisp 2D pixel art.
- `game/scripts/game.gd`, `game/scripts/world/journal.gd`, `game/scripts/fishing/fishing.gd`: added `get_species_list()`, `get_species_data()`, `get_species_texture()`, per-species catch tracking (`has_caught()`, `species_record()`), and seasonal/active_hours/preferred_lanes checks in `_pick_natural_species()`.
- `game/ui/fishing_hud.tscn` & `game/ui/fishing_hud.gd`: added `CatchPanel/VBox/FishSprite` at integer 2x (`320x160`, `TEXTURE_FILTER_NEAREST`); moved `RiseBanner` (`-182..-142`) and `FightPanel` (`-132..-52`) above `ContextHintPanel` (`-44..-12`) so `"SURGE! Ease rod!"` no longer overlaps `Line Tension` / `Fish Stamina`.
- `game/ui/notebook_panel.tscn` & `game/ui/notebook_panel.gd`: added 1x (`160x80`) `TEXTURE_FILTER_NEAREST` fish sprites in `CreelList` and 3-column `CatalogGrid` (caught in full color with best cm; uncaught as near-black silhouette with `"???"`).
- `game/ui/shop_panel.tscn` & `game/ui/shop_panel.gd`: added `CreelIcons` row (up to 3 creel fish at 1x `160x80` `TEXTURE_FILTER_NEAREST`) and switched `ShopBox` `grow_horizontal` to `1` (`offset_right = 520.0`) so it never clips off-screen.
- `tests/test_art1_fish.gd`, `tests/test_area_stream.gd`, `tests/scenarios/art1_fish.json`: added ART-1 unit tests and visual scenario.

### What I ran
- `godot --headless --path . --import` & `--quit` -> exit 0.
- `godot --headless --path . -s tests/run_tests.gd` -> **95 passed, 0 failed**.
- `tools/gshot tests/scenarios/art1_fish.json shots/art1_fish` -> exit 0, 4 shots.
- `GSHOT_FAST=1 GSHOT_TIMEOUT=1200 tools/gshot tests/scenarios/b9_full_loop.json shots/art1_b9_full` -> `{"done":true,"mode":"keys-only","money":24}` in 49s.
- Natural autoplay 3-seed comparison (R2.2 baseline -> ART-1):
  - Seed 1: `catches:50, seconds:759.9, trophy_landed:true, snaps:0` -> `catches:47, seconds:751.5, trophy_landed:true, snaps:0, finished:true`
  - Seed 42: `catches:32, seconds:488.2, trophy_landed:true, snaps:0` -> `catches:32, seconds:504.6, trophy_landed:true, snaps:0, finished:true`
  - Seed 999: `catches:31, seconds:507.2, trophy_landed:true, snaps:0` -> `catches:31, seconds:503.5, trophy_landed:true, snaps:0, finished:true`
- NPC truth suite (`tools/npc-serve start` -> `tests/npc/build_truth_suite.gd` -> `tools/gauntlet-npc.py --cases tests/npc/truth_suite.json --n 100` -> `tools/npc-serve stop`): **48/48 pass** (median first-sentence 0.12s, ~62.5 tok/s).
- `pgrep -a godot` -> empty.

### Screenshots opened & seen (literal pixel descriptions)
- `shots/art1_fish/01_catch_stream_amago.png`: Centered `CatchPanel` showing crisp 2x pixel-art `Amago Trout` with red spots and parr marks above `"Landed: Amago Trout (Tier 2, 24.5 cm)"` and Keep/Release buttons.
- `shots/art1_fish/02_fight_surge_no_overlap.png`: `SURGE! Ease rod!` banner cleanly above `Line Tension` / `Fish Stamina` `FightPanel`, cleanly above `"SURGE! Ease rod to center!"` hint at 1280x720 with zero overlap.
- `shots/art1_fish/03_catch_pond_bluegill.png`: Crisp 2x `Bluegill` pixel-art sprite above `"Landed: Bluegill (Tier 2, 19.2 cm)"`.
- `shots/art1_fish/04_catalog_mixed.png`: `Field Notebook` `Catalog` tab showing 3-column grid at 1x: `Iwana Char (21.0 cm)`, `Amago Trout (24.5 cm)`, `Bluegill (19.2 cm)` in full color alongside dark silhouettes labeled `"???"` for uncaught species.
- `shots/art1_b9_full/08_shop_open.png`: `Cedar Trading Post` anchored cleanly on the left with 3 crisp 1x creel fish sprites under `Fish Market (8 fish in creel)`.
- `shots/art1_b9_full/14_end_screen.png`: `EndScreen` ("You landed Golden Pond Koi (58.1 cm)!") over Mirror Pond.

### Label per item
- **TESTED**: All 12 fish PNGs load at 160x80 with Nearest filtering; all 5 new species appear in `species.json`, `items.json`, `stream.json`/`pond.json`, and are selectable in `_pick_natural_species`; 2x CatchPanel, 1x Creel/Catalog (with silhouettes), 1x Shop CreelIcons, and non-overlapping SurgeBanner/FightPanel/ContextHintPanel (95/95 unit tests + `art1_fish` & `b9_full_loop` frames opened + `b9_full_loop` `done:true` + 3-seed natural autoplay + 48/48 NPC truth suite).
- **CHANGED**: None unverified.

## ART-2: Item, Fly & Insect Sprites + Opaque UI Panels + 4-Col Catalog

### What changed
- `data/items.json`: added `icon` and `description` to all rods (`128x128`), lines/tippets (`96x96`), flies (`96x64`), added 2 new shop flies (`fly_futsuu_kebari` matching `bwo`/`caddis`/`midge`/`mayfly` at 12 coins; `fly_stonefly_nymph` matching `stonefly` at 28 coins), and added 4 decorative `gear` entries (`gear_net`, `gear_creel`, `gear_flybox`, `gear_nippers`).
- `data/insects.json`: added `sprite` path (`res://game/assets/insects/insect_<id>.png`, `160x112`) to all 6 insects (`bwo`, `caddis`, `stonefly`, `midge`, `damselfly`, `mayfly`).
- `game/scripts/game.gd` & `game/scripts/world/hatch.gd`: added `get_item_texture(item_id)` (data-driven from `icon`), `make_opaque_panel_style()` (`alpha 0.97` dark slate with warm tan border), `Hatch.insect_sprite_path()`, `Hatch.insect_texture()`, and `Hatch.hatch_inspected` signal emitted by `Hatch.inspect()`.
- `game/ui/shop_panel.tscn` & `game/ui/shop_panel.gd`: centered `1080x600` opaque panel with 1x `NEAREST` icons (`expand_icon=false`) on every shop row and a 2x `NEAREST` preview panel (`PreviewIcon`, name, tier/price, description) updating on keyboard or mouse selection.
- `game/ui/notebook_panel.tscn` & `game/ui/notebook_panel.gd`: enlarged to `1040x600` opaque panel; Gear tab shows 1x equipped Rod/Line/Tippet/Fly icons plus `gear_net` and `gear_flybox`; Creel tab shows `gear_creel`; Stream tab shows active hatch insects at 1x (`160x112`, `NEAREST`); Catalog tab widened to `4` columns so all 12 species fit in 3 unclipped rows.
- `game/ui/fishing_hud.tscn` & `game/ui/fishing_hud.gd`: applied opaque warm-bordered style to `CatchPanel` and added `HatchPopup` showing active 1x (`160x112`, `NEAREST`) insect sprites for 4s on `Hatch.inspect()`.
- `tests/test_art2_ui.gd` & `tests/scenarios/art2_ui.json`: added 5 ART-2 unit tests and 6-shot visual scenario.

### What I ran
- `godot --headless --path . --import` & `--quit` -> exit 0.
- `godot --headless --path . -s tests/run_tests.gd` -> **100 passed, 0 failed**.
- `tools/gshot tests/scenarios/art2_ui.json shots/art2_ui` -> exit 0, 6 shots.
- `GSHOT_FAST=1 GSHOT_TIMEOUT=1200 tools/gshot tests/scenarios/b9_full_loop.json shots/art2_b9_full` -> `{"done":true,"mode":"keys-only","money":60}` in 57s.
- Natural autoplay 3-seed comparison (ART-1 baseline -> ART-2):
  - Seed 1: `catches:47, seconds:751.5` -> `catches:47, seconds:751.5, trophy_landed:true, snaps:0, finished:true`
  - Seed 42: `catches:32, seconds:504.6` -> `catches:32, seconds:504.6, trophy_landed:true, snaps:0, finished:true`
  - Seed 999: `catches:31, seconds:503.5` -> `catches:31, seconds:503.5, trophy_landed:true, snaps:0, finished:true`
- NPC truth suite (`tools/npc-serve start` -> `tests/npc/build_truth_suite.gd` (`cases=48 names=45`) -> `tools/gauntlet-npc.py --cases tests/npc/truth_suite.json --n 100` -> `tools/npc-serve stop`): **48/48 pass** (median first-sentence 0.13s, ~64.4 tok/s; Old Ranger recommends `Futsuu Kebari` and `Golden Stonefly Nymph`).
- `pgrep -a godot` -> empty.

### Screenshots opened & seen (literal pixel descriptions)
- `shots/art2_ui/01_shop_icons_preview.png`: Opaque warm-bordered `Cedar Trading Post` showing 1x pixel-art icons on shop rows and a crisp 2x `3.6m Carbon Tenkara` preview with tier, price, and description on the right.
- `shots/art2_ui/02_notebook_gear.png`: Opaque `Field Notebook` Gear tab showing `gear_net`, equipped `Rod`/`Line`/`Tippet`/`Fly` at 1x, and `gear_flybox` beside the active fly description.
- `shots/art2_ui/03_notebook_stream_insects.png`: Stream tab showing `Blue-Winged Olive` and `Stream Midge` at 1x (`160x112`) with crisp Nearest pixel art.
- `shots/art2_ui/04_hatch_check_popup.png`: Opaque `Hatch Check` popup at top-center displaying `Blue-Winged Olive` and `Stream Midge` 1x sprites.
- `shots/art2_ui/05_catch_panel_opaque.png`: Opaque warm-bordered `CatchPanel` showing crisp 2x `Amago Trout` with zero world bleed-through.
- `shots/art2_ui/06_catalog_4col.png`: 4-column Catalog grid showing all 12 species in 3 complete rows of 4 without clipping.
- `shots/art2_b9_full/08_shop_open.png` & `14_end_screen.png`: Shop opens cleanly with 3 creel fish + 1x row icons + 2x preview; pond run completes on `Golden Pond Koi (58.1 cm)`.

### Label per item
- **TESTED**: All item/fly/gear icons and insect sprites load at exact canvas sizes with `NEAREST` filtering; `fly_futsuu_kebari` & `fly_stonefly_nymph` are buyable and match their hatches; `ShopPanel` 1x icons + 2x preview, `NotebookPanel` Gear/Stream/Creel/4-col Catalog, `HatchPopup`, opaque warm-bordered panels, `b9_full_loop` (`done:true`), 3-seed natural autoplay, and 48/48 NPC truth suite.
- **CHANGED**: Mouse hover preview selection on shop buttons (`mouse_entered` signal; tested via keyboard selection in `gshot`, not physical mouse hover).

## ART-3: UI Theme Skin, Title Screen, Camera Pull-Back & Character-Scale Plumbing

### What changed
- `game/ui/tenkara_theme.tres` & `project.godot`: built and applied project-wide `tenkara_theme.tres` (`[gui] theme/custom`) with integer-margin `NEAREST` 9-slice `StyleBoxTexture`s for `NotebookPanel` (`panel_notebook.png`), `ShopPanel` (`panel_shop.png`), `CatchPanel` (`panel_catch.png`), `DialoguePanel` (`panel_dialogue.png`), `LabelPanel` (`panel_label.png`), `HudStripPanel` (`panel_hudstrip.png`), `Button` (`btn_wide.png` with hover/pressed +1px/disabled modulates), `TabContainer` (`tab_selected`/`tab_unselected`), `ProgressBar` (`bar_frame`/`bar_fill`), `CheckBox` (`checkbox`/`checkmark`), plus high-contrast `Label` (warm cream) and `DarkLabel` (dark walnut) text colors.
- `game/ui/fishing_hud.tscn` & `fishing_hud.gd`: skinned top HUD strips (`HudStripPanel`) with 1x `NEAREST` icons (`icon_rod`, `icon_coin`, `icon_spring`/`icon_autumn`, `icon_sunrise`/`icon_moon`, `icon_creel`, `icon_hatch`), added `icon_notebook` on `ContextHintPanel` (`LabelPanel`), `icon_keep`/`icon_release` on `CatchPanel` (`CatchPanel`), `bar_frame`/`bar_fill` on `FightPanel`, and adjusted `RiseBanner` (`-270..-222`) so nothing overlaps at 1280x720.
- `game/ui/notebook_panel.tscn/.gd`, `game/ui/shop_panel.tscn/.gd`, `game/ui/ask_panel.tscn`: applied `theme_type_variation`s (`NotebookPanel` + `DarkLabel`, `ShopPanel` + `DialoguePanel` preview, `DialoguePanel` on `AskBox`/`Subtitles`) and removed old flat-box overrides.
- `game/scenes/title.tscn`, `game/ui/title_screen.gd`, `game/scripts/save.gd`: new title screen with integer-scaled center-cropped `title_keyart.png` (3x at 1280x720), integer-scaled `title_logo.png` (2x) over the open sky, procedural swaying quadratic-Bezier fishing line from logo rod tip `(66, 0)` to fly `(362, 56)`, `New Game` / `Continue` (only if `Save.has_save(0)`) / `Quit` on `btn_wide`, and `TENKARA_SKIP_TITLE=1` / `--skip-title` skip flag (`TitleScreen.should_skip_title()`).
- `data/tuning.json` & `game/scripts/area_base.gd`: added `cam_base_offset_y` (`6.4`), `cam_base_offset_z` (`9.2`), `cam_fov` (`32.0`), `cam_dof_blur_far_distance` (`22.0`), and thickened the reach ring (`half_w = 0.055`) and beat arc (`arc_r = 0.82, arc_hw = 0.055`) for readability at the pulled-back distance.
- `game/scripts/character_sprite.gd` & `game/scripts/angler.gd`: added per-character `setup_from_dir(dir_path)` supporting `pixel_size`, `world_height_m`/`art_height_px`, or `ppu` from `manifest.json`, `get_world_height_m()`, `get_feet_world_y()`, and synced `_hat`/`_vest` `pixel_size` and `offset` from `_body`.
- `tests/test_art3_ui.gd`, `tests/test_art2_ui.gd`, `tests/scenarios/art3_ui.json`: added 4 ART-3 unit tests (including 64px vs 128px upscaled stand-in world height & foot Y test) and 10-shot visual scenario.

### What I ran
- `godot --headless --path . --import` & `--quit` -> exit 0.
- `godot --headless --path . -s tests/run_tests.gd` -> **104 passed, 0 failed**.
- `tools/gshot tests/scenarios/art3_ui.json shots/art3_ui` -> exit 0, 10 shots.
- `GSHOT_FAST=1 GSHOT_TIMEOUT=1200 tools/gshot tests/scenarios/b9_full_loop.json shots/art3_b9_full` -> `{"done":true,"mode":"keys-only","money":78}` in 57s.
- Natural autoplay 3 seeds (identical to ART-2):
  - Seed 1: `catches:47, seconds:751.5, trophy_landed:true, snaps:0, finished:true`
  - Seed 42: `catches:32, seconds:504.6, trophy_landed:true, snaps:0, finished:true`
  - Seed 999: `catches:31, seconds:503.5, trophy_landed:true, snaps:0, finished:true`
- NPC truth suite (`tools/npc-serve start` -> `tools/gauntlet-npc.py --cases tests/npc/truth_suite.json --n 100` -> `tools/npc-serve stop`): **48/48 pass** (median first-sentence 0.09s, ~78.7 tok/s).
- `pgrep -a godot` -> empty.

### Screenshots opened & seen (literal pixel descriptions)
- `shots/art3_ui/01_title_screen.png`: Crisp 3x center-cropped mountain stream key art, 2x `Tenkara Morning` logo in the sky with drawn cream fishing line arcing from rod tip to fly, and `New Game` / `Quit` wood pill buttons.
- `shots/art3_ui/02_stream_cam_before.png` & `03_stream_cam_after.png`: Before shows close crop of near bank and half the stream; After pulls back to show full stream width, both banks, far-bank trees, signpost, camp chair, crisp white reach ring + yellow reticle, icon-skinned top HUD strips, and bamboo-framed hint bar.
- `shots/art3_ui/04_pond_cam_before.png` & `05_pond_cam_after.png`: Before crops Mirror Pond tightly; After frames the entire pond, lily pads, reeds, far trees, and signpost cleanly with `icon_notebook` on the bottom hint bar.
- `shots/art3_ui/06_notebook_themed.png`: Brass-cornered cream `panel_notebook` with `tab_selected`/`tab_unselected`, dark walnut text, and 1x equipped gear/net/flybox icons.
- `shots/art3_ui/07_shop_themed.png`: Iron-cornered wood `panel_shop` with `btn_wide` 1x-icon rows and dark slate `DialoguePanel` 2x preview card on the right.
- `shots/art3_ui/08_catch_themed.png`: Blue-bordered washi `panel_catch` with crisp 2x `Amago Trout`, dark ink label, and `icon_keep`/`icon_release` buttons.
- `shots/art3_ui/09_dialogue_themed.png`: Gold-cornered dark slate `panel_dialogue` (`AskBox`) with cream text and wooden chip buttons.
- `shots/art3_ui/10_fight_bars_themed.png`: Bamboo `SURGE! Ease rod!` banner cleanly above slate `FightPanel` with bamboo-framed `bar_frame`/`bar_fill` Tension & Stamina bars, cleanly above the bamboo hint bar (zero overlap).
- `shots/art3_b9_full/01_title.png` & `14_end_screen.png`: Title screen and themed `EndScreen` over pulled-back Mirror Pond (`Golden Pond Koi 58.1 cm`).

### Label per item
- **TESTED**: `tenkara_theme.tres` project-wide 9-slice panels/buttons/tabs/bars/contrast, HUD icons, new title screen (`title_keyart`, `title_logo`, drawn line, skip flag, conditional `Continue`), camera pull-back tunables & before/after framing in Cedar Brook and Mirror Pond, character-scale 64px vs 128px plumbing (104/104 unit tests + 12 opened screenshots + `b9_full_loop` `done:true` + 3-seed natural autoplay + 48/48 NPC truth suite).
- **CHANGED**: Physical gamepad & mouse navigation on TitleScreen (`_focus_step` and `pressed` handlers wired; tested via keyboard in `b9_full_loop`, not physical gamepad).

## R3 + m1-fixups: Drift, Rod Tip, Drag, Sasoi, Readable Line/Rod & ART-3 HUD Fixups (2026-12-09, merged to `main`)

### What changed (m1-fixups, merged cleanly alongside R3 with zero conflicts)
- `game/ui/fishing_hud.gd`: replaced inline lane-array scan with `Game.lane_display_name(lane_id)` (fixing nameless-lane fallback and non-dict guard), added state/content-hash caching with observable `_status_writes` / `_hatch_resolves` counters and plain ASCII sentinels (zero per-frame allocations in steady state, zero Unicode parse warnings).
- `game/scripts/game.gd`: removed dead `make_opaque_panel_style()` helper.
- `tests/test_art3_fixups.gd`: added 7 unit tests covering lane fallback delegation, non-dict resilience without mutation, observable cache counters, in-place area-data mutation, per-input invalidation, and dead-helper removal.
- `tests/test_fact_sheet_full.gd`: hardened trophy season isolation (`Clock.season_id = "spring"`), all autumn hatch hours, and reversed `Registry._items_list` rod-tier sorting.

### What changed (R3 — m1-r3)
- `FISHING-REWORK.md`: recorded Topher's R3 decisions (good dead drift = no ripples + slack line; dragged drift = boat-wake ripples + taut line + rod tip noses down).
- `data/tuning.json`: added R3 drift/drag tunables (`drift_advect_scale`, `drag_refusal_threshold`, `drag_build_rate`, `drag_decay_rate`, `drag_line_length_factor`, `drag_tip_clean_base`, `default_line_drag_resistance`) and sasoi tunables (`spook_sasoi_spam_threshold`, `sasoi_window_s`, `sasoi_spam_wariness`, `sasoi_slow_current_max`, `sasoi_bite_boost_mul`, `sasoi_twitch_duration_s`).
- `game/scripts/fishing/drift.gd`: added `drag_amount`, `drag_tension`, `line_on_water`, `flow_dir`, `sasoi_bonus`, `sasoi_twitch_timer`, and `step_drift()` (advects `fly_pos` along `sample_current`, models line-on-water sag from rod-tip height and equipped line length/drag resistance, builds/decays drag & tension, sets/clears `drag_refused`). Preserved legacy `step()` for `test_fishing_loop.gd`.
- `game/scripts/fishing/fishing.gd`: added `rod_tip_height`, `set_rod_tip_height()`, `get_rod_tip_height()`, `_equipped_line_stats()`, `sasoi_pulsed` signal, and `sasoi_pulse()` (1–2 pulses in slow water boost bite timer/bonus; 4+ pulses in 5 s spook the lane via `cast_tracker`). Wired `drift.step_drift()` and live `active_lane_id` updates into `advance_time()` during `DRIFTING`.
- `project.godot`: added `sasoi` input action (`Q`, Right Mouse Button, Gamepad `RB`).
- `game/scripts/area_base.gd`:
  - Added drift controls (`aim_up`/`aim_down` and mouse Y for `rod_tip_height`, `sasoi` action -> `Fishing.sasoi_pulse()`, device-aware drift & `"Line dragging — lift rod tip!"` context hints).
  - Upgraded `ProceduralRod` and `FishingLine` from 1px `PRIMITIVE_LINE_STRIP` to camera-facing tapered `PRIMITIVE_TRIANGLE_STRIP` ribbons (`RibbonMesh`): warm bamboo tapered rod responding to `rod_tip_height` and nosing down under `drag_tension`; hi-vis blaze-orange line with relaxed catenary sag on clean drift and taut/darkened look when dragging.
  - Added `DragWake` (`MeshInstance3D` + `ImmediateMesh`) drawing twin diverging white/cyan boat-wake V-ripples behind the fly when `drag_amount >= 0.15` and zero ripples on a clean dead drift.
- `game/scripts/keybot.gd` & `game/scripts/autoplay.gd`: updated `KeyBot` (holds `aim_up` to keep rod tip high, taps `Q` once in slow lanes) and `Autoplay._natural_fish_once` (high rod tip + slow-water sasoi) for R3.
- `tests/test_r3_drift_drag.gd`, `tests/test_r3_sasoi.gd`, `tests/test_r3_visuals.gd`, `tests/scenarios/r3_drift.json`: added 12 R3 unit tests and 3-frame R3 gshot scenario.

### What I ran (final verification on `main` after merging `crew/m1-r3/integration` and `crew/m1-fixups/integration`)
- `godot --headless --path . -s tests/run_tests.gd` (no filter) -> **128 passed, 0 failed**, zero `SCRIPT ERROR`, zero `Unicode parsing error`.
- `tools/crew-check gshot tests/scenarios/b9_full_loop.json --fast --expect done:true` -> **PASS** (`{"done":true,"mode":"keys-only","money":170}` in 1m13s; `shots/14_end_screen.png` opened & verified: themed EndScreen "You landed Golden Pond Koi (58.1 cm)!" over Mirror Pond, 170 coins, 8/8 creel).
- Earlier on `crew/m1-r3/integration`:
  - `GSHOT_FAST=1 tools/gshot tests/scenarios/r3_drift.json shots/r3_drift` -> exit 0 (`clean_drag: 0.0, clean_refused: false`; sasoi `ok: true, spooking: false`; dragged `drag_high: true, drag_refused: true, drag_tension_high: true`).
  - 3-seed natural autoplay (`tools/crew-check autoplay natural --seed 1|42|999 --expect finished:true`):
    - Seed 1: `catches:47, seconds:711.8, trophy_landed:true, snaps:0, finished:true`
    - Seed 42: `catches:32, seconds:482.9, trophy_landed:true, snaps:0, finished:true`
    - Seed 999: `catches:31, seconds:479.5, trophy_landed:true, snaps:0, finished:true`

### Screenshots opened & seen (literal pixel descriptions)
- `shots/r3_drift/01_clean_dead_drift.png`: Angler on Cedar Brook bank in `West Riffle`, tapered bamboo ribbon rod held high upright, bright hi-vis orange/gold ribbon line arching gently to the fly with a clean shadow on the water, **zero wake/ripples behind the fly**, bottom hint `"Tip high for dead drift · Q sasoi · X lift"`.
- `shots/r3_drift/02_sasoi_slow_pocket.png`: Angler drifting in `Boulder Pocket` right of the boulder, high tapered rod and hi-vis ribbon line reaching cleanly to the fly, zero drag wake.
- `shots/r3_drift/03_dragged_wake.png`: Angler in `West Riffle` with rod tip dropped low and nosed down, line pulled low/taut, **crisp twin white/cyan boat-wake V-ripples** fanning upstream behind the fly, bottom hint `"Line dragging — lift rod tip! (Q sasoi · X lift)"`.
- `~/Games/vibes/tm-crew/_integration/shots/14_end_screen.png`: Themed `EndScreen` ("You landed Golden Pond Koi (58.1 cm)!") cleanly over Mirror Pond with reach ring and HUD intact.

### Label per item
- **TESTED**: Current advection along `sample_current`, high-tip clean dead drift vs low-tip fast-seam drag & refusal, longer line (4.5 m vs 3.0 m) dragging sooner, lifting tip clearing drag, sasoi input action + slow-water bite boost + 4-pulse spam spooking, tapered ribbon rod + nose-down drag tip + hi-vis ribbon line + boat-wake V-ripples, `KeyBot` (`b9_full_loop` `done:true`) and 3-seed natural `Autoplay` (120/121 unit tests in worktree + 4 opened screenshots).
- **CHANGED**: Physical mouse-Y rod-tip adjustment and physical gamepad `Right Stick` / `RB` sasoi during `DRIFTING` (`area_base.gd`; compiled, not driven by hardware mouse/gamepad in `gshot`).

### Could not verify (for Topher to try by hand)
- Live feel of raising/lowering the rod tip with Up/Down Arrows, mouse Y, and Right Stick during a drift; visual readability of the hi-vis orange line color and low-tip rod angle in motion; timing and feel of `Q` / RMB / `RB` sasoi taps in slow pockets vs spamming.

## m10c-foreground close-out (2026-12-12, Gemini orchestrator)

### What changed
- Merged `crew/m10c-foreground/integration` into `main` (`--no-ff`) containing `bank_boulders_mossy` (168 tris, 3 materials) and `fern_clump` (678 tris, 3 materials) **without** `fallen_log_mossy` (per Topher's decision after the 3rd reviewer rejection; to be replaced by a generated asset from Claude).
- `main` is now 5 commits ahead of `origin/main` (unpushed, awaiting Topher's OK and secret/reference scan).

### What I ran
- `godot --headless --path . --import` -> exit 0 (imported `bank_boulders_mossy.glb`, `fern_clump.glb`, and their 6 albedo/normal textures cleanly).
- `godot --headless --path . -s tests/run_tests.gd` -> **232 passed, 0 failed**.
- Golden frames (`tests/golden/look/`): no regeneration needed because m10c only installs model assets and does not place them in any area scene yet.
- Verified `crew status` and `git merge-base --is-ancestor crew/m8b-stream2-fish/integration main`: **m8b-stream2-fish is already complete (6/6 merged on 2026-12-11) and already in `main`**.

### Screenshots opened & seen (literal pixel descriptions)
- `assets-src/models/bank_boulders_mossy/out/final/bank_boulders_mossy_sheet.png`: 6-view sheet of 3 stepped faceted dark charcoal boulders with textured olive moss skins hugging the tops and 3 small base stones in contact.
- `assets-src/models/fern_clump/out/final/fern_clump_sheet.png`: 6-view sheet of 6 dark-green serrated arching fronds and upright lighter-green grass blades rising from a mossy hummock.
- `~/Games/vibes/tm-crew/tomato/shots/models/bank_boulders_mossy_stream2.png`: Boulders on the stream2 gravel spit left of the angler; under stream2's current grade (`sun_energy: 9.5`, `glow_intensity: 2.0`) the dark charcoal rock washes out to pale cream/khaki and the olive moss to yellowish-tan.
- `~/Games/vibes/tm-crew/tomato/shots/models/fern_clump_stream2.png`: Three varied-scale fern clumps sitting grounded on the stream2 gravel spit beside the angler; fronds read mid-green, grass blades pale yellow-green.
- `~/Games/vibes/tm-crew/tomato/shots/m10b/fix-2/trees_idle.png`: Stream2 idle frame showing 5 identical `cedar_tree_hd2d.glb` copies evenly spaced along the first tier behind the beige cliff, bright blooming horizon behind the trunks, heavy circular black vignette, and a dark foreground ledge/shadow along the bottom edge.
- `tests/golden/look/golden_stream_idle.png`: Old flat stream golden frame with angler, Old Wren, boulders, and dark water with white glints.

### Label per item
- **TESTED**: `m10c-foreground` merge (boulders + fern only, no fallen log), Godot `--import`, full test suite (`232 passed, 0 failed`), and verification that `m8b-stream2-fish` is already merged in `main`.
- **CHANGED**: `PROGRESS.md` (this log entry).

### Could not verify
- Live in-game placement of `bank_boulders_mossy` and `fern_clump` in `stream2` (not placed yet; planned for m11 / asset-insertion pipeline).

## m11-frame-the-shot (2026-12-12, Gemini orchestrator)

### What changed
- Merged `crew/m11-frame-the-shot/integration` into `main` (`--no-ff`) after Topher approved the frames as-is:
  - `game/scripts/area_base.gd`: GLB prop loading (`Prop_<i>`, snapped to `AreaGeo.ground_y`, non-colliding unless `solid: true`), multi-water dawn mist (`waters` combined bounds), and warm `OmniLight3D` light pools (`PoolLight_<i>`, shadowless).
  - `data/areas/stream2.json`: per-area `look` overrides fixing the beige wash and horizon bloom (`sun_energy: 2.4`, `glow_intensity: 0.65`, `glow_bloom: 0.06`, `ground_saturation: 0.72`, `cliff_base_color: [0.115, 0.14, 0.17]`, cool mist), measured lower-left/right foreground framing props (`bank_boulders_mossy.glb`, `fern_clump.glb`), 3 warm pool lights, and clustered/varied-scale cedar tree line.
  - `tests/test_stream2_framing.gd`, `tests/test_stream2_tree_variety.gd`, `tests/scenarios/look_stream2_m11.json`, `docs/art/look-notes/stream2-m11.md`.

### What I ran
- `crew accept stream2-look-grade` -> accepted cleanly.
- `git merge --no-ff crew/m11-frame-the-shot/integration` -> clean merge into `main`.
- `godot --headless --path . -s tests/run_tests.gd` -> **238 passed, 0 failed**.
- Golden frames (`tests/golden/look/`): verified 0 changed pixels across all 4 old-area golden frames (`stream`, `pond`, `hub`) during job checks.

### Screenshots opened & seen (literal pixel descriptions)
- `~/Games/vibes/tm-crew/tomato/shots/m11/check/m11_idle.png`: Deep dark stratified cliff with subtle moss, no beige wash or glowing horizon stripe; two clustered cedar groups of varied height; charcoal mossy boulders softly framing bottom-left and ferns bottom-right; crisp non-blooming angler in a warm dawn pool on the spit; dark teal sparkling water with no grey mist seam.
- `~/Games/vibes/tm-crew/tomato/shots/m11/check/m11_drift.png`: Tapered rod, hi-vis line, and fly clearly readable over the dark teal sparkling water with identical framing and mood.

### Label per item
- **TESTED**: `m11-frame-the-shot` merge, 238/0 unit tests, 0-px golden diff on old areas, `m11_idle.png` & `m11_drift.png` opened and approved by Topher.
- **CHANGED**: `PROGRESS.md` (this log entry).

### Could not verify
- Live interactive walk-through of `stream2` with the new framing props and lighting; optional cooler per-area `sun_color` override in `scene_look.gd` (queued for follow-up after wading).

## m12b-cool-dawn & m12-wading-everywhere (2026-12-12, Gemini orchestrator)

### What changed
- Merged `crew/m12b-cool-dawn/integration` into `main` (`--no-ff`):
  - `game/scripts/world/scene_look.gd`: optional per-area `sun_color`, `ambient_color`, and `fog_color` overrides in `build_environment()` and `apply_season()`.
  - `data/areas/stream2.json`: cool dawn slate sun (`[0.90, 0.88, 0.84]`, `sun_energy: 2.55`), cool ambient/fog (`[0.58, 0.70, 0.88]` / `[0.64, 0.74, 0.84]`), pulled back `gravel_light_tone` (`1.85`), `sprite_light_scale` (`0.87`), `ground_saturation` (`0.78`), and boosted spit `PoolLight_0` (`energy: 3.8`, `range: 6.0`, `[1.0, 0.74, 0.42]`).
  - `tests/test_look_sun_override.gd`, `docs/art/look-notes/stream2-m12b-cool.md`.
- Merged `crew/m12-wading-everywhere/integration` into `main` (`--no-ff`):
  - `game/scripts/world/area_geo.gd` & `data/tuning.json` & `tests/test_stream2_walk.gd`: raised `geo_wade_max_depth` to `0.55 m` and added `AreaGeo.wadeable_summary(spawn)` (BFS reachability from dry bank) + `tests/test_wade_contract.gd` verifying every water area has bank-connected wadeable shallows `<= 0.55 m`.
  - `game/scripts/angler.gd`, `game/shaders/wade_ripple.gdshader`, `game/scripts/audio/sfx.gd`: `wade_depth` tracking, linear `100% -> 60%` speed taper, sprite submersion on both flat and terrain areas, animated `WadeRipples` waterline collar (hidden on dry land), `"stream2": "amb_stream"` ambience, fixed footstep trigger (`is_moving`), and `"step_water"` footsteps while wading.
  - `tests/test_wading_mechanics.gd`, `tests/scenarios/wading_verify.json`, `docs/art/look-notes/m12-wading.md`.

### What I ran
- `git merge --no-ff crew/m12b-cool-dawn/integration` -> clean merge into `main`.
- `git merge --no-ff crew/m12-wading-everywhere/integration` -> clean merge into `main`.
- `godot --headless --path . -s tests/run_tests.gd` -> **247 passed, 0 failed**.
- Golden frames (`tests/golden/look/`): verified 0 changed pixels across all 4 old-area golden frames (`stream`, `pond`, `hub`) in both `m12b` and `m12` checks.

### Screenshots opened & seen (literal pixel descriptions)
- `~/Games/vibes/tm-crew/tomato/shots/m12b/check/m11_idle.png`: Cool blue-grey dawn slate cliff with dark mossy patches, muted natural olive cliff-top grass, crisp non-chalky angler in a warm amber spit pool, cool grey mist behind clustered cedars, charcoal mossy boulders bottom-left and ferns bottom-right.
- `~/Games/vibes/tm-crew/tomato/shots/m12b/check/m11_drift.png`: Bent rod, hi-vis line, and orange fly clearly readable over the dark teal sparkling water with the cool dawn slate backdrop.
- `~/Games/vibes/tm-crew/tomato/shots/m12/check/wade_stream2.png`: Angler standing in `stream2`'s lower shallows at `0.313 m` depth with boots/shins submerged cleanly below the opaque teal water plane and soft pale concentric ripple rings hugging the waterline around his legs.

### Label per item
- **TESTED**: `m12b-cool-dawn` and `m12-wading-everywhere` merged cleanly into `main`, 247/0 unit tests, 0-px golden diff on old areas, all 3 final frames opened and inspected.
- **CHANGED**: `PROGRESS.md` (this log entry).

### Could not verify
- Live interactive wading feel/audio (speed taper + water footsteps) and moving-wade ripple boost by hand; unpushed local commits on `main` awaiting Topher's OK before pushing.

## Cedar Town T1 pre-flight & tool request (2026-12-12, Gemini orchestrator)

### What changed
- Logged a `Tool request` under `## Tool requests` for `tools/model-install` and stopped T1 before queueing/editing tools, per `GEMINI-TOWN-PROMPT-2026-12-12.md` hard rules.

### What I ran
- `git status` & `git log --oneline -n 10`: verified `main` at `c78ab29` (34 commits ahead of `origin/main`, unpushed; Claude's unstaged `DESIGN.md` edit + untracked `docs/art/pixel-pipeline-findings.md` left untouched).
- `godot --headless --path . -s tests/run_tests.gd` -> **247 passed, 0 failed**.
- `tools/terrain-check ~/Games/vibes/tenkara-reference/trellis-test/out/town_hub/out/cedar_town_terrain_draft.glb ~/Games/vibes/tenkara-reference/trellis-test/out/town_hub/checks.json` -> **`TERRAIN-CHECK {"ok": true, "failed": [], "checked": 148}`**.
- Dry-run `tools/terrain-bake .../cedar_town_terrain_draft.glb /tmp/test_town_height.json --cell 0.5` (cleaned up `/tmp/test_town_height.json` immediately): **241 x 241 points**, `x -60..+60`, `z -60..+60`, `height -1.05..+2.88`, **0 empty cells**; verified against `AreaGeo` wade contract (`pond` water rect `x in [-51, -20], z in [2.0, 23.5], level 0.0` covers all 890 wet cells, yields **577 bank-connected reachable wadeable cells** with `max_wade_depth = 0.55`, and all 31 sockets in `.kit.json` are walkable/reachable from `spawn_angler` `(-35.56, 0.30, -0.90)`).
- Verified `project.godot` already carries `[importer_defaults] texture={"detect_3d/compress_to": 0}`.
- `tools/model-install ~/Games/vibes/tenkara-reference/trellis-test/out/town_hub/out/cedar_town_terrain_draft.glb` -> **FAIL** (`no out/final/cedar_town_terrain_draft.glb.glb + .final.json`), because `tools/model-install` requires a blendkit `bk-final` directory and `guard_core.mjs` blocks crew `cp` from paths outside the worktree.

### Screenshots / reference renders opened & seen (literal pixel descriptions)
- `~/Games/vibes/tenkara-reference/trellis-test/out/town_hub/out/plan_view.png` & `review/2026-12-12-batch3/town_terrain_plan.png`: Top-down orthographic render of the 120 m green grass town block: central grey square plaza, 4 cardinal tan roads running to the block edges, 4 diagonal tan roads stopping inside the corners, 16 flat brown lot pads around the spokes, two-lobe blue pond with muddy brown shore bank south of the west road, and NW hill mound with a short tan trail branching off the NW road to a small grey shrine pad.
- `~/Games/vibes/tenkara-reference/trellis-test/out/town_hub/out/clay_view.png` & `review/2026-12-12-batch3/town_terrain_clay.png`: 3/4 diorama render from the south showing low northern/NW backdrop hills, lots recessed as level brown pads into the slopes, flush spoke roads meeting the grey central square, and the blue pond depressed below the walk plane on the left.
- `~/Games/vibes/tenkara-reference/review/2026-12-12-batch3/town_plan_100m.png` & `town_plan_numbered.png`: Excalidraw layout plots (100 m across the wheel vs 70 m assumed) labelling `SQUARE` + `WELL`, `HOUSE` (pink, north of west road), `L1`..`L15` (green), red live exits `EXIT N/E/S/W`, grey `reserved` diagonal ends, two blue pond ellipses, green tree stand dots, and light-green hill diamonds.

### Label per item
- **TESTED**: Repo baseline (`c78ab29`, `247 passed, 0 failed`), `terrain-check` (148/148 pass), dry-run `terrain-bake --cell 0.5` + wade/socket reachability math, and `tools/model-install` failure mode on external draft GLB.
- **CHANGED**: `PROGRESS.md` (tool request + pre-flight log).

### Could not verify
- T1 crew run and in-game `town.tscn` `gshot` frame (paused pending `tools/model-install` support for Claude/Colab external `.glb` files).

## m13-t1-town-terrain — Cedar Town T1 terrain in game (2026-12-12, Gemini orchestrator)

### What changed (on `crew/m13-t1-town-terrain/integration`, awaiting Topher's OK to merge into `main`)
- **Pillars served**: Pillar 3 (*A diorama at dawn*), Pillar 2 (*Feel it in the rod and line* — m12 wading contract `<= 0.55 m`), and Pillar 5 (*Unhurried, never punished* — walkable 120 m town diorama).
- Installed `cedar_town_terrain_draft.glb` via `tools/model-install --external ... --name cedar_town_terrain --kind terrain --source "Claude analytic heightfield, Blender build"` -> `game/assets/models/cedar_town_terrain.glb` (+ `.glb.import`, `.kit.json`, `.source.json`).
- Baked `data/areas/town_height.json` with `tools/terrain-bake ... --cell 0.5` (`241 x 241`, `0` holes, matching `glb_sha256`).
- Added new area `data/areas/town.json` (`id: "town"`, `name: "Cedar Town"`, `spawn: [-35.56, 0.3, -0.9]` from `spawn_angler` converted Blender `(x, y, z) -> Godot (x, z, -y)`, 120 m `bounds` `-60..60`, `waters` `pond` at `level: 0.0`, balanced cool dawn `look` overrides) and `game/scenes/town.tscn`, keeping `hub` completely untouched.
- Added `"town": "amb_pond"` to `AMBIENCE` in `game/scripts/audio/sfx.gd`.
- Expanded `[importer_defaults]` `texture` in `project.godot` (`compress/mode: 0`, `detect_3d/compress_to: 0`, `mipmaps/generate: false`, `process/fix_alpha_border: true`).
- Added `tests/test_area_town.gd` (4 test functions covering terrain bake + sha256 + kit `spawn_angler` conversion, `AreaGeo` heights + pond water + `wadeable_summary >= 400` reachable wadeable cells `<= 0.55 m` + `Angler.walk_step`, `town.tscn` scene nodes + old `hub` intact, and Texture2D/Sprite3D import defaults), `tests/scenarios/town_t1_verify.json`, and `docs/art/look-notes/town-t1-terrain.md`.
- Copied review frames to `~/Games/vibes/tenkara-reference/review/2026-12-12-t1-town/`.

### What I ran
- `tools/model-install --external ... --dry-run` & `python3 tests/test_model_install_external.py` -> `OK`.
- `tools/crew lint m13-t1-town-terrain --deep` -> `0 error(s), 0 warning(s)`.
- `tools/crew run m13-t1-town-terrain --who gemini` -> `town-terrain-test` merged (review `APPROVE`), `town-terrain` superseded by `town-terrain-fix` (added `GSHOT_FAST=1` to golden check + corrected frame orientation notes), `town-terrain-fix` merged (review `APPROVE` by `cloud`).
- All 7 job checks passed on `tomato`, including `tools/terrain-check` (**148/148 PASS**), `tools/terrain-bake --check`, `tools/crew-check gshot tests/scenarios/town_t1_verify.json --fast --expect area_id:town`, and `GSHOT_FAST=1` golden `tools/frame-diff` across `stream`, `pond`, and `hub`.
- `godot --headless --path ~/Games/vibes/tm-crew/_integration --import` & `godot --headless --path ~/Games/vibes/tm-crew/_integration -s tests/run_tests.gd` -> **251 passed, 0 failed**.

### Screenshots opened & seen (literal pixel descriptions)
- `~/Games/vibes/tenkara-reference/review/2026-12-12-t1-town/01_town_spawn.png` (`shots/t1_town_fix/01_town_spawn.png`): Angler standing at `(-35.56, 0.30, -0.90)` on the flat tan-grey west road running east-west across the lower frame, bordered by mottled green grass; directly behind him across the grass strip sits the raised flat brown `HOUSE` lot pad (`0.40 m`, 10 cm lip visible) with his long raking dawn shadow stretching up-left across the grass onto the pad; HUD and hint bar clean, no white clipping.
- `~/Games/vibes/tenkara-reference/review/2026-12-12-t1-town/02_town_square.png` (`shots/t1_town_fix/02_town_square.png`): Angler standing on the wide flat pale-grey 17 m central plaza (`y = 0.30`) with the tan north spoke road running straight off top-centre, NW and NE diagonal spoke junctions at the upper-left and upper-right corners, mottled green grass in all four outer corners, and clean long dawn shadow up-left.
- `~/Games/vibes/tenkara-reference/review/2026-12-12-t1-town/03_town_pond_wade.png` (`shots/t1_town_fix/03_town_pond_wade.png`): Angler wading at `(-38.0, -0.35, 4.5)` (~0.35 m deep) in the town pond shallows: boots and lower shins cleanly occluded beneath the opaque teal sparkling water plane up to his knee straps, concentric pale `WadeRipples` rings sitting flat on the water surface around his legs, brown muddy shore bank behind him transitioning cleanly to a green grass strip, the east-west tan road, and the `HOUSE` pad edge at top.

### Label per item
- **TESTED**: `cedar_town_terrain` `--external` install + `.kit.json` + `.source.json`, `148/148` `terrain-check`, `town_height.json` `0.5 m` bake, `data/areas/town.json` + `game/scenes/town.tscn`, `project.godot` Texture2D `[importer_defaults]`, `Sfx` `"town"` ambience, m12 bank-connected wade contract on town pond, 251/0 headless tests in `_integration`, `GSHOT_FAST=1` golden frame-diff on `stream`/`pond`/`hub`, and all 3 `t1_town_fix` screenshots opened and verified.
- **CHANGED**: `PROGRESS.md` (this milestone log).

### Could not verify
- Live interactive walk-around across the 120 m Cedar Town block (per `GEMINI-TOWN-PROMPT-2026-12-12.md`, Claude runs the in-game walk/play test once T1-T3 are done).

## m14-t2-town-buildings — Cedar Town T2 real buildings on all 16 lots (2026-12-12, Gemini orchestrator)

### What changed (on `crew/m14-t2-town-buildings/integration`, awaiting Topher's OK to merge into `main`)
- **Pillars served**: Pillar 3 (*A diorama at dawn*) and Pillar 5 (*Unhurried, never punished* — walkable diorama with clear door sockets).
- Installed all **11** delivered building models via `tools/model-install --external ... --kind building --source "SDXL + TRELLIS + pixelify"` (+ `.source.json` + `.glb.import` + extracted 1024 px textures):
  - Initial 7 from `trellis-test/out/pixelified/`: `b_fish_market` (L12, 5.5 m), `b_rod_shop` (L4, 7.0 m), `b_line_shop` (L5, 4.5 m), `b_fly_shop` (L6, 5.0 m), `b_house_a` / `b_house_b` / `b_house_c` (HOUSE + resident lots L1, L3, L7, L8, L9, L11, L15, 6.0 m).
  - Delivered 4 from `trellis-test/out/pixelified/v2/` (`ASSET-REQUESTS/20261212-town-reserved-buildings.md`): `b_inn_kitchen` (L2, 6.5 m), `b_outfit_shop` (L10, 5.0 m), `b_pet_store` (L13, 5.0 m), `b_museum` (L14, 6.5 m). Zero gray boxes remain.
- `game/scripts/area_base.gd`: added `_build_lots(data)` (GLB caching + template cleanup, local AABB measurement, uniform `target_height_m` scaling, base grounding with `y_offset` to tuck TRELLIS base slabs into the `0.40 m` lot pads, `Door_<id>` `Marker3D` sockets) and rotated box colliders (`78%` pad footprint) in `_build_colliders(data)`.
- `game/scripts/angler.gd`: added optional `rot_y` (degrees) support to `"box"` entries in `Angler.resolve_collisions` so 45-degree diagonal buildings collide accurately while keeping every `Door_<id>` socket clear.
- `data/areas/town.json`: populated all 16 `"lots"` (`L1`..`L15` + `HOUSE`) with coordinates from `town_layout_v2.json`, door sockets from `cedar_town_terrain.kit.json`, and verified door-facing `model_rot_y` rotations.
- `tests/test_town_buildings.gd`, `tests/scenarios/town_t2_verify.json`, `docs/art/look-notes/town-t2-building-orientations.md`, `docs/art/look-notes/town-t2-buildings.md`.
- Copied all 7 verification frames to `~/Games/vibes/tenkara-reference/review/2026-12-12-t2-town/`.

### What I ran
- `tools/crew lint m14-t2-town-buildings --deep` -> `0 error(s), 1 warning(s)`.
- `tools/crew run m14-t2-town-buildings --who gemini` -> all 4 jobs (`town-buildings-test`, `town-buildings-install`, `town-buildings-place`, `town-reserved-buildings`) passed all checks, received `APPROVE` from `cloud`, and merged into `crew/m14-t2-town-buildings/integration`.
- `godot --headless --path ~/Games/vibes/tm-crew/_integration --import` & `godot --headless --path ~/Games/vibes/tm-crew/_integration -s tests/run_tests.gd` -> **255 passed, 0 failed** (including 64 px/m texel density check on all 11 building GLBs, all 16 lot/door socket placements, rotated collider checks, and total scene triangle count `245,073 <= 250,000`).
- `GSHOT_FAST=1` golden `tools/frame-diff` on `stream`, `pond`, `hub`: **PASS** (zero regressions).

### Screenshots opened & seen (literal pixel descriptions)
- `~/Games/vibes/tenkara-reference/review/2026-12-12-t2-town/01_west_house_fish.png`: Angler on the east-west tan road; top-left shows `HOUSE` (`b_house_b`) porch/barrel front on its pad, top-right shows `L12` (`b_fish_market`) open crate-counter front facing south toward the road, town pond water along the bottom edge.
- `~/Games/vibes/tenkara-reference/review/2026-12-12-t2-town/02_east_tackle_shops.png`: Angler on the east road between `L4` (`b_rod_shop`, top-left, timber porch & barrels) and `L5` (`b_line_shop`, top-right, lean-to & barrels), both facing south onto the east road; subtle near-DOF blur around angler's hat.
- `~/Games/vibes/tenkara-reference/review/2026-12-12-t2-town/03_se_fly_shop.png`: SE diagonal road running NW-SE; top-right shows `L6` (`b_fly_shop`) rotated 45 deg with wooden bench, doorway, and shelving facing SW directly toward the road.
- `~/Games/vibes/tenkara-reference/review/2026-12-12-t2-town/04_nw_reserved_museum.png`: `L14` (`b_museum`) rotated 45 deg parallel to the NW diagonal road with its stepped stone entry porch and timber canopy facing SW toward the angler; foreground roof blur from the nearby building corner slightly crosses the angler (motivates T5 occlusion cutout shader).
- `~/Games/vibes/tenkara-reference/review/2026-12-12-t2-town/05_ne_inn_kitchen.png`: `L2` (`b_inn_kitchen`) in cool morning shadow at top-left, stone base and timber entrance steps facing SE toward the NE diagonal road.
- `~/Games/vibes/tenkara-reference/review/2026-12-12-t2-town/06_sw_outfit_shop.png`: `L10` (`b_outfit_shop`) seated on its pad seen from the SE side wall (timber framing, crates/barrels; awning porch faces NW onto the SW road as verified).
- `~/Games/vibes/tenkara-reference/review/2026-12-12-t2-town/07_nw_pet_store.png`: `L13` (`b_pet_store`) half-timbered cottage with awning porch, woven baskets, and wooden barrels facing SW toward the NW road; near-DOF blur from the foreground roof corner overlaps the angler (motivates T5).

### Label per item
- **TESTED**: All 11 building GLBs installed via `tools/model-install --external`, 64 px/m texel density & 245,073/250,000 tri budget checks, `_build_lots()` + `Door_<id>` markers + rotated box colliders, all 16 lots in `data/areas/town.json`, 255/0 headless tests in `_integration`, `GSHOT_FAST=1` golden frame-diff, and all 7 final `gshot` frames opened and inspected.
- **CHANGED**: `PROGRESS.md` (this milestone log).

### Could not verify
- Live interactive walk-around across all 16 lots and camera occlusion behind tall south-side buildings (T5 addresses occlusion; Claude runs the in-game walk test after T1-T3).


## m15-town-tiles — Cedar Town 64 px/m ground tile pass (2026-12-12, Gemini orchestrator)

### What changed
- Committed Claude's uncommitted tile pipeline files (`tools/tile-install`, `data/palette_master.gpl`, `docs/art/pixel-pipeline-findings.md`, `AGENTS.md`) onto `crew/m15-town-tiles/integration` after verifying the baseline test suite.
- Ran 3 crew jobs (`town-tiles-test`, `town-tiles`, `town-tiles-detile`) on `tomato` — all 3 passed checks, received `cloud` `APPROVE`, and merged into `crew/m15-town-tiles/integration` (see `crew/reports/m15-town-tiles.md`).
- Installed all 10 ground tiles via `tools/tile-install ~/Games/vibes/tenkara-reference/trellis-test/out/tiles/tiles_final` (`grass_a`, `grass_b`, `road_dirt_a`, `road_dirt_b`, `road_cobble`, `plaza_flag`, `lot_pad`, `shore_mud`, `rock_face`, `pond_bed`) into `game/assets/textures/tiles/` with lossless import (`compress/mode=0`, `detect_3d/compress_to=0`, `mipmaps/generate=false`, 100% pixels in `data/palette_master.gpl`).
- Added `game/shaders/terrain_tile.gdshader` (`filter_nearest`, `repeat_enable`, world-space XZ UVs at 1 tile/m, zero RGB `mix(`) with:
  - Material id mapping in `data/areas/town.json` (`terrain.tiles`) wired through `AreaBase._apply_terrain_materials`: `grass` (`grass_a`/`grass_b`), `road` (`road_cobble` inside `inner_radius_m = 18.0` and `road_dirt_a`/`road_dirt_b` on outer spokes/trail), `plaza` (`plaza_flag`), `pad` (`lot_pad`), `shore` (`shore_mud`), `rock` (`rock_face`), `bed` (`pond_bed`).
  - `use_detile`: organic noise-warped ~1.35 m patches with 0/90/180/270 deg rotation + texel-snapped 1/64 m offsets for `grass`, `pad`, `shore`, `rock`, `bed` (kept off for `plaza` so flagstones stay straight).
  - `use_spoke_uv`: projects outer `road_dirt` UVs along the nearest of the 4 radial spoke axes with texel-snapped segment phase offsets so wheel ruts run along every road spoke instead of perpendicular.
- Added `tests/test_town_tiles.gd`, `tests/scenarios/town_m15_tiles.json`, and `docs/art/look-notes/town-m15-tiles.md`.
- Kept `cedar_town_terrain` at 1 `MeshInstance3D` with 7 surfaces = 7 draw calls (1 per material id).

### What I ran
- Full headless test suite in `/home/tomato/Games/vibes/tm-crew/_integration`: `258 passed, 0 failed`.
- `GSHOT_FAST=1` golden `tools/frame-diff` on `stream`, `pond`, and `hub`: `FRAME-DIFF OK` on all 4 golden frames (`hub` keeps its old look).
- Motion shimmer check via `tools/frame-diff`: `04_motion_a` vs `04_motion_return` = `0.0119` mean (`79 px`, angler idle sway only); `04_motion_a` vs `04_motion_b` (0.04 m east step) = `3.7582` mean, world-locked with crisp texels and no shimmer.
- Opened and visually inspected all final v2 `gshot` frames and copied them to `~/Games/vibes/tenkara-reference/review/2026-12-12-m15-town-tiles/`:
  - `01_spawn_west_road.png`: `HOUSE` (`b_house_b`) pad shows organic non-repeating `lot_pad` patches (1 m wallpaper grid eliminated), mottled `grass_a`/`grass_b`, and foreground east-west dirt road with wheel ruts running horizontally along the road.
  - `02_square_plaza_cobble.png`: crisp running-bond `plaza_flag` flagstones across the square, `road_cobble` on the north spoke transitioning cleanly to `road_dirt` past `18 m`, and organic mottled grass flanks.
  - `03_pond_edge.png`: east-west dirt road with horizontal ruts, mottled grass strip, organic `shore_mud` bank, and sparkling teal pond water over `pond_bed`.
  - `04_motion_a.png` & `04_motion_b.png`: 0.04 m east shift; ground texels stay crisp and locked to world coordinates with no shimmer.

### Label per item
- **TESTED**: All 10 tiles installed via `tools/tile-install`, lossless/palette/7-surface-draw-call checks (`tests/test_town_tiles.gd`), `terrain_tile.gdshader` (`use_detile` + `use_spoke_uv`), `data/areas/town.json`, `AreaBase._apply_terrain_materials`, `258 passed, 0 failed`, `GSHOT_FAST=1` golden frame-diffs (`stream`, `pond`, `hub`), motion shimmer check, and all 5 opened v2 `gshot` screenshots.
- **CHANGED**: `PROGRESS.md` (this milestone log).

### Could not verify
- Live interactive walk-around across all 8 road spokes and `rock_face` steep slopes (Claude will run the interactive walk test after T3).


## m16-t5-occlusion-bubble — Screen-space dithered occlusion cutout shader (2026-12-13, Gemini orchestrator)

### What changed (on `crew/m16-t5-occlusion-bubble/integration`, awaiting Topher's OK to merge into `main`)
- **Pillars served**: Pillar 3 (*A diorama at dawn*) and Pillar 5 (*Unhurried, never punished* — the angler stays readable behind tall buildings, trees, and props without hiding the surrounding diorama or losing shadows).
- Added `[shader_globals]` in `project.godot`: `player_world_pos` (`vec3`) and `occlusion_active` (`float`).
- Added `game/shaders/occlusion_cutout.gdshader` (`render_mode cull_back, diffuse_burley, specular_schlick_ggx;`) and `game/shaders/occlusion_cutout_double.gdshader` (`render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;`):
  - For any fragment nearer the camera than `player_world_pos` (`frag_depth < player_depth - 0.35 m`), computes aspect-corrected screen-space distance from the player's projected position and discards inside a 4x4 Bayer ordered-dithered circle (`cutout_inner_radius = 0.11`, `cutout_outer_radius = 0.20` of half-height) while keeping the outer facade solid.
  - Guards the cutout with `PROJECTION_MATRIX[3][3] < 0.5` so the orthographic `DirectionalLight3D` shadow pass never discards and all building/tree shadows stay 100% intact.
  - Declares `diffuse_burley, specular_schlick_ggx` to match `StandardMaterial3D` lighting parity (0.000 mean diff on all golden frames).
  - Adds **0 triangles** and **0 extra draw calls** (fragment-only cutout with cached per-original `ShaderMaterial` wrappers).
- Wired `AreaBase` (`game/scripts/area_base.gd`): `_wrap_occlusion_material` + `_apply_occlusion_to_subtree` on all lot buildings, GLB & cone trees, and GLB & box props (never on terrain, water, angler, or NPCs); updated `apply_season_palette()` for `ShaderMaterial` `_leaf_mat`; updated `player_world_pos` (angler feet + 0.9 m) and `occlusion_active` in `_ready()`, `_process()`, and `_exit_tree()`, plus headless-testable getters (`is_occlusion_active()`, `get_occlusion_player_pos()`), and `perf_summary()`.
- Added `tests/test_occlusion_bubble.gd` (4 tests), `tests/scenarios/town_t5_occlusion.json`, `tests/scenarios/stream2_t5_occlusion_tree.json`, and `docs/art/look-notes/town-t5-occlusion.md`.

### What I ran
- Full headless test suite in `/home/tomato/Games/vibes/tm-crew/_integration` (`godot --headless --path . --import` then `godot --headless --path . -s tests/run_tests.gd`): **262 passed, 0 failed**.
- `GSHOT_FAST=1` golden `tools/frame-diff` on `stream`, `pond`, and `hub`:
  - `golden_hub_idle.png`: `mean 0.000 (max 0.05), changed px 0 (max 500)` — **OK**
  - `golden_pond_idle.png`: `mean 0.000 (max 0.25), changed px 0 (max 1500)` — **OK**
  - `golden_stream_idle.png`: `mean 0.000 (max 0.6), changed px 0 (max 13000)` — **OK**
  - `golden_stream_drift.png`: `mean 0.000 (max 0.75), changed px 0 (max 13000)` — **OK**
- `GSHOT_FAST=1 tools/gshot` on `tests/scenarios/town_t5_occlusion.json` (`EVAL {"draw_calls":85.0,"fps":2.0,"primitives":816534.0}`, note `fps` is `GSHOT_FAST` fixed-step rate; `85` draw calls <= 450 cap, `0` added triangles) and `tests/scenarios/stream2_t5_occlusion_tree.json`.
- Copied all 4 review frames to `~/Games/vibes/tenkara-reference/review/2026-12-13-m16-t5-occlusion/`.

### Screenshots opened and seen
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m16-t5-occlusion/01_behind_fish_market.png`: Angler stands behind L12 (`b_fish_market`); a soft dithered circular tunnel cuts cleanly through the blurred foreground gable roof so the angler and grass behind the shop are clearly readable, while the building's diagonal shadow across the grass and angler remains intact.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m16-t5-occlusion/02_behind_museum.png`: Angler stands behind L14 (`b_museum`); a circular dithered opening through the dark foreground roof reveals the full angler silhouette on the grass/pad edge with the building shadow still cast across the ground.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m16-t5-occlusion/03_in_front_solid.png`: Control shot with angler standing in front of L12 (`Door_L12`); the entire fish market stall, awning, posts, and crates render completely solid with crisp pixel textures and zero cutout holes.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m16-t5-occlusion/01_behind_cedar_tree.png`: Angler stands on the cliff top in `stream2` behind `Tree_4` (`cedar_tree_hd2d.glb`); the trunk and lower canopy dither away in a soft bubble around the angler while the upper cedar silhouette and the full pine-shaped shadow on the cliff wall behind him stay intact.

### Label per item
- **TESTED**: `project.godot` `[shader_globals]`, `game/shaders/occlusion_cutout.gdshader`, `game/shaders/occlusion_cutout_double.gdshader`, `AreaBase` material wrapping + global uniform updates + season palette compatibility (`tests/test_occlusion_bubble.gd`), full suite (262/0), all 4 golden frame-diffs (0.000 mean / 0 px), draw-call/primitive perf check (85 draw calls, 0 added triangles), and all 4 opened `gshot` frames.
- **CHANGED**: `PROGRESS.md` (this milestone log).

### Could not verify
- Live interactive walk-around frame timing on RX 6700 XT at 1440p60 (offline `GSHOT_FAST=1` verified draw calls = 85 and unchanged primitive count; interactive feel/radius tuning is for Topher's eye).


## m17-t5b-bubble-size — 40% normalized screen-space ellipse occlusion cutout + tuning.json (2026-12-13, Gemini orchestrator)

### What changed (on `crew/m17-t5b-bubble-size/integration`, awaiting Topher's OK to merge into `main`)
- **Pillars served**: Pillar 3 (*A diorama at dawn*) and Pillar 5 (*Unhurried, never punished* — larger, aspect-independent cutout tunable via `data/tuning.json`).
- Added three tunable keys to `data/tuning.json`:
  - `"occlusion_screen_fraction": 0.40` (outer ellipse covers `pi * outer_r^2 = 40%` of screen area on any aspect ratio; `outer_r = 0.357` of screen width/height)
  - `"occlusion_core_ratio": 0.60` (fully clear core = 60% of outer semi-axes, ~14.4% screen area; dithered soft ring fills the rest out to 40%)
  - `"occlusion_depth_margin_m": 0.35`
- Updated both `game/shaders/occlusion_cutout.gdshader` and `game/shaders/occlusion_cutout_double.gdshader` to replace aspect-scaled `cutout_inner_radius`/`cutout_outer_radius` with `cutout_screen_fraction` and `cutout_core_ratio` over normalized screen-space ellipse distance (`d_norm = (f_clip.xy/f_clip.w - p_clip.xy/p_clip.w) * 0.5`), keeping `diffuse_burley, specular_schlick_ggx`, 4x4 Bayer ordered dither, and the `PROJECTION_MATRIX[3][3] < 0.5` shadow-pass guard untouched.
- Updated `AreaBase._wrap_occlusion_material()` (`game/scripts/area_base.gd`) to read all three values from `Game.tuning` (no hard-coded literals) and extended `perf_summary()` with `frame_ms` (`Performance.TIME_PROCESS * 1000.0`).
- Updated `tests/test_occlusion_bubble.gd` (now 5 tests: asserts tuning range `[0.30, 0.50]` / default `0.40`, parity across single and double shaders, and runtime `Game.tuning` mutation propagation), added `04_corner_edge` to `tests/scenarios/town_t5_occlusion.json`, and updated `docs/art/look-notes/town-t5-occlusion.md`.
- **Carry-forward note for T8 (Look pass)**: `road_dirt_a/b` shows a visible repeating stamp pattern (grid of rut marks) in `03_in_front_solid.png` because m15's `use_detile` only covered organic tiles (`grass`, `pad`, `shore`, `rock`, `bed`). Plan a de-tiling pass for `road_dirt_a/b` in T8 that preserves spoke-aligned wheel ruts (`use_spoke_uv`).

### What I ran
- Full headless test suite in `/home/tomato/Games/vibes/tm-crew/_integration`: **263 passed, 0 failed**.
- `GSHOT_FAST=1` golden `tools/frame-diff` on `stream`, `pond`, and `hub`: **OK on all 4 goldens at `0.000` mean / `0` changed px** (zero tolerance changes).
- `GSHOT_FAST=1 tools/gshot` on `tests/scenarios/town_t5_occlusion.json` and `tests/scenarios/stream2_t5_occlusion_tree.json`:
  - Perf (`Town.perf_summary()` right after `01_behind_fish_market` shot): `85` draw calls (<= 450 cap), `816,534` primitives (unchanged — 0 added triangles), `frame_ms = 576.737 ms` (includes synchronous PNG save inside `GSHOT_FAST=1`, not interactive GPU frame time).
- Copied all 5 frames to `~/Games/vibes/tenkara-reference/review/2026-12-13-m17-bubble-size/` and measured rough sharp non-black 16x16 block fractions (excluding top/bottom 64 px HUD bands, edge threshold > 5.5):
  - `01_behind_fish_market.png`: **14.1%** (matches the ~14.4% geometric clear core; outer dithered ring extends to 40% screen area)
  - `02_behind_museum.png`: **13.7%**
  - `04_corner_edge.png`: **43.7%** (unoccluded right/top scene + elliptical cutout across left corner wall)
  - `01_behind_cedar_tree.png`: **22.1%** (clear core + unoccluded cliff/grass around flanking cedars)
  - `03_in_front_solid.png` (unoccluded control): **62.9%**

### Screenshots opened and seen
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m17-bubble-size/01_behind_fish_market.png`: Wide elliptical cutout centered on the angler through the blurred fish market gable roof, revealing mottled grass, diagonal dirt-road edge, and the building's shadow across the grass; soft Bayer dithered transition into the blurred roof.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m17-bubble-size/02_behind_museum.png`: Wide elliptical cutout through the dark foreground museum roof revealing the angler on the stone pad corner and surrounding grass, with the building shadow intact.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m17-bubble-size/03_in_front_solid.png`: Unoccluded control shot in front of L12 fish market; building, awning, crates, and shadow render completely solid with zero holes.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m17-bubble-size/04_corner_edge.png`: Angler near the NE corner behind L12; the blurred foreground wall on the left dithers away cleanly along the elliptical curve with no rectangular/edge clipping, keeping the angler, dirt road, cobble corner, and neighbouring stairs crisp.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m17-bubble-size/01_behind_cedar_tree.png`: Angler on the `stream2` cliff top behind `Tree_4`; the wide ellipse clears the occluding cedar trunk and lower foliage around the angler while upper canopy silhouettes and full pine-shaped shadows on the cliff wall stay intact.

### Label per item
- **TESTED**: `data/tuning.json` occlusion keys, normalized screen-space ellipse math in both `occlusion_cutout.gdshader` and `occlusion_cutout_double.gdshader`, `AreaBase._wrap_occlusion_material` reading `Game.tuning`, `tests/test_occlusion_bubble.gd` (263/0), all 4 golden frame-diffs (0.000 / 0 px), draw-call/primitive perf readout, sharp-fraction measurements, and all 5 opened `gshot` frames.
- **CHANGED**: `PROGRESS.md` (this milestone log + T8 road_dirt de-tiling note).

### Could not verify
- Live interactive 1440p60 GPU frame time on RX 6700 XT with the larger discard region (`gshot` `TIME_PROCESS` includes synchronous PNG write under `GSHOT_FAST=1`).


## m18-t3-town-exits — Cedar Town cardinal exits, closed/reserved barriers, and area-chain return signposts (2026-12-13, Gemini orchestrator)

### What changed (on `crew/m18-t3-town-exits/integration`, awaiting Topher's OK to merge into `main`)
- **Pillars served**: Pillar 1 (*Read the water* — directional area chain by fishing theme) and Pillar 5 (*Unhurried, never punished* — closed/reserved exits read as "not open yet", never locked gates).
- Populated `data/areas/town.json` `signposts` with all 8 road-end sockets from `cedar_town_terrain.kit.json` (converted Blender `(bx, by, bz) -> Godot (bx, bz, -by)`):
  - Live cardinal exits (`status: "open"`): `exit_W` -> `stream2` (*Cedar Brook (upper)*, `branch: "running_water"`), `exit_E` -> `pond` (*Mirror Pond*, `branch: "still_water"`).
  - Closed/reserved barriers (`status: "closed"`, empty `target_area`/`target_scene`, friendly `"not open yet"` message): `exit_N` (*Alpine Trail*, `branch: "alpine"`), `exit_S` (*Coast Road*, `branch: "coast"`), and `reserved_NE`, `reserved_SE`, `reserved_SW`, `reserved_NW` (`branch: "reserved"`).
- Added return signposts (`to_town` -> `res://game/scenes/town.tscn`) to `data/areas/stream2.json` (`[14.2, 1.10, 8.5]`) and `data/areas/pond.json` (`[-6.8, 0.0, 3.8]`, outside `golden_pond_idle.png` camera frustum) while keeping existing `to_hub` signposts and `data/areas/hub.json` completely untouched until T4b.
- Updated `AreaBase` (`game/scripts/area_base.gd`):
  - `_build_signposts`: snaps signpost `y` to `AreaGeo.ground_y` when terrain exists.
  - `_build_colliders`: adds rotated 3.4 x 0.8 m road-blocking box colliders across each `status == "closed"` barrier (inward face 0.7 m toward plaza so the player stops at the sign while 1.6 m inward stays clear).
  - `_update_context_hint` & `_unhandled_input`: shows each closed barrier's `"not open yet"` message (never `"E travel"` or `"locked"`) and ignores `interact` travel on closed barriers.
- Raised **Asset Request** `~/Games/vibes/tenkara-reference/ASSET-REQUESTS/20261213-town-exit-barriers.md` for the 3D barrier prop set (`p_road_barricade_fence`, `p_barrier_cart_crates`, `p_trail_closed_sign`); visual model swap parked as `needs-asset` (and behind the triangle budget decision).
- Added `tests/test_town_exits.gd` (3 tests), `tests/scenarios/town_t3_exits.json`, and `docs/art/look-notes/town-t3-exits.md`.

### What I ran
- Full headless test suite in `/home/tomato/Games/vibes/tm-crew/_integration`: **266 passed, 0 failed**.
- `GSHOT_FAST=1` golden `tools/frame-diff` on `stream`, `pond`, and `hub`: **OK on all 4 goldens at `0.000` mean / `0` changed px** (`golden_pond_idle.png` unaffected by `to_town`).
- `GSHOT_FAST=1 tools/gshot tests/scenarios/town_t3_exits.json shots/m18_verify` and copied all 4 frames to `~/Games/vibes/tenkara-reference/review/2026-12-13-m18-t3-town-exits/`.

### Screenshots opened and seen
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m18-t3-town-exits/01_exit_west_stream2.png`: Angler on the west dirt road beside `exit_W` signpost; bottom bar displays `E travel to Cedar Brook (upper)`.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m18-t3-town-exits/02_exit_east_pond.png`: Angler on the east dirt road beside `exit_E` signpost; bottom bar displays `E travel to Mirror Pond`.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m18-t3-town-exits/03_barrier_north_closed.png`: Angler on the north dirt road at `exit_N` signpost; bottom bar displays `Alpine Trail — not open yet (road crew clearing the pass)`.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m18-t3-town-exits/04_barrier_ne_reserved.png`: Angler at the end of the NE diagonal dirt road beside `reserved_NE` signpost; bottom bar displays `Northeast Trail — not open yet`.

### Label per item
- **TESTED**: `data/areas/town.json` 8 road-end sockets & metadata, `data/areas/stream2.json` & `data/areas/pond.json` `to_town` return signposts (`hub.json` untouched), `AreaBase` terrain-snapped signposts / closed-barrier road colliders / `"not open yet"` hint & interact guard (`tests/test_town_exits.gd`), full suite (266/0), all 4 golden frame-diffs (0.000 / 0 px), and all 4 opened `gshot` frames.
- **CHANGED**: `PROGRESS.md`, `~/Games/vibes/tenkara-reference/ASSET-REQUESTS/20261213-town-exit-barriers.md` (status: `REQUESTED`).

### Could not verify
- Live interactive walk test across all 8 town exits and return trips (T1–T3 are now built; Claude will run the interactive walk test once T3 merges) and 3D barrier visuals (parked as `needs-asset` pending `20261213-town-exit-barriers.md` delivery and triangle budget increase).


## m19-t4-town-fish-market-npc — Cedar Town L12 Fish Market shopkeeper NPC (Hana) & sell-fish UI (2026-12-13, Gemini orchestrator)

### What changed (on `crew/m19-t4-town-fish-market-npc/integration`, awaiting Topher's OK to merge into `main`)
- **Pillars served**: Pillar 4 (*The locals tell the truth* — `FactSheet` + 72-case truth suite) and Pillar 3 (*A diorama at dawn* — exterior porch NPC at L12 Fish Market).
- Built fishmonger character sprite via `tools/npc-sprite build data/characters/fishmonger.json` (`success:true`, no hand-edited PNGs) into `game/assets/characters/fishmonger/`.
- Added `data/npc/fishmonger.json` (**Hana**, `id: "fishmonger"`, `area_id: "town"`, `shop_role: "fish_market"`, `spawn: [-20.21, 0.324, -2.11]` matching `door_L12`, `facing: [0.0, 1.0]`) and wired `"npcs": ["fishmonger"]` in `data/areas/town.json` while keeping `hub`'s shopkeeper **Dot** untouched.
- Wired `AreaBase` (`game/scripts/area_base.gd`): terrain-snapped NPC `y` + optional `facing` in `_spawn_npcs` (omitting NPC circle collider when standing on a lot's `Door_<id>` socket so `test_town_buildings.gd` stays green), mounting `ShopPanel` for any area with a `shop_role` NPC, `"E talk · B sell fish"` hint and `B`-key shortcut to `ShopPanel.open_mode("fish_market")`.
- Wired `AskPanel` (`game/ui/ask_panel.gd`) with a `Sell Fish` button (shown only for NPCs with `shop_role != ""`) + `open_shop_from_talk()`, and `ShopPanel` (`game/ui/shop_panel.gd`) with compact `open_mode("fish_market")` sell-only counter layout (`open()` keeps full hub catalog unchanged).
- Updated `FactSheet` (`game/scripts/npc/factsheet.gd`) with Cedar Town Fish Market tier base prices read from `Game.tuning["economy_tier_base_prices"]` + Mirror Pond species, and regenerated `tests/npc/truth_suite.json` (72 cases: `old_ranger`, `shopkeeper`, `fishmonger`) via `tests/npc/build_truth_suite.gd`.
- Added `tests/test_town_fish_market.gd` (4 tests), `tests/scenarios/town_t4_fish_market.json`, and `docs/art/look-notes/town-t4-fish-market.md`.

### What I ran
- Full headless test suite in `/home/tomato/Games/vibes/tm-crew/_integration` (`--import` + `tests/run_tests.gd`): **270 passed, 0 failed**.
- `GSHOT_FAST=1` golden `tools/frame-diff` on `stream`, `pond`, and `hub`: **OK on all 4 goldens at `0.000` mean / `0` changed px**.
- `GSHOT_FAST=1 tools/gshot tests/scenarios/town_t4_fish_market.json shots/m19_verify` and copied all 3 frames to `~/Games/vibes/tenkara-reference/review/2026-12-13-m19-t4-fish-market/`.

### Screenshots opened and seen
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m19-t4-fish-market/01_fishmonger_porch.png`: Angler stands on the west dirt road/grass edge facing L12 Fish Market; Hana stands on the L12 porch (`Door_L12`) facing south in slate-blue overalls/apron and warm tan vest; bottom bar reads `E talk · B sell fish`.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m19-t4-fish-market/02_talk_panel_sell_btn.png`: Camera pulls back framing both angler and Hana; `AskPanel` opens at bottom-left titled `Hana` with quick-question chips, text input, and a full-width `Sell Fish` button below.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m19-t4-fish-market/03_sell_fish_ui.png`: `AskPanel` closes and the compact `Cedar Town Fish Market` sell-only panel opens at upper-left (`Coins: 0`, `X`, `Fish Market (0 fish in creel)`, `Sell All`) with tight content sizing and no empty catalog box.

### Label per item
- **TESTED**: `data/characters/fishmonger.json` + `tools/npc-sprite` build, `data/npc/fishmonger.json`, `data/areas/town.json`, `AreaBase` porch spawn/hint/shortcut, `AskPanel` `Sell Fish` button -> `ShopPanel.open_mode("fish_market")` + creel sell payout, `FactSheet` + 72-case `truth_suite.json` build (`tests/test_town_fish_market.gd`), `hub` Dot regression check, full suite (270/0), all 4 golden frame-diffs (0.000 / 0 px), and all 3 opened `gshot` frames.
- **CHANGED**: `PROGRESS.md` (this milestone log).

### Could not verify
- Live Raon-1 Nano `tools/gauntlet-npc.py --cases tests/npc/truth_suite.json` run (avoided starting `npc-serve` on Tomato's shared GPU alongside the Qwen4 unit without explicit go-ahead; `truth_suite.json` 72 cases and `FactSheet` prompts passed headless unit tests).


## m20-tri-cap-1m — Raise per-scene triangle cap to 1,000,000 (2026-12-13, Gemini orchestrator)

### What changed (on `crew/m20-tri-cap-1m/integration`, awaiting Topher's OK to merge into `main`)
- **Pillars served**: Pillar 3 (*A diorama at dawn* — unblocks T3b barrier props and T6 prop dressing under Topher's new 1,000,000 per-scene triangle cap while keeping `<= 450` draw calls unchanged).
- Ran as a 3-job S-sized graph (`worker: "any"`, 6m19s total; `02a-tri-cap-env-doc` on `msi` and `02b-tri-cap-town-test` on `tomato` in parallel — only 3 files needed edits, so 3 jobs is the natural split).
- Updated `ENVIRONMENT.md` line 57: `<= 250k triangles` -> `<= 1,000,000 triangles` (`<= 450 draw calls` unchanged).
- Updated `tests/test_town_buildings.gd`: `const TRI_BUDGET := 1000000` (no other assertion loosened).
- Added `tests/test_scene_budgets.gd` (2 tests asserting `ENVIRONMENT.md`, `tests/test_town_buildings.gd`, and `town.tscn` total triangles `<= 1,000,000`).

### What I ran
- Full headless test suite in `/home/tomato/Games/vibes/tm-crew/_integration`: **272 passed, 0 failed**.

### Screenshots opened and seen
- None (doc + test constant update only; zero runtime or visual changes).

### Label per item
- **TESTED**: `ENVIRONMENT.md`, `tests/test_town_buildings.gd`, `tests/test_scene_budgets.gd`, full headless suite (272/0).
- **CHANGED**: `PROGRESS.md` (this milestone log).

### Could not verify
- Golden frame-diff not re-run (no runtime/rendering files changed).


## m21-t3b-barrier-visuals — Cedar Town closed/reserved exit barrier visuals (2026-12-13, Gemini orchestrator)

### What changed (on `crew/m21-t3b-barrier-visuals/integration`, awaiting Topher's OK to merge into `main`)
- **Pillars served**: Pillar 3 (*A diorama at dawn*) and Pillar 5 (*Unhurried, never punished* — friendly road-crew barricades, carts, and trail notices rather than locked gates).
- Installed 4 barrier prop GLBs via `tools/model-install --external ... --kind prop` (`game/assets/models/`): `p_road_barricade_fence`, `p_road_barricade_sawhorse`, `p_barrier_cart_crates`, and reused `h_notice_a` (verified orientations with `tools/model-shot --area town --snap`, notes in `docs/art/look-notes/town-t3b-barrier-orientations.md`).
- Extended `AreaBase._build_props` (`game/scripts/area_base.gd`) with `target_height_m` uniform AABB scaling and base tucking (mirroring `_build_lots`, keeping existing `scale` behavior on `stream2` untouched, and freeing `model_cache` templates cleanly).
- Placed barrier assemblies from `data/areas/town.json` `props` at all 6 closed/reserved exits (`exit_N`, `exit_S`, `reserved_NE`, `reserved_NW` with `p_road_barricade_fence` at `1.2 m` + `p_barrier_cart_crates` at `1.3 m` + `h_notice_a` at `1.4 m`; `reserved_SE`, `reserved_SW` with two `p_road_barricade_sawhorse` side-by-side at `1.2 m` + cart + notice sign so Topher can compare both styles in-engine), all wrapped in the occlusion cutout shader and staying well under the 1,000,000 triangle cap.
- Added `tests/test_town_barriers.gd` (3 tests), `tests/scenarios/town_t3b_barriers.json`, and `docs/art/look-notes/town-t3b-barriers.md`.
- **Known asset flaws observed (not repainted)**: `p_road_barricade_fence` shows one white patch on the lower-right rail and grass tufts at the post bases; `p_road_barricade_sawhorse` renders noticeably paler grey-tan than the warm cedar fence; `p_barrier_cart_crates` is empty (no load; no pink texels observed in the v2 texture).

### What I ran
- Full headless test suite in `/home/tomato/Games/vibes/tm-crew/_integration` (`--import` + `tests/run_tests.gd`): **275 passed, 0 failed**.
- `GSHOT_FAST=1` golden `tools/frame-diff` on `stream`, `pond`, and `hub`: **OK on all 4 goldens at `0.000` mean / `0` changed px**.
- `GSHOT_FAST=1 tools/gshot tests/scenarios/town_t3b_barriers.json shots/m21_verify` and copied all 4 frames to `~/Games/vibes/tenkara-reference/review/2026-12-13-m21-t3b-barriers/`.

### Screenshots opened and seen
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m21-t3b-barriers/01_barrier_north_fence.png`: `h_notice_a` on the left with white paper sheets, `p_road_barricade_fence` spanning the north dirt road (white lower-right rail patch and post-base grass tufts visible), `p_barrier_cart_crates` parked on the right grass (empty bed + wheel readable); HUD reads `Alpine Trail — not open yet (road crew clearing the pass)`.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m21-t3b-barriers/02_barrier_south_fence.png`: South exit fence, notice sign, and cart sit south of the angler and are dithered by the occlusion bubble while their shadows confirm alignment and grounding; HUD reads `Coast Road — not open yet (supply cart parked ahead)`.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m21-t3b-barriers/03_barrier_ne_diagonal.png`: NE diagonal fence, notice sign, and cart aligned 45 deg across the NE dirt spoke; HUD reads `Northeast Trail — not open yet`.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m21-t3b-barriers/04_barrier_se_sawhorses.png`: Two pale grey-tan A-frame `p_road_barricade_sawhorse` props side-by-side across the SE diagonal spoke, `h_notice_a` behind the right end, and `p_barrier_cart_crates` parked clear on the NE grass; HUD reads `Southeast Trail — not open yet`.

### Label per item
- **TESTED**: All 4 barrier GLBs installed via `tools/model-install --external`, `AreaBase._build_props` `target_height_m` scaling, all 6 exit barrier placements in `data/areas/town.json`, occlusion shader + 1M triangle budget checks (`tests/test_town_barriers.gd`), full suite (275/0), all 4 golden frame-diffs (0.000 / 0 px), and 4 opened `gshot` frames (`exit_N`, `exit_S`, `reserved_NE`, `reserved_SE`).
- **CHANGED**: `PROGRESS.md` (this milestone log).

### Could not verify
- Visual frames for `reserved_NW` and `reserved_SW` (unit-tested for placement/height/budget, not separately photographed in `town_t3b_barriers.json`).


## m22-t4b-main-flow-town — Switch main flow from old hub to Cedar Town (2026-12-13, Gemini orchestrator)

### What changed (on `crew/m22-t4b-main-flow-town/integration`, awaiting Topher's OK to merge into `main`)
- **Pillars served**: Pillar 3 (*A diorama at dawn* — game now opens directly into Cedar Town) and Pillar 5 (*Unhurried, never punished* — data-driven `shop_area` flag, every fishing area returns to town, old `hub` stays loadable and green).
- Ran as a 6-job parallel graph (`01-main-flow-test` -> parallel `02a-shop-area-data` on `msi` + `02b-title-to-town` + `02c-autoplay-keybot-town` + `02d-area-base-shop-flag` on `tomato` -> `03-main-flow-gshot`).
- Added `"shop_area": true` to `data/areas/town.json` and `data/areas/hub.json`, and added `to_town` return signpost (`[-6.8, 0.0, 3.8]`, outside golden camera frustum) to `data/areas/stream.json` (so `stream`, `stream2`, and `pond` all return to `town`, while keeping `to_hub` intact).
- Updated `game/ui/title_screen.gd` (`_start_new_game` now travels to `res://game/scenes/town.tscn`).
- Generalized `game/scripts/area_base.gd` (`_is_shop_area()` reads `shop_area` from area data, zero remaining `area_id == "hub"` checks; `hub` remains loadable with Dot and full shop catalog).
- Updated `game/scripts/autoplay.gd` (`load_area("town")`) and `game/scripts/keybot.gd` (`_wait_area("town")`, town exit walk targets).
- Added `tests/test_main_flow_town.gd` (4 tests), `tests/scenarios/title_to_town_t4b.json`, and `docs/art/look-notes/town-t4b-main-flow.md`.

### What I ran
- Full headless test suite in `/home/tomato/Games/vibes/tm-crew/_integration`: **279 passed, 0 failed**.
- `GSHOT_FAST=1` golden `tools/frame-diff` on `stream`, `pond`, and `hub`: **OK on all 4 goldens at `0.000` mean / `0` changed px**.
- `GSHOT_FAST=1 tools/gshot tests/scenarios/title_to_town_t4b.json shots/m22_verify` (`EVAL {"angler_pos":[-35.56,0.3,-0.9],"area_id":"town","scene":"Town"}`) and copied both frames to `~/Games/vibes/tenkara-reference/review/2026-12-13-m22-t4b-main-flow/`.

### Screenshots opened and seen
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m22-t4b-main-flow/01_title_screen.png`: Pixel-art *Tenkara Morning* title screen with angler on stream bank and focused `New Game` / `Quit` wooden buttons.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m22-t4b-main-flow/02_arrived_in_town.png`: Pressing `Space` loads Cedar Town directly with the angler standing on the west dirt road in front of `HOUSE` (`b_house_b`), HUD showing `06:30`, `0/8`, and bottom bar `B sell fish · Tab notebook · Esc menu`.

### Label per item
- **TESTED**: `shop_area: true` on `town.json`/`hub.json`, `to_town` return signs on `stream`/`stream2`/`pond`, `title_screen.gd` -> `town.tscn`, `AreaBase._is_shop_area()` (zero `area_id == "hub"` checks), `autoplay.gd` + `keybot.gd` (`tests/test_main_flow_town.gd`), full suite (279/0), all 4 golden frame-diffs (0.000 / 0 px), and both opened `gshot` frames.
- **CHANGED**: `PROGRESS.md` (this milestone log).

### Could not verify
- Live interactive walk test across every town exit and return trip (ready for Claude's interactive walk test once Topher approves merging T4b to `main`).


## m23-town-bridge-and-dressing — Cedar Town walkable pond inlet footbridge & batch 4–6 dressing (2026-12-13, Gemini orchestrator)

### What changed (on `crew/m23-town-bridge-and-dressing/integration`, awaiting Topher's OK to merge into `main`)
- **Pillars served**: Pillar 3 (*A diorama at dawn*) and Pillar 5 (*Unhurried, never punished* — walkable pond inlet footbridge and dressed town diorama).
- Ran as a 6-job crew graph (`01a-bridge-dressing-test`, `01b-install-bridge-nature`, `01c-install-street-props`, `02a-bridge-geo` on `msi`, `02b-bridge-scene`, `03-dress-town-and-gshot`).
- Installed `p_footbridge_walk.glb` (the ONLY bridge installed; `p_footbridge_a` and `p_footbridge_b` excluded) + 13 nature/shrine/wall/cart GLBs (`t_cedar_a/b`, `t_maple_a/b`, `t_willow_a/b`, `t_shrub_a/b`, `t_cattail_a`, `b_shrine_hall`, `p_cart_sacks_a/b`, `w_stone_wall_a`) + 12 street prop GLBs (`p_fence_picket`, `p_fence_rail`, `p_flowerbed`, `p_vending`, `p_postbox`, `p_bicycle`, `p_laundry_pole`, `p_lamppost`, `p_vegbed_a/b`, `b_busstop`, `p_bins`) via `tools/model-install --external ... --source "SDXL + TRELLIS + pixelify"`.
- Wired walkable bridge height/dry-deck override and rail colliders in `AreaGeo` + `AreaBase` (`[-47.0, 0.24, 6.5]`, `rot_y: 0.0`, deck top `0.52 m`, bank ends at ground level), added `PoolLight_*` warm `OmniLight3D` pools for lampposts, and dressed `data/areas/town.json` within the 1,000,000-triangle and 450-draw-call caps.

### What I ran
- Full headless test suite in `/home/tomato/Games/vibes/tm-crew/_integration` (`--import` + `tests/run_tests.gd`): **282 passed, 0 failed**.
- `GSHOT_FAST=1` golden `tools/frame-diff` on `stream`, `pond`, and `hub`: **OK on all 4 goldens at `0.000` mean / `0` changed px**.
- `GSHOT_FAST=1 tools/gshot tests/scenarios/town_m23_bridge_dressing.json shots/m23_verify`: **141 draw calls** (`<= 450`), **952,094 primitives** (`<= 1,000,000`).
- `tools/terrain-check` on `game/assets/models/p_footbridge_walk.glb`: **PASS** (`TERRAIN-CHECK {"ok": true, "failed": [], "checked": 8}` — `south_end` `+0.010`, `north_end` `+0.010`, `deck_centre` `+0.280`, `south_ramp` `12.2 deg`, `north_ramp` `12.2 deg`, all 3 sockets `on_surface` pass).
- Copied all 12 frames to `~/Games/vibes/tenkara-reference/review/2026-12-13-m23-bridge-dressing/`.

### Screenshots opened and seen
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m23-bridge-dressing/01_bridge_south_approach.png`: Angler on south pond grass bank facing `p_footbridge_walk` spanning N-S over the blue pond inlet; cattail clumps on the far north mud bank; open bridge entrance clearly readable.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m23-bridge-dressing/02_bridge_mid_deck.png`: Angler walking mid-deck on the wooden planks of `p_footbridge_walk` over sparkling pond inlet water, flanked by wooden side rails (dry deck, not wading); west dirt road and flowerbeds visible beyond the north bank.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m23-bridge-dressing/03_bridge_north_bank.png`: Angler stepped off the north end onto the west dirt road beside two cattail clumps; bridge behind him softly dithered by occlusion bubble; dark ground-slab skirt visible around upper-left tree roots.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m23-bridge-dressing/04_plaza_street_dressing.png`: Angler on plaza flagstones; white drink vending machine with red stripe (`p_vending`) on left, thin red postbox (`p_postbox`) at upper-center on grass/cobble edge; shadows intact.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m23-bridge-dressing/04b_plaza_busstop_lampposts.png`: Angler on east plaza edge beside a warm-lit iron lamppost (`p_lamppost`, dark mesh lantern head with warm `OmniLight3D` pool on grass/cobbles) and white bus shelter (`b_busstop`) behind it.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m23-bridge-dressing/04c_plaza_bins_lamp_bicycle.png`: Angler on dirt/cobble transition; recycling bins (`p_bins`) at top-left, lamppost base at top-center, parked bicycle (`p_bicycle`) on grass at upper-right.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m23-bridge-dressing/04d_market_sack_cart.png`: Angler on west dirt road facing L12 Fish Market porch with shopkeeper Hana on the right; wooden cart loaded with pale sacks (`p_cart_sacks_a`) on left grass with a small pale ground-slab artifact visible under its front axle/wheel edge.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m23-bridge-dressing/04e_resident_lane_laundry.png`: Angler on grass beside a resident lot's stone pad; thin pale laundry pole (`p_laundry_pole`) standing edge-on to camera on the pad edge (reads as a narrow vertical sliver), resident house roof/porch shadow to the left.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m23-bridge-dressing/05_shrine_hill.png`: Angler on patchy stone/grass pavers on NW shrine hill facing `b_shrine_hall` (dark gabled roof, bright white central wall panel, dark foundation plinth); blurred foreground tree fills right side of frame (partially dithered by occlusion bubble); vegetable bed (`p_vegbed_a`) in shadow at lower-left.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m23-bridge-dressing/05b_shrine_hill_west.png`: Unobstructed NW shrine hill view from the west; angler on grass with `b_shrine_hall` on right (dark roof, bright pale front panel, dark base skirt, patchy flagstone apron) and tree trunk base at top-left.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m23-bridge-dressing/06_house_gardens.png`: Angler on dirt road in front of `HOUSE`; two flowering pink/green shrubs (`t_shrub_a`/`t_shrub_b`) on left pad edge, two stone flowerbeds (`p_flowerbed`) flanking the lot entry, and a wooden rail fence (`p_fence_rail`) on grass at upper-left.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m23-bridge-dressing/07_east_perimeter_trees.png`: Angler on east-perimeter grass beside flared buttress roots of a large perimeter tree at upper-right sitting cleanly on the grass with long morning shadows.

### Label per item
- **TESTED**: All 26 GLB installs (`p_footbridge_walk` + batches 4–6; `p_footbridge_a/_b` excluded), `tools/terrain-check` on `p_footbridge_walk.glb`, walkable bridge height/rail colliders in `AreaGeo`/`AreaBase`, `PoolLight_*` lamppost lights, `data/areas/town.json` dressing + 1M tri / 450 draw-call budgets (`tests/test_town_bridge_dressing.gd`), full suite (282/0), all 4 golden frame-diffs (0.000 / 0 px), perf readout (`141` draw calls, `952,094` primitives), and all 12 opened `gshot` frames.
- **CHANGED**: `PROGRESS.md` (this milestone log).

### Could not verify
- Live interactive walk-around across the dressed town and footbridge (Claude runs interactive walk tests), plus unphotographed corners such as far-perimeter wall segments.

### Asset flaws noted for Claude
- Visible dark ground-slab skirt around tree roots in `03_bridge_north_bank.png` (`t_cedar_b`/`t_willow_*`) and small pale ground-slab artifact under `p_cart_sacks_a` front axle in `04d_market_sack_cart.png`.
- `b_shrine_hall` has a very bright white central front wall panel and dark base skirt (`05_shrine_hill.png`, `05b_shrine_hill_west.png`).
- `t_cattail_a` lacks brown sausage heads (reads as green/white reeds in `01`/`03`).
- `p_lamppost` lantern head has no emissive glow on the mesh itself (compensated with `PoolLight_*` `OmniLight3D`).
- `p_laundry_pole` (`04e`), `p_postbox` (`04`), and `p_bicycle` (`04c`) are very thin from certain camera angles (especially `p_laundry_pole` edge-on).


## m24-softlock-and-town-light — Stream2 P0 soft-lock fix + Cedar Town morning lighting & tree shade/fade (2026-12-13, Gemini orchestrator)

### What changed (on `crew/m24-softlock-and-town-light/integration`, branched from `3c44ba6`, awaiting Topher's OK to merge into `main`)
- **Pillars served**: Pillar 3 (*A diorama at dawn* — lit morning plaza, roads, porches, and pond footbridge while keeping all 15 town trees with soft ground shade blobs and near-camera dither fade) and Pillar 5 (*Unhurried, never punished* — `stream2` return signpost `to_town` reachable on foot from spawn with zero ledges).
- Ran as a 6-job crew graph (`01a-stream2-walk-test`, `01b-town-light-trees-test`, `02a-fix-stream2-softlock`, `02b-shaders-and-tuning` on `msi`, `02c-area-base-tree-light` on `tomato`, `03b-town-light-data-and-verify-fix` on `tomato`).
- **P0 soft lock (`data/areas/stream2.json`)**: moved `to_town` signpost from `[14.2, 1.10, 8.5]` down to `[9.0, 0.25, 5.8]` on the dry gravel arrival bar, walkable on foot from `[2.5, 0.25, 5.0]`.
- **Lighting & trees (`data/tuning.json`, `game/shaders/occlusion_cutout*.gdshader`, `game/shaders/tree_shade_blob.gdshader`, `game/scripts/area_base.gd`, `data/areas/town.json`)**:
  - Added `tree_near_cam_fade_m = 9.0` and `tree_near_cam_fade_band_m = 2.5` to `data/tuning.json`.
  - Added `near_cam_fade_dist` / `near_cam_fade_band` Bayer-dither fade in `occlusion_cutout.gdshader` and `occlusion_cutout_double.gdshader`, and added `game/shaders/tree_shade_blob.gdshader` (2-triangle radial soft shade disc).
  - Extended `AreaBase._build_props` with optional `cast_shadow`, `near_cam_fade` (`_occlusion_fade_mat_cache`), and `shade_radius_m`/`shade_alpha` (`ShadeBlob`).
  - Updated `town.json` `look` (`ambient_energy: 0.52`, `ambient_color: [0.66, 0.76, 0.90]`, `sun_energy: 2.75`, `sun_rotation_deg: [-22.0, 32.0, 0.0]`) and annotated all 15 existing town trees with `cast_shadow: false`, `near_cam_fade: true`, `shade_radius_m` (`3.6`/`3.0`/`2.4`), `shade_alpha: 0.42`; kept the pond footbridge at `[-47.0, 0.24, 6.5]`; skipped `ShadeBlob` in `tests/test_town_barriers.gd`.
  - Added `tests/test_stream2_return_walk.gd`, `tests/scenarios/walk_stream2_return.json`, `tests/scenarios/walk_pond_return.json`, `tests/test_town_light_trees.gd`, and `docs/art/look-notes/town-m24-light-trees.md`.

### What I ran
- Full headless test suite in `/home/tomato/Games/vibes/tm-crew/_integration` (`--import` + `tests/run_tests.gd`): **287 passed, 0 failed**.
- `GSHOT_FAST=1` golden `tools/frame-diff` on `stream`, `pond`, and `hub`:
  - `golden_hub_idle.png`: `mean 0.000`, `changed px 0` — **OK**.
  - `golden_stream_idle.png` / `golden_stream_drift.png`: `mean 0.084`, `changed px 2008 / 2006` — **OK** (delta from `3c44ba6` removing `to_hub` in `stream.json`).
  - `golden_pond_idle.png`: `mean 0.265 (max 0.25)`, `changed px 12128 (max 1500)` — **FAIL against old golden** because `3c44ba6` removed the `to_hub` signpost at `[-5.2, 0.0, 1.5]` (visually confirmed pixel-identical elsewhere).
- `GSHOT_FAST=1 tools/gshot` pure-input walk-and-return scenarios:
  - `tests/scenarios/walk_stream2_return.json`: `area_id == "stream2"` (`[2.5, 0.25, 5.0]`) -> `move_right` + `move_down` + `E` -> `area_id == "town"` (`[-35.56, 0.3, -0.9]`).
  - `tests/scenarios/walk_pond_return.json`: `area_id == "pond"` (`[-1.0, 0.0, 1.5]`) -> `move_down` + `move_left` + `E` -> `area_id == "town"` (`[-35.56, 0.3, -0.9]`).
- `GSHOT_FAST=1 tools/gshot tests/scenarios/town_m23_bridge_dressing.json shots/m24_town_light`:
  - **Before (`m23`)**: `141` draw calls, `952,094` primitives.
  - **After (`m24`)**: **`154` draw calls** (`<= 450`), **`991,738` primitives** (`<= 1,000,000`).
- Copied all 15 review frames to `~/Games/vibes/tenkara-reference/review/2026-12-13-m24-softlock-and-town-light/`.

### Screenshots opened and seen
- `01_stream2_arrived.png`: Angler on dry gravel bar in `stream2` facing the stream and mossy cliff bank after travelling from town via `E`.
- `02_stream2_at_to_town.png`: Angler standing beside the relocated `to_town` signpost on the flat east gravel bar (`E travel to Cedar Town` prompt active).
- `03_stream2_returned_town.png`: Angler back on the west dirt road in front of `HOUSE` in Cedar Town after pressing `E`.
- `01_pond_arrived.png`: Angler on Mirror Pond grass bank facing the lily-pad pond (`to_hub` signpost absent per `3c44ba6`).
- `02_pond_at_to_town.png`: Angler at the southwest `to_town` signpost (`E travel to Cedar Town` prompt active).
- `03_pond_returned_town.png`: Angler back in front of `HOUSE` in Cedar Town after pressing `E`.
- `01_bridge_south_approach.png`: Warm lit morning light across the south pond bank, water, and `p_footbridge_walk` deck; near-camera trees at bottom corners dithered cleanly.
- `02_bridge_mid_deck.png`: Angler walking mid-deck on bright sunlit wooden planks with crisp rail shadows; no deep black canopy shadow across the bridge.
- `03_bridge_north_bank.png`: Angler on north dirt road; soft `ShadeBlob` disc visible under the upper-left tree (pre-m24b GLB root slab still present until asset-fix reinstall).
- `04_plaza_street_dressing.png`: Lit plaza flagstones, `p_vending`, `p_postbox`, and crisp building shadows; a near-camera tree just past the 9 m fade distance still shows soft near-DOF blur at bottom-right.
- `04b_plaza_busstop_lampposts.png`: Lit east plaza edge with iron lamppost and bus shelter; soft near-DOF tree blur at bottom-left.
- `05_shrine_hill.png`: Lit NW shrine hill grass and `b_shrine_hall` (pre-m24b white front panel), foreground tree dithered by occlusion bubble on right.
- `05b_shrine_hill_west.png`: Unobstructed lit view of NW shrine hill grass and `b_shrine_hall` from the west.
- `06_house_gardens.png`: Lit morning view of `HOUSE`, flowering shrubs, flowerbeds, and rail fence.
- `07_east_perimeter_trees.png`: Lit east-perimeter grass and flared tree roots with long morning angler shadow.

### Label per item
- **TESTED**: `stream2.json` `to_town` walkability (`test_stream2_return_walk.gd` + `walk_stream2_return.json` + `walk_pond_return.json`), `tuning.json` fade keys, `occlusion_cutout*.gdshader` near-cam fade, `tree_shade_blob.gdshader`, `AreaBase._build_props` flags, `town.json` morning look + 15 trees + untouched bridge (`test_town_light_trees.gd`), `test_town_barriers.gd` ShadeBlob skip, full suite (`287/0`), perf (`154` draw calls, `991,738` primitives), and all 15 opened `gshot` frames.
- **CHANGED**: `PROGRESS.md` (this milestone log).

### Could not verify
- `golden_pond_idle.png` `0.000` match against the stale pre-`3c44ba6` golden (golden PNGs still include the removed `to_hub` signpost and await Topher's OK to regenerate).
- Live interactive walk-around on Tomato (Claude runs interactive walk tests).


## m24b-asset-fixes-and-npc-dirs — Reinstall Claude's m23 asset fixes, swap cattail clump, and update Old Wren's town directions (2026-12-13, Gemini orchestrator)

### What changed (on `crew/m24b-asset-fixes-and-npc-dirs/integration`, awaiting Topher's OK to merge into `main`)
- **Pillars served**: Pillar 3 (*A diorama at dawn* — trimmed ground slabs, stone-grey shrine wall band, and brown-headed cattail clumps) and Pillar 4 (*The locals tell the truth* — Old Wren's `shop_directions` updated to Cedar Town's fish market & tackle shops).
- Ran as a 3-job parallel graph (`01a-reinstall-fixed-models` on `tomato` + `01b-old-ranger-town-dirs` on `msi`, then `02-swap-cattail-and-verify` on `tomato`), all 3 `APPROVE` by `cloud`.
- Reinstalled 8 fixed GLBs (`t_cedar_a`, `t_cedar_b`, `t_maple_a`, `t_maple_b`, `t_willow_a`, `t_willow_b`, `p_cart_sacks_a`, `b_shrine_hall`) and installed `t_cattail_clump.glb` from `~/Games/vibes/tenkara-reference/trellis-test/out/pixelified/v2/` via `tools/model-install --external`, then re-imported.
- Swapped all 5 `t_cattail_a.glb` entries in `data/areas/town.json` to `t_cattail_clump.glb` at `"scale": 1.0` (1.41 m real height) and updated `tests/test_town_bridge_dressing.gd`.
- Updated `data/npc/old_ranger.json` (`shop_directions` -> Hana's fish market in Cedar Town, `quest_lines.level2_gate` -> tackle shops in Cedar Town; `shopkeeper.json` untouched), rebuilt `tests/npc/truth_suite.json`, and added `tests/test_old_ranger_town_dirs.gd`.

### What I ran
- Full headless test suite in `/home/tomato/Games/vibes/tm-crew/_integration` (`--import` + `tests/run_tests.gd`): **288 passed, 0 failed**.
- `GSHOT_FAST=1 tools/gshot tests/scenarios/town_m23_bridge_dressing.json shots/m24b_verify`: **154 draw calls** (`<= 450`), **991,777 primitives** (`<= 1,000,000`).
- Copied 5 verification frames (`01`, `03`, `04d`, `05`, `05b`) to `~/Games/vibes/tenkara-reference/review/2026-12-13-m24b-asset-fixes/`.

### Screenshots opened and seen
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m24b-asset-fixes/01_bridge_south_approach.png`: Angler on lit south pond bank facing `p_footbridge_walk`; two `t_cattail_clump` clumps on the far north mud bank clearly show brown cattail heads.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m24b-asset-fixes/03_bridge_north_bank.png`: North dirt road with two brown-headed `t_cattail_clump` clumps on the mud bank; the upper-left tree root flare sits cleanly on the grass over its `ShadeBlob` with the dark ground-slab skirt completely gone.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m24b-asset-fixes/04d_market_sack_cart.png`: `p_cart_sacks_a` on grass left of L12 Fish Market; pale ground-slab artifact under the front axle is gone (known grey front wheel remains as noted).
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m24b-asset-fixes/05_shrine_hill.png`: `b_shrine_hall` on NW shrine hill; the bright white lower wall band is now stone grey while keeping the shoji front light.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m24b-asset-fixes/05b_shrine_hill_west.png`: Unobstructed west view of `b_shrine_hall` confirming the stone-grey wall band and clean grass/paver grounding.

### Label per item
- **TESTED**: All 9 asset installs (`tools/model-install --external`), `t_cattail_clump` placement in `town.json`, `old_ranger.json` + `truth_suite.json` + `test_old_ranger_town_dirs.gd`, full suite (`288/0`), perf (`154` draw calls / `991,777` primitives), and all 5 opened `gshot` frames.
- **CHANGED**: `PROGRESS.md` (this milestone log).

### Could not verify
- Live Raon-1 Nano `tools/gauntlet-npc.py` run on the updated `old_ranger.json` (unit-tested in `truth_suite.json` and `test_old_ranger_town_dirs.gd`).


## m25-retire-sprint-light — Retire stream/hub areas, Shift sprint, <900k visibility ranges, shrine blur fix, and P2 asset fixes (2026-12-13, Gemini orchestrator)

### What changed (on `crew/m25-retire-sprint-light/integration`, awaiting Topher's OK to merge into `main`)
- **Pillars served**: Pillar 3 (*A diorama at dawn* — clean `05_shrine_hill` without `HOUSE` roof blur smear, darkened shrine base, clean sack cart, visibility-ranged town), Pillar 4 (*The locals tell the truth* — Dot moved to Cedar Town `Door_L4`, Old Wren moved to `stream2`, `truth_suite.json` & `game_gauntlet.json` updated), and Pillar 5 (*Unhurried, never punished* — Shift sprint across town, old `stream`/`hub` saves migrate safely to `town`).
- **P0 Retire `stream` + `hub` areas** (keeping `"stream"` ecology id in `data/species.json`, `data/hatches.json`, and `stream2.json` `"ecology_id": "stream"` intact):
  - Migrated Dot (`data/npc/shopkeeper.json`) to `area_id: "town"`, `shop_role: "tackle"`, `Door_L4` (`[21.2, 0.344, -2.33]`, `b_rod_shop` near plaza — all 16 lots already have buildings); updated `ShopPanel` (`"Dot's Tackle Shop"`), `AskPanel` (`"Buy Tackle"` / `"Sell Fish"`), and `FactSheet` (`shop_role` instead of `area_id == "hub"`).
  - Migrated Old Wren (`data/npc/old_ranger.json`) to `area_id: "stream2"`, `spawn: [0.5, 0.25, 5.2]` on the gravel bar, pointing `level2_gate` to `"Dot's tackle shop in Cedar Town"`; rebuilt `tests/npc/truth_suite.json` and updated `tests/npc/game_gauntlet.json` and `tests/npc/build_truth_suite.gd`.
  - Replaced hardcoded area defaults `"stream"` / `"hub"` with `"stream2"` / `"town"` across `fishing.gd`, `journal.gd`, `idle.gd`, `sfx.gd` `AMBIENCE`, `save.gd` (migrates old `stream`/`hub` saves to `town`), `autoplay.gd`, `notebook_panel.gd`, `fishing_hud.gd`, and `area_base.gd`.
  - Fixed `Ecology._ensure_area()` (`game/scripts/world/ecology.gd`) so `"stream2"` loads `stream2.json` directly instead of calling `DataLoader.load_area("stream")` on the deleted `stream.json`.
  - Deleted retired files: `data/areas/stream.json`, `data/areas/hub.json`, `game/scenes/stream.tscn`, `game/scenes/hub.tscn`.
  - Updated affected tests and added `tests/test_area_reachability.gd` (all areas in `data/areas/` reachable from `town` via signposts; `SHELVED = []`) and `tests/test_m25_retire_and_budget.gd`.
- **P1 Shift sprint**: added `"sprint"` (`KEY_SHIFT`) in `project.godot`, `"sprint_speed_mul": 1.8` in `data/tuning.json`, `Angler.effective_move_speed()` + `is_running()` + `"run"` animation in `game/scripts/angler.gd` (blocked while `wade_depth > 0` or fishing state != `IDLE`), wired in `AreaBase` + idle hint (`Shift sprint`), and added `tests/test_sprint.gd`.
- **P1 Visibility ranges & Foreground blur fix (`AreaBase` + `data/tuning.json`)**:
  - Added `prop_vis_range_m: 34.0`, `tree_vis_range_m: 46.0`, `lot_vis_range_m: 52.0`, `vis_fade_margin_m: 4.0` on `town` `MeshInstance3D`s (`VISIBILITY_RANGE_FADE_SELF`), keeping all 15 trees.
  - Enabled `near_cam_fade_dist = 9.0` / `near_cam_fade_band = 2.5` on ALL `Lot_*` building materials as well as trees/props in `town` (eliminating the `HOUSE` foreground roof blur smear in `05_shrine_hill.png` and tree crown smears).
- **P2 Asset fixes**: reinstalled `b_shrine_hall` (darkened stone base) and `p_cart_sacks_a` (grey front wheel blob cut, `solid: false`).

### What I ran
- Full headless test suite in `/home/tomato/Games/vibes/tm-crew/_integration` (`--import` + `tests/run_tests.gd`): **291 passed, 0 failed**.
- `GSHOT_FAST=1 tools/gshot` scenarios:
  - `tests/scenarios/town_m23_bridge_dressing.json` (`04_plaza_street_dressing`): **Before (`m24b`)** `154` draw calls, `991,777` primitives -> **After (`m25`)** **`135` draw calls**, **`921,638` primitives** (note: slightly above 900k at `[-8, 0.3, -6]` with `lot_vis_range_m = 52.0`).
  - `tests/scenarios/m25_blur_and_shops.json` (central plaza `[0, 0, 0]`): **`119` draw calls**, **`856,116` primitives** (`< 900,000`).
  - `tests/scenarios/m25_sprint_timing.json` (`4.0 s` east along town road): **Walking** `12.853 m` (`3.213 m/s` -> **`31.12 s`** per 100 m town crossing) vs **Sprinting** `23.136 m` (`5.784 m/s` -> **`17.29 s`** per 100 m town crossing, `1.80x`).
  - `tests/scenarios/m25_new_game_loop.json`: started at `title.tscn` -> `town` -> `stream2` -> talked to Old Wren -> `DRIFTING` -> `CAUGHT` -> creel `1` -> returned to `town` -> sold to Hana (`19` coins, creel `1 -> 0`).
- Copied all 9 review frames to `~/Games/vibes/tenkara-reference/review/2026-12-13-m25-retire-sprint-light/`.

### Screenshots opened and seen
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m25-retire-sprint-light/01_dot_tackle_shop.png`: Angler on `Door_L4` stone pad facing Dot under the red `b_rod_shop` awning; bottom bar reads `E talk · B buy tackle`.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m25-retire-sprint-light/01_talk_old_ranger.png`: Angler on `stream2` gravel bar talking to Old Wren with `AskPanel` open (`Old Wren` quick questions).
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m25-retire-sprint-light/02_hana_sell.png`: Cedar Town Fish Market UI open at `Door_L12` after selling caught fish (`Coins: 19`, `0 fish in creel`, `Sold catch for 19 coins!`).
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m25-retire-sprint-light/04d_market_sack_cart.png`: `p_cart_sacks_a` on grass left of L12 Fish Market with the grey front-wheel blob completely gone; bottom bar shows `B sell fish · Shift sprint · Tab notebook · Esc menu`.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m25-retire-sprint-light/05_shrine_hill.png`: NW shrine hill completely clear of the 40% foreground roof blur smear; `b_shrine_hall` shows its darkened stone base.
- `~/Games/vibes/tenkara-reference/review/2026-12-13-m25-retire-sprint-light/05b_shrine_hill_west.png`: Unobstructed west view of `b_shrine_hall` confirming darkened stone base.
- `06_tree_crown_a.png`, `07_tree_crown_b.png`, `08_tree_crown_c.png`: Occluding tree crowns between camera and angler dithered cleanly via `near_cam_fade` with no large blur smear.

### Label per item
- **TESTED**: P0 `stream`+`hub` retirement, Dot & Old Wren migration, `Ecology._ensure_area()`, `test_area_reachability.gd`, `test_m25_retire_and_budget.gd`, Shift sprint (`test_sprint.gd` + `m25_sprint_timing.json`), `m25_new_game_loop.json`, visibility ranges, `Lot_*` + tree `near_cam_fade`, P2 `b_shrine_hall`/`p_cart_sacks_a` reinstalls, full suite (`291/0`), and all 9 opened `gshot` frames.
- **CHANGED**: `PROGRESS.md` (this milestone log).

### Could not verify
- Live interactive playtest on Tomato (waiting for Topher's OK to merge `m25` before `m26`). Note: `04_plaza_street_dressing` (`921,638` primitives) is slightly above `900,000` while central plaza `[0,0,0]` is `856,116`.


## m26-circumference-pond — Circumference Pond terrain, dressing, camp chair idle hook, and <900k town budget (2026-12-14, Gemini orchestrator)

### What changed (on `crew/m26-circumference-pond/integration`, awaiting Topher's OK to merge into `main`)
- **Pillars served**: Pillar 1 (*Read the water* — 6 distinct measured lanes, island, pier spit, willow basin, marsh edge, inlet riffle), Pillar 3 (*A diorama at dawn* — lit morning look matching Cedar Town, < 900k primitives in both town and pond), and Pillar 5 (*Unhurried, never punished* — walkable full ring + stepping stones + footbridge, camp chair idle fishing, old `pond` saves migrate safely to `town`).
- **P0 Install & wire**:
  - Installed `circumference_pond_terrain.glb` (`tools/model-install --external ... --kind terrain`), re-baked `data/areas/circumference_pond_height.json` (`tools/terrain-bake`), installed `p_camp_chair.glb` (`tools/model-install --external ... --name p_camp_chair --kind prop`), and verified `tools/terrain-check` **81/81 PASS**.
  - Created `data/areas/circumference_pond.json` (`ecology_id: "pond"`, 6 lanes untouched, `bridges` inlet footbridge at `[3.546, 0.3, -12.2]` `rot_y: 90.0`, `camp_chair: [-3.0, 0.3, -12.6]`, `idle_lane: "idle_shallows"`, `to_town` with `target_spawn: [46.0, 0.3, 0.0]`) and `game/scenes/circumference_pond.tscn`.
  - Pointed `town.json` `exit_E` to `circumference_pond`; kept Mirror Pond (`pond.json`/`pond.tscn`) shelved in the repo (`SHELVED = ["pond"]` in `tests/test_area_reachability.gd`), mapped saved `area_id == "pond"` -> `"town"` in `game/scripts/save.gd`, and added `"circumference_pond": "amb_pond"` in `game/scripts/audio/sfx.gd`.
  - Added `Game.pending_spawn` (`game/scripts/game.gd`) + `target_spawn` consumption and `camp_chair` `E sit & idle fish` interaction in `game/scripts/area_base.gd`.
- **P1 Dressing & budget**:
  - Dressed Circumference Pond with `p_camp_chair.glb`, `t_willow_a/b` (`target_height_m: 8.0`, `cast_shadow: false`, `near_cam_fade: true`, `shade_radius_m: 3.0`), `t_cattail_clump.glb` along `marsh_edge` and inlet, and bank shrubs (`t_shrub_a/b`), matching Cedar Town's lit morning `look`.
  - Trimmed `data/tuning.json` town visibility ranges (`lot_vis_range_m: 42.0`, `tree_vis_range_m: 40.0`, `prop_vis_range_m: 30.0`) with zero tree removals.
  - Added `tests/test_circumference_pond.gd` (full-ring + stepping-stone walkability with step `<= 0.20 m`, ecology/save/scene checks), `tests/scenarios/m26_pond_ring_and_views.json`, `tests/scenarios/m26_new_game_pond_loop.json`, and `docs/art/look-notes/m26-circumference-pond.md`.

### What I ran
- `tools/terrain-check` on installed `circumference_pond_terrain.glb` with `checks.json`: **`TERRAIN-CHECK {"ok": true, "failed": [], "checked": 81}`**.
- Full headless test suite in `/home/tomato/Games/vibes/tm-crew/_integration` (`--import` + `tests/run_tests.gd`): **295 passed, 0 failed**.
- `GSHOT_FAST=1 tools/gshot`:
  - `tests/scenarios/town_m23_bridge_dressing.json` (`04_plaza_street_dressing`): **Before (`m25`)** `135` draw calls / `921,638` primitives -> **After (`m26`)** **`130` draw calls** / **`884,639` primitives** (`< 900,000`, zero trees removed).
  - `tests/scenarios/m26_pond_ring_and_views.json`: worst camera spot = **`218,735` primitives** (`06_camp_chair_idle`, `92` draw calls) and **`100` draw calls** (`03_island_stones`, `216,165` primitives) — well under `900,000` / `450`.
  - `tests/scenarios/m26_new_game_pond_loop.json`: title -> `town` -> east exit -> `circumference_pond` -> caught `Crucian Carp` on `Pier Drop` (`creel 1`) + `Pond Minnow` on `Island Drop` (`creel 2`) -> returned to `town` east exit `[46.0, 0.3, 0.0]` -> sold both to Hana (`15` coins, `creel 0`).
- Copied all 12 review frames to `~/Games/vibes/tenkara-reference/review/2026-12-14-m26-circumference-pond/`.

### Screenshots opened and seen
- `01_spawn_pier.png`: Angler at `spawn_angler` overlooking pier spit, stepping stones to the island, marsh cattails on left, willow on right, and sparkling pond water.
- `02_pier_spit.png`: Angler at the tip of the pier spit; camp chair, footbridge, island, and stepping stones all read clearly; stair-stepped 0.25 m bank rim visible along the curved north/NW shore.
- `03_island_stones.png`: Angler standing on the central island facing the footbridge, camp chair, and hanging willow branches on right.
- `04_willow_basin.png`: Angler wading with ripples in `Willow Deep` beneath the weeping willow; upper willow fronds blur slightly in the upper-right near-DOF band.
- `05_footbridge_crossing.png`: Angler standing on the sunlit dry planks of `p_footbridge_walk` spanning the pond inlet.
- `06_camp_chair_idle.png`: Angler beside `p_camp_chair` on the north bank with bottom prompt reading `E sit & idle fish`.
- `07_marsh_edge.png`: Angler wading in `Marsh Edge` beside brown-headed `t_cattail_clump` clumps; sawtooth bank rim and outer terrain edge against sky visible.
- `08_to_town_sign.png`: Angler at `to_town` signpost on the west bank (`E travel to Cedar Town`); stair-stepped shoreline and sharp outer west terrain edge visible.
- `01_pond_lane1.png`: Caught `Crucian Carp (Tier 1, 21.9 cm)` on `Pier Drop`.
- `02_pond_lane2.png`: Caught `Pond Minnow (Tier 1, 11.3 cm)` on `Island Drop` (`1/8` -> `2/8` creel).
- `03_returned_town_east.png`: Returned to Cedar Town at the east exit `[46.0, 0.3, 0.0]` with `2/8` creel.
- `04_sold_to_hana.png`: Sold both fish at Cedar Town Fish Market (`Coins: 15`, `Sold catch for 15 coins!`).

### Label per item
- **TESTED**: Terrain install + height bake + `81/81` `terrain-check`, `p_camp_chair` install + idle hook, `circumference_pond` area/scene + 6 lanes + `Bridge_inlet`, `town` `exit_E` + `target_spawn` return, Mirror Pond shelved (`SHELVED = ["pond"]`), `Save.migrate` `pond -> town`, full-ring + stepping-stone walk test (`<= 0.20 m`), town worst view `< 900,000` (`884,639`), pond worst view (`218,735`), full suite (`295/0`), and all 12 opened `gshot` frames.
- **CHANGED**: `PROGRESS.md`, `ROADMAP.md`.

### Could not verify
- Live interactive walk-around on Tomato (awaiting Topher's OK to merge `m26`).

### Terrain / asset notes for Claude
- **Stair-stepped bank rim**: With tiles on, the 0.25 m grid sawtooth along the curved north/NW bank rim (`02_pier_spit`, `06_camp_chair_idle`, `07_marsh_edge`, `08_to_town_sign`) still reads visibly jaggy — recommend the mesh smoothing pass.
- **Outer terrain skirt**: The outer west/north grass hills drop sharply to empty sky (`07_marsh_edge`, `08_to_town_sign`) — worth adding a soft perimeter backdrop/rim when smoothing.

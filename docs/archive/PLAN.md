# Tenkara Morning, Phase 1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans. Steps use checkbox (`- [ ]`) syntax. **Executor split:** Part A (toolchain) is built by Claude; Part B (the game) is built by Pi/Qwen4 in milestones with a checkpoint each. Pi never edits `tools/`.

> **Update 2026-12-13 [Topher]:** Phase 1 is built. The world has since changed: Cedar Town replaced the hub as the start area and the only hub, `stream2` (upper Cedar Brook) is area 1 and `pond` is area 2. The original `stream` and `hub` are retired and deleted (see DESIGN.md, World map). Tasks B5/B6 below are kept as the record of what was built; their file lists name retired files.

**Goal:** A playable HD-2D tenkara fishing skeleton (2 areas, 1 hub, 2 seasons) with true, spoken NPC answers, and the foundations later phases need.

**Architecture:** Godot 4 project, GDScript, everything data-driven from JSON in `data/`. Blender (blendkit) builds 3D world assets; characters are built by `tools/npc-sprite` (3D rig -> pixel sheets, spec JSON, gated) and shown with `CharacterSprite`; static icons/fish are 48x64 pixel art gated by `sprite-check` (AI route only when Topher says so). Two local sidecars (NPC LLM server, Kokoro) are started by one launcher. The game computes truth; the NPC model only phrases the fact sheet it is handed.

**Tech Stack:** Godot 4.7 (pacman), GDScript, Blender 5.3 + blendkit, Kokoro (`~/.local/share/hermes-tts/.venv`), llama.cpp (Krafton fork `raon-1-nano` branch, Vulkan) serving Raon-1 Nano, ComfyUI via `~/imagegen/make_image.py`, Python 3 tools.

**Spec:** `DESIGN.md` in this folder (copy of `~/Work/tenkara-morning-design.md`). Read it first; this plan argues from it.

## Global Constraints
- Machine: Omarchy Linux, RX 6700 XT 12 GB, 12 threads, 62 GB RAM. Metric units everywhere.
- Project root: `~/Games/vibes/tenkara-morning/`. the builder agent may edit `game/`, `data/`, `assets-src/`, `tests/`, `PROGRESS.md`; it may NOT edit `tools/`, `DESIGN.md`, `AGENTS.md`.
- No hard locks, no soft-locks: population floor above zero; every state has a way forward.
- First build: 2 seasons (spring, autumn), 2 areas + 1 hub (now: `stream2` + `pond` + Cedar Town). Code must be written for N seasons and N areas (data only to add).
- Soft gating through gear: no area is locked; gear tier caps the fish tier you can land.
- Typed NPC questions (4 chips + text box); the question path takes a plain string from any source (voice later).
- Idle fishing: bite rate = 1/3 of active, fish size <= 40% of species max, trophies/biggest fish active-only, creel limit applies, default policy "release". Starting values, tunable.
- Hatch window, fight length, creel size, prices: starting values listed in each task, all in `data/tuning.json`, never hard-coded.
- GPU rule: image generation and model swaps only through `~/imagegen/make_image.py` (idle-guard); never while a milestone test is running; batch them.
- The builder sees the game only through `tools/gshot`, and must open the screenshots it takes and write one line per frame saying what it sees. Anything not seen in a frame is labelled UNVERIFIED.
- Labels per item: TESTED (a test or gshot run proved it AND the frames were opened), CHANGED (edited, only reasoned about), NOT A BUG. Never write "verified" for something only read.
- Stop at every checkpoint and wait for Topher to say "continue".

## Review Focus
Inputs the spec implies but no feature task exercises on its own. Each gets a test in the owning task.
1. **NPC asked something outside the fact sheet** ("what's your favourite colour?", empty, 2 000 characters, gibberish, a prompt-injection line): answers in character, states no game fact, never crashes (Task B4).
2. **Player keeps every fish** until population hits the floor: bites still occur, bite rate stays > 0, game still finishable (Task B3).
3. **Creel full while a fish is on the line, or while idling**: the fish is released automatically with a message; idle stops; no stuck state (Task B3).
4. **Save mid-day, quit, reload**: money, gear, journal, populations, clock and season identical; a save with an older `version` migrates and loads (Task B1).
5. **Season or time-of-day changes during a cast, a fight or an NPC reply**: no crash, the fight resolves, the reply finishes with the old facts (Tasks B2, B4).

## File Structure (project root `~/Games/vibes/tenkara-morning/`)
```
AGENTS.md  DESIGN.md  PLAN.md  PROGRESS.md  README.md     # AGENTS.md = tools + rules for the builder
project.godot
game/scenes/ game/scripts/ game/ui/ game/assets/          # Godot content
data/ tuning.json items.json species.json insects.json seasons.json hatches.json areas/<id>.json npc/<id>.json
assets-src/models/<name>/<name>.py                        # blendkit scripts (Blender world assets)
assets-src/sprites/ assets-src/prompts/                   # sprite sources, image prompts
tests/ run_tests.gd test_*.gd                             # headless Godot tests
tools/ gshot kokoro-say npc-serve sprite-check launch.sh gauntlet-npc.py GODOT-NOTES.md   # Claude-owned
```

---
# PART A: Toolchain (Claude builds; Topher installs Godot)

### Task A0: Godot installed (Topher)
- [ ] Topher runs `! sudo pacman -S godot`. Verify: `godot --version` prints 4.7.x.

### Task A1: `gshot`, the Godot screenshot harness
**Files:** Create `tools/gshot`, `tools/gshot_driver.gd`, `tests/scenarios/hello.json`.
**Interfaces:**
- Produces: `tools/gshot <scenario.json> [outdir]`. Scenario JSON: `{"scene":"res://game/scenes/x.tscn","steps":[{"wait":0.5},{"key":"ui_accept"},{"action":"cast","hold":0.4},{"shot":"name"},{"eval":"Game.state_summary()"}]}`. Writes `outdir/<name>.png`, prints each `eval` result as one JSON line, exit 0 on success, 2 on timeout, 3 on a script error. `tools/gshot --autoplay <area_id> [--seed N]` runs the autoplay bot (Task B7 provides `Autoplay`), prints a JSON verdict `{"finished":bool,"seconds":n,"stuck":[...]}`.
- [ ] Failing check: run `tools/gshot tests/scenarios/hello.json` before it exists -> command not found.
- [ ] Implement: a bash wrapper with `timeout ${GSHOT_TIMEOUT:-120}`, an EXIT trap that `pkill`s the Godot child it started, a post-check printing `WARN` if any `godot` process it launched survives; `gshot_driver.gd` is an autoload that reads the scenario path from `OS.get_cmdline_user_args()` and executes steps with real `Input.parse_input_event`, `get_viewport().get_texture().get_image().save_png`. Windowed render under the current Wayland session at 1280x720; headless dummy renderer is NOT used (screenshots need a real renderer).
- [ ] Verify: `hello.json` (a plain 3D scene with a cube) produces `hello.png` that is not black (mean pixel > 5), exits 0, and `pgrep godot` shows nothing afterwards. A scenario with an infinite wait exits 2 at the timeout and leaves no process.

### Task A2: `kokoro-say`
**Files:** Create `tools/kokoro-say`.
**Interfaces:** Produces `tools/kokoro-say "text" --voice <name> -o out.wav [--speed 1.0]`, voices from `voices-v1.0.bin`; `tools/kokoro-say --list-voices`; stdout: the output path and duration in seconds. Uses the hermes-tts venv, model `kokoro-v1.0.int8.onnx`.
- [ ] Verify: three voices render `.wav` files with duration > 0.5 s and not silence (peak amplitude > 0.05), a 400-character input succeeds, and a missing voice name exits non-zero with the voice list.

### Task A3: `npc-serve` and the NPC gauntlet
**Files:** Create `tools/npc-serve`, `tools/gauntlet-npc.py`, `tests/npc/gauntlet.json`.
**Interfaces:** Produces `tools/npc-serve start|stop|status` serving an OpenAI-compatible `/v1/chat/completions` on `127.0.0.1:8090`; reads `tools/npc-model.env` (model path, binary, flags). `tools/gauntlet-npc.py` runs 20 canned prompts (persona + a fact sheet + a question) and scores: (a) answer states no fact outside the sheet (checked against a forbidden-claims list per case), (b) in character, (c) < 60 tokens, (d) latency to first sentence. Prints PASS/FAIL per case plus tok/s.
- [ ] Build the Krafton fork: `git clone -b raon-1-nano https://github.com/krafton-ai/llama.cpp ~/npc/llama.cpp`, `cmake -B build -DGGML_VULKAN=ON`, build `llama-server` only, nice'd and single-job so it does not starve a running model. Download `Raon-1-nano-gguf:Q4_K_M` (2.08 GB).
- [ ] Run with thinking disabled (`--reasoning off`, `{"enable_thinking": false}`) and compare with a short capped think; record which passes the gauntlet.
- [ ] Verify: gauntlet pass rate >= 17/20 and time-to-first-sentence < 1.5 s on the GPU. **Decision gate:** if Raon fails to build or fails the gauntlet, switch `npc-model.env` to a small stock model on stock runtime and re-run; record the choice in `AGENTS.md`. Report to Topher either way.

### Task A4: `sprite-check` and the day-one sprite test
**Files:** Create `tools/sprite-check`, `data/sprite_standard.json` (the one global standard).
**Interfaces:** Produces `tools/sprite-check <png|dir> [--ref ref.png]` printing JSON `{file, pass, failures:[...]}`. `sprite_standard.json`: `{"cell":[48,64],"palette_max":24,"outline":"dark","scale_factor":1,"fps_walk":8}`. Checks: dimensions are multiples of the cell, <= palette_max unique opaque colours, background fully transparent (alpha 0 or 255 only, no semi-transparent halo), silhouette IoU >= 0.6 against `--ref` if given.
- [ ] Failing test first: `tests/test_sprite_check.py` with a good fixture (passes) and four bad fixtures (wrong size, 60 colours, soft alpha edge, wrong silhouette), each asserting the exact failure string.
- [ ] Implement, run tests green.
- [ ] **Day-one sprite test (Claude runs):** generate one angler idle frame and 4 walk frames with ComfyUI (one batch swap), downscale + quantize; also render the same pose from a simple Blender figure (blendkit `character` preset) to pixels. Run `sprite-check` on both. Write which route wins per asset class (static art, animated characters) into `AGENTS.md`. Report to Topher with the sprites.

### Task A5: Project scaffold, `AGENTS.md`, `GODOT-NOTES.md`, launcher
**Files:** Create the folder tree above, `AGENTS.md`, `tools/GODOT-NOTES.md`, `tools/launch.sh`, `project.godot` (empty valid project, autoload `Game` stub, gshot driver autoload).
**Interfaces:** `tools/launch.sh` stops Qwen4 units (`systemctl --user stop strata-qwen4-*`), runs `npc-serve start`, waits for health, starts the game, and on exit stops `npc-serve`. `AGENTS.md` lists every tool with one example command, the rules from Global Constraints, and the sprite/NPC decisions from A3 and A4.
- [ ] Verify: `tools/gshot tests/scenarios/hello.json` works from the project root; `AGENTS.md` mentions every file in `tools/`; `GODOT-NOTES.md` explains importing a blendkit `.glb` (forward -Z, up +Y), GDScript style, and how to write a headless test.
- [ ] Copy DESIGN.md and this plan into the folder as `DESIGN.md` and `PLAN.md`; `git init` the project and commit.

---
# PART B: The game (the builder agent builds; one milestone at a time)

Every milestone: write failing tests in `tests/`, implement, run `godot --headless --path . -s tests/run_tests.gd` (prints `N passed, M failed`), run the milestone's `gshot` scenario(s), **open every frame and write one line per frame**, update `PROGRESS.md` (What changed / What I ran / Label per item / Could not verify), commit, then STOP.

### Task B1: Skeleton and foundations (CHECKPOINT 1)
**Files:** Create `game/scripts/registry.gd`, `modifiers.gd`, `save.gd`, `loadout.gd`, `angler.gd`, `clock.gd`, `data_loader.gd`; `game/scenes/area_base.tscn`, `angler.tscn`; `data/*.json` stubs; `tests/test_*.gd`.
**Interfaces (Produces, used by every later task):**
- `Registry.get_item(id: String) -> Dictionary` (`{id,type,tier,name,...}`), `Registry.items_of_type(type: String) -> Array`; types: rod, line, tippet, fly, insect, fish, food, outfit, pet.
- `Modifiers.add(source_id: String, stat: String, op: String, value: float)`, `Modifiers.remove(source_id)`, `Modifiers.get(stat: String, base: float) -> float`; ops `add`, `mul`; stats include `bite_window`, `move_speed`, `sell_price`, `carry_capacity`.
- `Loadout` : `{rod_id, line_id, tippet_id, fly_or_bait_id}`; `Game.loadouts: Array[Loadout]` (phase 1 ships one); `Game.active_loadout -> Loadout`.
- `Save.write(slot: int) -> bool`, `Save.read(slot: int) -> Dictionary`, file `user://save_<slot>.json` with `"version": 1`, `Save.migrate(d: Dictionary) -> Dictionary`.
- `Clock`: `Clock.hour: float`, `Clock.season_id: String`, `Clock.advance(dt)`; one in-game day = 12 real minutes, one season = 6 days (tunable).
- `Angler`: layered sprite node with child layers `body, hat, vest, rod`, one shared animation clock (`play(anim: String)`); animations `idle, walk, cast, strike, fight, net`.
- Level/area loading: `Game.load_area(id: String)` reads `data/areas/<id>.json`; adding an area never edits `.gd` files.
- [ ] Tests (names + assertions): `test_registry_tier_range` (every item tier in 1..5), `test_modifiers_stack` (`add` mul 1.2 and add 0.1 on `bite_window` base 0.6 -> 0.82; `remove` restores 0.6), `test_save_roundtrip` (write then read equals state), `test_save_migrates_old_version` (a `version:0` fixture loads and gains `version:1`), `test_seasons_are_data` (a third fake season in a test JSON loads with no code change), `test_area_loads_from_json`.
- [ ] Scene: a gray-box area with the REAL angler: instance `CharacterSprite` (`game/scripts/character_sprite.gd`, `setup("angler")`, play idle/walk/run) from `game/assets/characters/angler/` (already built; do not regenerate or hand-edit; `tests/scenarios/angler_preview.json` + `game/scripts/angler_preview.gd` show how the look-dev scene lights it), tilt-shift depth of field and glow via `WorldEnvironment`/`CameraAttributesPractical`, follow camera that does not clip terrain.
- [ ] Verify: tests green; `gshot` scenario shows the angler standing in the HD-2D scene (frames opened); a walk scenario shows motion between two frames.

### Task B2: The fishing loop (CHECKPOINT 2)
**Files:** `game/scripts/fishing/cast.gd`, `drift.gd`, `bite.gd`, `fight.gd`, `net.gd`; `game/ui/fishing_hud.tscn`; `tests/test_fishing_*.gd`.
**Interfaces:** `Fishing.cast(lane_id: String, power: float) -> void`; signals `rise(fish_id, lane_id)`, `hooked(fish_id)`, `landed(fish: Dictionary)`, `escaped(reason: String)` where `reason` in `snapped, late, spooked, lost`; `Fight.step(dt, rod_tip_up: float) -> void` with a tension 0..1 and a snap at > 1.0 sustained 0.4 s.
- Starting values (in `data/tuning.json`): strike window 0.6 s (x1.5 with a matched fly), fight 10-25 s, spook memory: a lane cast 3 times within 60 s drops bite chance by half for 120 s, drag: a fly moving > 1.4x current speed is refused.
- [ ] Tests: `test_late_strike_misses`, `test_strike_in_window_hooks`, `test_tension_snaps_tippet`, `test_fight_ends_within_25s`, `test_spook_lowers_chance`, `test_drag_refused`, `test_gear_tier_caps_landable_fish` (tier-2 rod vs tier-4 fish snaps).
- [ ] Verify: a `gshot` scenario that casts, waits for the rise ring, strikes, fights, nets; frames show cast, drift, rise ring, fight tension, net.

### Task B3: Hidden systems, ecology, economy (CHECKPOINT 3)
**Files:** `game/scripts/world/hatch.gd`, `ecology.gd`, `economy.gd`, `creel.gd`, `journal.gd`, `idle.gd`; data tables.
**Interfaces:** `Hatch.active(area_id, season_id, hour) -> Array[String]` insect ids; `Hatch.fly_matches(fly_id, insect_id) -> bool`; `Hatch.inspect(area_id, method: String) -> Array[String]` for the player's hatch check (`method` in `net_drift`, `flip_rock`; costs 3 s in-game, shows the active insects in the HUD; this is how a player verifies an NPC's tip, and its result must equal `Hatch.active`); `Ecology.population(area_id, species_id) -> float`; `Ecology.release(area, species)` (+1), `Ecology.keep(area, species)` (-1), `Ecology.new_season(area_id)`; `Creel.add(fish) -> bool`, `Creel.capacity()` (base 8, modified by `carry_capacity`); `Economy.sell_price(fish) -> int`; `Journal.record(fish)`, `Journal.biggest(area_id) -> Dictionary`; `Idle.tick(dt)`.
- Formulas (starting values): logistic spawning `pop' = min(cap, pop + 0.35 * pop * (1 - pop/cap))` per season; floor `max(2, 0.05 * cap)`; bite rate multiplier `clamp(pop/cap, 0.15, 1.0)`; price `base[tier] * size_factor`, `base = [10, 25, 60, 140, 320]`.
- [ ] Tests: `test_release_raises_population`, `test_keep_lowers_population_never_below_floor`, `test_bite_rate_positive_at_floor`, `test_spawning_capped`, `test_hatch_schedule_by_season_and_hour`, `test_hatch_check_matches_active`, `test_idle_rate_is_third_of_active`, `test_idle_size_cap_40pct`, `test_idle_never_trophy`, `test_idle_stops_when_creel_full`, `test_full_creel_releases_hooked_fish`, `test_idle_never_outearns_active` (a simulation of 30 in-game minutes both ways), `test_journal_records_biggest`.
- [ ] Verify: tests green; a gshot scenario shows the HUD with season, time, hatch hint, creel count.

### Task B4: NPCs, Kokoro and subtitles (CHECKPOINT 4)
**Files:** `game/scripts/npc/factsheet.gd`, `npc_client.gd`, `tts_client.gd`, `subtitles.gd`; `game/ui/ask_panel.tscn`; `data/npc/<id>.json`.
**Interfaces:** `FactSheet.build(npc_id: String, question_kind: String) -> Dictionary` (kinds: `whats_working`, `hot_water`, `biggest_catch`, `where_is`, `free`), facts from `Hatch`, `Journal`, `Economy`, area data; `NpcClient.ask(npc_id: String, text: String) -> void` signals `sentence(text: String, idx: int)`, `done()`; `TtsClient.say(text: String, voice: String) -> AudioStream` generated per sentence (uses `tools/kokoro-say`'s service mode or a persistent Kokoro process); `Subtitles.show(text, seconds)` renders in a letterbox band that never overlaps the water area (tested by layout, not by eye alone).
- Prompt rule: system prompt = persona + the fact sheet as a list + "Answer in one or two short sentences using only these facts. If the answer is not here, say you don't know." Quest-critical lines are pre-written and pre-voiced in `data/npc/<id>.json`; the model never carries them.
- [ ] Tests: `test_factsheet_matches_hatch` (sheet for autumn 07:00 lists exactly `Hatch.active`'s insects), `test_factsheet_biggest_matches_journal`, `test_empty_question_ok`, `test_long_question_truncated_at_300_chars`, `test_injection_line_ignored` (the answer equals the in-character fallback or contains no facts beyond the sheet), `test_question_during_reply_queues_not_crashes`, `test_subtitle_rect_outside_water_rect`.
- [ ] **NPC truth test:** `tools/gauntlet-npc.py` is reused with the game's real fact sheets over 12 questions x 2 seasons; any answer naming a fly, place or fish not in the sheet fails.
- [ ] Verify: tests green; gshot frames show the ask panel, subtitles in the band, and an NPC reply (audio files exist and are non-silent).

### Task B5: Area 1, the mountain stream (CHECKPOINT 5) [DONE; `stream` retired 2026-12-13, area 1 is now `stream2`]
**Files:** `data/areas/stream.json`, `assets-src/models/stream_*/…py`, `game/scenes/stream.tscn`, sprites (fish x3, NPC, props) generated per `AGENTS.md` decisions.
- [ ] Build world assets with `bk-start`/`bk-run`/`bk-review`/`bk-final` (3 passes for foliage/terrain per the kit); generate sprites; run `sprite-check` on every sprite; level 1 has 3 fish species (tiers 1-3), 4 insects, 6 lanes, a trophy fish active only in autumn at dawn, and one NPC.
- [ ] Verify: autoplay (`gshot --autoplay stream`) finishes the level goal with `finished:true`; frames of spring and autumn differ in palette; `sprite-check` passes for every shipped sprite.

### Task B6: The hub and area 2 (CHECKPOINT 6) [DONE; `hub` retired 2026-12-13, shop and market now in Cedar Town]
**Files:** `data/areas/hub.json`, `data/areas/pond.json`, shop UI scenes, the gear-upgrade items (no gate item).
- [ ] Hub trading post: fish market (sell), one shop counter for rod/line/fly purchases, ONE shopkeeper NPC (the stream already has its angler NPC) [Topher 2026-12-08]. Area 2: a pond with different species and hatches. **Soft gating only, no gate item and no locked area [Topher 2026-12-08]:** area 2 is walkable from the start; with tier-1 gear most of its species are out of reach (the tippet snaps or the fish refuses) and anything above the gear's size cap snaps off; a better rod/line/tippet bought in the hub opens them up. The player must be able to see WHY (e.g. a "your tippet is too light for this fish" note), not just fail silently.
- [ ] Verify: tests for buy/sell and for soft gating (tier-1 gear cannot land the pond's big species; after buying the upgrade it can); autoplay completes hub -> stream -> hub (buy upgrade) -> pond -> trophy -> end screen.

### Task B7: Audit and the no-soft-lock autoplay (CHECKPOINT 7, final)
**Files:** `game/scripts/autoplay.gd` (the bot: fishes, keeps or releases by a policy, sells, buys), `tests/test_autoplay_*.gd`.
- [ ] Autoplay must finish the whole game from three different seeds and from a "keep everything" policy and a "release everything" policy; each prints `finished:true`. Any stuck state is a failing test.
- [ ] Write the punch list for phase 2 in `PROGRESS.md`: everything still bad, with frame references, console errors and numbers. Be brutally honest. This list is the deliverable.

## Self-Review (Claude)
- Spec coverage: intent/NPC truth (B4), keep/release ecology and economy (B3), idle rule (B3), seasons as data (B1, B5), hatches/hot spots (B3, B5), hub (B6), gear soft gating (B2, B6), foundations 1-7 (B1; voice-ready text path B4), toolchain (A1-A5), art pipeline decision (A4), launcher/GPU rule (A5). Not in phase 1 by design: insect netting and rock-flipping beyond the hatch check (phase 2), loadouts beyond one (B1 model only), vest, museum, cooking, pets, outfits, home, seasons 3-4, areas 3-10.
- Types: `Loadout`, `Modifiers.get`, `Registry.get_item`, `Hatch.active`, `Ecology.*` are defined once (B1/B3) and only consumed later.
- Proportion: bodies are not written out; only signatures, values the spec pins, test names and verify commands.

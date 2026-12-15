# Tenkara Morning: Cloud LLM GDD Workshop Brief

## Instructions for the Cloud LLM
You are helping Topher run a clean-slate Game Design Document (GDD) workshop for **Tenkara Morning**, a cozy isometric HD-2D tenkara fishing game rebuilt in **Godot 4.7.2** and **Blender 5.3** while carrying over proven local tooling and assets.

Follow this exact 4-stage workflow. Do NOT skip ahead or rush past approval gates.

### Stage 1: Detailed Game Vision Prompt
- Synthesize the Audited Project Snapshot below into a crisp, detailed **Game Vision Prompt** covering: core fantasy, player loop, fishing feel, world/areas, NPCs, art/audio direction, scope boundaries, and what is explicitly OUT of scope for v1.
- Present the prompt to Topher and ask for corrections or additions.
- Wait for Topher's explicit approval before moving to Stage 2.

### Stage 2: Generate the Clean-Slate GDD (`GDD.md`)
- Using the approved prompt and the carryover scaffold below, generate a complete, implementation-ready `GDD.md` covering:
  1. Core Pillars & Player Fantasy
  2. Core Gameplay Loop & Tenkara Fishing Mechanics (casting, drift, strike, landing, tackle/flies)
  3. World, Areas, Progression & Economy
  4. Characters, Dialogue & Cozy Systems
  5. Art Direction, Camera, Scale & Audio Spec (aligned to Godot 4.7.2 Forward+, Blender 5.3 `blendkit`, and 2D sprite pipelines)
  6. Technical Architecture & Scene/Data Contracts (Godot 4.7.2 typed GDScript, testability, `gshot` visual verification hooks)
  7. Carryover Scaffold Integration (exact tools/assets reused vs. rebuilt)
  8. Explicit Non-Goals & Scope Guardrails

### Stage 3: Iterative Review & Clarification Loop
- After presenting `GDD.md`, list the top 3 to 5 open design decisions, ambiguities, or scope risks.
- Loop with Topher: incorporate his clarifications, cuts, and additions into `GDD.md` cleanly on each pass.
- Repeat until Topher explicitly says `GDD.md` is locked.

### Stage 4: Master Checklist & Final Local Crew Orchestrator Prompt
Once `GDD.md` is locked, produce two ready-to-save files:
1. **`MASTER_CHECKLIST.md`**:
   - Milestone-ordered build plan from vertical slice to complete game.
   - Every task tagged with a `crew` size (`S`, `M`, or `L`), explicit file ownership (`owns`), dependencies, and verification command (`TEST_ONLY=...`, `gshot` scenario, `autoplay`, or `blendkit` + `model-shot`).
   - Clear separation between Godot code tasks (test-first pairs: failing test job -> implementation job) and Blender 3D / 2D sprite tasks.
   - Explicit human playtest checkpoints at the end of every milestone.
2. **`CREW_ORCHESTRATOR_PROMPT.md`**:
   - A final prompt for Topher's local **Qwen4 (`Qwen4-35B-A3B`)** agent to orchestrate the build AND execute tasks via `crew` alongside the MSI laptop and cloud reviewer.
   - Must enforce the **Turn-Based VRAM Architecture** (because `tomato` has a single 12 GB RX 6700 XT GPU, Qwen4 cannot run as an orchestrator and a heavy worker simultaneously):
     - **Orchestrator Turn (Qwen4):** Read `GDD.md` + `MASTER_CHECKLIST.md` -> generate the next milestone's `crew` queue JSON (assigning `S` tasks so `msi` can pull them alongside `tomato`, `M`/`L` tasks to `tomato`, disjoint `owns`, test-first pairs, and `gshot`/`model-shot` checks) -> lint the queue -> present the milestone summary to Topher and stop to free VRAM.
     - **Approval Gate (Topher):** Approve the milestone queue before running `crew`.
     - **Worker Turn (`crew`):** Run `crew` on the milestone integration branch (`tomato` [Qwen4] on L/M/S, `msi` on S, `cloud` on reviews only; optional `breaker` if jobs pass review but fail in play). Respect `crew.toml` auto-pause when windowed Godot is open and never mix ComfyUI image generation with active milestone runs.
     - **Checkpoint Turn (Qwen4):** Collect test results, `gshot` / `model-shot` frames, and review notes -> update `MASTER_CHECKLIST.md` -> pause for Topher's playtest and clarification loop before merging to `main` or queuing the next milestone.

---

## Audited Project Snapshot (Populated by Qwen4/Vivian audit, 2026-12-14)

Sources audited read-only on 2026-12-14: `~/Games/vibes/tenkara-morning/` (main @ dd5bad7), `~/Games/vibes/tenkara-reference/`, `~/Games/vibes/tm-crew/`, `~/Games/vibes/tm-crewtool/`, plus `~/Projects/crew`, `~/Games/blender-assets/blendkit/`, `~/Projects/sprite-kit/`. Every claim below is grounded in files that were actually read; anything not confirmed is marked [UNCONFIRMED - NEEDS TOPHER INPUT].

### 1. Core Game Vision & Pillars

**What it is:** A cozy third-person tenkara (Japanese fly fishing, no reel) game in an HD-2D look — pixel-art sprites standing in a real lit 3D world, tilt-shift DoF, glow, warm dynamic light, Octopath Traveler as the stated look reference. Built originally as a capability test of local coding agents ("can Qwen4 finish a real game with a real toolchain"); not shipping to Steam. [DESIGN.md]

**The signature hook:** NPCs are small on-device language models (Raon-1 Nano, 1.5B effective, served locally) whose answers are TRUE. The game computes truth (active hatch, hot spots, journal records, prices, populations) and builds a compact fact sheet; the model only phrases facts it is handed and says "I don't know" otherwise. Quest-critical lines are pre-written/pre-voiced, never model-generated. Replies are spoken with local Kokoro TTS per sentence, letterboxed subtitles that never cover the water. An NPC tip actually makes you catch more fish. [DESIGN.md, AGENTS.md]

**Fishing pillars (FISHING-REWORK.md section 3, Topher-approved):**
1. Read the water — seams, pockets, foam lines, fish shadows and rises are visible and mean something.
2. Your feet are the reel — reach is rod + line only (~7-8 m), so positioning and stealth are the first skill.
3. The drift is the game — keep the line off the water; drag is visible and refused.
4. The take is subtle — primary cue is the LINE going taut then sliding off in the fish's direction; species/fly take differently; fake-outs exist.
5. The fight is the rod, not a meter — V1 is 1D side pressure: the hooked fish swims left/right, the player swings the rod the opposite way (mouse/arrow/right stick).
6. Every failure has a visible reason — never a silent dice roll. A skilled player CAN land a fish one tier above their gear; two tiers above stays effectively impossible.
7. Minimal HUD — rod bend, line shape, splash and sound carry information; optional assist meter for accessibility.

**Cast flow (final, after two playtest iterations):** reticle follows mouse/stick (aiming never costs anything); first click locks aim; press-and-HOLD the cast button and the rod swings 12<->2 o'clock for as long as you hold (unlimited false casts, no wariness); release on a forward green window = good cast, release toward the back = bad cast. "Relaxed Cast" easy assist exists. (The earlier tap-each-stroke rhythm was REPLACED because tapping did not work in playtest.) [FISHING-REWORK.md §0, §9]

**Core loop:** walk the bank or wade, position inside the reach ring, cast, watch the dead drift (rod tip high, line off water), strike when the line goes taut, fight with side pressure, net, then keep or release. Wading counts as positioning: closer = more reach, less stealth. Spooking is gentle and never punishing (lanes recover in ~11 s, always shows why). [FISHING-REWORK.md]

**Idle fishing [Topher's rule]:** camp chair fishes for you at ~1/3 the active bite rate, fish up to ~40% of species max size, no trophies, creel limit applies, default policy release, and it must NEVER out-earn active play (enforced by a simulation test). [DESIGN.md, PLAN.md B3]

**World (current map, 2026-12-13 decisions):** Cedar Town is the start area and the only hub — a 100 m radial town, 8 road exits, walkable from the start, Shift to sprint. Live exits: W -> upper Cedar Brook (`stream2`, area 1, Old Ranger guide NPC), E -> Circumference Pond (area 2: island, pier spit, reed marsh, willow basin, inlet riffle; replaces Mirror Pond). N (Alpine Trail) and S (Coast Road) are closed barriers; NE/SE/SW/NW reserved for future areas. Retired and deleted: original lower `stream` and `hub` trading post (species/NPCs/shop moved to stream2 + town; do not re-add). Shelved, kept in repo: Mirror Pond (`pond`) for a later rework. [DESIGN.md "World map", ROADMAP.md]

**Soft gating [Topher]:** no hard area locks anywhere. Gear tier (5 tiers: rods, fly effectiveness, fish size/value) decides the biggest fish you can land; areas offer fish up to a tier ceiling. Exploration is never punished. [DESIGN.md, ROADMAP.md §0]

**Hidden systems (all data-driven):** time of day, 2 seasons shipped (spring/autumn) with code written for N seasons, hatches (matching fly lengthens bite window), hot spots per species/season/time, ecology populations (release adds, keep subtracts, spawning capped, floor above zero so over-keeping can never soft-lock), economy (kept fish sell at the town fish market to Hana; price scales with size; money buys rods/line/tippet/flies). [DESIGN.md, PLAN.md B3]

**Phase order:** P1 skeleton (2 areas, core fishing, hidden systems, NPCs) -> P2 insects, tiers, loadouts -> P3 areas 3-10 + seasons 3-4 -> P4 museum + cooking buffs -> P5 pets, outfits, home -> P6 voice input. Long-term: 8-10 areas, 4 seasons, town stores, museum, cooking, pets (a corgi, obviously), outfits, home. [DESIGN.md]

**Look decisions:** real HD-2D with a heavy lean into Octopath (Topher 2026-12-10; `docs/art/hd2d-look-target.md` overrides ENVIRONMENT.md's "restrained post-processing"). One pixel density for the whole world: 64 px/m (character art pixel = environment texel = 1/64 m; Sprite3D pixel_size 0.015625); angler ~115-122 px tall; ground tiles 128x128 px = 2x2 m; Nearest filtering. Camera: narrow-FOV perspective pulled back, fixed three-quarter follow, never clipping terrain; current target ~FOV 26-32, pitch 32-35 deg (tunables in Game.tuning). Wading fixed via alpha-scissor sprites + water_y shader + ripple collar + footstep rings. Occlusion: screen-space dithered cutout "bubble" (40% normalized ellipse) for anything between camera and angler. Budgets: <= 1,000,000 triangles/scene (town target < 900,000), <= 450 draw calls, 1440p60 on the RX 6700 XT, GPU <= 12 ms. [ENVIRONMENT.md, ROADMAP.md, PROGRESS.md m16-m26]

**Explicitly OUT of scope for v1 [DESIGN.md]:** no combat, no survival, no multiplayer, no mobile build, no speech input (typed questions only; voice input is a later phase), no Steam release. v1 = 2 seasons, 2 water areas + 1 town, complete start-to-finish loop (title -> town -> area 1 -> area 2 -> end screen) with no soft-locks.

### 2. Current State & Progress Summary

**Built, tested, and merged (as of audit date):**
- Phase 1 skeleton complete (tasks B1-B9): foundations (Registry, Modifiers, Save v1 + migration, Loadout, Clock), fishing loop, hidden systems/ecology/economy/creel/journal/idle, NPCs + Kokoro TTS + subtitles + fact sheets, title/end screens, field notebook (4-tab 2-page spread), ultra-minimal HUD, autoplay audit (3 seeds, keep-all/release-all policies), human-playability passes B8/B9. [ROADMAP.md §1, PROGRESS.md]
- Fishing rework R1 (scale/reach/aim + zone-based lanes), R2 (rhythm cast), R2.1 (tap-cast, replaced), R2.2 (lock-and-hold swing cast + 1D side-pressure fight), R3 (drift, rod tip, drag, sasoi, hi-vis readable line/rod) — all merged. R4-R8 and the final animation pass have NO completion entries in PROGRESS.md [UNCONFIRMED - NEEDS TOPHER INPUT on exact status]. [FISHING-REWORK.md §9, PROGRESS.md]
- Art passes ART-1..3 (fish sprites + 5 new species, item/fly/insect sprites + UI panels, UI theme + title + camera pull-back + character-scale plumbing). [PROGRESS.md]
- Wading-everywhere fix (m12, 2026-12-12) confirmed by Topher 2026-12-13: no longer "walking on water". [ROADMAP.md §1b]
- Crew-era milestones m10-m26 merged: tree lines, foreground, cool dawn, Cedar Town terrain/buildings/tiles/occlusion-bubble/exits/fish-market-NPC/triangle-cap/barrier-visuals/main-flow-town/bridge+dressing/softlock-fix+morning-light/asset-fixes, retirement of stream+hub, Shift sprint, visibility ranges, and Circumference Pond install+wire+dress (m26, 2026-12-14). [PROGRESS.md]
- Test suite: 295 passed / 0 failed at m26 (run in `tm-crew/_integration`); golden frame-diff tooling (`tools/frame-diff`) gates visual regressions; NPC truth suite 48 cases (2 NPCs x 2 seasons x 12 questions) built from the game's own fact sheets. [PROGRESS.md m25/m26]
- Verified end-to-end autoplay loops: title -> town -> stream2 -> talk to Old Wren -> drift -> catch -> sell to Hana; and title -> town -> Circumference Pond -> catch -> sell. [PROGRESS.md m25/m26]
- Characters: angler + 3 NPCs via `tools/npc-sprite` (64x64 frames, 5 views mirrored to 8 directions, animations idle/walk/run/wade/cast/hookset/fight/net). [AGENTS.md]
- 12 fish species in `data/species.json`; 7 have swim/hooked animations in `~/Projects/sprite-kit/out/` (ayu_t1, char_trophy_t3, crucian_t1, iwana_t1, minnow_t1, sakuramasu_t4, yamame_t2). Animation install into the game is deliberately NOT done yet (loading contract undecided — see §7). [AGENTS.md "Animated sprites", audit]

**In flight / unmerged at audit time:**
- m27 (camera zones + interior scene support, code-only) on crew branches: 7-job queue in `crew/queue/m27-camera-zones-and-interiors/` (camera zone math, AreaGeo interior decks, angler cam-relative + save, deck-walk/doors fix, interior fixture + tests, gshot + contract). Integration branch in `tm-crew/_integration`; the `tm-crew/msi` worktree holds 2 staged-but-uncommitted files (m27 look-note + interior camera walk scenario). Queue JSON + report are untracked in the main checkout. [git status, crew/queue/]
- Next queued after m27/m28: building interiors starting with the player house and fish market (TRELLIS furniture + scripted room shells; Topher decisions recorded 2026-12-14: keep uneven floor, two rooms joined by a threshold with a 90-degree camera rotate, keep cutaway posts/roof beams). [ROADMAP.md NOW block]
- Older open jobs: T7 (town pond fishing), T8 (look pass, road de-tiling), J1 (fish-animation design note only — do NOT install sprite-kit output). [ROADMAP.md]
- `main` is 15 commits ahead of `origin/main` (unpushed). [git status]

**Known gaps flagged in-repo:** NPC fact sheets too thin (~half the answers are "I don't know" for things the game knows — biggest catch, trophy timing, Dot not knowing she IS the tackle shop); movement feel (speed/acceleration/camera follow) unjudged; fish sprites for caught-fish/catalog and menu icons still open; rod still not drawn procedurally; cast animation doesn't follow the real 12<->2 drill yet. [ROADMAP.md §1b/§2]

### 3. Hard-Won Lessons Learned (Do Not Repeat These Mistakes)

**Godot 4.7 / GDScript quirks [LESSONS-LEARNED.md]:**
1. `Object.get()` cannot be overridden with 2 arguments — name stat lookups something else (`get_stat`).
2. Godot 4.7 treats Variant type inference (`:=`) from ternaries/`get_node()` as a Parse Error — always explicitly type and cast (`as Node3D`).
3. `SceneTree._initialize()` runs BEFORE autoload `_ready()` — defer test starts with `call_deferred`.
4. New `class_name` scripts are invisible until `godot --headless --path . --import` — run it before gshot or tests.
5. Animation name aliases are data (`strike` -> `hookset` in the angler manifest), not code.
6. `Image.load_from_file("res://...")` works in-editor but will NOT work on export — use `load()`/`ResourceLoader` before bundling.
7. A `test_*.gd` with a parse error hangs the headless runner forever — check `scr.can_instantiate()` before `.new()` and keep a 30 s `_process()` timeout that calls `quit(2)`.
8. gshot's historic "1 fps" was vsync on a hidden Hyprland window, NOT VRAM — vsync is now forced off; `GSHOT_FAST=1` for bot runs.
9. Autoload methods are not properties — `node.get("count")` on a method returns null; use `call()` or a typed reference.

**Fishing-feel lessons [FISHING-REWORK.md §0, PROGRESS.md]:**
- Tap-each-stroke casting failed in playtest (2nd tap cast before a rhythm could start) — replaced by press-and-hold swing with a release window.
- Space/hold-tip fighting was replaced by 1D side pressure (swing opposite to the fish's run) — it "feels much better" per Topher.
- The original loop was "Stardew-style meter play with no water reading in it, which is the one thing that makes tenkara tenkara" — Topher's verdict: "needs to be reworked for sure."
- Wading that doesn't submerge the sprite reads as walking ON water — fixed with alpha-scissor + waterline shader + ripple collar; Topher confirmed the fix.
- Mechanics first, animations later: placeholder animation is fine while R1-R6 land; one animation pass afterwards.
- Design the feel WITH Topher (his real tenkara experience) before a builder implements; never let a builder redesign it alone.

**Sprite/3D pipeline constraints [AGENTS.md, art/README.md, ENVIRONMENT.md]:**
- Never bake the tenkara rod or line into sprite sheets (explodes canvas size, kills AI consistency, prevents dynamic bend) — draw them procedurally in Godot. [GEMINI-SPRITE-RESEARCH.md conclusion 2]
- Characters come from `tools/npc-sprite` JSON specs only; never hand-edit PNGs; rebuild from spec. Known rough edges (faceless, grey-hair-over-face) are accepted for now.
- AI pixel sheets (Nano Banana) go through `tools/sheet-chop` (magenta keyed, proper-pixel-art snap, 32 colors, 160x80 fish canvas facing left); JPEG downloads bleed pink into outlines.
- blendkit flat colors need dark albedos (~0.15-0.30/channel) because the game's sun_energy is 9.5, or they glow white; rocks/ground usually take the game's own shaders instead (preview with `model-shot --material rock|ground`).
- Blender views alone say nothing about in-game looks — ALWAYS run `tools/model-shot` and READ the frame.
- `bk-tex` AI texture generation swaps Tomato's own Qwen4 model out for 2-4 min — batch every texture ONE `bk-tex batch` call, timeout >= 900 s, tomato jobs only.
- Terrain comes from Colab/TRELLIS bakes installed via `tools/model-install --external`; orientation is unverified — `model-shot --snap` first; known flaws (dark ground slabs, soft tree textures) get handled, not hidden.
- Qwen-Image 2.1 is licensed NON-COMMERCIAL — fine for prototyping, swap shipped assets to Apache-2.0 models or the Blender 3D-to-2D pipeline if this ever ships commercially. [GEMINI-SPRITE-RESEARCH.md conclusion 3]
- GEMINI-SPRITE-RESEARCH.md was written for WINDOWS and an older repo state (32 px/m assumptions are halved; Blender is 5.3 not 5.2 LTS; its "[Verified]" tool-version tags were never checked). Treat it as background, not truth. [ENVIRONMENT.md "Corrections"]

**Agent/test/crew pitfalls [CREW.md, PROGRESS.md Tool requests]:**
- Crew agents' `godot` is time-limited (10 min authors, 4 min reviewers/breaker via `crew/bin/godot`); a probe script with an error never reaches `quit()` and hangs — make probes quit on every path.
- `*.import` files are gitignored, so fresh crew worktrees regenerate default import settings (broke ambience loop tests) — `crew/setup.sh` copies them from the main checkout; change import settings ONLY in the main checkout.
- Scope unit-test checks with `TEST_ONLY=`/`TEST_SKIP=`; a `TEST_ONLY` name that doesn't exist fails the run; never `tail -3 | grep ' 0 failed'` (the summary isn't in the last 3 lines once a test prints).
- `.crew-scratch/` leaked into reviewer diffs and deadlocked a job (guard blocks unstaging); `.uid` files for owned scripts are auto-allowed.
- A check that writes files makes them part of the job (`build_truth_suite.gd` regenerates `tests/npc/truth_suite.json` — list it in `owns`).
- Milestone integration branches are cut from main when the milestone starts; merge main in for later runner changes.
- Never run image generation or model swaps during a milestone test; the GPU is shared (single 12 GB RX 6700 XT).
- Topher plays with a windowed Godot; `crew.toml [pause]` auto-pauses tomato (job re-queued, not failed) — `tools/launch.sh` also runs `crew pause tomato`.
- TTS must never be called synchronously on the main thread (0.6-1.3 s block per sentence freezes the game) — background thread/sidecar. [GEMINI-IDEAS.md]
- Trust only "TESTED" when a screenshot was actually opened; "ran it" without a frame opened is CHANGED at best. [HANDOFF.md rule 2]

### 4. Proven Carryover Scaffold (Keep for the Fresh Rebuild)

**Carry over vs. rebuild — the boundary:**
- CARRY OVER: everything in `tools/`, `crew/` config, `crew.toml`, the external toolchains (`~/Projects/crew`, blendkit, sprite-kit), `data/` schemas + validated tables (species/items/insects/seasons/hatches/tuning/palette/sprite_standard/character specs/NPC personas), validated art in `game/assets/` (characters, fish/flies/insects/items sprites, tiles, models, audio placeholders), `tests/` harness + truth-suite builder + golden frames, shaders (water, occlusion bubble, rock/ground, tilt-shift), and the docs that encode decisions (`docs/art/hd2d-look-target.md`, look-notes, `LESSONS-LEARNED.md`, `FISHING-REWORK.md` §0/§9, `ENVIRONMENT.md` adopted decisions).
- REBUILD FRESH: game architecture, scenes, GDScript gameplay systems, progression wiring. The old repo's `game/scripts` (33 scripts incl. fishing/, world/, npc/) and 15 scenes are reference material, not scaffold — the clean-slate rebuild writes them new against the same data contracts.

**Toolchain & scripts (`tools/`, `crew/`, `tests/`) — exact inventory:**
- `tools/gshot <scenario.json> [outdir]` — leak-proof Godot screenshot harness: real renderer, scripted steps (`wait/key/action/shot/eval`), exit 0/2/3, EXIT-trap kills Godot; `GSHOT_FAST=1` = 5-20x game speed for bot runs; `tools/gshot --autoplay <area_id> [--seed N]` plays headless and prints a JSON verdict. Scenarios live in `tests/scenarios/` (55 files). Driver: `tools/gshot_driver.gd` (autoload).
- `tools/crew` — 8-line shim; the real crew tool is `crew` on PATH from `~/Projects/crew` (`crew lint <m> --deep`, `crew run`, `crew watch`, `crew pause <worker>`).
- `tools/crew-check gshot tests/scenarios/<x>.json --fast --expect key:value` — crew-facing check wrapper; bot runs: `tools/crew-check autoplay campaign --seed 1 --expect finished:true --expect catches:>=10`.
- `tools/frame-diff` — golden-frame regression gate (m21/m22 ran all 4 goldens at 0.000 mean / 0 changed px).
- `tools/model-install assets-src/models/<name>` (blendkit-stamped only) and `tools/model-install --external <glb> --kind prop|terrain|building --source TEXT` (Colab/TRELLIS assets; checks GLB 2.0, size, tri budget; writes `.source.json`; allow-listed to `tenkara-reference/trellis-test/out/`).
- `tools/model-shot <file.glb> --area <area> [--material rock|ground] [--terrain SOCKET] [--snap]` — renders the model in the REAL area with game light/shaders/camera; the sign-off frame for 3D assets.
- `tools/terrain-bake` + `tools/terrain-check <glb> <checks.json>` (+ `terrainlib.py`) — bakes height grids; measures surface heights at named points, steepest step along slope lines, sockets in `.kit.json` (m26 pond: 81/81 PASS).
- `tools/tile-install <png>` — 64x64 ground tiles (1 m at 64 px/m); enforces opaque + every color in `data/palette_master.gpl`.
- `tools/npc-sprite build data/characters/<name>.json` — JSON spec -> 64x64, 5-view character sheets + manifest + preview GIFs (CPU, 10-40 s); `list`/`validate` subcommands; gate must print `success:true`.
- `tools/sprite-check <png|dir> [--ref]` + `data/sprite_standard.json` — acceptance test: cell multiples, palette cap, hard alpha, silhouette IoU vs Blender ref.
- `tools/sheet-chop SHEET --names ...` — AI sheet (flat magenta) -> clean sprites; fish 160x80 facing left; uses proper-pixel-art venv `~/.local/share/pixelart-venv`.
- `tools/npc-serve start|stop|status` + `tools/npc-model.env` — Raon-1 Nano Q4_K_M (Krafton llama.cpp fork, Vulkan, thinking OFF) at `127.0.0.1:8090/v1/chat/completions`. Gauntlet: 20/20 twice + 10/10 held-out; GPU first sentence ~0.2 s, 35-49 tok/s. Validated system prompt wording is in AGENTS.md (keep it; retest changes with `tools/gauntlet-npc.py`).
- `tools/kokoro-say "text" --voice <v> -o out.wav` — local TTS (~0.6-1.3 s/sentence); venv `~/.local/share/hermes-tts/.venv`.
- `tools/launch.sh` — stops `strata-qwen4-*` user services, starts npc-serve, waits for health, launches the game, cleans up on exit.
- `tools/look_stats.py` / `tools/look_compare.py` — frame metrics vs HD-2D references + labeled side-by-side sheets (use instead of writing PIL scripts).
- `tools/sfx-synth.py` — synthesized placeholder SFX/ambience (`game/assets/audio/*.wav`; loop via `.import` loop_mode=2); `Sfx` autoload plays them; muted in gshot (`GSHOT_SOUND=1` to hear).
- `tools/gauntlet-npc.py` — NPC truth gauntlet (forbidden-claims scoring); `tests/npc/build_truth_suite.gd` builds the 48-case suite from live fact sheets; `tests/npc/truth_suite.json`, `heldout.json`, `game_gauntlet.json`.
- Misc proven: `tools/anim-chop`, `tools/comfy-repaint`, `tools/strip-batch`, `tools/GODOT-NOTES.md` (blendkit GLB import: forward -Z, up +Y; headless rules).
- `crew/` config: `AGENT.md` (crew agent overrides: job file list = whole permission, no commits, no PROGRESS edits, no checkpoint stops), `setup.sh` (copies main checkout's `*.import` into the worktree + conditional `--import`), `bin/godot` (time-limited wrapper), `crew.toml` (worktree_root `../tm-crew`; `[checks]` suite/test commands; `[pause]` tomato while windowed Godot runs). Crew tests: `crew/tests/test_crew_check.py`, `test_godot_wrapper.py`, `test_setup.py`.
- `tests/run_tests.gd` — headless runner printing `N passed, M failed`; `TEST_ONLY=`/`TEST_SKIP=` presets `test:`/`suite`; 30 s hang timeout.

**3D & 2D asset pipelines (external, verified present):**
- blendkit: `~/Games/blender-assets/blendkit/` — `bk-start`, `bk-run`, `bk-review`, `bk-status`, `bk-final`, `bk-tex` (list/synth/make/batch), `bk-index`, `bk-new`, `bk-pack`, `bk-snippet`, `bk-test`, `bk-viewport` (NEVER run for agents), plus `blendkit.py`, `scenekit.py`, `terrain.py`, `texgen.py`. Blender 5.3 headless; no rigging/animation. Review gates: props 2 reviews, trees/foliage/buildings 3, terrain 4; `BK_ALLOW_UNREVIEWED` is Topher's only. Read `~/Games/blender-assets/README.md` + `docs/PI-PROMPT-modeling.md` first. Model loop: plan.json before first run -> bk-run -> fix VERIFY FAILs -> READ draft sheet -> bk-review -> bk-final -> model-install -> model-shot + READ frame.
- `~/Projects/crew` — ORCHESTRATING.md (roles, queue format, lint, running, hand-offs, end-of-milestone), `crewlib/`, `bin/`. Worker roster: tomato (Qwen4, L/M/S), msi (RTX 3050 4 GB, S only), cloud (OpenRouter deepseek-v4.1-flash reviews only), breaker (opt-in, anti-cheat review), beelink (too slow for default crew). Queue JSON shape (from m27 examples): `{id, title, size, worker, deps, base_branch, owns[], context[], brief, checks[], review, max_attempts}`.
- `~/Projects/sprite-kit` — headless Aseprite + Lua fish animation: `tools/new-fish-batch <milestone> <fish_id>...` queues crew jobs (~3 min/fish on Qwen4; passes `tools/check_fish.py`); `species/<fish_id>.lua` fin settings; outputs `_sheet.png` + `.json` (swim 16 frames, hooked 8 frames + mouth points); results land in `~/Projects/sprite-kit-crew/_integration/out/` until merged; Topher judges motion from `_x4.gif` before merge. NOT crew-ready for NPCs/pets/angler (rig system exists, needs Claude).

**Reusable art & data (validated, worth carrying):**
- `data/`: `species.json` (12 species, tiers t1-t4 incl. char_trophy_t3 + koi_trophy_t4), `items.json`, `insects.json`, `hatches.json`, `seasons.json`, `look.json`, `tuning.json` (98 keys — every fishing/fight/spook/drift/camera constant), `palette_master.gpl` (the one global palette), `sprite_standard.json`, `areas/` (town, stream2, circumference_pond, shelved pond + 3 height grids), `npc/` (fishmonger/Hana, old_ranger, shopkeeper/Dot personas), `characters/` (4 npc-sprite specs). Schemas are the contract: Registry types rod/line/tippet/fly/insect/fish/food/outfit/pet; areas are pure data (adding an area never edits `.gd`).
- `game/assets/`: characters (angler 8 anims x 5 views + 3 NPCs), fish/flies/insects/items sprite sets (sheet-chop pipeline, canvases documented in `art/README.md`), models (installed GLBs + `.kit.json` sockets), textures/tiles (64 px/m, palette-gated), title art, audio placeholders.
- `assets-src/models/`: 6 blendkit model dirs (stream terrain, 3 cedar tree variants, mossy boulders, fern clump) with committed review history (`out/draft/runs.jsonl` must stay committed).
- Shaders/look: water shader (current seams), screen-space dithered occlusion cutout (40% ellipse, `near_cam_fade` for tree crowns/foreground buildings), rock/ground materials via `SceneLook`, tilt-shift DoF + AgX + morning-light setup; all tuned in `docs/art/look-notes/` (~35 notes) + `docs/art/hd2d-look-target.md`.
- `tests/golden/` + `tests/fixtures/` + 55 scenario JSONs — the visual-regression net worth re-creating against.

### 5. Four-Folder Audit Notes (`~/Games/vibes/`)

- **`tenkara-morning/` (726 MB):** main @ dd5bad7, clean except untracked `crew/queue/m27-camera-zones-and-interiors/` + `crew/reports/m27-camera-zones-and-interiors.md`; 15 commits ahead of origin/main (unpushed). Doc set to mine for the workshop: `HANDOFF.md` (roles + 9 rules that survive any model), `DESIGN.md` (vision; 2026-12-13 world map), `FISHING-REWORK.md` (§0 Topher decisions + §9 final build plan R1-R8 are the fishing canon), `ENVIRONMENT.md` (13 adopted decisions), `LESSONS-LEARNED.md` (9 Godot gotchas), `PLAN.md` (Part A toolchain / Part B game contracts — the interface specs are worth keeping verbatim), `ROADMAP.md` (NOW queue + open decisions), `AGENTS.md` (tool table + blendkit/sprite-kit rules), `CREW.md` + `crew.toml`, `GEMINI-IDEAS.md` (all 16 items approved), `project.godot` (4.7/Forward+, 19 autoloads, WASD+arrows input, 1280x720). `.gitignore` notes: Godot `.import` sidecars ARE committed (they hold import settings); `shots/`, `crew/state/`, `crew/runs/`, `.crew-scratch/` ignored. Subdirs: `game/` (33 scripts, 15 scenes — reference only, rebuild fresh), `tools/` (28 entries, inventory above), `crew/` (config + 27 milestone reports m0-pilot..m27), `tests/` (~60 test files, 55 scenarios, npc truth suite), `data/`, `docs/` (crew design specs, deepseek review, art look-target + ~35 look-notes), `research/` (GEMINI-HD2D-ENVIRONMENT.md — background), `art/` (AI source sheets + README pipeline rules), `assets-src/` (blendkit model dirs, sprite loops, prompts).
- **`tenkara-reference/` (840 MB) — NEVER copy into the public repo [CREW.md rule]:** `ASSET-REQUESTS/` (protocol README: Gemini -> Topher -> Claude/Colab; 7 dated requests + TEMPLATE.md; delivered assets land in `trellis-test/out/pixelified/` with MANIFEST files), `trellis-test/` (`inputs/`, `colab/`, `out/` — the Colab TRELLIS pipeline output: buildings b_house_a/b/c, b_fish_market, b_fly_shop, b_inn_kitchen, props, terrain bakes, `out/pixelified/v2/` manifests batch4-6), `octopath/` (~15 look-reference screenshots), `interior-refs/` (house room FINAL jpegs, furniture reference photos, angler_v2 art, palette_master copies), `review/` (~20 dated milestone review-frame folders — the human-judgment record), `compare/`, and 3 GEMINI prompt/notes files. Visual direction: Octopath Traveler II framing, warm low morning sun, cozy Japanese mountain town, pixel-ified 3D props, one master palette. NOTE: `GEMINI-FIRST-PROMPT.md` is 2 bytes (literal "w") — junk/empty, ignore.
- **`tm-crew/` (1.3 GB):** git worktrees of the tenkara-morning repo — `_integration/` (branch `crew/m27-camera-zones-and-interiors/integration`, clean), `msi/` (branch `m27-gshot-and-contract`; 2 STAGED UNCOMMITTED files: `docs/art/look-notes/m27-camera-zones-interiors.md`, `tests/scenarios/m27_interior_camera_walk.json` — rescue before m27 merges), `tomato/` (branch `test-interior-fixture-and-tests-v2`, clean). A stale `/tmp/crew-lint-*` lint worktree exists. Unmerged work = all of m27 (camera zones + interiors, code-only); m26 and earlier are merged to main.
- **`tm-crewtool/` (148 MB):** git worktree on branch `crew-tool` — the original crew pilot repo. Still unique here: `crew/runs/m0-pilot/` + `crew/reports/m0-pilot.md` (kept "until the game ships" per CREW.md history) and the original 12.6 KB `CREW.md` playbook (superseded by `~/Projects/crew/ORCHESTRATING.md` + the game's game-specific CREW.md; its worker table documents beelink/breaker details). Untracked `.uid` files are engine noise. Nothing else unique — safe to archive the whole folder after confirming m0-pilot records are copied somewhere durable.
- **External paths verified:** `~/Projects/crew/ORCHESTRATING.md` EXISTS (crew repo on `main` with UNCOMMITTED modifications to `crewlib/infra.py` + `crewlib/prompts.py` — commit or note before the rebuild leans on it); blendkit at `~/Games/blender-assets/blendkit/` EXISTS (bk-* suite complete); `~/Projects/sprite-kit/` EXISTS (own repo + own crew; `out/` has 7 animated fish; `tools/new-fish-batch` + `check_fish.py` present; `species/` has 11 lua configs).

### 6. Hardware, Engine & `crew` Constraints

- **Target Engine:** Godot 4.7.2-stable (Forward+ Vulkan; project.godot features = "4.7", "Forward Plus"), typed GDScript (tabs, typed signatures, no per-frame allocations in hot paths, nothing that can throw in `_process`); Blender 5.3 headless (`blendkit`, no rigging/animation).
- **Workers:**
  - `tomato` (Desktop, RX 6700 XT 12 GB VRAM, 62 GB RAM per live `free -g` and DESIGN.md — the "32 GB" figure in older research docs is stale): Local Qwen4 (`L`, `M`, `S` jobs + Orchestrator turns; auto-pauses when windowed Godot runs via `crew.toml [pause]`; Qwen4 cannot orchestrate AND run heavy worker jobs at once on one 12 GB GPU — hence the Turn-Based VRAM Architecture).
  - `msi` (Laptop, RTX 3050 4 GB VRAM, 64 GB RAM): `S` jobs only (Topher 2026-12-10: it slows runs).
  - `cloud`: OpenRouter deepseek-v4.1-flash-1214 (image input verified 2026-12-14), code/visual reviews only, never codes; optional `breaker` (anti-cheat/test-gap reviewer) only when jobs pass review but fail in play — opt-in to save credits. Beelink exists but is too slow for the default crew.
- **Non-Negotiable Verification Rules:** test-first (`TEST_ONLY=...` must fail red before implementation; code jobs prove `test:` preset passes with no SCRIPT ERROR, then suite with `TEST_SKIP=`); `gshot` screenshots opened and inspected — one line per frame saying what is actually seen, not seen = UNVERIFIED; `model-shot` frame read for 3D `.glb` sign-off; golden `frame-diff` for visual regressions; human playtest checkpoint (Topher's "continue") before merging any milestone branch to `main`; labels per item TESTED / CHANGED / NOT A BUG.
- **GPU sharing rules:** never run image generation (`~/imagegen/make_image.py`, ComfyUI) or model swaps during milestone tests; `bk-tex` AI textures swap tomato's own Qwen4 out for 2-4 min (batch one call, timeout >= 900 s); NPC model + game share the GPU at runtime (launcher stops Qwen4 units).
- **Metric units everywhere.** 64 px/m world density. Per-scene budgets: <= 1,000,000 tris (town < 900,000), <= 450 draw calls.

### 7. Open Questions & Contradictions Found in the Docs

1. **Push policy conflict:** HANDOFF.md rule 7 says "commit AND push after each task" (remote rayman546/tenkara-morning), but a session prompt embedded in PROGRESS.md (2026-12-13) says "Never push: the repo is PUBLIC and main is 108 commits ahead of origin" — and git currently shows main 15 ahead. Which policy governs the rebuild? [UNCONFIRMED - NEEDS TOPHER INPUT]
2. **sprite-kit completion claim vs reality:** AGENTS.md says "11 of 12 species are done" but `~/Projects/sprite-kit/out/` (and the crew integration dir) contain only 7 animated fish — missing kajika_t1, amago_t2, bluegill_t2, carp_t3, koi_trophy_t4. Stale claim, or outputs lost/unmerged? [UNCONFIRMED - NEEDS TOPHER INPUT]
3. **Fishing rework status:** HANDOFF.md says "next on the fishing plan: R3"; PROGRESS.md shows R3 merged 2026-12-09; ROADMAP.md's R1-R8 block is still unticked; R4-R8 + the animation pass have no completion entries. What is actually finished (R1-R3 only? more?) and what does the clean-slate rebuild inherit as "proven feel"? [UNCONFIRMED - NEEDS TOPHER INPUT]
4. **Camera/scale numbers drift:** ENVIRONMENT.md (adopted) = 64 px/m, target FOV ~26, pitch 32-35 deg, distance 18-20 m; AGENTS.md's blendkit section still says "~32 px per metre at ~11 m, ~31 deg"; angler v2 (~120 px) repaint was pending. Which camera/scale spec does the GDD lock? [UNCONFIRMED - NEEDS TOPHER INPUT]
5. **Town triangle budget:** ROADMAP target "< 900,000" vs the 1,000,000 hard cap; m25 measured 921,638 at one plaza spot ("slightly above"), m26 trimmed to 884,639. Is 900k a hard requirement or a target? [UNCONFIRMED - NEEDS TOPHER INPUT]
6. **Reviewer model drift:** tm-crewtool's CREW.md names deepseek-v4.1-flash-1017; ROADMAP (2026-12-14) says the reviewer is now 1214 with "crew tests run as a package only." Minor, but the orchestrator prompt should name the current one.
7. **Uncommitted m27 work in `tm-crew/msi`** (look-note + scenario JSON staged, uncommitted) — rescue into the m27 merge or discard? [UNCONFIRMED - NEEDS TOPHER INPUT]
8. **`~/Projects/crew` has uncommitted edits** (`crewlib/infra.py`, `crewlib/prompts.py`) — the rebuild's crew depends on this repo; commit/stash before relying on it.
9. **Junk file:** `tenkara-reference/GEMINI-FIRST-PROMPT.md` is 2 bytes ("w") — empty/corrupt, safe to ignore or delete.
10. **Fish-animation install contract undecided:** AGENTS.md explicitly says do NOT copy sprite-kit output into `game/assets/` until Topher decides how the game loads swim/hooked animations (sheet + json). The GDD must define this loading contract (it is also J1's open note). [UNCONFIRMED - NEEDS TOPHER INPUT]
# Tenkara Morning — Agent Contract

How to work in this repo. Read `MASTER.md` for where the project is and what is queued, and `DESIGN.md`
for what the game is and its rules. **This file is the only instruction file a worker needs before
grabbing a job.** Owned by the orchestrator; crew agents never edit `MASTER.md`, `DESIGN.md`,
`AGENTS.md`, or `CREW.md` (archived). Metric units everywhere. Topher approves every merge.
`research/` = vetted research digests (background, with recipes; **DESIGN wins on conflict**). Raw
research dossiers live outside the repo in `../tenkara-reference/research/` — never follow them
directly. Dated specs/plans live in `docs/design/`.

You work on Tomato (Omarchy Linux, project root `~/Games/vibes/tenkara-morning/`) and may be ANY model
(Gemini/Antigravity, Claude, a local Qwen via Pi/crew...). Nothing here assumes a specific model.

## Crew agents vs orchestrators vs solo builders

**If your prompt says you are a crew agent (a `crew` job):** the job's `owns` file list is your whole
permission — it replaces the "may / may not touch" rules below. Do not commit, do not edit `MASTER.md`
or any root doc, do not stop for checkpoints (the dispatcher and orchestrator do those). On vision
jobs you can read `.png` frames with the read tool; otherwise you cannot. Never claim you looked at a
frame you did not read. `godot` on this machine is time-limited (10 min authors, 4 min reviewers) — any
probe script must call `quit()` on every path or it hangs.

**If you are the orchestrator:** read `~/Projects/crew/ORCHESTRATING.md` plus the game specifics in
"Crew orchestration (this game)" below. You own `MASTER.md` updates, queues, reviews, and merges.

**Solo builder (any LLM):** you may edit `game/`, `data/`, `assets-src/`, `tests/`; you may not edit
`tools/` or the root docs. If a tool is missing something, write a note in your hand-off and stop.

## Non-negotiable rules

1. **One task at a time; tests first.** Write the failing test, run it (`TEST_ONLY=...` must fail red),
   implement, run the test then the suite (`TEST_ONLY=`/`TEST_SKIP=` scoped while pairs are red), then a
   `tools/gshot` scenario. A job is done only when the `test:` preset passes with no `SCRIPT ERROR` and
   the full suite shows no `FAIL`.
2. **Look at what you built.** After every `gshot` / `model-shot` / `bk-*` run, open EVERY screenshot
   with your image-read tool and write one line per frame saying what you SEE. A path not opened is not
   evidence. Anything not seen is labelled UNVERIFIED.
3. **Labels per item:** **TESTED** (a test or gshot run proved it AND frames were opened), **CHANGED**
   (edited, syntax-clean, only reasoned about), **NOT A BUG**. Never write "verified" for something only
   read. Trust only "TESTED" when a frame was actually opened.
4. **Never run `godot`, `playwright-cli`, `chromium` or a browser by hand to look at the game** — use
   `tools/gshot` only (headless `godot --headless --path . -s tests/run_tests.gd` for unit tests is
   fine). One `gshot` run at a time. If gshot prints `WARN` or `TIMEOUT`, stop and report.
5. **Never edit character PNGs by hand** — change `data/characters/<name>.json` and run
   `tools/npc-sprite build`.
6. **After adding/renaming a script with `class_name`:** run `godot --headless --path . --import`
   before gshot or tests.
7. **Everything tunable lives in `data/tuning.json`.** Items, species, insects, seasons, hatches, areas
   are JSON records, never hard-coded. Adding an area never edits `.gd`.
8. **Keep one global art standard** (`data/sprite_standard.json`); the master palette is
   `data/palette_master.gpl`; world density is 64 px/m (`DESIGN.md` "Look & camera canon").
9. **GDScript:** tabs, typed signatures, no per-frame allocations in hot paths, nothing that can throw
   in `_process`. Godot gotchas are in `DESIGN.md` "Technical canon" — read them.
10. **GPU sharing:** never run image generation (`~/imagegen/make_image.py`, ComfyUI), `bk-tex` AI
    textures, or model swaps during a milestone test or while another crew job is running. `bk-tex` AI
    generation swaps Tomato's own Qwen4 out for 2–4 min and runs on tomato jobs only (one
    `bk-tex batch` call, timeout >= 900 s). Never run image generation or model swaps while windowed
    Godot is open.
11. **Never push from inside a job.** The orchestrator merges to `main` after Topher's OK and pushes
    **after every milestone** (`git push origin main`). The repo is PUBLIC: never commit
    `~/Games/vibes/tenkara-reference/` content, Octopath references, or any secrets.
12. **Ask rather than invent when design is unclear.** `DESIGN.md` wins over everything else.
13. **Stop at every milestone checkpoint** and wait for Topher's "continue" before merging to `main`.
14. **Playtest checkpoints:** every milestone ends with Topher playing the build; "TESTED" in a report
    never replaces his eyes. Playtest template: `docs/playtests/TEMPLATE.md`.

## Your tools (all in `tools/`, run from the project root)

| Tool | Use |
|---|---|
| `tools/gshot <scenario.json> [outdir]` | Leak-proof Godot screenshot harness: real renderer, scripted steps (`wait/key/action/shot/eval`), exit 0/2/3, EXIT-trap kills Godot. Scenario: `{"scene":"res://game/scenes/x.tscn","steps":[{"wait":0.5},{"key":"Space","hold":0.1},{"action":"cast","hold":0.4},{"shot":"name"},{"eval":"Game.state_summary()"}]}`. Output `SHOT <path>` / `EVAL <json>`. Window 1280×720 off-screen. `GSHOT_FAST=1` = fixed 60 fps uncapped, 5–20× game speed for bot runs. `GSHOT_TIMEOUT` overrides timeouts. Scenarios live in `tests/scenarios/` (55 files). |
| `tools/gshot --autoplay <area_id> [--seed N]` | Runs the autoplay bot headless, prints JSON verdict (`finished`, `catches`, ...). |
| `tools/crew-check gshot tests/scenarios/<x>.json --fast --expect key:value` | Crew-facing check wrapper (also `tools/crew-check autoplay campaign --seed 1 --expect finished:true --expect catches:>=10`). |
| `tools/frame-diff` | Golden-frame regression gate (mean/changed px vs `tests/golden/`). |
| `tools/crew` | Shim to the real `crew` on PATH from `~/Projects/crew` (`crew lint <m> --deep`, `crew run`, `crew watch`, `crew pause tomato`). |
| `godot --headless --path . -s tests/run_tests.gd` | Headless unit tests; prints `N passed, M failed`. `TEST_ONLY=` / `TEST_SKIP=` presets (`test:` / `suite`); 30 s hang timeout. No rendering — use gshot for anything visual. |
| `tools/launch.sh` | Stops `strata-qwen4-*` user services, starts `npc-serve`, waits for health, launches the game, cleans up on exit; also runs `crew pause tomato`. |
| `tools/npc-serve start\|stop\|status` + `tools/npc-model.env` | Local NPC LLM (Raon-1 Nano Q4_K_M, Krafton llama.cpp fork, Vulkan, thinking OFF) at `127.0.0.1:8090/v1/chat/completions`. |
| `tools/kokoro-say "text" --voice af_heart -o out.wav` | Local TTS (~0.6–1.3 s/sentence); venv `~/.local/share/hermes-tts/.venv`; `--list-voices`. |
| `tools/gauntlet-npc.py` | NPC truth gauntlet (forbidden-claims scoring); `tests/npc/build_truth_suite.gd` builds the 48-case suite from live fact sheets; cases in `tests/npc/truth_suite.json`, `heldout.json`, `game_gauntlet.json`. |
| `tools/sfx-synth.py` | Synthesizes placeholder SFX/ambience into `game/assets/audio/*.wav`; `Sfx` autoload plays them, muted in gshot (`GSHOT_SOUND=1` to hear). |
| `tools/char-build <chop\|normalize\|palette\|manifest\|all> CONFIG [--chop]` | Generic painted-character build: config JSON (`art/characters/<name>/build.json`) → 128-cell frames + manifest into `game/assets/characters/<name>/`: chop magenta strips (`tools/sheet-chop`), normalize per anim/view sheet to `target_height_px` with feet on `anchor_y-1` and torso centred, build a 40-colour palette (`~/Projects/sprite-kit/mkpalette.py`) and snap via Aseprite/sprite-kit (`tools/char-snap.lua`), write manifest + `hand_r`. Cleans `out` first. Current user: angler v2 (`art/characters/angler_v2/`). Tests: `tests/test_char_build.py`, `tests/test_angler_v2.gd`. |
| `tools/npc-sprite build\|list\|validate` | JSON spec `data/characters/<name>.json` → 64×64 5-view character sheets + manifest + preview GIFs in `game/assets/characters/<name>/` (CPU, 10–40 s; gate must print `success:true`). Use `CharacterSprite` in Godot. |
| `tools/sheet-chop SHEET --names a,b,...` | AI pixel sheet (flat magenta) → clean sprites on fixed canvas; fish 160×80 facing left; uses `~/.local/share/pixelart-venv`; JPEG downloads bleed pink into outlines. |
| `tools/sprite-check <png\|dir> [--ref ref.png]` | Sprite acceptance test (`data/sprite_standard.json`): cell multiples, palette cap, hard alpha, silhouette IoU vs Blender ref. |
| `tools/tile-install <png\|dir> [--name N] [--replace] [--dry-run]` | Installs 64×64 ground tiles (1 m at 64 px/m) from `~/Games/vibes/tenkara-reference/trellis-test/out/` into `game/assets/textures/tiles/`; checks opaque + palette; writes `.source.json`; then `--import`. |
| `tools/model-install assets-src/models/<name>` | Copies a blendkit-stamped model into `game/assets/models/<name>.glb` (+ `.kit.json`). |
| `tools/model-install --external <glb> [--name N] [--kind prop\|terrain\|building] [--source TEXT] [--replace] [--dry-run]` | Installs a Claude/Colab TRELLIS asset from `~/Games/vibes/tenkara-reference/trellis-test/out/`; checks GLB 2.0/size/tri budget, copies `.kit.json`, writes `<name>.source.json`; then `--import`. |
| `tools/part-crafter <validate\|build\|sheet\|install\|all> <assembly.json> [--out DIR] [--no-sheet] [--install] [--replace] [--dry-run]` | **Multi-part 3D prop assembly** (CPU + headless Blender 5.3, zero GPU contention with Qwen4): combines Colab TRELLIS `.glb` bases with procedural primitives (`box`/`cyl`/`sphere`/`ring`/`plane` w/ Closest-filtered PNGs), resolves `attach_to` bbox anchors/sockets, checks seam gaps (`_report.json`), keeps named animation pivot nodes (`merge: false`), merges provenance into `.source.json`, renders 6-view `_sheet.png`, and installs to `game/assets/models/`. Spec: `docs/design/2026-12-19-part-crafter.md`. **Not for characters** (characters stay 2D `Sprite3D` via `char-build`). |
| `tools/model-shot <file.glb> [--area <any scene on area_base>] [--snap] [--grounded] [--material rock\|ground\|gltf] [--at "dx,dz[,rot,scale];..."]` | Renders the model in the REAL area next to the angler (game light/shaders/camera/tilt-shift) to `shots/models/`. `--grounded` lifts centered TRELLIS/Colab meshes onto the floor; `--terrain [SOCKET]` previews a terrain piece with the area ground hidden. Always READ this frame. |
| `tools/terrain-bake` / `tools/terrain-check <file.glb> <checks.json>` / `terrainlib.py` | Bake height grids; measure surface heights at named points, steepest steps along slope lines, `.kit.json` sockets; PASS/FAIL each, then `TERRAIN-CHECK {json}`. |
| `tools/look_stats.py`, `tools/look_compare.py` | Frame metrics vs HD-2D references; labeled side-by-side sheets. Use these instead of writing PIL scripts, then READ the output. |
| `tools/anim-chop`, `tools/comfy-repaint`, `tools/strip-batch` | Misc proven pixel utilities. `tools/GODOT-NOTES.md` = blendkit GLB import (forward -Z, up +Y, headless rules). |
| blendkit `~/Games/blender-assets/blendkit/` | `bk-start`, `bk-run`, `bk-review`, `bk-status`, `bk-final`, `bk-tex` (list/synth/make/batch), `bk-index`, `bk-new`, `bk-pack`, `bk-snippet`, `bk-test`, `bk-viewport` (NEVER run for agents), plus `blendkit.py`, `scenekit.py`, `terrain.py`, `texgen.py`. Blender 5.3 headless; no rigging/animation. Read `~/Games/blender-assets/README.md` + `~/Games/blender-assets/docs/PI-PROMPT-modeling.md` first. |
| `~/imagegen/make_image.py` | ComfyUI image generation (stops the language model while it runs): batch requests; only when Topher or the plan says so. |

## Godot / project rules

- **Coordinate/scale:** 64 px/m world density; `Sprite3D.pixel_size 0.015625`; blendkit scripts are
  metres, forward +Y, up +Z, origin at floor centre; in game +Y faces AWAY from the camera.
- **`*.import` sidecars ARE committed** (they hold import settings): change import settings ONLY in the
  main checkout, never inside a crew worktree; `crew/setup.sh` copies them into worktrees.
- **Camera/light numbers** live in `DESIGN.md` + `Game.tuning`; do not hardcode.
- **Areas:** spawn/lanes/water/bounds/exits are data; `data/areas/<id>.json`; every area reachable from
  town or listed in `SHELVED`; retired `stream`/`hub` must not return.
- **UI text:** player-facing prose never ships in "AI voice"; Topher writes/edits final text.

## Characters (`tools/npc-sprite` / `tools/char-build`)

**Angler v2 and future Nano Banana NPCs** use the generic painted-character pipeline: source frames
in `art/characters/<src>/`, build config `build.json`, output `game/assets/characters/<name>/` via
`tools/char-build all art/characters/<src>/build.json` (cell 128, ppu 64 for angler; hand_r JSON
supplies rod sockets in metres from the feet anchor). Review stage `game/scenes/angler_v2_review.tscn`
+ `tests/scenarios/angler_v2_review.json`. The older 64px npc-sprite path still exists for the other
NPCs: every such character is a JSON spec in `data/characters/<name>.json`, built with
`tools/npc-sprite build data/characters/<name>.json` (CPU only ~10–40 s). `list` shows allowed
hair/shirt/pants/boots/hats/colour keys/animations; `validate` explains mistakes. Output:
`game/assets/characters/<name>/` (64×64 frames, 5 views: front, front34, side, back34, back; mirrored
in game for 8 directions; `manifest.json`; preview GIFs). Must pass gate (`success:true`). Animations:
idle walk run wade cast hookset fight net. Look-dev: `tests/scenarios/angler_preview.json`. Known rough
edges (accepted for now): no facial features, grey hair can cover face, thin props 1–2 px.

## Audio

`Sfx` autoload (`game/scripts/audio/sfx.gd`): ambience bed per area (`AMBIENCE` table), one-shots from
Fishing signals, footsteps, coin sound. `Sfx.play("name", db)`. Files `game/assets/audio/*.wav` from
`tools/sfx-synth.py`; Topher may swap any for a real recording with the same name; ambience loops via
`.import` `edit/loop_mode=2`. Muted in gshot (`GSHOT_SOUND=1` to hear).

## 3D models (Colab TRELLIS, `tools/part-crafter`, blendkit)

Rocks, trees, logs, stalls, bank pieces, buildings, terrain are 3D `.glb` models; never meshes
generated in GDScript. **NPCs, pets, and the angler stay 2D `Sprite3D` sprites (`tools/char-build`)** —
never glue separate TRELLIS limb meshes together.

- **Single-piece props (rocks, boulders, crates, logs):** prefer **Colab TRELLIS** (keeps Qwen4 live
  on `:8083`) → `tools/model-install --external` → `godot --headless --path . --import` →
  `tools/model-shot --grounded` (READ the frame). Use blendkit directly when crisp painted faces or
  exact geometric shapes matter and GPU is free.
- **Complex multi-part props (`trail_lantern`, `signpost`, `display_rack`, stalls, carts, moving/swinging
  parts, crisp painted panels):** generate sculpted bases in Colab TRELLIS, author
  `assets-src/models/<name>/assembly.json` (spec `docs/design/2026-12-19-part-crafter.md`), and run:
  `tools/part-crafter all assets-src/models/<name>/assembly.json` (runs CPU + headless Blender 5.3
  alongside Qwen4). Check `_report.json` seam distances, **OPEN `_sheet.png`**, then
  `tools/part-crafter install ...` → `godot --headless --path . --import` → `tools/model-shot` (READ).
  Use `"merge": false, "pivot_anchor": "top"` on swinging/rotating sub-parts so Godot gets a clean
  pivot node.
- **Blendkit model dirs** in `assets-src/models/<name>/`. Loop for every blendkit model: `$BK/bk-start <category> <name>
  assets-src/models/<name>` → fill `plan.json` (summary 20+ chars, parts with sizes in metres, budgets)
  BEFORE first run → `$BK/bk-run assets-src/models/<name>/<name>.py` → fix every VERIFY FAIL with its
  numbers → READ `out/draft/<name>_sheet.png` and list visible flaws → `$BK/bk-review assets-src/models/
  <name> --flaws "..." --fixes "..."` → edit/run/review until `bk-status` says READY (props 2 reviews,
  trees/foliage/buildings 3, terrain 4) → `$BK/bk-final` → `tools/model-install` → `tools/model-shot
  game/assets/models/<name>.glb --area <area> [--material rock|ground]` → READ the frame. Done = all
  of that. Without vision use `bk-review --mode numeric` (quote two numbers from `_report.json`).
- Never set `BK_ALLOW_UNREVIEWED` (it is Topher's). Never run `bk-viewport`.
- Textures: `$BK/bk-tex list` / `synth` (procedural, instant); AI textures (`bk-tex make`/`batch`) only
  on tomato jobs; one `bk-tex batch` call for all textures, timeout >= 900 s, describe the material not
  the object, `--size 256` or less; `--force` required.
- Tenkara look: HD-2D, chunky flat-shaded planes, no subdivision/smooth shading. Real sizes next to the
  1.75 m angler (stone 0.15–0.4 m, boulder 0.6–1.6 m, tree 4–9 m). Budgets: stone 40–200 tris, boulder
  150–800, prop 200–1500, tree 400–3000; <= 4 materials. Detail under ~3 cm vanishes at game scale.
- Colour: sun is strong (`sun_energy` 9.5); flat blendkit colours need dark albedos (~0.15–0.30 per
  channel) or they glow white; rocks/ground take game shaders (`SceneLook.rock_material()` /
  `ground_material()`, preview `model-shot --material rock|ground`).
- Axes: see "Godot / project rules".

## Animated sprites (sprite-kit, 2026-12-13)

Static pixel art = Nano Banana + `tools/sheet-chop`. Animated fish = `~/Projects/sprite-kit` (headless
Aseprite + Lua, own repo + own crew; read its `README.md`).
- **Fish:** 7 of 12 species animated (`~/Projects/sprite-kit/out/<fish_id>/`: `.aseprite`, `_swim.gif`/
  `_x4.gif` for Topher to judge motion, `_sheet.png` + `.json` with swim 16 frames + hooked 8 frames +
  mouth points). Clean sprites, no line/hook/bait/rod baked in. Queue with
  `cd ~/Projects/sprite-kit && tools/new-fish-batch <milestone> <fish_id>... [--about "..."]`, then
  `crew lint`, `crew run`, `crew watch` (~3 min/fish on Qwen4; passes `tools/check_fish.py` or fails).
  Results land in `~/Projects/sprite-kit-crew/_integration/out/` until Topher watches the gif and merges.
  `species/<fish_id>.lua` are fin settings; do not hand-write Lua.
- **Other pixel entities (NPCs, pets, angler)** are not crew-ready yet (rig exists in
  `examples/angler.lua`, `import_angler.lua`; needs Claude).
- **Install contract undecided (J1):** do NOT copy sprite-kit output into `game/assets/` until Topher
  decides how the game loads swim/hooked animations. Ask Claude for the install step.
- **Split:** Gemini asks for a sprite → queues on this crew; Claude (Colab/TRELLIS) owns 3D models;
  Claude owns sprite-kit code and `tools/`.

## Verification commands

- Unit tests: `godot --headless --path . -s tests/run_tests.gd` → `N passed, M failed` (expect 305/0 at
  m27; no `SCRIPT ERROR`). Scope with `TEST_ONLY=test_x.gd` / `TEST_SKIP=test_y.gd`.
- Visual: `GSHOT_FAST=1 tools/gshot tests/scenarios/<scenario>.json <outdir>` then READ every shot.
- Golden frames: `tools/frame-diff` (0.000 mean / 0 changed px on goldens).
- Autoplay: `GSHOT_FAST=1 GSHOT_TIMEOUT=1200 tools/gshot tests/scenarios/b9_full_loop.json` (or
  `tools/crew-check autoplay campaign --seed 1`).
- 3D: `tools/terrain-check` PASS lines; `tools/model-shot` frame READ.

## Crew orchestration (this game) — folded from the old CREW.md

- Crew tool lives at `~/Projects/crew` (`crew` on PATH; `tools/crew` here is a shim). **Read
  `~/Projects/crew/ORCHESTRATING.md` first** — roles, queue JSON format `{id, title, size, worker, deps,
  base_branch, owns[], context[], brief, checks[], review, max_attempts}`, lint (`crew lint <m>
  --deep`), run, watch, hand-offs, end-of-milestone.
- **Why the crew exists (Topher's words):** "use as little of my usage limits from Claude and Gemini
  as possible to get as much of the game done as possible, and then later we can finish by polishing
  things up using Gemini or Claude. But I want the meat and bones to be produced by QWEN4."
- **Workers:** default `tomato` (Qwen4, L/M/S + orchestrator turns), `msi` (S only; Topher 2026-12-10:
  it slows runs; RTX 3050 4 GB), `cloud` (OpenRouter `deepseek/deepseek-v4.1-flash-1214`, vision yes,
  **reviews only, never codes**). `breaker` opt-in only when jobs pass review but fail in play
  (`--workers tomato,msi,cloud,breaker`; costs credits). `beelink` too slow for default.
- **Settings:** `crew.toml` (name, worktree_root `../tm-crew`, `[setup]` runs `crew/setup.sh`,
  `[checks]` suite/test commands, `[agent]` prompt_file `crew/AGENT.md`, `[pause]` tomato auto-pauses
  while a windowed `godot --path` runs; job re-queued, not failed; `tools/launch.sh` also pauses).
- **Crew tests run as a package only:** `cd ~/Projects/crew && python3 -m unittest discover -s
  crewlib/tests -t . -q` (bare `-s` discover skips the package fixture and reads real configs /
  spams notifications). `crew watch` notifies desktop on run end/needs-orchestrator — kill stale
  watchers.
- **Godot specifics:** agents' `godot` is wrapped (`crew/bin/godot`): 10 min authors, 4 min reviewers/
  breaker (`GSHOT_TIMEOUT` + 1 min if longer); override `CREW_AGENT_GODOT_TIMEOUT`. Import settings
  come from main checkout via `crew/setup.sh`. `.uid` files for owned scripts auto-allowed.
- **Checks:** scope unit-test checks to job's own files (`TEST_ONLY=test_x.gd`); test job must fail
  red (`"expect_red": true` or title "Failing test: ..."); code job proves `test:` preset passes with
  no `SCRIPT ERROR`, then suite with `TEST_SKIP=` the other still-red pairs shows no `FAIL`. Never
  `tail -3 | grep ' 0 failed'`. A check that writes files makes them part of the job (`build_truth_suite.gd`
  regenerates `tests/npc/truth_suite.json` — list in `owns`). Visual/flow checks:
  `tools/crew-check gshot tests/scenarios/<x>.json --fast --expect key:value`.
- **Milestone branches:** cut from main when milestone starts; merge main in for later runner changes.
  Scope jobs before queuing: every job owns cost — unnecessary jobs are how a 2-hour milestone becomes
  a 2-hour milestone (m27 took 2h04 with 7 merges / 4 needs-orchestrator / 1 blocked).
- **Look/feel work:** vision jobs run on `tomato` only (with `strata-qwen4swift-256k-vision` unit);
  briefs name the reference frame(s) and traits; ask "describe what differs from the reference", never
  "does this look like Octopath?"; checks still pass; Topher looks at the frames before merge; if two
  attempts don't converge, escalate to Claude/Gemini or Topher, not a third reroll.
- **End of milestone:** full suite + natural autoplay in `~/Games/vibes/tm-crew/_integration/` (first
  time `godot --headless --path . --import` or every texture fails); open frames; update `MASTER.md`
  with results; merge `--no-ff` to main after Topher's OK; commit queue + report; **push main**.
- **History:** crew built/piloted 2026-12-09 in `~/Games/vibes/tm-crewtool/` (branch `crew-tool`, kept
  until game ships: `crew/runs/m0-pilot/` + `crew/reports/m0-pilot.md`); moved to `~/Projects/crew`
  2026-12-10.

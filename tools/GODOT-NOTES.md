# Godot notes for this project (Godot 4.7, GDScript)

## Layout
`game/scenes/*.tscn` scenes, `game/scripts/*.gd` code, `game/ui/` UI scenes, `game/assets/` imported art and models, `data/*.json` all content, `tests/` headless tests + gshot scenarios.
Autoloads (singletons) are set in `project.godot` under `[autoload]`: `Game` (state), `GshotDriver` (screenshot driver; do not touch). Add yours there the same way (`Registry="*res://game/scripts/registry.gd"`).

## Running things
- Visual check: `tools/gshot tests/scenarios/<name>.json shots/<name>` then OPEN the PNGs.
- Unit tests (no rendering): `godot --headless --path . -s tests/run_tests.gd`. Write `run_tests.gd` as a `SceneTree` script: `extends SceneTree`, in `_init()` load every `tests/test_*.gd`, call each method named `test_*`, count passes/fails, print `N passed, M failed`, `quit(1 if M else 0)`. A test is a method that calls your `assert_true(cond, msg)` helper.
- Headless has no renderer: anything visual (shaders, depth of field, sprites on screen) is only verifiable with gshot.
- Parse errors show as `SCRIPT ERROR` / `Parse Error` in the output. Run `godot --headless --path . --quit` after edits to catch them.

## GDScript style
Tabs. Type everything: `func cast(lane_id: String, power: float) -> void:`. `class_name` for reusable classes. Signals for events (`signal landed(fish: Dictionary)`). `@export` for tunables you want in the editor; but real tunables go in `data/tuning.json`.
Load JSON with `JSON.parse_string(FileAccess.get_file_as_string(path))` and validate keys. Never allocate (`Vector3.new`, arrays) every frame in `_process`.

## HD-2D look (what the scene needs)
3D terrain and props; sprites as `Sprite3D` with `billboard = BaseMaterial3D.BILLBOARD_FIXED_Y`, `texture_filter = NEAREST`, `shaded = true` so they receive light, `alpha_cut = ALPHA_CUT_DISCARD`. A `Camera3D` with `CameraAttributesPractical` (`dof_blur_far_enabled`, `dof_blur_near_enabled`) for tilt-shift, `WorldEnvironment` with `glow_enabled`, a warm `DirectionalLight3D`, optional `OmniLight3D`s. Fixed three-quarter camera angle (about 35 degrees down) that follows the angler.
Sprites follow `data/sprite_standard.json`: props/fish/icons 48x64 px cells, <= 24 colours; CHARACTERS 64x64 cells, <= 40 colours (built by `tools/npc-sprite`, which gates them itself). Transparent background, no soft alpha. Check with `tools/sprite-check`. World scale: **64 px = 1 m** (Sprite3D.pixel_size 0.015625; the angler manifest is `ppu` 64, 128x128 cells) per DESIGN.md "Canonical scale". The older 32 px = 1 m (0.03125) figure is STALE and only describes the legacy 48x64 prop/fish/icon cells; do not size new ground, terrace or prop textures to it.

## Importing Blender models
blendkit writes `.glb` (glTF forward -Z, up +Y, metres). Copy `out/final/<name>.glb` into `game/assets/models/` and let Godot import it (run `godot --headless --path . --import` once). Instance the imported scene; no rigging, so animate by moving separate child nodes.

## Input
Define actions in `project.godot` `[input]` (move_left/right/up/down, cast, strike, interact, ask) so gshot can drive them with `{"action":"cast"}`.

## GOTCHA: new `class_name` scripts
A script with `class_name` is invisible to other scripts ("Could not find type X") until the class cache is rebuilt: run `godot --headless --path . --import` after adding or renaming one, BEFORE gshot. gshot then runs but the scene script fails to load and you get black/empty shots with only a SCRIPT ERROR in the log: always read the log head, not just the PNG list.
## Characters
Built with `tools/npc-sprite build data/characters/<name>.json` (never hand-edit the PNGs). Use `CharacterSprite` (`game/scripts/character_sprite.gd`): `setup("angler")`, `play("walk")`, `set_facing(Vector2(1,0))` (screen-space direction, 8 directions from 5 rendered views front/front34/side/back34/back; side and 3/4 art faces LEFT and is mirrored for right). Node origin = feet. Preview scene: `tests/scenarios/angler_preview.json`.
- Rod hand: the angler sprite has NO baked rod (the rod is drawn in 3D by the game). Attach the rod/line to `CharacterSprite.hand_position()` (world position of the right hand in the current frame, from manifest `hand_r`), not to a fixed offset, so the rod follows the arm through cast, hookset, fight and net.

## GOTCHA: gshot ran at 1 fps until 2026-12-08
Hyprland sends no frame callbacks to the hidden `special:gshot` window, so a vsync-locked Godot crawled at ~1 fps: every "wait 1" took ~10 s of wall time and real-time bots looked broken. gshot now always passes `--disable-vsync` (+ `--max-fps 60`, or `--fixed-fps 60` with `GSHOT_FAST=1`). Do NOT stop the Qwen/Strata server to "free the GPU" for gshot; that was a wrong diagnosis. Check speed with `{"eval":"Game.debug_fps()"}`.
- Export-safe sprites (2026-12-08): CharacterSprite loads imported textures with `load()`; `project.godot` `[importer_defaults]` sets `detect_3d/compress_to=0` so pixel art stays lossless when used in 3D. A freshly built character must be imported (`godot --headless --path . --import`) before shipping; until then CharacterSprite falls back to reading the PNG (dev only). For an export, the preset's non-resource filter must include `game/assets/characters/*/manifest.json` (and other data/*.json).

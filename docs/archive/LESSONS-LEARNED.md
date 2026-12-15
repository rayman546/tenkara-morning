# Lessons Learned (Godot 4.7 / GDScript / Toolchain Gotchas)

Running log of issues and quirks discovered during the build so follow-on agents (including Qwen-4) do not hit the same traps.

1. **`Object.get()` cannot be overridden with 2 arguments (`Modifiers.get_stat`)**
   * `Node` inherits `Object.get(property: StringName) -> Variant`. Defining `func get(stat: String, base: float)` conflicts with `Object.get()`.
   * **Rule:** Use `Modifiers.get_stat(stat: String, base: float) -> float`.

2. **Godot 4.7 treats Variant type inference (`:=`) as a Parse Error**
   * Example that failed: `var scene_name := scene.name if scene != null else ""` (`StringName` vs `String` ternary resolves to `Variant`).
   * Example that failed: `var p := scene.get_node("Angler").global_position` (`get_node()` returns `Node`, not `Node3D`).
   * **Rule:** Explicitly type variables (`var scene_name: String = ...`) and cast `get_node(...) as Node3D` whenever Godot cannot statically narrow the type.

3. **`SceneTree._initialize()` runs before autoload `_ready()`**
   * In `tests/run_tests.gd`, running tests directly inside `_initialize()` ran before `Registry._ready()` and `Game._ready()` executed, causing `Registry.all_items()` to be empty.
   * **Rule:** Use `call_deferred("_run_all")` inside `_initialize()` so autoload `_ready()` callbacks complete before tests start.

4. **New `class_name` scripts require `--import` before `gshot` or tests**
   * Scripts like `DataLoader`, `Loadout`, `Angler`, `AreaBase` are invisible to other scripts until the global class cache updates.
   * **Rule:** Always run `godot --headless --path . --import` after adding or renaming any script with `class_name`.

5. **Character animation name mapping (`strike` -> `hookset`)**
   * `data/characters/angler.json` and `manifest.json` use `"hookset"` rather than `"strike"`. `Angler.play()` maps `"strike"` -> `"hookset"` via `ANIM_ALIAS`.

6. **Export warning in `CharacterSprite._apply()` (deferred note for bundling)**
   * `game/scripts/character_sprite.gd:67` uses `Image.load_from_file("res://...")`, which logs: `WARNING: Loaded resource as image file, this will not work on export`. Fine for in-editor/dev `gshot` runs, but will need `ResourceLoader.load()` / `load()` before building an exported binary/tarball for playtesters.

7. **`tests/run_tests.gd` hanging if a test script fails to compile**
   * If a `test_*.gd` script has a parse error, `load(path)` returns a `GDScript` whose `.new()` fails/aborts before `quit()` runs, leaving a headless `godot` process alive indefinitely.
   * **Rule:** Always check `scr is GDScript and scr.can_instantiate()` before `scr.new()`, and keep a 30 s `_process()` timeout in `tests/run_tests.gd` that calls `quit(2)`.

8. **gshot's 1 fps was vsync on a hidden Hyprland window, not VRAM** (found by Claude, 2026-12-08). Fixed in tools/gshot (vsync off by default; `GSHOT_FAST=1` for fast bot runs). The /tmp/b9_run.sh "stop strata, run gshot, restart" trick is no longer needed.
9. **Autoload methods are not properties:** `node.get("count")` on a method returns null and `int(null)` errors ("Nonexistent 'int' constructor"). Use `node.call("count")` or a typed reference.

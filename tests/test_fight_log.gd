extends RefCounted

# Fight log (JSONL) tests. Style follows test_fishing_loop.gd: drive the real
# path (Game.load_area, Fishing.reset, cast_to, advance_time, trigger_rise,
# strike) and then step the fight with step_fight().
#
# New Fishing API under test (does not exist yet -> these tests fail):
#   var fight_log_path: String = "user://fight_log.jsonl"
#   var fight_log_force: bool = false  (logging is OFF in headless/gshot/autoplay)
# Each test sets the path to a private file, deletes it first, forces logging
# on, and restores both at the end.

const LOG_FILE := "test_fight_log.jsonl"
const LOG_PATH := "user://" + LOG_FILE
const DEFAULT_PATH := "user://fight_log.jsonl"


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


# The log API is new: poll the property list so a missing API produces a clean
# assertion failure instead of a load/compile error.
func _has_log_api(t, f: Node) -> bool:
	var names := {}
	for p in f.get_property_list():
		names[str(p.get("name", ""))] = true
	var ok := names.has("fight_log_path") and names.has("fight_log_force")
	if not ok:
		t.assert_true(false, "Fishing is missing the fight_log_path / fight_log_force API")
	return ok


func _set_log_config(t, f: Node, force: bool) -> void:
	f.set("fight_log_path", LOG_PATH)
	f.set("fight_log_force", force)
	t.assert_eq(f.get("fight_log_path"), LOG_PATH, "fight_log_path should be settable")
	t.assert_eq(f.get("fight_log_force"), force, "fight_log_force should be settable")


func _clear_log_config(f: Node) -> void:
	if f == null:
		return
	for p in f.get_property_list():
		var n := str(p.get("name", ""))
		if n == "fight_log_path":
			f.set("fight_log_path", DEFAULT_PATH)
		elif n == "fight_log_force":
			f.set("fight_log_force", false)


func _delete_log() -> void:
	var d := DirAccess.open("user://")
	if d != null and d.file_exists(LOG_FILE):
		d.remove(LOG_FILE)


func _log_file_exists() -> bool:
	var d := DirAccess.open("user://")
	return d != null and d.file_exists(LOG_FILE)


func _read_log_lines() -> Array[String]:
	var out: Array[String] = []
	var fa := FileAccess.open(LOG_PATH, FileAccess.READ)
	if fa == null:
		return out
	while not fa.eof_reached():
		var line := fa.get_line().strip_edges()
		if line != "":
			out.append(line)
	fa.close()
	return out


func _begin(t, f: Node) -> bool:
	t.assert_true(f != null, "Fishing autoload missing")
	if f == null:
		return false
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return false
	g.load_area("stream2")
	f.natural_bites_enabled = false # tests force rises via trigger_rise()
	f.reset()
	return true


func _end(t, f: Node) -> void:
	_clear_log_config(f)
	if f == null:
		return
	f.natural_bites_enabled = true
	f.reset()


# boulder_pocket lane position from data/areas/stream.json.
func _cast_to_boulder_pocket(f: Node, t) -> bool:
	f.cast_to(Vector3(-2.2, -0.04, -2.3))
	for _i in range(60): # at most ~3 s at dt 0.05
		f.advance_time(0.05)
		if f.get_state() == "DRIFTING":
			return true
	t.assert_true(false, "cast_to should reach DRIFTING, state is %s" % str(f.get_state()))
	return false


# Cast, hook fish_iwana_t1 inside the bite window, then step the fight with no
# rod input until the state leaves FIGHTING (cap 60 s of steps).
func _hook_and_step(t, f: Node) -> bool:
	if not _begin(t, f):
		return false
	if not _cast_to_boulder_pocket(f, t):
		return false
	f.trigger_rise("fish_iwana_t1", false)
	f.advance_time(0.3)
	var hooked: bool = f.strike()
	t.assert_true(hooked, "strike at 0.3s inside the bite window should hook the fish")
	if not hooked:
		return false
	for _i in range(1200): # cap 60 s at dt 0.05
		f.step_fight(0.05, 0.0)
		if f.get_state() != "FIGHTING":
			break
	return true


func _fight_outcome(f: Node) -> String:
	var fight: Variant = f.get("fight")
	if fight == null:
		return ""
	return str(fight.outcome)


# Drive a real fight to a line_out ending. First try the honest no-input
# fight; if the fish was landed instead, drop that fight's log lines, rehook,
# and shrink the line (plus keep a surge running, since a tier-1 fish never
# surges on its own) so the line runs out.
func _finish_line_out_fight(t, f: Node) -> String:
	if _hook_and_step(t, f) and _fight_outcome(f) == "line_out":
		return "line_out"
	_delete_log() # discard the landed (or failed) fight's log line(s)
	if not _begin(t, f):
		return ""
	if not _cast_to_boulder_pocket(f, t):
		return ""
	f.trigger_rise("fish_iwana_t1", false)
	f.advance_time(0.3)
	if not f.strike():
		t.assert_true(false, "second strike should hook the fish")
		return ""
	var fight: Variant = f.get("fight")
	if fight != null:
		fight.max_line_out = 0.5
		fight.is_surging = true
		fight.surge_timer = 60.0
	for _i in range(1200): # cap 60 s at dt 0.05
		f.step_fight(0.05, 0.0)
		if f.get_state() != "FIGHTING":
			break
	return _fight_outcome(f)


func test_line_out_is_logged(t) -> void:
	var f := _autoload("Fishing")
	t.assert_true(f != null, "Fishing autoload missing")
	if f == null:
		return
	if not _has_log_api(t, f):
		return
	_delete_log()
	_set_log_config(t, f, true)

	var outcome := _finish_line_out_fight(t, f)
	t.assert_eq(outcome, "line_out", "no-rod-input fight should end with the line running out")

	var lines := _read_log_lines()
	t.assert_eq(lines.size(), 1, "a finished fight should append exactly one log line")
	if lines.size() == 1:
		var parsed: Variant = JSON.parse_string(lines[0])
		t.assert_true(parsed is Dictionary, "log line should be a JSON object")
		if parsed is Dictionary:
			t.assert_eq(str(parsed.get("outcome", "")), "line_out", "logged outcome should be line_out")
	_end(t, f)


func test_log_line_fields(t) -> void:
	var f := _autoload("Fishing")
	t.assert_true(f != null, "Fishing autoload missing")
	if f == null:
		return
	if not _has_log_api(t, f):
		return
	_delete_log()
	_set_log_config(t, f, true)

	var outcome := _finish_line_out_fight(t, f)
	t.assert_eq(outcome, "line_out", "no-rod-input fight should end with the line running out")

	var lines := _read_log_lines()
	t.assert_eq(lines.size(), 1, "a finished fight should append exactly one log line")
	if lines.size() != 1:
		_end(t, f)
		return
	var parsed: Variant = JSON.parse_string(lines[0])
	if not (parsed is Dictionary):
		t.assert_true(false, "log line should be a JSON object")
		_end(t, f)
		return
	var dict: Dictionary = parsed
	for key in ["time", "area_id", "species_id", "tier", "outcome", "duration_s", "line_out_max_m", "line_out_limit_m", "max_tension", "rod_id", "tippet_id"]:
		t.assert_true(dict.has(key), "log line should have key '%s'" % key)
	t.assert_true(float(dict.get("duration_s", -1.0)) > 0.0, "duration_s should be > 0")
	t.assert_true(float(dict.get("line_out_max_m", -1.0)) >= 0.0, "line_out_max_m should be >= 0")
	t.assert_true(float(dict.get("line_out_limit_m", -1.0)) >= 0.0, "line_out_limit_m should be >= 0")
	t.assert_true(float(dict.get("max_tension", -1.0)) >= 0.0, "max_tension should be >= 0")
	_end(t, f)


func test_no_log_without_force(t) -> void:
	var f := _autoload("Fishing")
	t.assert_true(f != null, "Fishing autoload missing")
	if f == null:
		return
	if not _has_log_api(t, f):
		return
	_delete_log()
	_set_log_config(t, f, false) # headless: logging must stay OFF

	var outcome := _finish_line_out_fight(t, f)
	t.assert_eq(outcome, "line_out", "no-rod-input fight should end with the line running out")
	t.assert_true(not _log_file_exists(), "fight_log_force = false must not create the log file")
	_end(t, f)
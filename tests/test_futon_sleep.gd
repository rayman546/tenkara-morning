extends RefCounted
# Futon sleep tests (docs/design/2026-12-17-playtest-r3.md section C 'Tests'):
# interacting with the futon in player_house with the game's E key sleeps the
# angler until morning via the existing Clock.apply_sleep path (the 2 AM
# auto-sleep routine), autosaves once, does nothing outside 18:00-05:00, and
# never rolls the day twice for a bed after midnight (the lw-core-fix rule).
#
# Synchronous only (no `await`): the futon is driven through the area's real
# interact path — a synthetic "interact" action delivered to
# AreaBase._unhandled_input, exactly what the E key press makes — and every
# missing method/behaviour must surface as FAIL lines, never SCRIPT ERROR, so
# all lookups go through has_method/dynamic getters. Clock/Game state and the
# user:// save slots are backed up before writing and restored after.

const HOUSE_SCENE := "res://game/scenes/player_house.tscn"
const HOUSE_AREA_JSON := "res://data/areas/player_house.json"
const FUTON_MODEL := "ph_futon.glb"
const SAVE_SLOTS: Array[int] = [0, 1]
const SAVE_SUFFIXES: Array[String] = ["", ".bak", ".tmp"] # Save.write() rotates .bak; leftovers must not leak
## A subclass of the real Save autoload that counts write() calls, so
## 'autosaves exactly once' is proven by a counter and not just by the slot
## existing (a duplicate overwrite of slot 0 would be invisible otherwise).
## Swapped in as root node 'Save' for the duration of a test, then restored.
const SAVE_COUNTER_SRC := (
	"extends \"res://game/scripts/save.gd\"\n"
	+ "var writes := 0\nvar last_slot := -1\n"
	+ "func write(slot: int, state: Dictionary = {}) -> bool:\n"
	+ "\twrites += 1\n\tlast_slot = slot\n\treturn super.write(slot, state)\n")

var _save_backups: Dictionary = {}
var _save_original: Node = null
var _save_counter: Node = null


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node(node_name) if r.has_node(node_name) else null


func _clock() -> Node:
	return _autoload("Clock")


## The futon position comes ONLY from the area data (data-driven rule): a
## missing ph_futon.glb prop is an assertion failure, never a silent fallback.
func _futon_pos(t) -> Vector3:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(HOUSE_AREA_JSON))
	var data: Dictionary = parsed if parsed is Dictionary else {}
	var found := Vector3.INF
	for raw in data.get("props", []):
		var prop: Dictionary = raw
		var model: String = str(prop.get("model", ""))
		if model.get_file() == FUTON_MODEL:
			var p: Variant = prop.get("pos", null)
			if typeof(p) == TYPE_ARRAY and (p as Array).size() == 3:
				var a: Array = p
				found = Vector3(float(a[0]), float(a[1]), float(a[2]))
	t.assert_true(found != Vector3.INF,
			"player_house.json must define the '%s' futon prop (no hard-coded fallback)" % FUTON_MODEL)
	return found


func _backup_and_clear_saves() -> void:
	_save_backups.clear()
	for s in SAVE_SLOTS:
		for suffix in SAVE_SUFFIXES:
			var p := "user://save_%d.json%s" % [s, suffix]
			if FileAccess.file_exists(p):
				_save_backups[p] = FileAccess.get_file_as_string(p)
	for s in SAVE_SLOTS:
		for suffix in SAVE_SUFFIXES:
			var p := "user://save_%d.json%s" % [s, suffix]
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _restore_saves() -> void:
	for s in SAVE_SLOTS:
		for suffix in SAVE_SUFFIXES:
			var p := "user://save_%d.json%s" % [s, suffix]
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	for p in _save_backups.keys():
		var f := FileAccess.open(str(p), FileAccess.WRITE)
		if f != null:
			f.store_string(str(_save_backups[p]))
			f.close()


func _save_clock_state() -> Dictionary:
	var c := _clock()
	if c == null:
		return {}
	return {"hour": float(c.get("hour")), "day": int(c.get("day")),
			"season_index": int(c.get("season_index")), "season_id": str(c.get("season_id")),
			"paused": bool(c.get("paused"))}


## Swap the Save autoload for the counting subclass (see SAVE_COUNTER_SRC).
## Returns the counter node, or null when the swap failed (already asserted).
func _install_save_counter(t) -> Node:
	var root := _root()
	var original := root.get_node_or_null("Save")
	t.assert_true(original != null, "Save autoload missing")
	if original == null:
		return null
	var src := GDScript.new()
	src.source_code = SAVE_COUNTER_SRC
	t.assert_true(src.reload() == OK, "the save-counting Save subclass must compile")
	if src.reload() != OK:
		return null
	var counter: Node = src.new()
	if counter == null:
		t.assert_true(false, "the save-counting Save subclass must instantiate")
		return null
	_save_original = original
	_save_counter = counter
	original.set_name("SaveTestOriginal")
	counter.name = "Save"
	root.add_child(counter)
	return counter


## Put the real Save autoload back and drop the counting subclass.
func _restore_save_node() -> void:
	if _save_counter != null:
		if _save_counter.get_parent() != null:
			_save_counter.get_parent().remove_child(_save_counter)
		_save_counter.free()
		_save_counter = null
	if _save_original != null:
		_save_original.set_name("Save")
		_save_original = null


func _restore_clock_state(st: Dictionary) -> void:
	var c := _clock()
	if c == null or st.is_empty():
		return
	c.set("hour", float(st.get("hour", 6.5)))
	c.set("day", int(st.get("day", 1)))
	c.set("season_index", int(st.get("season_index", 0)))
	c.set("season_id", str(st.get("season_id", "spring")))
	c.set("paused", bool(st.get("paused", false)))


func _save_game_state() -> Dictionary:
	var g := _autoload("Game")
	if g == null:
		return {}
	return {"current_area_id": str(g.get("current_area_id")),
			"current_area_data": (g.get("current_area_data") as Dictionary).duplicate(true),
			"pending_spawn": g.get("pending_spawn")}


func _restore_game_state(st: Dictionary) -> void:
	var g := _autoload("Game")
	if g == null or st.is_empty():
		return
	g.set("current_area_id", str(st.get("current_area_id", "")))
	var d: Dictionary = st.get("current_area_data", {})
	g.set("current_area_data", d)
	g.set("pending_spawn", st.get("pending_spawn", null))
	SceneLook.set_area_look(d.get("look", {}))


## The player_house scene with the angler standing right beside the futon
## (0.9 m in front of it), Fishing idle, Clock at the requested hour/day.
func _make_house_at_futon(t, hour: float, day: int) -> Node3D:
	var g := _autoload("Game")
	var c := _clock()
	var f := _autoload("Fishing")
	t.assert_true(g != null and c != null, "Game/Clock autoloads missing")
	if g == null or c == null:
		return null
	c.set("paused", false)
	c.set("hour", hour)
	c.set("day", day)
	g.set("pending_spawn", null)
	g.call("load_area", "player_house")
	if f != null and f.has_method("reset"):
		f.call("reset")
	var ps := load(HOUSE_SCENE) as PackedScene
	t.assert_true(ps != null, "player_house.tscn must load")
	if ps == null:
		return null
	var area := ps.instantiate() as Node3D
	t.assert_true(area != null, "player_house.tscn must instantiate")
	if area == null:
		return null
	_root().add_child(area)
	var futon := _futon_pos(t)
	if futon == Vector3.INF:
		return null
	var angler: Variant = area.get("_angler")
	t.assert_true(angler is Node3D, "player_house must spawn an angler (_angler)")
	if angler is Node3D:
		(angler as Node3D).global_position = futon + Vector3(0.0, 0.0, 0.9)
	return area


func _free_area(area: Node) -> void:
	if area == null:
		return
	if area.get_parent() != null:
		area.get_parent().remove_child(area)
	area.free()


## The same call the E key press makes: the "interact" action through the
## area's _unhandled_input (AreaBase), not a private helper.
func _press_interact(t, area: Node) -> void:
	t.assert_true(area.has_method("_unhandled_input"), "AreaBase must handle input via _unhandled_input")
	if not area.has_method("_unhandled_input"):
		return
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	area.call("_unhandled_input", ev)


## Refresh the context hint the way the area's frame loop does, then read the
## HUD hint label (the door/NPC prompt surface).
func _hint_text(t, area: Node) -> String:
	t.assert_true(area.has_method("_update_context_hint"), "AreaBase must expose _update_context_hint(delta)")
	if not area.has_method("_update_context_hint"):
		return ""
	area.call("_update_context_hint", 0.016)
	var hud: Variant = area.get("_hud")
	if hud == null or not (hud is Node):
		return ""
	var lbl := (hud as Node).get_node_or_null("ContextHintPanel/HBox/Label") as Label
	var panel := (hud as Node).get_node_or_null("ContextHintPanel") as CanvasItem
	if lbl == null or panel == null or not panel.visible:
		return ""
	return str(lbl.text)


# 1. At hour 20.2, E on the futon sleeps to the next day's wake hour
# (day + 1, hour = Clock.wake_hour_for(20.2)) and autosaves exactly once.
func test_01_futon_sleep_at_20_2_wakes_next_day_and_saves_once(t) -> void:
	var c := _clock()
	var s := _autoload("Save")
	t.assert_true(c != null and s != null, "Clock/Save autoloads missing")
	if c == null or s == null:
		return
	var st := _save_clock_state()
	var g_st := _save_game_state()
	_backup_and_clear_saves()
	var counter := _install_save_counter(t)
	var day0 := 6
	var hour0 := 20.2
	var area := _make_house_at_futon(t, hour0, day0)
	if area == null or counter == null:
		_restore_save_node()
		_restore_saves()
		_restore_game_state(g_st)
		_restore_clock_state(st)
		return
	_press_interact(t, area)
	var want_wake := hour0
	t.assert_true(c.has_method("wake_hour_for"), "Clock.wake_hour_for(bed_hour) must exist")
	if c.has_method("wake_hour_for"):
		want_wake = float(c.call("wake_hour_for", hour0))
	t.assert_near(float(c.get("hour")), want_wake, 0.001,
			"sleeping at hour 20.2 wakes at Clock.wake_hour_for(20.2) == %.2f (got %.2f)" % [want_wake, float(c.get("hour"))])
	t.assert_eq(int(c.get("day")), day0 + 1, "sleeping before midnight wakes the NEXT day (day + 1)")
	t.assert_eq(int(counter.get("writes")), 1,
			"futon sleep must autosave EXACTLY once (one write() call, duplicate overwrites would slip past a slot-existence check)")
	t.assert_eq(int(counter.get("last_slot")), 0, "the single autosave goes to slot 0")
	t.assert_true(bool(s.call("has_save", 0)), "futon sleep autosaves the slot 0 save")
	t.assert_true(not bool(s.call("has_save", 1)), "futon sleep writes exactly ONE save (slot 1 untouched)")
	if bool(s.call("has_save", 0)):
		var loaded: Dictionary = s.call("read", 0) as Dictionary
		var clk_saved: Dictionary = loaded.get("clock", {}) as Dictionary
		t.assert_eq(int(clk_saved.get("day", -1)), day0 + 1, "the autosave carries the new day")
		t.assert_near(float(clk_saved.get("hour", -1.0)), want_wake, 0.001, "the autosave carries the wake hour")
	_free_area(area)
	_restore_save_node()
	_restore_saves()
	_restore_game_state(g_st)
	_restore_clock_state(st)


# 2. At hour 12 (midday) the futon does nothing: the hour/day are unchanged,
# nothing is saved, and the prompt says 'Not tired yet'.
func test_02_futon_noon_nothing_changes_prompt_not_tired(t) -> void:
	var c := _clock()
	var s := _autoload("Save")
	if c == null or s == null:
		t.assert_true(false, "Clock/Save autoloads missing")
		return
	var st := _save_clock_state()
	var g_st := _save_game_state()
	_backup_and_clear_saves()
	var area := _make_house_at_futon(t, 12.0, 3)
	if area == null:
		_restore_saves()
		_restore_game_state(g_st)
		_restore_clock_state(st)
		return
	var hint := _hint_text(t, area)
	t.assert_true(hint.contains("Not tired yet"),
			"at hour 12 the futon prompt must say 'Not tired yet', got <%s>" % hint)
	_press_interact(t, area)
	t.assert_near(float(c.get("hour")), 12.0, 0.001, "at hour 12 the hour must not change")
	t.assert_eq(int(c.get("day")), 3, "at hour 12 the day must not change")
	t.assert_true(not bool(s.call("has_save", 0)), "at hour 12 the futon must not save (slot 0)")
	t.assert_true(not bool(s.call("has_save", 1)), "at hour 12 the futon must not save (slot 1)")
	_free_area(area)
	_restore_saves()
	_restore_game_state(g_st)
	_restore_clock_state(st)


# 3. At hour 1.0 (after midnight) the day does not roll twice: advance()
# already rolled it at midnight, so sleep must keep the SAME calendar day
# (the lw-core-fix rule) and wake at wake_hour_for(1.0).
func test_03_futon_after_midnight_day_not_rolled_twice(t) -> void:
	var c := _clock()
	var s := _autoload("Save")
	if c == null or s == null:
		t.assert_true(false, "Clock/Save autoloads missing")
		return
	var st := _save_clock_state()
	var g_st := _save_game_state()
	_backup_and_clear_saves()
	var counter := _install_save_counter(t)
	var day0 := 7
	var area := _make_house_at_futon(t, 1.0, day0)
	if area == null or counter == null:
		_restore_save_node()
		_restore_saves()
		_restore_game_state(g_st)
		_restore_clock_state(st)
		return
	_press_interact(t, area)
	t.assert_eq(int(c.get("day")), day0, "bed at hour 1.0 must keep the SAME calendar day (no double roll)")
	var want_wake := 6.0
	if c.has_method("wake_hour_for"):
		want_wake = float(c.call("wake_hour_for", 1.0))
	t.assert_near(float(c.get("hour")), want_wake, 0.001,
			"bed at hour 1.0 wakes at wake_hour_for(1.0) == %.2f (got %.2f)" % [want_wake, float(c.get("hour"))])
	t.assert_eq(int(counter.get("writes")), 1,
			"futon sleep after midnight must autosave EXACTLY once (one write() call)")
	t.assert_eq(int(counter.get("last_slot")), 0, "the single autosave goes to slot 0")
	t.assert_true(bool(s.call("has_save", 0)), "futon sleep after midnight still autosaves once")
	t.assert_true(not bool(s.call("has_save", 1)), "futon sleep after midnight writes exactly ONE save")
	if bool(s.call("has_save", 0)):
		var loaded: Dictionary = s.call("read", 0) as Dictionary
		var clk_saved: Dictionary = loaded.get("clock", {}) as Dictionary
		t.assert_eq(int(clk_saved.get("day", -1)), day0, "the autosave keeps the same calendar day")
	_free_area(area)
	_restore_save_node()
	_restore_saves()
	_restore_game_state(g_st)
	_restore_clock_state(st)


# 4. The prompt reads 'Sleep until morning' from 18:00 to 05:00 and
# 'Not tired yet' outside that window.
func test_04_futon_prompt_sleep_window_18_to_05(t) -> void:
	var st := _save_clock_state()
	var g_st := _save_game_state()
	var area := _make_house_at_futon(t, 20.0, 2)
	if area == null:
		_restore_game_state(g_st)
		_restore_clock_state(st)
		return
	for bed_hour in [18.0, 20.5, 23.5, 0.5, 4.5]:
		_clock().set("hour", float(bed_hour))
		var hint := _hint_text(t, area)
		t.assert_true(hint.contains("Sleep until morning"),
				"at hour %.1f the prompt must say 'Sleep until morning', got <%s>" % [float(bed_hour), hint])
	# 05:00 is the explicit cutoff: the window is 18:00 THROUGH 05:00, so 5.0
	# is already 'Not tired yet'.
	for off_hour in [5.0, 5.5, 12.0, 17.5]:
		_clock().set("hour", float(off_hour))
		var hint := _hint_text(t, area)
		t.assert_true(hint.contains("Not tired yet"),
				"at hour %.1f the prompt must say 'Not tired yet', got <%s>" % [float(off_hour), hint])
	_free_area(area)
	_restore_game_state(g_st)
	_restore_clock_state(st)
extends RefCounted
# Living-world clock tests (DESIGN.md "Living world" -> Clock & day; failing-first
# pair with the clock/look implementation job). Synchronous only (no `await`):
# missing methods or data must surface as FAIL lines, never SCRIPT ERROR, so every
# lookup goes through has_method/has-node/dynamic getters. Clock/Game state and the
# user:// save slots are backed up before writing and restored after.

const STREAM2_SCENE := "res://game/scenes/stream2.tscn"
const SAVE_SLOTS: Array[int] = [0, 1]

var _save_backups: Dictionary = {}


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node(node_name) if r.has_node(node_name) else null


func _clock() -> Node:
	return _autoload("Clock")


func _backup_and_clear_saves() -> void:
	_save_backups.clear()
	for s in SAVE_SLOTS:
		var p := "user://save_%d.json" % s
		if FileAccess.file_exists(p):
			_save_backups[s] = FileAccess.get_file_as_string(p)
	for s in SAVE_SLOTS:
		var p := "user://save_%d.json" % s
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _restore_saves() -> void:
	for s in SAVE_SLOTS:
		var p := "user://save_%d.json" % s
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	for s in _save_backups.keys():
		var f := FileAccess.open("user://save_%d.json" % int(s), FileAccess.WRITE)
		if f != null:
			f.store_string(str(_save_backups[s]))
			f.close()


func _save_clock_state() -> Dictionary:
	var c := _clock()
	if c == null:
		return {}
	return {"hour": float(c.get("hour")), "day": int(c.get("day")),
			"season_index": int(c.get("season_index")), "season_id": str(c.get("season_id")),
			"paused": bool(c.get("paused"))}


func _restore_clock_state(st: Dictionary) -> void:
	var c := _clock()
	if c == null or st.is_empty():
		return
	c.set("hour", float(st.get("hour", 6.5)))
	c.set("day", int(st.get("day", 1)))
	c.set("season_index", int(st.get("season_index", 0)))
	c.set("season_id", str(st.get("season_id", "spring")))
	c.set("paused", bool(st.get("paused", false)))


## Game state touched by load_area()/area instantiation (pending_spawn is
## consumed by _spawn_angler); restored on every path so later tests never
## inherit it, and the area look (SceneLook) goes back with the data.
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


func _make_area(path: String) -> Node3D:
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var area := ps.instantiate() as Node3D
	_root().add_child(area)
	return area


func _free_area(area: Node) -> void:
	if area == null:
		return
	if area.get_parent() != null:
		area.get_parent().remove_child(area)
	area.free()


# 1. data/tuning.json carries the Living-world pacing constants.
func test_01_tuning_pacing_constants(t) -> void:
	var d: Dictionary = DataLoader.load_tuning()
	t.assert_near(float(d.get("day_length_seconds", 0.0)), 1008.0, 0.5,
			"tuning day_length_seconds ~ 1008.0 (42 s per game hour)")
	t.assert_eq(int(d.get("days_per_season", 0)), 14, "tuning days_per_season == 14")
	t.assert_near(float(d.get("wake_hour", 0.0)), 5.0, 0.001, "tuning wake_hour == 5.0")
	t.assert_near(float(d.get("drowsy_hour", 0.0)), 1.0, 0.001, "tuning drowsy_hour == 1.0")
	t.assert_near(float(d.get("sleep_hour", 0.0)), 2.0, 0.001, "tuning sleep_hour == 2.0")
	t.assert_near(float(d.get("latest_wake_hour", 0.0)), 7.0, 0.001, "tuning latest_wake_hour == 7.0")
	t.assert_near(float(d.get("start_hour", 0.0)), 5.0, 0.001, "tuning start_hour == 5.0")


# 2. Clock.advance paces at 42 s per game hour, wraps the day at 24 and rolls the
# season once 14 days complete.
func test_02_advance_hour_day_season(t) -> void:
	var c := _clock()
	t.assert_true(c != null, "Clock autoload missing")
	if c == null:
		return
	var st := _save_clock_state()
	c.set("paused", false)
	c.set("hour", 8.0)
	c.set("day", 4)
	c.call("advance", 42.0)
	t.assert_near(float(c.get("hour")), 9.0, 0.02, "advance(42.0) moves the hour +1.0")
	# Crossing midnight: +1.5 h takes 23.5 -> 01.0 on the next day.
	c.set("hour", 23.5)
	c.call("advance", 63.0)
	t.assert_eq(int(c.get("day")), 5, "crossing 24 increments the day")
	t.assert_near(float(c.get("hour")), 1.0, 0.02, "the hour wraps past 24")
	# Season rolls once 14 days complete (spring -> summer with the 4 shipped).
	c.set("day", 14)
	c.set("hour", 23.0)
	c.set("season_index", 0)
	c.set("season_id", "spring")
	c.call("advance", 42.0)
	t.assert_eq(int(c.get("day")), 15, "the day advances to 15")
	t.assert_eq(str(c.get("season_id")), "summer", "the season rolls after 14 days")
	# The full 4-season cycle: each further 14-day roll steps one season, and
	# the fourth roll wraps winter back to spring.
	c.set("day", 28)
	c.set("hour", 23.0)
	c.call("advance", 42.0)
	t.assert_eq(int(c.get("day")), 29, "the day advances to 29")
	t.assert_eq(int(c.get("season_index")), 2, "the season index steps with 4 seasons")
	t.assert_eq(str(c.get("season_id")), "autumn", "the second 14-day roll steps summer -> autumn")
	c.set("day", 42)
	c.set("hour", 23.0)
	c.call("advance", 42.0)
	t.assert_eq(int(c.get("day")), 43, "the day advances to 43")
	t.assert_eq(int(c.get("season_index")), 3, "the third roll lands on winter")
	t.assert_eq(str(c.get("season_id")), "winter", "the third 14-day roll steps autumn -> winter")
	c.set("day", 56)
	c.set("hour", 23.0)
	c.call("advance", 42.0)
	t.assert_eq(int(c.get("day")), 57, "the day advances to 57")
	t.assert_eq(int(c.get("season_index")), 0, "the season index wraps with 4 seasons")
	t.assert_eq(str(c.get("season_id")), "spring", "the fourth 14-day roll wraps winter -> spring")
	_restore_clock_state(st)


# 3. The area ticks the Clock in real time: _process(42.0) advances one hour, and
# a paused Clock never advances.
func test_03_area_process_ticks_clock(t) -> void:
	var g := _autoload("Game")
	var c := _clock()
	t.assert_true(g != null and c != null, "Game/Clock autoloads missing")
	if g == null or c == null:
		return
	var st := _save_clock_state()
	var g_st := _save_game_state()
	g.call("load_area", "stream2")
	c.set("paused", false)
	c.set("hour", 10.0)
	var area := _make_area(STREAM2_SCENE)
	t.assert_true(area != null, "stream2.tscn must instantiate")
	if area == null:
		_free_area(area)
		_restore_game_state(g_st)
		_restore_clock_state(st)
		return
	area.call("_process", 42.0)
	t.assert_near(float(c.get("hour")), 11.0, 0.05, "the area's _process ticks the Clock (42 s = +1 h)")
	c.set("paused", true)
	c.set("hour", 10.0)
	area.call("_process", 42.0)
	t.assert_near(float(c.get("hour")), 10.0, 0.001, "Clock.paused blocks the area tick")
	_free_area(area)
	_restore_game_state(g_st)
	_restore_clock_state(st)


# 4. Wake schedule, drowsy band and apply_sleep: bed before midnight wakes at 5
# and the NEXT day; a bed after midnight (0 <= bed <= latest_wake_hour) is the
# SAME calendar day, because advance() already rolled it at midnight. Past
# midnight wake = 5 + hours past midnight, clamped at latest_wake_hour 7.
func test_04_wake_drowsy_sleep(t) -> void:
	var c := _clock()
	if c == null:
		t.assert_true(false, "Clock autoload missing")
		return
	var st := _save_clock_state()
	t.assert_true(c.has_method("wake_hour_for"), "Clock.wake_hour_for(bed_hour) must exist")
	if c.has_method("wake_hour_for"):
		t.assert_near(float(c.call("wake_hour_for", 23.0)), 5.0, 0.001, "bed 23.0 -> wake 5.0")
		t.assert_near(float(c.call("wake_hour_for", 0.25)), 5.25, 0.001, "bed 0.25 -> wake 5.25")
		t.assert_near(float(c.call("wake_hour_for", 1.5)), 6.5, 0.001, "bed 1.5 -> wake 6.5")
		t.assert_near(float(c.call("wake_hour_for", 2.0)), 7.0, 0.001, "bed 2.0 -> wake 7.0")
		t.assert_near(float(c.call("wake_hour_for", 3.0)), 7.0, 0.001, "bed 3.0 clamps at latest_wake_hour 7.0")
	t.assert_true(c.has_method("is_drowsy"), "Clock.is_drowsy() must exist")
	if c.has_method("is_drowsy"):
		c.set("hour", 1.5)
		t.assert_true(bool(c.call("is_drowsy")), "drowsy at hour 1.5")
		c.set("hour", 0.5)
		t.assert_true(not bool(c.call("is_drowsy")), "not drowsy at hour 0.5")
		c.set("hour", 2.5)
		t.assert_true(not bool(c.call("is_drowsy")), "not drowsy at hour 2.5")
	t.assert_true(c.has_method("apply_sleep"), "Clock.apply_sleep(bed_hour) must exist")
	if c.has_method("apply_sleep"):
		c.set("day", 13)
		c.set("hour", 23.0)
		c.set("season_index", 0)
		c.set("season_id", "spring")
		c.call("apply_sleep", 23.0)
		t.assert_near(float(c.get("hour")), 5.0, 0.001, "apply_sleep sets the hour to the wake time")
		t.assert_eq(int(c.get("day")), 14, "bed before midnight wakes the next day")
		t.assert_eq(str(c.get("season_id")), "spring", "no season roll while day 14 is not complete")
		# Bed after midnight: advance() already rolled the day at midnight, so
		# apply_sleep must NOT roll it again.
		c.set("day", 14)
		c.call("apply_sleep", 0.25)
		t.assert_eq(int(c.get("day")), 14, "bed after midnight (0.25) keeps the SAME calendar day")
		t.assert_near(float(c.get("hour")), 5.25, 0.001, "apply_sleep honours the late wake (bed 0.25)")
		t.assert_eq(str(c.get("season_id")), "spring", "no extra season roll on a same-day sleep")
		# The roll still happens when a pre-midnight bed completes day 14.
		c.set("day", 14)
		c.set("hour", 23.0)
		c.set("season_index", 0)
		c.set("season_id", "spring")
		c.call("apply_sleep", 23.0)
		t.assert_eq(int(c.get("day")), 15, "bed 23.0 on day 14 wakes on day 15")
		t.assert_near(float(c.get("hour")), 5.0, 0.001, "bed 23.0 wakes at 5.0")
		t.assert_eq(str(c.get("season_id")), "summer", "the season rolls when day 14 completes")
	_restore_clock_state(st)


# 5. Auto-sleep at 2 AM in play: crossing the sleep hour sends the player home
# (state only — the scene swap itself is not asserted) and autosaves. The day is
# already rolled at midnight by advance(), so waking must not skip a day.
func test_05_auto_sleep_at_2am_sends_player_home(t) -> void:
	var g := _autoload("Game")
	var c := _clock()
	var s := _autoload("Save")
	t.assert_true(g != null and c != null and s != null, "Game/Clock/Save autoloads missing")
	if g == null or c == null or s == null:
		return
	var st := _save_clock_state()
	var g_st := _save_game_state()
	_backup_and_clear_saves()
	c.set("paused", false)
	c.set("hour", 1.98)
	c.set("day", 2)
	c.set("season_index", 0)
	c.set("season_id", "spring")
	g.set("pending_spawn", null)
	g.call("load_area", "stream2")
	var area := _make_area(STREAM2_SCENE)
	t.assert_true(area != null, "stream2.tscn must instantiate")
	if area == null:
		_restore_saves()
		_restore_game_state(g_st)
		_restore_clock_state(st)
		return
	# 2.1 s at the new pace = +0.05 h: the hour crosses the 2 AM sleep hour.
	area.call("_process", 42.0 * 0.05)
	t.assert_eq(int(c.get("day")), 2, "auto-sleep at 2 AM keeps the SAME calendar day (no double day roll)")
	t.assert_near(float(c.get("hour")), 7.0, 0.05, "auto-sleep wakes the player at 7 AM")
	t.assert_eq(str(g.get("current_area_id")), "player_house", "auto-sleep sends the player home")
	var ps: Variant = g.get("pending_spawn")
	var ok_spawn: bool = ps is Vector3 and absf((ps as Vector3).x - 0.9) < 0.2 and absf((ps as Vector3).z + 0.7) < 0.2
	t.assert_true(ok_spawn, "pending_spawn is the player_house spawn (~0.9, ~-0.7), got %s" % str(ps))
	t.assert_true(bool(s.call("has_save", 0)), "auto-sleep writes the slot 0 save")
	if bool(s.call("has_save", 0)):
		var loaded: Dictionary = s.call("read", 0) as Dictionary
		var clk_saved: Dictionary = loaded.get("clock", {}) as Dictionary
		t.assert_eq(int(clk_saved.get("day", -1)), 2, "the autosave carries day 2")
		t.assert_near(float(clk_saved.get("hour", -1.0)), 7.0, 0.05, "the autosave carries hour ~7")
	_free_area(area)
	_restore_saves()
	_restore_game_state(g_st)
	_restore_clock_state(st)


# 6. Clock.to_dict/from_dict round trip keeps hour, day and season.
func test_06_clock_to_from_dict_roundtrip(t) -> void:
	var c := _clock()
	if c == null:
		t.assert_true(false, "Clock autoload missing")
		return
	var st := _save_clock_state()
	t.assert_true(c.has_method("to_dict"), "Clock.to_dict() must exist")
	t.assert_true(c.has_method("from_dict"), "Clock.from_dict(d) must exist")
	if not (c.has_method("to_dict") and c.has_method("from_dict")):
		_restore_clock_state(st)
		return
	c.set("hour", 13.5)
	c.set("day", 7)
	c.set("season_index", 2)
	c.set("season_id", "autumn")
	var d: Dictionary = c.call("to_dict")
	c.set("hour", 1.0)
	c.set("day", 1)
	c.set("season_index", 0)
	c.set("season_id", "spring")
	c.call("from_dict", d)
	t.assert_near(float(c.get("hour")), 13.5, 0.001, "roundtrip keeps the hour")
	t.assert_eq(int(c.get("day")), 7, "roundtrip keeps the day")
	t.assert_eq(str(c.get("season_id")), "autumn", "roundtrip keeps the season")
	_restore_clock_state(st)
extends RefCounted
# FAILING tests for docs/design/2026-12-18-dev-time-skip.md: the pause-menu
# dev time-skip controls (DevSkip1hButton, DevSkip4hButton, DevNextMorningButton
# under PauseBox/VBox, gated by DevNotes.enabled(OS.is_debug_build())) and the
# Clock.advance_hours contract they use. Red today: pause_menu.gd has no dev
# time-skip buttons and Clock has no advance_hours, so the lookups fail on
# has-method/missing-node asserts, never on a script error. Synchronous only,
# same discipline as tests/test_gear_equip.gd (debug-seam mirror + restore on
# every exit path).


const PAUSE_SCENE := "res://game/ui/pause_menu.tscn"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node(node_name) if r.has_node(node_name) else null


func _clock() -> Node:
	return _autoload("Clock")


func _make_pause() -> CanvasLayer:
	var ps := load(PAUSE_SCENE) as PackedScene
	if ps == null:
		return null
	var pause := ps.instantiate() as CanvasLayer
	_root().add_child(pause)
	return pause


func _free_pause(pause: CanvasLayer) -> void:
	if pause == null:
		return
	if pause.get_parent() != null:
		pause.get_parent().remove_child(pause)
	pause.free()


func _save_clock_state() -> Dictionary:
	var c := _clock()
	if c == null:
		return {}
	return {"hour": float(c.get("hour")), "day": int(c.get("day")),
			"season_index": int(c.get("season_index")), "season_id": str(c.get("season_id"))}


func _restore_clock_state(st: Dictionary) -> void:
	var c := _clock()
	if c == null or st.is_empty():
		return
	c.set("hour", float(st.get("hour", 6.5)))
	c.set("day", int(st.get("day", 1)))
	c.set("season_index", int(st.get("season_index", 0)))
	c.set("season_id", str(st.get("season_id", "spring")))


# 1. Debug seam: the pause menu (dev-enabled) creates DevSkip1hButton,
# DevSkip4hButton and DevNextMorningButton under PauseBox/VBox; the seam itself
# mirrors tests/test_gear_equip.gd (a ==OS.is_debug_build() assert would fail
# in a release build even with a correct seam).
func test_01_dev_skip_buttons_exist_under_vbox(t) -> void:
	var pause := _make_pause()
	if pause == null:
		t.assert_true(false, "pause_menu.tscn must instantiate")
		return
	t.assert_eq(DevNotes.enabled(false), false, "DevNotes.enabled(false) must be false (release seam)")
	t.assert_eq(DevNotes.enabled(true), true, "DevNotes.enabled(true) must be true")
	pause.call("open")
	var vbox := pause.get_node_or_null("PauseBox/VBox")
	if vbox == null:
		t.assert_true(false, "PauseBox/VBox missing in pause menu")
		_free_pause(pause)
		return
	var names := ["DevSkip1hButton", "DevSkip4hButton", "DevNextMorningButton"]
	if DevNotes.enabled(OS.is_debug_build()):
		# This process runs as a debug build, so all three controls must exist
		# under PauseBox/VBox, as Buttons.
		for n in names:
			var node: Node = vbox.get_node_or_null(n)
			t.assert_true(node != null, "debug build must create %s under PauseBox/VBox" % n)
			t.assert_true(node is Button, "%s must be a Button (got %s)" % [n, str(node)])
	else:
		# Release build: the seam is false, so the controls must be absent.
		for n in names:
			t.assert_true(vbox.get_node_or_null(n) == null, "release build must NOT create %s" % n)
	pause.call("close")
	_free_pause(pause)


# 2. Clock.advance_hours(hours) exists and advances the hour by the given
# amount, wrapping midnight and rolling the day.
func test_02_clock_advance_hours_contract(t) -> void:
	var c := _clock()
	if c == null:
		t.assert_true(false, "Clock autoload missing")
		return
	var st := _save_clock_state()
	t.assert_true(c.has_method("advance_hours"), "Clock.advance_hours(hours: float) must exist")
	if c.has_method("advance_hours"):
		c.set("hour", 9.0)
		c.set("day", 1)
		c.call("advance_hours", 1.0)
		t.assert_near(float(c.get("hour")), 10.0, 0.001, "advance_hours(1.0) moves the hour +1.0")
		# Wrapping midnight: 23.5 + 1.0 -> 0.5 on the next day.
		c.set("hour", 23.5)
		c.set("day", 4)
		c.call("advance_hours", 1.0)
		t.assert_near(float(c.get("hour")), 0.5, 0.001, "advance_hours wraps 23.5 -> 0.5")
		t.assert_eq(int(c.get("day")), 5, "wrapping past midnight rolls the day")
	_restore_clock_state(st)


# 3. Pressing "Dev: +1 h" advances Clock.hour by 1.0, and wraps 23.5 -> 0.5
# with day + 1.
func test_03_skip_one_hour_advances_and_wraps(t) -> void:
	var c := _clock()
	if c == null:
		t.assert_true(false, "Clock autoload missing")
		return
	var st := _save_clock_state()
	var pause := _make_pause()
	if pause == null:
		t.assert_true(false, "pause_menu.tscn must instantiate")
		return
	pause.call("open")
	var btn: Node = pause.get_node_or_null("PauseBox/VBox/DevSkip1hButton")
	t.assert_true(btn != null and btn is Button, "DevSkip1hButton must exist (PauseBox/VBox)")
	if btn != null and btn is Button:
		c.set("hour", 10.0)
		c.set("day", 3)
		(btn as Button).pressed.emit()
		t.assert_near(float(c.get("hour")), 11.0, 0.001, "+1 h advances Clock.hour by 1.0")
		t.assert_eq(int(c.get("day")), 3, "+1 h within the day keeps the same day")
		# Wrap: 23.5 + 1.0 -> 0.5 on day + 1.
		c.set("hour", 23.5)
		c.set("day", 6)
		(btn as Button).pressed.emit()
		t.assert_near(float(c.get("hour")), 0.5, 0.001, "+1 h wraps 23.5 -> 0.5")
		t.assert_eq(int(c.get("day")), 7, "wrapping +1 h rolls the day")
	pause.call("close")
	_free_pause(pause)
	_restore_clock_state(st)


# 4. Pressing "Dev: +4 h" advances Clock.hour by 4.0.
func test_04_skip_four_hours_advances(t) -> void:
	var c := _clock()
	if c == null:
		t.assert_true(false, "Clock autoload missing")
		return
	var st := _save_clock_state()
	var pause := _make_pause()
	if pause == null:
		t.assert_true(false, "pause_menu.tscn must instantiate")
		return
	pause.call("open")
	var btn: Node = pause.get_node_or_null("PauseBox/VBox/DevSkip4hButton")
	t.assert_true(btn != null and btn is Button, "DevSkip4hButton must exist (PauseBox/VBox)")
	if btn != null and btn is Button:
		c.set("hour", 10.0)
		c.set("day", 2)
		(btn as Button).pressed.emit()
		t.assert_near(float(c.get("hour")), 14.0, 0.001, "+4 h advances Clock.hour by 4.0")
		t.assert_eq(int(c.get("day")), 2, "+4 h within the day keeps the same day")
	pause.call("close")
	_free_pause(pause)
	_restore_clock_state(st)


# 5. Pressing "Dev: Next Morning" jumps to the morning wake hour (5.0-7.0 per
# tuning) and advances the day, even at 10:00 AM with no tiredness (is_drowsy
# must be false there, so the control cannot be gated on tiredness).
func test_05_next_morning_wakes_and_rolls_day(t) -> void:
	var c := _clock()
	if c == null:
		t.assert_true(false, "Clock autoload missing")
		return
	var st := _save_clock_state()
	var pause := _make_pause()
	if pause == null:
		t.assert_true(false, "pause_menu.tscn must instantiate")
		return
	pause.call("open")
	var btn: Node = pause.get_node_or_null("PauseBox/VBox/DevNextMorningButton")
	t.assert_true(btn != null and btn is Button, "DevNextMorningButton must exist (PauseBox/VBox)")
	if btn != null and btn is Button:
		c.set("hour", 10.0)
		c.set("day", 8)
		c.set("season_index", 0)
		c.set("season_id", "spring")
		t.assert_true(not bool(c.call("is_drowsy")), "setup: 10:00 AM must be outside the drowsy band")
		(btn as Button).pressed.emit()
		var hour_after := float(c.get("hour"))
		t.assert_true(hour_after >= 5.0 and hour_after <= 7.0,
				"Next Morning must wake in the morning band 5.0-7.0 (got %s)" % str(hour_after))
		t.assert_eq(int(c.get("day")), 9, "Next Morning must advance the day even from 10:00 AM")
		t.assert_eq(str(c.get("season_id")), "spring", "Next Morning from day 8 must not roll the season early")
	pause.call("close")
	_free_pause(pause)
	_restore_clock_state(st)
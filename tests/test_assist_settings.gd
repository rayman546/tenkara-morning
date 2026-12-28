extends RefCounted
# Assist settings: the pause-menu Auto Strike toggle persists through the save
# (Game.assists, default false); the false-take chance and auto-strike delay
# range live in data/tuning.json and false_takes.gd reads them from there.

const FT := preload("res://game/scripts/features/false_takes.gd")


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _rng(seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return rng


func _tuning() -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/tuning.json"))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func test_tuning_json_carries_assist_numbers(t) -> void:
	var tun := _tuning()
	t.assert_true(not tun.is_empty(), "tuning.json parses to a dictionary")
	if tun.is_empty():
		return
	t.assert_true(tun.has("false_take_chance"), "false_take_chance key in tuning.json")
	t.assert_true(tun.has("auto_strike_delay_min_s"), "auto_strike_delay_min_s key in tuning.json")
	t.assert_true(tun.has("auto_strike_delay_max_s"), "auto_strike_delay_max_s key in tuning.json")


func test_false_takes_reads_tuning_numbers(t) -> void:
	var tun := _tuning()
	if tun.is_empty() or not tun.has("false_take_chance"):
		t.assert_true(false, "tuning.json missing false_take_chance")
		return
	# The default (no style key) roll must agree with the tuned chance.
	var expect: bool = _rng(21).randf() < float(tun["false_take_chance"])
	t.assert_eq(FT.roll_false_take({}, _rng(21)), expect,
		"default false-take roll did not match the tuned chance")
	# Assisted delays stay inside the tuned min/max range.
	if tun.has("auto_strike_delay_min_s") and tun.has("auto_strike_delay_max_s"):
		var lo := float(tun["auto_strike_delay_min_s"])
		var hi := float(tun["auto_strike_delay_max_s"])
		for seed in [31, 32, 33, 34]:
			var delay := FT.auto_strike_delay(true, _rng(seed))
			t.assert_true(delay >= lo and delay <= hi,
				"assisted delay outside tuned range: " + str(delay))
	t.assert_eq(FT.auto_strike_delay(false, _rng(35)), -1.0, "unassisted delay is -1.0")


func test_auto_strike_assist_default_false_and_roundtrips(t) -> void:
	var s := _autoload("Save")
	var g := _autoload("Game")
	t.assert_true(s != null and g != null, "Save/Game autoload missing")
	if s == null or g == null:
		return
	t.assert_true(not bool((g.assists as Dictionary).get("auto_strike", false)),
		"auto_strike must default off in assists")
	g.assists["auto_strike"] = true
	t.assert_true(s.write(99), "Save.write(99) should succeed")
	g.assists["auto_strike"] = false
	g.apply_state(s.read(99))
	t.assert_true(bool(g.assists.get("auto_strike", false)), "auto_strike roundtrips through save")
	g.assists["auto_strike"] = false
	if FileAccess.file_exists("user://save_99.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save_99.json"))


func test_pause_menu_auto_strike_toggle(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var scene := load("res://game/ui/pause_menu.tscn")
	t.assert_true(scene != null, "pause_menu.tscn loads")
	if scene == null:
		return
	var menu: Node = scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(menu)
	g.assists["auto_strike"] = false
	menu.open()
	var btn := menu.get_node_or_null("PauseBox/VBox/AutoStrikeToggle") as CheckButton
	t.assert_true(btn != null, "AutoStrikeToggle exists in the pause menu")
	if btn == null:
		menu.close()
		menu.free()
		return
	t.assert_true(not btn.button_pressed, "toggle reflects the default false")
	btn.button_pressed = true
	t.assert_true(bool(g.assists.get("auto_strike", false)),
		"toggle on writes assists.auto_strike")
	menu.close()
	g.assists["auto_strike"] = false
	menu.open()
	t.assert_true(not btn.button_pressed, "toggle reflects false after reset")
	menu.close()
	menu.free()

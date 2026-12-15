extends RefCounted

# Playtest feedback, HUD half: the fight panel needs a line-out readout
# (FightPanel/VBox/LineLabel + LineBar, linear 0..100 over fight.line_out /
# fight.max_line_out, green when safe, warning amber/red near the limit) and
# the surge hint (RiseBanner + bottom context hint) must tell the player to
# ease the rod to CENTER. LineLabel/LineBar do not exist yet and the banner
# copy lacks "center", so all of this is reached with get_node_or_null and
# fails as FAIL assertions, never as a parse/SCRIPT ERROR. No await.

const DT: float = 0.05


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _set_default_loadout(g: Node) -> void:
	g.active_loadout.rod_id = "rod_bamboo_t1"
	g.active_loadout.tippet_id = "tippet_4x_t1"


func _start_fight(f: Node, t) -> bool:
	var g := _autoload("Game")
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return false
	_set_default_loadout(g)
	g.load_area("stream2")
	f.natural_bites_enabled = false
	f.set_seed(1)
	f.reset()
	f.cast_to(Vector3(0.0, f.water_y_at(0.0, -2.7), -2.7))
	for _i in 40:
		if f.get_state() == "DRIFTING":
			break
		f.advance_time(DT)
	if f.get_state() != "DRIFTING":
		t.assert_true(false, "cast must reach DRIFTING (state=%s)" % f.get_state())
		return false
	f.trigger_rise("fish_yamame_t2", true)
	if not f.strike():
		t.assert_true(false, "strike must hook the risen fish")
		return false
	f.fight.run_dir = 1
	f.fight.run_timer = 999.0
	f.fight.surge_cooldown = 999.0
	f.fight.is_surging = false
	f.fight.surge_timer = 0.0
	return true


func _is_green_dominant(c: Color) -> bool:
	return c.g > c.r and c.g >= c.b - 0.05


func _is_warning(c: Color) -> bool:
	return (c.r >= 0.8 and c.g <= 0.7) or (c.r > c.g * 1.2)


func _mk_hud(t) -> CanvasLayer:
	var hud = load("res://game/ui/fishing_hud.tscn").instantiate()
	t.assert_true(hud != null, "fishing_hud.tscn must instantiate")
	if hud == null:
		return null
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	return hud


func test_line_bar_and_label_nodes_exist(t) -> void:
	var hud := _mk_hud(t)
	if hud == null:
		return
	t.assert_true(hud.get_node_or_null("FightPanel/VBox/LineLabel") is Label,
		"FightPanel/VBox/LineLabel Label must exist")
	t.assert_true(hud.get_node_or_null("FightPanel/VBox/LineBar") is ProgressBar,
		"FightPanel/VBox/LineBar ProgressBar must exist")
	t.assert_true(hud.get_node_or_null("FightPanel/VBox/TensionBar") != null,
		"FightPanel/VBox/TensionBar must still exist")
	t.assert_true(hud.get_node_or_null("FightPanel/VBox/StaminaBar") != null,
		"FightPanel/VBox/StaminaBar must still exist")
	hud.queue_free()


func test_line_bar_maps_line_out_linearly(t) -> void:
	var f := _autoload("Fishing")
	if f == null:
		t.assert_true(false, "Fishing autoload missing")
		return
	var hud := _mk_hud(t)
	if hud == null:
		return
	var line_bar := hud.get_node_or_null("FightPanel/VBox/LineBar") as ProgressBar
	var line_label := hud.get_node_or_null("FightPanel/VBox/LineLabel") as Label
	t.assert_true(line_bar != null, "FightPanel/VBox/LineBar ProgressBar must exist")
	t.assert_true(line_label != null, "FightPanel/VBox/LineLabel Label must exist")
	if line_bar == null or line_label == null:
		f.rod_angle_input = 0.0
		f.reset()
		hud.queue_free()
		return
	# Deterministic layout without awaiting container re-layout.
	if line_bar.max_value <= 0.0:
		line_bar.max_value = 100.0
	line_bar.size = Vector2(300.0, 25.0)
	if not _start_fight(f, t):
		f.rod_angle_input = 0.0
		f.reset()
		hud.queue_free()
		return
	t.assert_eq(f.get_state(), "FIGHTING", "must be FIGHTING after forced strike")
	var max_out: float = float(f.fight.max_line_out)
	# Linear mapping: line_out fraction * 100, visible, and safe/warning colours.
	for frac in [0.0, 0.5, 0.9]:
		f.fight.line_out = frac * max_out
		hud.call("refresh")
		t.assert_true(bool(line_bar.visible), "LineBar must be visible in FIGHTING at line_out %.2f" % frac)
		t.assert_near(float(line_bar.value), frac * 100.0, 2.0,
			"LineBar value must map line_out %.1f of max linearly to 0/50/90 (got %s)" % [frac, str(line_bar.value)])
	f.fight.line_out = 0.0
	hud.call("refresh")
	var c_safe: Color = line_bar.modulate
	t.assert_true(_is_green_dominant(c_safe),
		"LineBar at line_out 0 must be green-dominant (got %s)" % str(c_safe))
	f.fight.line_out = 0.9 * max_out
	hud.call("refresh")
	var c_warn: Color = line_bar.modulate
	t.assert_true(not _is_green_dominant(c_warn) and _is_warning(c_warn),
		"LineBar at 0.9 of max line must show a warning colour (amber/red, got %s)" % str(c_warn))
	t.assert_true(line_label.text.contains("Line") or line_label.text.contains("line"),
		"LineLabel text must mention the line (got '%s')" % line_label.text)
	f.fight.is_surging = false
	f.rod_angle_input = 0.0
	f.reset()
	hud.queue_free()


func test_surge_hint_tells_player_to_center(t) -> void:
	var f := _autoload("Fishing")
	if f == null:
		t.assert_true(false, "Fishing autoload missing")
		return
	var hud := _mk_hud(t)
	if hud == null:
		return
	var banner_label := hud.get_node_or_null("RiseBanner/Label") as Label
	t.assert_true(banner_label != null, "RiseBanner/Label must exist")
	if banner_label == null:
		f.rod_angle_input = 0.0
		f.reset()
		hud.queue_free()
		return
	if not _start_fight(f, t):
		f.rod_angle_input = 0.0
		f.reset()
		hud.queue_free()
		return
	# Non-surging: banner must not carry the surge copy.
	f.fight.is_surging = false
	hud.call("refresh")
	t.assert_true(not banner_label.text.contains("SURGE"),
		"banner text must not be the surge text when not surging (got '%s')" % banner_label.text)
	# Surging: banner must say SURGE and point at center.
	f.fight.is_surging = true
	f.fight.surge_timer = 5.0
	hud.call("refresh")
	t.assert_true(banner_label.text.contains("SURGE"),
		"surging banner must contain SURGE (got '%s')" % banner_label.text)
	t.assert_true(banner_label.text.contains("center"),
		"surging banner must tell the player to ease the rod to center (got '%s')" % banner_label.text)
	# The bottom context hint must also say center while surging: pin the actual
	# surging-FIGHTING hint line in area_base (a bare contains("center") would
	# be satisfied by unrelated math in the file).
	var src := FileAccess.get_file_as_string("res://game/scripts/area_base.gd")
	var surge_hint_pinned := false
	for raw_line in src.split("\n"):
		var line := String(raw_line)
		if line.contains("SURGE") and line.contains("center"):
			surge_hint_pinned = true
	t.assert_true(surge_hint_pinned,
		"area_base context hint for surging FIGHTING must mention easing to center (no line pairs SURGE with center)")
	f.fight.is_surging = false
	f.rod_angle_input = 0.0
	f.reset()
	hud.queue_free()
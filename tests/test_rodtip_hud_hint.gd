extends RefCounted

# Rod-tip HUD hint (3-state with hysteresis) and vertical HUD gauge:
# AreaBase._update_context_hint() must classify the drift into "Tip too low:
# line dragging" / "Tip just right: dead drift" / "Tip too high: fly skating"
# from rod_tip_height, with switch-back hysteresis around the band edges, and
# fishing_hud.tscn must carry a vertical RodTipGauge (SweetZone + TipMarker)
# that only shows while DRIFTING with the marker tracking rod tip height.
# Drives the real Fishing code path and the real stream2.tscn / fishing_hud.tscn
# nodes so tests FAIL cleanly while the feature is missing.


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _make_area(t) -> Node:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return null
	g.load_area("stream2")
	f.reset()
	f.set_seed(4)
	var scene := load("res://game/scenes/stream2.tscn") as PackedScene
	t.assert_true(scene != null, "stream2.tscn must load")
	if scene == null:
		return null
	var area: Node = scene.instantiate()
	t.assert_true(area != null, "stream2.tscn must instantiate")
	if area == null:
		return null
	(Engine.get_main_loop() as SceneTree).root.add_child(area)
	t.assert_true(area is Node3D, "stream2 root must be a Node3D")
	return area


func _cleanup(area: Node, hud: Node, f: Node) -> void:
	if area != null:
		area.queue_free()
	if hud != null:
		hud.queue_free()
	if f != null:
		f.natural_bites_enabled = true
		f.reset()


func _drift(t, f: Node, target: Vector3) -> bool:
	t.assert_true(f.has_method("cast_to"), "Fishing.cast_to(target) must exist")
	if not f.has_method("cast_to"):
		return false
	f.natural_bites_enabled = false
	f.cast_to(target)
	f.advance_time(0.4)
	t.assert_eq(f.get_state(), "DRIFTING", "fly drifts after cast lands")
	return f.get_state() == "DRIFTING"


func _hint_text(area: Node) -> String:
	var hud: Node = area.get("_hud")
	if hud == null:
		return ""
	var lbl := hud.get_node_or_null("ContextHintPanel/HBox/Label") as Label
	return str(lbl.text) if lbl != null else ""


func test_three_state_drift_hint_by_position(t) -> void:
	var f := _autoload("Fishing")
	var area := _make_area(t)
	if area == null or f == null:
		_cleanup(area, null, f)
		return
	if not _drift(t, f, Vector3(-4.8, -0.04, -2.0)):
		_cleanup(area, null, f)
		return
	t.assert_near(float(f.drift.drag_amount), 0.0, 0.001, "clean drift start must have drag_amount == 0.0")
	t.assert_true(area.has_method("_update_context_hint"), "AreaBase must expose _update_context_hint(delta)")
	if not area.has_method("_update_context_hint"):
		_cleanup(area, null, f)
		return
	f.set_rod_tip_height(0.30)
	area.call("_update_context_hint", 0.016)
	var hint_low: String = _hint_text(area)
	t.assert_true(hint_low.contains("Tip too low: line dragging"), "low tip must hint 'Tip too low: line dragging', got <%s>" % hint_low)
	t.assert_true(hint_low.contains("sasoi"), "low tip hint must mention sasoi, got <%s>" % hint_low)
	t.assert_true(hint_low.contains("lift"), "low tip hint must mention lift, got <%s>" % hint_low)
	f.set_rod_tip_height(0.70)
	area.call("_update_context_hint", 0.016)
	var hint_mid: String = _hint_text(area)
	t.assert_true(hint_mid.contains("Tip just right: dead drift"), "mid tip must hint 'Tip just right: dead drift', got <%s>" % hint_mid)
	f.set_rod_tip_height(0.95)
	area.call("_update_context_hint", 0.016)
	var hint_high: String = _hint_text(area)
	t.assert_true(hint_high.contains("Tip too high: fly skating"), "high tip must hint 'Tip too high: fly skating', got <%s>" % hint_high)
	_cleanup(area, null, f)


func test_drift_hint_hysteresis_edges(t) -> void:
	var f := _autoload("Fishing")
	var area := _make_area(t)
	if area == null or f == null:
		_cleanup(area, null, f)
		return
	if not _drift(t, f, Vector3(-4.8, -0.04, -2.0)):
		_cleanup(area, null, f)
		return
	if not area.has_method("_update_context_hint"):
		_cleanup(area, null, f)
		return
	# Band edges: low = 0.55, high = 0.85, switch-back margin = 0.02.
	# Starting in "just right" at 0.70, the tip must not chatter across an edge.
	var steps: Array = [
		[0.70, "Tip just right: dead drift"],   # start: just right
		[0.54, "Tip just right: dead drift"],   # above low - margin: stays just right
		[0.52, "Tip too low: line dragging"],   # below low - margin: switches to too low
		[0.56, "Tip too low: line dragging"],   # back inside margin: hysteresis holds too low
		[0.58, "Tip just right: dead drift"],   # above low + margin: returns to just right
		[0.86, "Tip just right: dead drift"],   # inside high + margin: stays just right
		[0.88, "Tip too high: fly skating"],    # above high + margin: switches to too high
		[0.84, "Tip too high: fly skating"],    # back inside margin: hysteresis holds too high
		[0.82, "Tip just right: dead drift"],   # below high - margin: returns to just right
	]
	for s in steps:
		var tip: float = float(s[0])
		var want: String = str(s[1])
		f.set_rod_tip_height(tip)
		area.call("_update_context_hint", 0.016)
		var got: String = _hint_text(area)
		t.assert_true(
			got.contains(want),
			"tip %.2f must hint '%s' (hysteresis), got <%s>" % [tip, want, got]
		)
	_cleanup(area, null, f)


func test_hud_rodtip_gauge_visibility_and_marker(t) -> void:
	var f := _autoload("Fishing")
	t.assert_true(f != null, "Fishing autoload missing")
	if f == null:
		return
	f.reset()
	var scene := load("res://game/ui/fishing_hud.tscn") as PackedScene
	t.assert_true(scene != null, "fishing_hud.tscn must load")
	if scene == null:
		return
	var hud: Node = scene.instantiate()
	t.assert_true(hud != null, "fishing_hud.tscn must instantiate")
	if hud == null:
		_cleanup(null, null, f)
		return
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	t.assert_true(hud.has_method("refresh"), "FishingHUD must expose refresh()")
	if not hud.has_method("refresh"):
		_cleanup(null, hud, f)
		return
	# IDLE: the gauge must exist but be hidden.
	hud.call("refresh")
	var gauge := hud.get_node_or_null("RodTipGauge")
	t.assert_true(gauge != null, "FishingHUD must have a RodTipGauge node")
	if gauge == null:
		_cleanup(null, hud, f)
		return
	t.assert_true(not bool(gauge.visible), "RodTipGauge must be hidden while IDLE")
	# DRIFTING: the gauge shows with a sweet zone and a tip marker.
	if not _drift(t, f, Vector3(-4.8, -0.04, -2.0)):
		_cleanup(null, hud, f)
		return
	hud.call("refresh")
	t.assert_true(bool(gauge.visible), "RodTipGauge must be visible while DRIFTING")
	var zone := gauge.find_child("SweetZone", true, false)
	var marker := gauge.find_child("TipMarker", true, false)
	t.assert_true(zone != null, "RodTipGauge must contain a SweetZone node")
	t.assert_true(marker != null, "RodTipGauge must contain a TipMarker node")
	if zone == null or marker == null:
		_cleanup(null, hud, f)
		return
	# The marker tracks rod tip height: a higher tip moves the marker up the gauge.
	f.set_rod_tip_height(0.20)
	hud.call("refresh")
	var y_low: float = (marker as Control).position.y if marker is Control else 0.0
	f.set_rod_tip_height(0.85)
	hud.call("refresh")
	var y_high: float = (marker as Control).position.y if marker is Control else 0.0
	t.assert_true(
		y_high < y_low,
		"higher rod tip must move TipMarker up the gauge: y(0.85)=%s must be < y(0.20)=%s" % [str(y_high), str(y_low)]
	)
	_cleanup(null, hud, f)


func test_area_base_uses_sensitivity_tuning_keys(t) -> void:
	var src := ""
	var fa := FileAccess.open("res://game/scripts/area_base.gd", FileAccess.READ)
	if fa != null:
		src = fa.get_as_text()
		fa.close()
	t.assert_true(src != "", "area_base.gd must be readable at res://game/scripts/area_base.gd")
	t.assert_true(src.contains("rod_tip_mouse_per_px"), "area_base.gd must use tuning key 'rod_tip_mouse_per_px' for mouse sensitivity")
	t.assert_true(src.contains("rod_tip_key_rate"), "area_base.gd must use tuning key 'rod_tip_key_rate' for keyboard sensitivity")

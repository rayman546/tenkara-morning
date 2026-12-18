extends RefCounted

# Fish-feel rework HUD half (DESIGN.md "Fight", R5/queued): the bottom bar must
# become a directional struggle track with a center tick, a 1:1 rod knob and a
# fish-velocity marker. RED tests: StruggleTrack/TrackBg/CenterTick/FishMarker/
# RodMarker do not exist yet, and refresh() does not map rod/fish onto them.
# All new nodes/APIs are reached with get_node_or_null / has_method so the
# script loads and fails as FAIL assertions, never as a parse/SCRIPT ERROR.

const DT: float = 0.05


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _step_s(f: Node, seconds: float, rod: float) -> void:
	var n: int = int(round(seconds / DT))
	for _i in n:
		f.advance_time(DT, rod)


func _force_fight(f: Node) -> void:
	f.fight.run_dir = 1
	f.fight.run_timer = 999.0
	f.fight.surge_cooldown = 999.0
	f.fight.is_surging = false
	f.fight.surge_timer = 0.0
	f.fight.fish_x = 0.0


func _marker_center_x(marker: Control, track: Control) -> float:
	return marker.get_position().x + marker.get_size().x * 0.5 - track.get_size().x * 0.5


func _norm(marker: Control, track: Control) -> float:
	var half: float = track.get_size().x * 0.5 - marker.get_size().x * 0.5
	if half <= 1.0:
		return 0.0
	return _marker_center_x(marker, track) / half


func _effective_color(rect: ColorRect) -> Color:
	return rect.color * rect.modulate


func _start_fight(f: Node, hud) -> void:
	var g := _autoload("Game")
	g.load_area("stream2")
	f.set_seed(1)
	f.reset()
	f.cast_to(Vector3(0.0, -0.04, -2.7))
	f.advance_time(0.4)
	f.trigger_rise("fish_iwana_t1", true)
	f.strike()
	_force_fight(f)


func test_struggle_track_nodes_exist(t) -> void:
	var hud = load("res://game/ui/fishing_hud.tscn").instantiate()
	t.assert_true(hud != null, "fishing_hud.tscn must instantiate")
	if hud == null:
		return
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	var track := hud.get_node_or_null("FightPanel/VBox/StruggleTrack") as Control
	t.assert_true(track != null, "FightPanel/VBox/StruggleTrack Control must exist")
	if track != null:
		t.assert_true(track.get_node_or_null("TrackBg") != null, "StruggleTrack needs child TrackBg")
		t.assert_true(track.get_node_or_null("CenterTick") != null, "StruggleTrack needs child CenterTick")
		t.assert_true(track.get_node_or_null("FishMarker") != null, "StruggleTrack needs child FishMarker")
		t.assert_true(track.get_node_or_null("RodMarker") != null, "StruggleTrack needs child RodMarker")
	t.assert_true(hud.get_node_or_null("FightPanel/VBox/TensionBar") != null, "FightPanel/VBox/TensionBar must still exist")
	t.assert_true(hud.get_node_or_null("FightPanel/VBox/StaminaBar") != null, "FightPanel/VBox/StaminaBar must still exist")
	hud.queue_free()


func test_struggle_track_maps_rod_and_fish(t) -> void:
	var f := _autoload("Fishing")
	t.assert_true(f != null, "Fishing autoload missing")
	if f == null:
		return
	var hud = load("res://game/ui/fishing_hud.tscn").instantiate()
	if hud == null:
		return
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	var track := hud.get_node_or_null("FightPanel/VBox/StruggleTrack") as Control
	var rod_marker := hud.get_node_or_null("FightPanel/VBox/StruggleTrack/RodMarker") as Control
	var fish_marker := hud.get_node_or_null("FightPanel/VBox/StruggleTrack/FishMarker") as Control
	var tick := hud.get_node_or_null("FightPanel/VBox/StruggleTrack/CenterTick") as Control
	t.assert_true(track != null and rod_marker != null and fish_marker != null and tick != null,
		"StruggleTrack + CenterTick/FishMarker/RodMarker must exist")
	if track == null or rod_marker == null or fish_marker == null or tick == null:
		f.rod_angle_input = 0.0
		f.reset()
		hud.queue_free()
		return
	# Deterministic layout: run_tests calls tests synchronously, so never rely on
	# deferred VBox/container re-layout — pin sizes before asserting or refreshing.
	track.size = Vector2(300.0, 32.0)
	if rod_marker.size.x <= 0.0:
		rod_marker.size = rod_marker.get_combined_minimum_size()
	if fish_marker.size.x <= 0.0:
		fish_marker.size = fish_marker.get_combined_minimum_size()
	if tick.size.x <= 0.0:
		tick.size = tick.get_combined_minimum_size()
	hud.call("refresh")
	# CenterTick center in track-local coordinates, from track.size — no hardcoding.
	var tick_center_x: float = tick.get_position().x + tick.get_size().x * 0.5
	t.assert_true(absf(tick_center_x - track.get_size().x * 0.5) <= 2.0,
		"CenterTick must sit at track center +/- 2 px (center %.1f vs %.1f)" % [tick_center_x, track.get_size().x * 0.5])
	# Real Fishing: hook a fish, hold rod at 0.6.
	_start_fight(f, hud)
	t.assert_eq(f.get_state(), "FIGHTING", "must be FIGHTING after forced strike")
	f.rod_angle_input = 0.6
	_step_s(f, 0.05, 0.6)
	hud.call("refresh")
	var track_center_x: float = track.get_size().x * 0.5
	t.assert_true(rod_marker.get_position().x + rod_marker.get_size().x * 0.5 - track_center_x > 0.0,
		"rod 0.6 must put RodMarker right of track center")
	var rod_norm := _norm(rod_marker, track)
	t.assert_true(absf(rod_norm - 0.6) <= 0.1 or absf(_marker_center_x(rod_marker, track) - 0.6 * (track.get_size().x * 0.5 - rod_marker.get_size().x * 0.5)) <= 3.0,
		"RodMarker offset must map rod 0.6 (norm %.3f)" % rod_norm)
	t.assert_true(fish_marker.get_position().x + fish_marker.get_size().x * 0.5 - track_center_x > 0.0,
		"FishMarker must sit right of track center while the fish runs right")
	# Centered 0.8 s: fish offset must grow past 0.6 of the track.
	_step_s(f, 0.8, 0.0)
	hud.call("refresh")
	var fish_centered := _norm(fish_marker, track)
	t.assert_true(fish_centered > 0.6, "after 0.8 s centered the fish marker offset must be > 0.6 (got %.3f)" % fish_centered)
	# Opposing rod 1.2 s: fish offset shrinks, rod marker left of center.
	_step_s(f, 1.2, -1.0)
	hud.call("refresh")
	var fish_opp := _norm(fish_marker, track)
	t.assert_true(fish_opp < 0.6 * fish_centered,
		"opposing rod must shrink the fish offset (was %.3f now %.3f)" % [fish_centered, fish_opp])
	t.assert_true(fish_opp > 0.05, "fish marker offset must stay > 0.05 while opposing (got %.3f)" % fish_opp)
	t.assert_true(rod_marker.get_position().x + rod_marker.get_size().x * 0.5 - track_center_x < 0.0,
		"rod -1 must put RodMarker left of track center")
	# Same-direction rod 1.2 s: fish offset near full and greater than opposing.
	_step_s(f, 1.2, 1.0)
	hud.call("refresh")
	var fish_same := _norm(fish_marker, track)
	t.assert_true(fish_same >= 0.9, "same-direction rod must push fish offset >= 0.9 (got %.3f)" % fish_same)
	t.assert_true(fish_same > fish_opp, "same-direction fish offset must exceed opposing")
	f.rod_angle_input = 0.0
	f.reset()
	hud.queue_free()


func test_struggle_track_surge_colour(t) -> void:
	var f := _autoload("Fishing")
	if f == null:
		return
	var hud = load("res://game/ui/fishing_hud.tscn").instantiate()
	if hud == null:
		return
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	var fish_marker := hud.get_node_or_null("FightPanel/VBox/StruggleTrack/FishMarker") as ColorRect
	t.assert_true(fish_marker != null, "StruggleTrack/FishMarker ColorRect must exist")
	if fish_marker == null:
		f.rod_angle_input = 0.0
		f.reset()
		hud.queue_free()
		return
	_start_fight(f, hud)
	f.rod_angle_input = 0.0
	_step_s(f, 0.3, 0.0)
	f.fight.is_surging = true
	f.fight.surge_timer = 99.0
	hud.call("refresh")
	var surge_col := _effective_color(fish_marker)
	t.assert_true(surge_col.r > surge_col.g * 1.2 and surge_col.r > surge_col.b * 1.2,
		"surging FishMarker must be red-dominant (color*modulate = %s)" % str(surge_col))
	f.fight.is_surging = false
	hud.call("refresh")
	var calm_col := _effective_color(fish_marker)
	t.assert_true(not (calm_col.r > calm_col.g * 1.2 and calm_col.r > calm_col.b * 1.2),
		"non-surging FishMarker must not be red-dominant (%s)" % str(calm_col))
	f.rod_angle_input = 0.0
	f.reset()
	hud.queue_free()


func test_struggle_track_tension_meter_assist(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if g == null or f == null:
		return
	var hud = load("res://game/ui/fishing_hud.tscn").instantiate()
	if hud == null:
		return
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	var panel := hud.get_node_or_null("FightPanel") as Control
	if panel == null:
		f.rod_angle_input = 0.0
		f.reset()
		hud.queue_free()
		return
	_start_fight(f, hud)
	f.rod_angle_input = 0.0
	# The FightPanel bar assertions only hold for the "full" gauge; the default
	# "arc" gauge replaces the bars with the TensionArc (test_fight_cues).
	var prev_gauge: Variant = g.tuning.get("fight_gauge", "arc")
	g.tuning["fight_gauge"] = "full"
	g.assists["show_tension_meter"] = false
	hud.call("refresh")
	t.assert_true(not bool(panel.visible), "show_tension_meter assist off must hide FightPanel in FIGHTING")
	g.assists["show_tension_meter"] = true
	hud.call("refresh")
	t.assert_true(bool(panel.visible), "show_tension_meter assist on must show FightPanel in FIGHTING")
	# Mirror case: with the default "arc" gauge, FightPanel hides and TensionArc shows.
	g.tuning["fight_gauge"] = "arc"
	hud.call("refresh")
	var arc: Control = hud.get_node_or_null("TensionArc") as Control
	t.assert_true(arc != null, "fishing_hud must contain a TensionArc control")
	t.assert_true(not bool(panel.visible), "default arc gauge must hide FightPanel in FIGHTING")
	t.assert_true(arc != null and bool(arc.visible), "default arc gauge must show TensionArc in FIGHTING")
	g.tuning["fight_gauge"] = prev_gauge
	g.assists["show_tension_meter"] = true
	f.rod_angle_input = 0.0
	f.reset()
	hud.queue_free()
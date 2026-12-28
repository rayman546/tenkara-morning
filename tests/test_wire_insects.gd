extends RefCounted

# Wire-insects (skeleton): in FISHABLE areas (area data "lanes"), when nothing
# else offers an E action and the angler is near water and not fishing, E
# swings the bug net or flips a rock (the action that fires sets the next
# preference to the other) and the HUD says what was found. Findings land in
# FeatureStore.section("insects")["insects"] (the helpers bump state["insects"];
# the live section is passed directly as the state), which Game.save() serializes.
# Drives the REAL stream2.tscn / town.tscn + the real _unhandled_input("interact")
# path so the tests fail cleanly while the feature is missing.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _make_area(t, area_file: String = "stream2") -> Node:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return null
	g.load_area(area_file)
	f.reset()
	var scene := load("res://game/scenes/%s.tscn" % area_file) as PackedScene
	t.assert_true(scene != null, area_file + ".tscn must load")
	if scene == null:
		return null
	var area: Node = scene.instantiate()
	t.assert_true(area != null, area_file + ".tscn must instantiate")
	if area == null:
		return null
	(Engine.get_main_loop() as SceneTree).root.add_child(area)
	t.assert_true(area is Node3D, area_file + " root must be a Node3D")
	return area


func _cleanup(area: Node, f: Node) -> void:
	if area != null:
		area.queue_free()
	if f != null:
		f.natural_bites_enabled = true
		f.reset()


func _set_clock(t, hour: float, season: String) -> void:
	var clk := _autoload("Clock")
	t.assert_true(clk != null, "Clock autoload missing")
	if clk != null:
		clk.set("hour", hour)
		clk.set("season_id", season)


func _place_angler(t, area: Node, pos: Vector3) -> void:
	var angler: Node = area.get("_angler")
	t.assert_true(angler != null, "area must spawn an angler")
	if angler != null:
		angler.global_position = pos


## stream2 in spring morning: water box "upper" covers x -18..-5, z -4.6..3.2,
## far from the old ranger (0.4, 6.0) and every signpost, so E falls through
## to the wire-insect fallback and nothing else eats the press.
const _WATER_SPOT := Vector3(-10.0, 0.55, 0.0)
## In-bounds dry spot: north of every stream2 water box (the lowest water ends
## at z 5.6, +1.5 m margin = 7.1) yet inside the area bounds (z <= 13.5), and
## out of E reach of the old ranger and every signpost — so the press really
## exercises the water-proximity check, not the map edge.
const _DRY_SPOT := Vector3(0.0, 0.25, 10.0)
## Town's pond (x -51..-20, z 2..23.5): town has no lanes, so it is not
## fishable and the scout must stay silent there.
const _TOWN_POND_SPOT := Vector3(-40.0, 0.0, 12.0)


func _press_e(area: Node) -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_E
	ev.physical_keycode = KEY_E
	ev.pressed = true
	area.call("_unhandled_input", ev)


## Total insect count stored in the FeatureStore section: the helpers bump
## state["insects"][id] and the wiring passes the live section directly as the
## state, so the counts live under section("insects")["insects"].
func _insect_total() -> int:
	var sec: Dictionary = FeatureStore.section("insects")
	var inv: Variant = sec.get("insects", {})
	var total := 0
	if inv is Dictionary:
		for iid in inv as Dictionary:
			total += int((inv as Dictionary)[iid])
	return total


func _subtitle_text(area: Node) -> String:
	var ask: Node = area.get("_ask_panel")
	if ask == null:
		return ""
	var lbl := ask.get_node_or_null("Subtitles/Margin/SubtitleLabel") as Label
	return str(lbl.text) if lbl != null else ""


func test_e_near_water_records_finding(t) -> void:
	var f := _autoload("Fishing")
	var area := _make_area(t)
	if area == null or f == null:
		_cleanup(area, f)
		return
	_set_clock(t, 8.0, "spring")
	_place_angler(t, area, _WATER_SPOT)
	var before := _insect_total()
	_press_e(area)
	t.assert_true(_insect_total() > before, "E at the water must record a finding (%d -> %d)" % [before, _insect_total()])
	var inv: Variant = FeatureStore.section("insects").get("insects", null)
	t.assert_true(inv is Dictionary and not (inv as Dictionary).is_empty(), "findings live in FeatureStore.section('insects')['insects']")
	t.assert_true(_subtitle_text(area).contains("found"), "HUD says what was found, got '%s'" % _subtitle_text(area))
	t.assert_true(FeatureStore.to_dict().has("insects"), "the section rides Game.save()'s features blob")
	_cleanup(area, f)


func test_alternates_net_and_rock(t) -> void:
	var f := _autoload("Fishing")
	var area := _make_area(t)
	if area == null or f == null:
		_cleanup(area, f)
		return
	_set_clock(t, 8.0, "spring")
	_place_angler(t, area, _WATER_SPOT)
	t.assert_true(area.get("_insect_scout_next_net") != null, "scout alternation state must exist")
	var first: Variant = area.get("_insect_scout_next_net")
	var before := _insect_total()
	_press_e(area)
	t.assert_true(_insect_total() > before, "first press finds something")
	t.assert_eq(area.get("_insect_scout_next_net"), not bool(first), "a find flips net/rock for the next press")
	var mid := _insect_total()
	_press_e(area)
	t.assert_true(_insect_total() > mid, "second press finds something too")
	t.assert_eq(area.get("_insect_scout_next_net"), bool(first), "alternation flips back")
	_cleanup(area, f)


func test_fishing_state_blocks_scout(t) -> void:
	var f := _autoload("Fishing")
	var area := _make_area(t)
	if area == null or f == null:
		_cleanup(area, f)
		return
	_set_clock(t, 8.0, "spring")
	_place_angler(t, area, _WATER_SPOT)
	f.natural_bites_enabled = false
	f.cast_to(Vector3(-4.0, 0.0, -2.0))
	f.advance_time(0.4)
	t.assert_eq(f.get_state(), "DRIFTING", "line out for the not-fishing gate")
	var before := _insect_total()
	_press_e(area)
	t.assert_eq(_insect_total(), before, "E while fishing changes nothing")
	_cleanup(area, f)


func test_far_from_water_blocks_scout(t) -> void:
	var f := _autoload("Fishing")
	var area := _make_area(t)
	if area == null or f == null:
		_cleanup(area, f)
		return
	_set_clock(t, 8.0, "spring")
	_place_angler(t, area, _DRY_SPOT)
	var before := _insect_total()
	_press_e(area)
	t.assert_eq(_insect_total(), before, "E away from water changes nothing")
	_cleanup(area, f)


func test_town_pond_not_fishable(t) -> void:
	var f := _autoload("Fishing")
	var area := _make_area(t, "town")
	if area == null or f == null:
		_cleanup(area, f)
		return
	_set_clock(t, 8.0, "spring")
	_place_angler(t, area, _TOWN_POND_SPOT)
	var before := _insect_total()
	_press_e(area)
	t.assert_eq(_insect_total(), before, "town's pond is not fishable: E records nothing")
	t.assert_true(not _subtitle_text(area).contains("found"), "no find message at the town pond")
	_cleanup(area, f)
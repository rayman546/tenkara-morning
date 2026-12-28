extends RefCounted

# Wire-insects (skeleton): in FISHABLE areas (area data "lanes"), when nothing
# else offers an E action and the angler is near water and not fishing, E
# swings the bug net or flips a rock (the action that fires sets the next
# preference to the other) and the HUD says what was found. Findings land in
# FeatureStore.section("insects")["insects"]: the helpers bump state["insects"]
# and the live section is passed directly as the state (no wrapper; Game.save
# rides the section as-is), checked here through the REAL save path
# (serialize_state -> JSON -> apply_state).
# Drives the REAL stream2.tscn / town.tscn / pond.tscn + the real
# _unhandled_input("interact") path so the tests fail cleanly while the
# feature is missing. FeatureStore is cleared per test and restored on cleanup
# so insect counts never leak across tests.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const FlyTying := preload("res://game/scripts/features/fly_tying.gd")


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


## Snapshot + wipe the FeatureStore so insect counts from earlier tests (or
## files) cannot leak in; the matching restore happens in _cleanup().
func _reset_store() -> Dictionary:
	var backup := FeatureStore.to_dict()
	FeatureStore.clear()
	return backup


func _cleanup(area: Node, f: Node, store_backup: Dictionary) -> void:
	if area != null:
		area.queue_free()
	if f != null:
		f.natural_bites_enabled = true
		f.reset()
	FeatureStore.from_dict(store_backup)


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
## pond.tscn has ONE "water" footprint box (no "waters" array): pos
## [0.2, -0.12, -3.5], size [12, 0.14, 6] -> x -5.8..6.2, z -6.5..-0.5. The
## water spot sits inside that box; the dry spot is 3.5 m north of its edge
## (beyond the 1.5 m scout margin) and far from pond's only signpost (-6.8, 3.8).
const _POND_WATER_SPOT := Vector3(0.2, 0.0, -3.5)
const _POND_DRY_SPOT := Vector3(0.0, 0.0, 3.0)


func _press_e(area: Node) -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_E
	ev.physical_keycode = KEY_E
	ev.pressed = true
	area.call("_unhandled_input", ev)


## Count of one insect under the live section's state["insects"] map (the
## layout the helpers write when the section itself is their state).
func _count_of(insect_id: String) -> int:
	var inv: Variant = FeatureStore.section("insects").get("insects", {})
	if inv is Dictionary:
		return int((inv as Dictionary).get(insect_id, 0))
	return 0


## Int-coerced copy of a count map: JSON turns ints into floats on the way
## through a save file, exactly like the real load path (helpers read with int()).
func _int_counts(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d.keys():
		out[str(k)] = int(d[k])
	return out


## Total insect count stored in the FeatureStore section.
func _insect_total() -> int:
	var inv: Variant = FeatureStore.section("insects").get("insects", {})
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
		_cleanup(area, f, FeatureStore.to_dict())
		return
	var store_backup := _reset_store()
	_set_clock(t, 8.0, "spring")
	_place_angler(t, area, _WATER_SPOT)
	var before := _insect_total()
	_press_e(area)
	t.assert_true(_insect_total() > before, "E at the water must record a finding (%d -> %d)" % [before, _insect_total()])
	var inv: Variant = FeatureStore.section("insects").get("insects", null)
	t.assert_true(inv is Dictionary and not (inv as Dictionary).is_empty(), "findings live in FeatureStore.section('insects')['insects']")
	t.assert_true(_subtitle_text(area).contains("found"), "HUD says what was found, got '%s'" % _subtitle_text(area))
	_cleanup(area, f, store_backup)


func test_alternates_net_and_rock(t) -> void:
	var f := _autoload("Fishing")
	var area := _make_area(t)
	if area == null or f == null:
		_cleanup(area, f, FeatureStore.to_dict())
		return
	var store_backup := _reset_store()
	# autumn 08:00 in stream2 makes the two helpers' outputs DISJOINT, so the
	# found insect proves which action fired: net-drift candidates are bwo only
	# (stonefly is flip_rock), while rock flips can only yield stonefly/caddis/
	# mayfly (bwo is spring-only in the crawler table).
	_set_clock(t, 8.0, "autumn")
	_place_angler(t, area, _WATER_SPOT)
	t.assert_true(area.get("_insect_scout_next_net") != null, "scout alternation state must exist")
	_press_e(area)
	t.assert_eq(_count_of("bwo"), 1, "press 1: the bug net fired (bwo is the only net-drift insect now)")
	t.assert_true(_subtitle_text(area).contains("bwo"), "HUD names the netted insect, got '%s'" % _subtitle_text(area))
	t.assert_eq(bool(area.get("_insect_scout_next_net")), false, "a net find prefers rock next")
	_press_e(area)
	t.assert_eq(_count_of("bwo"), 1, "press 2: bwo untouched — the net cannot have fired")
	t.assert_true(_insect_total() > 1, "press 2 found a crawler under the rock")
	t.assert_eq(bool(area.get("_insect_scout_next_net")), true, "a rock find prefers net next")
	_press_e(area)
	t.assert_eq(_count_of("bwo"), 2, "press 3: the bug net fired again — the actions really alternate")
	_cleanup(area, f, store_backup)


func test_fishing_state_blocks_scout(t) -> void:
	var f := _autoload("Fishing")
	var area := _make_area(t)
	if area == null or f == null:
		_cleanup(area, f, FeatureStore.to_dict())
		return
	var store_backup := _reset_store()
	_set_clock(t, 8.0, "spring")
	_place_angler(t, area, _WATER_SPOT)
	f.natural_bites_enabled = false
	f.cast_to(Vector3(-4.0, 0.0, -2.0))
	f.advance_time(0.4)
	t.assert_eq(f.get_state(), "DRIFTING", "line out for the not-fishing gate")
	var before := _insect_total()
	_press_e(area)
	t.assert_eq(_insect_total(), before, "E while fishing changes nothing")
	_cleanup(area, f, store_backup)


func test_far_from_water_blocks_scout(t) -> void:
	var f := _autoload("Fishing")
	var area := _make_area(t)
	if area == null or f == null:
		_cleanup(area, f, FeatureStore.to_dict())
		return
	var store_backup := _reset_store()
	_set_clock(t, 8.0, "spring")
	_place_angler(t, area, _DRY_SPOT)
	var before := _insect_total()
	_press_e(area)
	t.assert_eq(_insect_total(), before, "E away from water changes nothing")
	_cleanup(area, f, store_backup)


func test_town_pond_not_fishable(t) -> void:
	var f := _autoload("Fishing")
	var area := _make_area(t, "town")
	if area == null or f == null:
		_cleanup(area, f, FeatureStore.to_dict())
		return
	var store_backup := _reset_store()
	_set_clock(t, 8.0, "spring")
	_place_angler(t, area, _TOWN_POND_SPOT)
	var before := _insect_total()
	_press_e(area)
	t.assert_eq(_insect_total(), before, "town's pond is not fishable: E records nothing")
	t.assert_true(not _subtitle_text(area).contains("found"), "no find message at the town pond")
	_cleanup(area, f, store_backup)


func test_save_roundtrip_restores_insects(t) -> void:
	# The REAL save path, not just the blob shape: catch something, push it
	# through Game.serialize_state() -> JSON text -> Game.apply_state() and
	# assert the insects section comes back with the same counts.
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	var area := _make_area(t)
	if g == null or area == null or f == null:
		_cleanup(area, f, FeatureStore.to_dict())
		return
	var store_backup := _reset_store()
	_set_clock(t, 8.0, "spring")
	_place_angler(t, area, _WATER_SPOT)
	_press_e(area)
	var inv: Dictionary = FeatureStore.section("insects").get("insects", {})
	t.assert_true(not inv.is_empty(), "a finding was recorded before saving")
	var parsed: Variant = JSON.parse_string(JSON.stringify(g.serialize_state()))
	t.assert_true(parsed is Dictionary, "serialize_state -> JSON -> parse round-trips")
	g.apply_state(parsed as Dictionary)
	var restored: Dictionary = FeatureStore.section("insects")
	t.assert_eq(_int_counts(restored.get("insects", {})), _int_counts(inv), "the insects section restores through the real save path")
	_cleanup(area, f, store_backup)


func test_tie_fly_from_wire_caught_insects(t) -> void:
	# Same state contract for fly_tying: the live section is its state too, so
	# flies tie from insects caught via the E scout. autumn 08:00 stream2:
	# every net press catches bwo (the only net-drift insect), so three presses
	# bank two bwo — exactly the cost of fly_bwo_t1 ({bwo: 2}).
	var f := _autoload("Fishing")
	var area := _make_area(t)
	if area == null or f == null:
		_cleanup(area, f, FeatureStore.to_dict())
		return
	var store_backup := _reset_store()
	_set_clock(t, 8.0, "autumn")
	_place_angler(t, area, _WATER_SPOT)
	_press_e(area)
	_press_e(area)
	_press_e(area)
	t.assert_eq(_count_of("bwo"), 2, "three scouts bank two bwo (net presses 1 and 3)")
	var res: Dictionary = FlyTying.tie(FeatureStore.section("insects"), "fly_bwo_t1")
	t.assert_true(bool(res.get("ok", false)), "fly_tying ties from insects caught via the E scout")
	t.assert_eq(_count_of("bwo"), 0, "the tie consumed the caught bwo")
	var flies: Variant = FeatureStore.section("insects").get("flies", {})
	t.assert_true(flies is Dictionary and int((flies as Dictionary).get("fly_bwo_t1", 0)) == 1, "the tied fly counts in the same section")
	_cleanup(area, f, store_backup)


func test_single_water_box_area_scouts(t) -> void:
	# pond.tscn carries ONE "water" footprint box (no "waters" array) plus
	# pond_lobes: _near_water() must see it, so any fishable area with water
	# bounds works — not just multi-water maps.
	var f := _autoload("Fishing")
	var area := _make_area(t, "pond")
	if area == null or f == null:
		_cleanup(area, f, FeatureStore.to_dict())
		return
	var store_backup := _reset_store()
	_set_clock(t, 8.0, "spring")
	_place_angler(t, area, _POND_WATER_SPOT)
	t.assert_true(bool(area.call("_near_water")), "a single 'water' footprint box counts as water")
	_place_angler(t, area, _POND_DRY_SPOT)
	t.assert_true(not bool(area.call("_near_water")), "dry ground beyond the scout margin does not")
	_place_angler(t, area, _POND_WATER_SPOT)
	var before := _insect_total()
	_press_e(area)
	t.assert_true(_insect_total() > before, "E at the pond records a finding (%d -> %d)" % [before, _insect_total()])
	t.assert_true(_subtitle_text(area).contains("found"), "HUD says what was found at the pond, got '%s'" % _subtitle_text(area))
	_cleanup(area, f, store_backup)
extends RefCounted
# Home-stations tests (job "home-stations"): the area data "stations" records
# ({id, label, pos, panel}), the hide rule (a station whose panel file does not
# exist is hidden — dropped at build, never nearest, never opened), the E-open
# path riding the business-panel contract (open(id)/close()/is_open(), counted
# as a modal, closed by the pause key first), and the pet-follower hook guard
# (file-existence check in _spawn_angler). New APIs are reached dynamically so
# a missing method FAILS instead of raising a script error. No await anywhere.

const AREA_SCRIPT := "res://game/scripts/area_base.gd"
const HOUSE_JSON := "res://data/areas/player_house.json"
const SHOP_SCENE := "res://game/ui/shop_panel.tscn"
const MISSING_PANEL := "res://game/ui/no_such_station_panel_fixture.tscn"
const STATION_IDS := ["kitchen", "tying_bench", "tackle_box", "wardrobe"]
## The brief's exact station -> panel-file mapping (a wrong path must fail).
const PANEL_FOR_ID := {
	"kitchen": "res://game/ui/kitchen_panel.tscn",
	"tying_bench": "res://game/ui/tying_panel.tscn",
	"tackle_box": "res://game/ui/loadout_panel.tscn",
	"wardrobe": "res://game/ui/wardrobe_panel.tscn",
}
## The station interact radius both the E path and the hint path use.
const STATION_REACH_M := 2.0


## Captures the HUD context hint so the real _update_context_hint path can be
## asserted without a HUD scene.
class HintSpy extends CanvasLayer:
	var last := "<none>"
	func set_context_hint(text: String) -> void:
		last = text


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _area_script(t) -> GDScript:
	var s := load(AREA_SCRIPT) as GDScript
	if s == null:
		t.assert_true(false, "%s must load" % AREA_SCRIPT)
	return s


## A bare AreaBase on a Node3D (its _ready load fails cleanly for the fixture
## area id — engine errors are notes, never failures, see run_tests.gd).
func _make_area(t, s: GDScript, area_id: String = "no_such_station_fixture_area") -> Node3D:
	var area := ClassDB.instantiate("Node3D") as Node3D
	if area == null:
		t.assert_true(false, "Node3D must instantiate")
		return null
	area.set_script(s)
	area.set("area_id", area_id)
	_root().add_child(area)
	return area


func _json(t, path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		t.assert_true(false, "%s must exist" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		t.assert_true(false, "%s must parse to a JSON object" % path)
		return {}
	return parsed as Dictionary


## GDScript resources don't answer has_method() for their own methods;
## the method list is the reliable probe (same pattern as test_sun_path.gd).
func _has_script_method(s: GDScript, mname: String) -> bool:
	for m in s.get_script_method_list():
		if str((m as Dictionary).get("name", "")) == mname:
			return true
	return false


## 1) player_house.json carries the four home stations with the record shape:
## id + label + 3-element pos + panel under res://game/ui/*.tscn, and every
## spot stands inside the house bounds on a deck at exactly its top height
## (reachable ground, never inside the irori pit or a wall collider).
func test_player_house_station_records(t) -> void:
	var area := _json(t, HOUSE_JSON)
	if area.is_empty():
		return
	var raw: Variant = area.get("stations", null)
	if not (raw is Array):
		t.assert_true(false, "player_house.json must carry a 'stations' array")
		return
	var stations: Array = raw as Array
	t.assert_eq(stations.size(), STATION_IDS.size(), "player_house must list the four home stations")
	var bounds: Dictionary = area.get("bounds", {})
	var decks: Array = area.get("decks", [])
	for raw_st in stations:
		if not (raw_st is Dictionary):
			t.assert_true(false, "every station must be an object")
			return
		var st := raw_st as Dictionary
		var st_id := str(st.get("id", ""))
		if not STATION_IDS.has(st_id):
			t.assert_true(false, "unexpected station id '%s'" % st_id)
			continue
		t.assert_true(str(st.get("label", "")) != "", "station '%s' needs a label" % st_id)
		var pos: Variant = st.get("pos", null)
		if not (pos is Array) or (pos as Array).size() != 3:
			t.assert_true(false, "station '%s' needs a 3-element pos" % st_id)
			continue
		var p := pos as Array
		var px := float(p[0])
		var py := float(p[1])
		var pz := float(p[2])
		t.assert_true(px >= float(bounds.get("min_x", 0.0)) and px <= float(bounds.get("max_x", 0.0))
				and pz >= float(bounds.get("min_z", 0.0)) and pz <= float(bounds.get("max_z", 0.0)),
				"station '%s' pos must sit inside the house bounds" % st_id)
		var on_deck := false
		for raw_deck in decks:
			if not (raw_deck is Dictionary):
				continue
			var deck := raw_deck as Dictionary
			if px >= float(deck.get("min_x", 0.0)) and px <= float(deck.get("max_x", 0.0)) \
					and pz >= float(deck.get("min_z", 0.0)) and pz <= float(deck.get("max_z", 0.0)) \
					and is_equal_approx(py, float(deck.get("top_y", 0.0))):
				on_deck = true
				break
		t.assert_true(on_deck, "station '%s' pos must stand on a deck at its top height" % st_id)
		var panel := str(st.get("panel", ""))
		var want_panel := str(PANEL_FOR_ID.get(st_id, ""))
		t.assert_eq(panel, want_panel,
				"station '%s' must point at %s (the brief's mapping), got '%s'" % [st_id, want_panel, panel])


## 2) The hide rule and the record validation, straight through the real build
## path: a station whose panel file does not exist is dropped; entries without
## id / pos / panel are dropped; a station with an existing panel survives with
## its label and world pos.
func test_station_without_panel_is_hidden(t) -> void:
	var s := _area_script(t)
	if s == null:
		return
	if not _has_script_method(s, "_build_stations"):
		t.assert_true(false, "area_base.gd must expose _build_stations(data)")
		return
	var area := _make_area(t, s)
	if area == null:
		return
	var data := {"stations": [
		{"id": "hidden_one", "label": "Hidden", "pos": [1.0, 0.0, 1.0], "panel": MISSING_PANEL},
		{"id": "shown_one", "label": "Shown", "pos": [2.0, 0.5, 3.0], "panel": SHOP_SCENE},
		{"id": "no_pos", "label": "No pos", "panel": SHOP_SCENE},
		{"id": "no_panel", "label": "No panel", "pos": [1.0, 0.0, 1.0]},
		{"label": "No id", "pos": [1.0, 0.0, 1.0], "panel": SHOP_SCENE},
	]}
	t.assert_true(ResourceLoader.exists(SHOP_SCENE), "%s must exist for the fixture" % SHOP_SCENE)
	t.assert_true(not ResourceLoader.exists(MISSING_PANEL), "the fixture panel must not exist")
	area.call("_build_stations", data)
	var stations: Array = area.get("_stations")
	t.assert_eq(stations.size(), 1, "only the station with an existing panel file survives")
	if stations.size() != 1:
		area.free()
		return
	var st: Dictionary = stations[0]
	t.assert_eq(str(st.get("id", "")), "shown_one", "the surviving station keeps its id")
	t.assert_eq(str(st.get("label", "")), "Shown", "the surviving station keeps its label")
	t.assert_eq(st.get("world_pos"), Vector3(2.0, 0.5, 3.0), "the surviving station keeps its world pos")
	area.free()


## 3) The real player_house data: _stations equals the stations whose panel
## file exists (today all four panel files are still missing, so none show;
## the check stays true whenever a panel job adds a file).
func test_player_house_stations_hidden_until_panels_exist(t) -> void:
	var s := _area_script(t)
	if s == null:
		return
	var area_data := _json(t, HOUSE_JSON)
	if area_data.is_empty():
		return
	var area := _make_area(t, s, "player_house")
	if area == null:
		return
	area.call("_build_stations", area_data)
	var stations: Array = area.get("_stations")
	var expected := 0
	for raw in area_data.get("stations", []):
		if raw is Dictionary and ResourceLoader.exists(str((raw as Dictionary).get("panel", ""))):
			expected += 1
	t.assert_eq(stations.size(), expected,
			"a station shows only when its panel file exists (expected %d)" % expected)
	for st in stations:
		t.assert_true(STATION_IDS.has(str(st.get("id", ""))),
				"a visible player_house station must be one of the four home stations")
	area.free()


## 4) The open path the game really uses: _nearest_station picks the closest
## visible station, and _open_station rides the business-panel contract — the
## panel instance is cached per id, opened with open(id), counts as a modal
## (_any_modal_open) and the pause close path closes it.
func test_station_open_path_is_modal(t) -> void:
	var s := _area_script(t)
	if s == null:
		return
	if not _has_script_method(s, "_nearest_station") or not _has_script_method(s, "_open_station"):
		t.assert_true(false, "area_base.gd must expose _nearest_station/_open_station")
		return
	var area := _make_area(t, s)
	if area == null:
		return
	area.call("_build_stations", {"stations": [
		{"id": "st_a", "label": "A", "pos": [0.0, 0.0, 0.0], "panel": SHOP_SCENE},
		{"id": "st_b", "label": "B", "pos": [5.0, 0.0, 0.0], "panel": SHOP_SCENE},
		{"id": "st_hidden", "label": "H", "pos": [0.1, 0.0, 0.0], "panel": MISSING_PANEL},
	]})
	# A real (tree-parented) angler stands in: _angler is typed Angler, so a bare
	# Node3D would be refused by the property setter, and global_position on an
	# unparented node is identity in this engine build.
	var angler_scene := load("res://game/scenes/angler.tscn") as PackedScene
	if angler_scene == null:
		t.assert_true(false, "angler.tscn must load for the fixture")
		area.free()
		return
	var angler := angler_scene.instantiate()
	if angler == null:
		t.assert_true(false, "angler.tscn must instantiate")
		area.free()
		return
	area.add_child(angler)
	angler.global_position = Vector3(0.2, 0.0, 0.0)
	area.set("_angler", angler)
	t.assert_eq(str((area.call("_nearest_station", 2.0) as Dictionary).get("id", "")), "st_a",
			"the nearest visible station wins (the hidden one at 0.1 m is never returned)")
	angler.global_position = Vector3(4.8, 0.0, 0.0)
	t.assert_eq(str((area.call("_nearest_station", 2.0) as Dictionary).get("id", "")), "st_b",
			"moving near the other station switches the nearest pick")
	angler.global_position = Vector3(100.0, 0.0, 0.0)
	t.assert_true((area.call("_nearest_station", 2.0) as Dictionary).is_empty(),
			"no station in range returns {}")
	area.call("_open_station", {"id": "st_a", "panel": SHOP_SCENE})
	var inst := area.get_node_or_null("BusinessPanel_st_a")
	t.assert_true(inst != null, "opening a station instances its panel scene")
	if inst == null:
		area.free()
		return
	t.assert_true(bool(inst.call("is_open")), "the instanced panel is open after open(id)")
	t.assert_true(bool(area.call("_any_modal_open")), "an open station panel counts as a modal")
	t.assert_true(bool(area.call("_close_biz_panels")), "_close_biz_panels reports closing one")
	t.assert_true(not bool(inst.call("is_open")), "the pause close path closes the station panel")
	t.assert_true(not bool(area.call("_any_modal_open")), "closed panel is no longer a modal")
	# The instance is reused, not re-created.
	area.call("_open_station", {"id": "st_a", "panel": SHOP_SCENE})
	t.assert_eq(area.get_node("BusinessPanel_st_a"), inst, "panel instance is cached per station")
	angler.free()
	area.free()


## 5) The pet-follower hook is guarded: _spawn_angler only calls the feature
## script when res://game/scripts/features/pet_follower.gd exists (the file is
## not owned by this job, so the guard is proven by source inspection).
func test_pet_follower_hook_is_guarded(t) -> void:
	if not FileAccess.file_exists(AREA_SCRIPT):
		t.assert_true(false, "%s must exist" % AREA_SCRIPT)
		return
	var src := FileAccess.get_file_as_string(AREA_SCRIPT)
	t.assert_true(src.contains("_PET_FOLLOWER_SCRIPT"),
			"area_base.gd must reference the pet-follower script path")
	t.assert_true(src.contains("FileAccess.file_exists(_PET_FOLLOWER_SCRIPT)"),
			"the pet-follower spawn call must be guarded by a file-existence check")
	t.assert_true(src.contains("pf_script.call(\"spawn\", self, _angler)"),
			"the hook must call the static spawn(area_node, angler_node) after the angler spawns")

## The futon/radio interact props of the real player_house: center + radius.
func _interact_prop(t, house: Dictionary, want_id: String) -> Dictionary:
	for raw in house.get("props", []):
		if not (raw is Dictionary):
			continue
		var p := raw as Dictionary
		var it: Variant = p.get("interact", null)
		if not (it is Dictionary):
			continue
		var d := it as Dictionary
		if str(d.get("id", "futon")) != want_id:
			continue
		var pos: Variant = p.get("pos", null)
		if typeof(pos) != TYPE_ARRAY or (pos as Array).size() != 3:
			continue
		var a := pos as Array
		return {"pos": Vector3(float(a[0]), float(a[1]), float(a[2])),
				"radius": float(d.get("radius_m", 1.8))}
	t.assert_true(false, "player_house must carry a '%s' interact prop" % want_id)
	return {}


func _restore_stream2(t) -> void:
	var r := _root()
	var g := r.get_node_or_null("Game")
	if g != null:
		g.call("load_area", "stream2")


## 6) Clearance: every station spot stands outside BOTH the futon's and the
## radio's interact radius (neither path shadows the other), and the futon and
## radio centers stand outside every station's 2.0 m reach.
func test_station_spots_clear_futon_and_radio(t) -> void:
	var house := _json(t, HOUSE_JSON)
	if house.is_empty():
		return
	var futon := _interact_prop(t, house, "futon")
	var radio := _interact_prop(t, house, "radio")
	if futon.is_empty() or radio.is_empty():
		return
	for raw in house.get("stations", []):
		if not (raw is Dictionary):
			continue
		var st := raw as Dictionary
		var pos: Variant = st.get("pos", null)
		if not (pos is Array) or (pos as Array).size() != 3:
			continue
		var p := pos as Array
		var sp := Vector2(float(p[0]), float(p[2]))
		var d_futon := sp.distance_to(Vector2(futon["pos"].x, futon["pos"].z))
		var d_radio := sp.distance_to(Vector2(radio["pos"].x, radio["pos"].z))
		t.assert_true(d_futon > float(futon["radius"]),
				"station '%s' must stand outside the futon radius (%.2f > %.2f)"
				% [st.get("id", "?"), d_futon, float(futon["radius"])])
		t.assert_true(d_radio > float(radio["radius"]),
				"station '%s' must stand outside the radio radius (%.2f > %.2f)"
				% [st.get("id", "?"), d_radio, float(radio["radius"])])
	# The futon/radio spots themselves must not be shadowed by a station.
	for center in [futon, radio]:
		var cpos: Vector3 = center["pos"]
		for raw in house.get("stations", []):
			if not (raw is Dictionary):
				continue
			var pos: Variant = (raw as Dictionary).get("pos", null)
			if not (pos is Array) or (pos as Array).size() != 3:
				continue
			var p := pos as Array
			var d := Vector2(float(p[0]), float(p[2])).distance_to(Vector2(cpos.x, cpos.z))
			t.assert_true(d > STATION_REACH_M,
					"the futon/radio spot must stay outside every station's %.1f m reach (%.2f)"
					% [STATION_REACH_M, d])


## 7) E and the hint agree at every station's REAL position: with visible
## fixture panels standing in for the (still missing) panel files, the real
## hint path names the station and the real E path opens exactly that
## station's panel; the futon and radio spots keep their own hints and expose
## no station. Both paths run the same station-first priority.
func test_e_and_hint_agree_at_every_real_spot(t) -> void:
	var s := _area_script(t)
	if s == null:
		return
	var house := _json(t, HOUSE_JSON)
	if house.is_empty():
		return
	var area := _make_area(t, s, "player_house")
	if area == null:
		return
	area.call("_find_interact_prop", house)
	# Visible fixture stations at the real spots (same ids/labels/positions,
	# a panel file that exists so they are not hidden).
	var fixtures: Array = []
	for raw in house.get("stations", []):
		if raw is Dictionary:
			var st := raw as Dictionary
			fixtures.append({"id": st.get("id", ""), "label": st.get("label", ""),
					"pos": st.get("pos", null), "panel": SHOP_SCENE})
	area.call("_build_stations", {"stations": fixtures})
	var angler_scene := load("res://game/scenes/angler.tscn") as PackedScene
	if angler_scene == null:
		t.assert_true(false, "angler.tscn must load for the fixture")
		area.free()
		_restore_stream2(t)
		return
	var angler := angler_scene.instantiate()
	if angler == null:
		t.assert_true(false, "angler.tscn must instantiate")
		area.free()
		_restore_stream2(t)
		return
	area.add_child(angler)
	area.set("_angler", angler)
	var spy := HintSpy.new()
	area.set("_hud", spy)
	# The hint chain reads the Fishing state first; pin it to IDLE so another
	# job's test cannot leave a fight state leaking into this one.
	var f_node: Node = _root().get_node_or_null("Fishing")
	if f_node != null:
		f_node.set("state", "IDLE")
	for raw in house.get("stations", []):
		if not (raw is Dictionary):
			continue
		var st := raw as Dictionary
		var st_id := str(st.get("id", ""))
		var label := str(st.get("label", ""))
		var pos: Variant = st.get("pos", null)
		if typeof(pos) != TYPE_ARRAY or (pos as Array).size() != 3:
			t.assert_true(false, "station '%s' needs a 3-element pos" % st_id)
			continue
		var p := pos as Array
		angler.global_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		# The real hint path must name this station ...
		area.call("_update_context_hint", 0.016)
		t.assert_eq(spy.last, "E " + label,
				"the hint at the '%s' spot must name the station" % st_id)
		# ... and the real E path must open exactly that station's panel.
		var ev := InputEventAction.new()
		ev.action = "interact"
		ev.pressed = true
		area.call("_unhandled_input", ev)
		var inst := area.get_node_or_null("BusinessPanel_" + st_id)
		t.assert_true(inst != null, "E at the '%s' spot opens its station panel" % st_id)
		if inst != null:
			t.assert_true(bool(inst.call("is_open")), "the '%s' panel is open after E" % st_id)
		area.call("_close_biz_panels")
	# The futon and radio spots keep their own hints; no station shadows them.
	var futon := _interact_prop(t, house, "futon")
	var radio := _interact_prop(t, house, "radio")
	if not futon.is_empty():
		angler.global_position = futon["pos"]
		t.assert_true((area.call("_nearest_station", STATION_REACH_M) as Dictionary).is_empty(),
				"no station reaches the futon spot")
		area.call("_update_context_hint", 0.016)
		var fi: Dictionary = area.get("_futon_interact")
		var expect_futon := str(fi.get("label", "Sleep until morning")) \
				if bool(area.call("_futon_sleep_window")) \
				else str(fi.get("not_tired_text", "Not tired yet"))
		t.assert_eq(spy.last, "E " + expect_futon, "the futon spot keeps its futon hint")
	if not radio.is_empty():
		angler.global_position = radio["pos"]
		t.assert_true((area.call("_nearest_station", STATION_REACH_M) as Dictionary).is_empty(),
				"no station reaches the radio spot")
		area.call("_update_context_hint", 0.016)
		var ri: Dictionary = area.get("_radio_interact")
		t.assert_eq(spy.last, "E " + str(ri.get("label", "Listen to weather report")),
				"the radio spot keeps its radio hint")
	angler.free()
	area.free()
	_restore_stream2(t)

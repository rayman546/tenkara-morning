extends RefCounted
# Living-world core regression tests (2 AM day skip + save that drops species).
# No `await`: every API is reached through has_method/dynamic getters so missing
# behaviour is a FAIL line, never a SCRIPT ERROR. Clock / Game / Ecology state
# and the user:// save slots are backed up before writing and restored after.

const AREAS_DIR := "res://data/areas"
const STREAM2 := "stream2"
const IWANA := "fish_iwana_t1"
const AYU := "fish_ayu_t1"
const SAVE_SLOTS: Array[int] = [0, 1]

var _save_backups: Dictionary = {}


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node(node_name) if r.has_node(node_name) else null


func _read_area_json(area_id: String) -> Dictionary:
	var p := AREAS_DIR.path_join(area_id + ".json")
	if not FileAccess.file_exists(p):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return parsed as Dictionary if parsed is Dictionary else {}


func _starting_stock(area_id: String, species_id: String) -> float:
	var st: Variant = _read_area_json(area_id).get("species_stock", {})
	return float((st as Dictionary).get(species_id, 0.0))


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
	var c := _autoload("Clock")
	if c == null:
		return {}
	return {"hour": float(c.get("hour")), "day": int(c.get("day")),
			"season_index": int(c.get("season_index")), "season_id": str(c.get("season_id")),
			"paused": bool(c.get("paused"))}


func _restore_clock_state(st: Dictionary) -> void:
	var c := _autoload("Clock")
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


func _eco() -> Node:
	return _autoload("Ecology")


func _eco_api(t) -> Node:
	var eco := _eco()
	if eco != null and eco.has_method("to_dict") and eco.has_method("from_dict"):
		return eco
	t.assert_true(eco != null, "Ecology autoload missing")
	if eco != null:
		t.assert_true(eco.has_method("to_dict"), "Ecology.to_dict() must exist")
		t.assert_true(eco.has_method("from_dict"), "Ecology.from_dict(d) must exist")
	return null


# --- SAVE / STOCK --------------------------------------------------------------

# A save blob that omits a species the area stocks must fall back to that
# species' STARTING stock, not to stock 0 forever.
func test_from_dict_keeps_species_missing_from_the_blob(t) -> void:
	var eco := _eco_api(t)
	if eco == null:
		return
	var ayu_start := _starting_stock(STREAM2, AYU)
	t.assert_true(ayu_start > 0.0, "stream2.json species_stock carries %s (got %s)" % [AYU, str(ayu_start)])
	eco.call("reset")
	eco.call("set_present_area", STREAM2)
	eco.call("keep", STREAM2, IWANA)
	var kept := float(eco.call("stock", STREAM2, IWANA))
	t.assert_true(kept < 1.0, "setup: a keep should lower %s stock, got %s" % [IWANA, str(kept)])
	var blob: Dictionary = eco.call("to_dict") as Dictionary
	var stocks: Variant = blob.get("stocks", {})
	t.assert_true(stocks is Dictionary, "Ecology.to_dict() carries a stocks object")
	if not (stocks is Dictionary):
		eco.call("reset")
		return
	# Drop one stocked species (ayu) from the blob: the save came from a build
	# that did not know about it (roster grew after the save was written).
	for eco_raw in (stocks as Dictionary).keys():
		((stocks as Dictionary)[eco_raw] as Dictionary).erase(AYU)
	eco.call("from_dict", blob)
	t.assert_near(float(eco.call("stock", STREAM2, IWANA)), kept, 0.0001,
			"a species present in the blob keeps its saved stock")
	t.assert_near(float(eco.call("stock", STREAM2, AYU)), ayu_start, 0.0001,
			"a species missing from the blob falls back to its starting stock (%s), not 0" % str(ayu_start))
	eco.call("reset")


# Same rule through the real save path: Game.serialize_state() -> drop a
# stocked species from state.ecology -> Game.apply_state(state).
func test_save_path_restores_species_missing_from_ecology_blob(t) -> void:
	var eco := _eco_api(t)
	var g := _autoload("Game")
	var save_node := _autoload("Save")
	if eco == null or g == null or save_node == null:
		if g == null:
			t.assert_true(false, "Game autoload missing")
		if save_node == null:
			t.assert_true(false, "Save autoload missing")
		return
	var c_st := _save_clock_state()
	var g_st := _save_game_state()
	_backup_and_clear_saves()
	var ayu_start := _starting_stock(STREAM2, AYU)
	eco.call("reset")
	g.call("load_area", STREAM2)
	if eco.has_method("set_present_area"):
		eco.call("set_present_area", "town")
	eco.call("keep", STREAM2, IWANA)
	var kept := float(eco.call("stock", STREAM2, IWANA))
	var state: Dictionary = g.call("serialize_state") as Dictionary
	t.assert_true(state.has("ecology"), "Game.serialize_state() carries an ecology blob")
	if not state.has("ecology"):
		eco.call("reset")
		_restore_saves()
		_restore_game_state(g_st)
		_restore_clock_state(c_st)
		return
	var stocks: Variant = (state["ecology"] as Dictionary).get("stocks", {})
	if not (stocks is Dictionary):
		t.assert_true(false, "the ecology blob carries a stocks object")
		eco.call("reset")
		_restore_saves()
		_restore_game_state(g_st)
		_restore_clock_state(c_st)
		return
	for eco_raw in (stocks as Dictionary).keys():
		((stocks as Dictionary)[eco_raw] as Dictionary).erase(AYU)
	t.assert_true(save_node.call("write", 0, state), "Save.write(slot 0)")
	var reloaded := save_node.call("read", 0) as Dictionary
	g.call("apply_state", reloaded)
	t.assert_near(float(eco.call("stock", STREAM2, IWANA)), kept, 0.002,
			"a species in the saved blob survives serialize/apply_state")
	t.assert_near(float(eco.call("stock", STREAM2, AYU)), ayu_start, 0.0001,
			"apply_state gives a species missing from the ecology blob its starting stock (%s), not 0" % str(ayu_start))
	eco.call("reset")
	_restore_saves()
	_restore_game_state(g_st)
	_restore_clock_state(c_st)
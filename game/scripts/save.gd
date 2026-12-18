extends Node

const CURRENT_VERSION := 3
## Fixed world seed for old saves that predate the weather core (v3): a save
## without one replays the same (fixed) weather instead of a fresh random seed.
const DEFAULT_WORLD_SEED := 20261216
## The single save slot the game uses: pause Save writes it, title Continue reads it.
const DEFAULT_SLOT := 0


func slot_path(slot: int) -> String:
	return "user://save_%d.json" % slot


func has_save(slot: int = DEFAULT_SLOT) -> bool:
	return FileAccess.file_exists(slot_path(slot))


func write(slot: int, state: Dictionary = {}) -> bool:
	var data := state.duplicate(true)
	if data.is_empty() and get_tree().root.has_node("Game"):
		data = get_tree().root.get_node("Game").serialize_state()
	data["version"] = CURRENT_VERSION
	var f := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return true


func read(slot: int) -> Dictionary:
	var p := slot_path(slot)
	if not FileAccess.file_exists(p):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(p))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return migrate(parsed as Dictionary)


func migrate(d: Dictionary) -> Dictionary:
	var out := d.duplicate(true)
	var v := int(out.get("version", 0))
	if v < 1:
		if not out.has("money"):
			out["money"] = 0
		if not out.has("loadouts"):
			out["loadouts"] = [Loadout.new().to_dict()]
		if not out.has("active_loadout_index"):
			out["active_loadout_index"] = 0
		if not out.has("journal"):
			out["journal"] = {}
		if not out.has("populations"):
			out["populations"] = {}
		if not out.has("clock"):
			out["clock"] = {"hour": 6.5, "day": 1, "season_index": 0, "season_id": "spring"}
		out["version"] = 1
	if v < 2:
		# v2: Living-world ecology blob. Old saves keep the retired "populations"
		# counts (harmless); a missing "ecology" restores starting stocks on load.
		if not out.has("populations"):
			out["populations"] = {}
		out["version"] = 2
	if v < 3:
		# v3: Weather core. Old saves get the fixed default world seed and an
		# empty weather blob (Weather restores its own defaults on load).
		if not out.has("world_seed"):
			out["world_seed"] = DEFAULT_WORLD_SEED
		if not out.has("weather"):
			out["weather"] = {}
		out["version"] = 3
	if not out.has("assists") or typeof(out["assists"]) != TYPE_DICTIONARY:
		out["assists"] = {"relaxed_cast": false, "show_tension_meter": true}
	else:
		var a := out["assists"] as Dictionary
		if not a.has("relaxed_cast"):
			a["relaxed_cast"] = false
		if not a.has("show_tension_meter"):
			a["show_tension_meter"] = true
	if out.has("owned_items") and typeof(out["owned_items"]) == TYPE_ARRAY:
		var mapped_owned: Array = []
		for raw_id in out["owned_items"]:
			var oid := str(raw_id)
			if oid == "line_level_30":
				oid = "line_level_t1"
			if not mapped_owned.has(oid):
				mapped_owned.append(oid)
		out["owned_items"] = mapped_owned
	# Area defaults moved: the old "stream", "hub" and "pond" area ids are
	# retired in favour of "stream2", "town" and the wired-up areas; a loaded
	# save carrying any of them starts in Cedar Town. A saved area whose data or
	# scene no longer exists (deleted/renamed interior) also falls back to town,
	# dropping the saved position so the angler spawns at town's spawn.
	var saved_area := str(out.get("area_id", ""))
	if saved_area != "" and (saved_area == "stream" or saved_area == "hub" or saved_area == "pond"
			or not FileAccess.file_exists("res://data/areas/%s.json" % saved_area)
			or not ResourceLoader.exists("res://game/scenes/%s.tscn" % saved_area)):
		out["area_id"] = "town"
		out.erase("angler_pos")
	if out.has("loadouts") and typeof(out["loadouts"]) == TYPE_ARRAY:
		for raw_lo in out["loadouts"]:
			if typeof(raw_lo) == TYPE_DICTIONARY:
				var lo := raw_lo as Dictionary
				if str(lo.get("line_id", "")) == "line_level_30":
					lo["line_id"] = "line_level_t1"
	return out

extends Node

const CURRENT_VERSION := 3
## Fixed world seed for old saves that predate the weather core (v3): a save
## without one replays the same (fixed) weather instead of a fresh random seed.
const DEFAULT_WORLD_SEED := 20261216
## The single save slot the game uses: pause Save writes it, title Continue reads it.
const DEFAULT_SLOT := 0

## Set by read(): "" = normal load (or no save at all, a fresh game),
## "recovered from backup" = the main file was unreadable and the .bak was used,
## "save could not be read, starting fresh" = nothing usable anywhere. Player-facing
## copy lives in the UI; this is the machine-readable reason.
var last_load_note := ""


func slot_path(slot: int) -> String:
	return "user://save_%d.json" % slot


## Whether a Continue is possible: a save file is present (read() reports the
## recovery/fresh state through last_load_note), or a usable .bak exists even
## when the main file is gone.
func has_save(slot: int = DEFAULT_SLOT) -> bool:
	var path := slot_path(slot)
	if FileAccess.file_exists(path):
		return true
	return not _load_candidate(path + ".bak").is_empty()


## Atomic write, in the only safe order: serialize into .tmp and close it
## FIRST, so a temp-file failure never touches main or .bak. Only after the
## new content is fully on disk does the previous good save rotate to .bak
## (validated with the same rules read() uses: dictionary, non-empty, version
## <= CURRENT_VERSION — an empty or future-version main never eats a good
## .bak). A failed final rename rolls the rotation back. Returns false when
## nothing could be written.
func write(slot: int, state: Dictionary = {}) -> bool:
	var data := state.duplicate(true)
	if data.is_empty() and get_tree().root.has_node("Game"):
		data = get_tree().root.get_node("Game").serialize_state()
	data["version"] = CURRENT_VERSION
	var path := slot_path(slot)
	var tmp := path + ".tmp"
	var bak := path + ".bak"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	var rotated := not _load_candidate(path).is_empty()
	if rotated:
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		DirAccess.rename_absolute(path, bak)
	if DirAccess.rename_absolute(tmp, path) != OK:
		DirAccess.remove_absolute(tmp)
		if rotated and FileAccess.file_exists(bak):
			DirAccess.rename_absolute(bak, path) # roll the rotation back
		return false
	return true


## Robust read: the main slot first, then its .bak; a save newer than this
## build is rejected instead of half-applied. An empty result means "start
## clean"; last_load_note says which path was taken.
func read(slot: int) -> Dictionary:
	last_load_note = ""
	var data := _load_candidate(slot_path(slot))
	if data.is_empty():
		data = _load_candidate(slot_path(slot) + ".bak")
		if not data.is_empty():
			last_load_note = "recovered from backup"
	if data.is_empty():
		if FileAccess.file_exists(slot_path(slot)):
			last_load_note = "save could not be read, starting fresh"
		return {}
	return migrate(data)


## One candidate file: missing/unparsable/wrong-type/empty/future-version all
## read as an empty Dictionary (never a crash, never a half-apply). Also used
## by write() to decide whether the current main is good enough to rotate to
## .bak, so rotation and read agree on what "usable" means.
func _load_candidate(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = _parse_file(path)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var d := parsed as Dictionary
	if d.is_empty():
		return {}
	if int(d.get("version", 0)) > CURRENT_VERSION:
		return {}
	return d


## Parse one save file; null on missing file or invalid JSON.
func _parse_file(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var text := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(text)
	return parsed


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

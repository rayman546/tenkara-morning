extends Node

signal hatch_inspected(insect_ids: Array)

var _hatches: Array = []
var _insects_by_id: Dictionary = {}
var _insect_tex_cache: Dictionary = {}
var last_hatch_hint: Array[String] = []


func _ready() -> void:
	load_data()


func load_data() -> void:
	var hd := DataLoader.load_dict("res://data/hatches.json", ["hatches"])
	_hatches = hd.get("hatches", []).duplicate(true)
	var idata := DataLoader.load_dict("res://data/insects.json", ["insects"])
	_insects_by_id.clear()
	for raw in idata.get("insects", []):
		if typeof(raw) == TYPE_DICTIONARY:
			var ins := raw as Dictionary
			_insects_by_id[str(ins.get("id", ""))] = ins


func active(area_id: String, season_id: String, hour: float) -> Array[String]:
	area_id = DataLoader.ecology_id(area_id)
	var out: Array[String] = []
	for raw in _hatches:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var h := raw as Dictionary
		if str(h.get("area_id", "")) != area_id:
			continue
		if str(h.get("season_id", "")) != season_id:
			continue
		var s_hr: float = float(h.get("start_hour", 0.0))
		var e_hr: float = float(h.get("end_hour", 24.0))
		if hour >= s_hr and hour <= e_hr:
			for ins in h.get("insects", []):
				var iid := str(ins)
				if not out.has(iid):
					out.append(iid)
	return out


func insect_name(insect_id: String) -> String:
	var ins: Dictionary = _insects_by_id.get(insect_id, {})
	return str(ins.get("name", insect_id))


func insect_sprite_path(insect_id: String) -> String:
	var ins: Dictionary = _insects_by_id.get(insect_id, {})
	return str(ins.get("sprite", ""))


func insect_texture(insect_id: String) -> Texture2D:
	if _insect_tex_cache.has(insect_id):
		return _insect_tex_cache[insect_id] as Texture2D
	var path := insect_sprite_path(insect_id)
	if path == "" or not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	if tex != null:
		_insect_tex_cache[insect_id] = tex
	return tex


func active_display_names(area_id: String, season_id: String, hour: float) -> Array[String]:
	var ids: Array[String] = active(area_id, season_id, hour)
	var out: Array[String] = []
	for iid in ids:
		out.append(insect_name(iid))
	return out


func fly_matches(fly_id: String, insect_id: String) -> bool:
	if not get_tree().root.has_node("Registry"):
		return false
	var item: Dictionary = get_tree().root.get_node("Registry").get_item(fly_id)
	var matches: Array = item.get("matches", [])
	return matches.has(insect_id)


func inspect(area_id: String, _method: String) -> Array[String]:
	area_id = DataLoader.ecology_id(area_id)
	var season := "spring"
	var hr := 6.5
	if get_tree().root.has_node("Clock"):
		var clk := get_tree().root.get_node("Clock")
		var cost := 3.0
		if get_tree().root.has_node("Game"):
			cost = float(get_tree().root.get_node("Game").tuning.get("hatch_inspect_cost_seconds", 3.0))
		clk.advance(cost)
		season = clk.season_id
		hr = clk.hour
	last_hatch_hint = active(area_id, season, hr)
	hatch_inspected.emit(last_hatch_hint.duplicate())
	return last_hatch_hint.duplicate()

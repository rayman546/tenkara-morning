class_name DataLoader
extends RefCounted


static func load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("DataLoader: missing file " + path)
		return null
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if parsed == null:
		push_error("DataLoader: invalid JSON in " + path)
	return parsed


static func load_dict(path: String, required_keys: Array[String] = []) -> Dictionary:
	var parsed = load_json(path)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DataLoader: expected Dictionary in " + path)
		return {}
	var d := parsed as Dictionary
	for k in required_keys:
		if not d.has(k):
			push_error("DataLoader: missing key '%s' in %s" % [k, path])
	return d


static func load_area(area_id: String, areas_dir: String = "res://data/areas") -> Dictionary:
	var path := areas_dir.path_join(area_id + ".json")
	return load_dict(path, ["id", "spawn", "bounds", "lanes", "water"])


static func load_tuning(path: String = "res://data/tuning.json") -> Dictionary:
	return load_dict(path, ["day_length_seconds", "days_per_season"])

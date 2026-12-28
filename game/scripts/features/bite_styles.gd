extends RefCounted
# Bite styles (skeleton): per-species bite style and strike window seconds.
# Pure static helpers over a plain data Dictionary loaded from
# data/bite_styles.json; JSON-safe values only, no autoloads, no scene access.
# Placeholder style names and windows; the real call path is the Fishing take.


const _STYLES_PATH := "res://data/bite_styles.json"
static var _styles: Dictionary = {}   # cached parse of the bite styles table


## The bite style for a species: the mapped style id, or the configured default
## style when the species is unmapped (or the id is empty).
static func style_for(species_id: String) -> String:
	var parsed := _load()
	var default_id: String = str(parsed.get("default_style", "sharp_tap"))
	var species_map: Dictionary = parsed.get("species", {})
	var style_id := default_id
	if typeof(species_map) == TYPE_DICTIONARY:
		var mapped = species_map.get(species_id, "")
		if typeof(mapped) == TYPE_STRING and mapped != "":
			style_id = mapped
	if style_id == "":
		style_id = default_id
	return style_id


## Strike window seconds for a species: the window of the species' resolved
## style (style_for, which falls back to the configured default style), or the
## caller's base window only when that style has no window entry.
static func window_for(species_id: String, base_window: float) -> float:
	var parsed := _load()
	var style_id := style_for(species_id)
	var styles: Dictionary = parsed.get("styles", {})
	if typeof(styles) == TYPE_DICTIONARY:
		var window_s = styles.get(style_id, null)
		if typeof(window_s) == TYPE_FLOAT or typeof(window_s) == TYPE_INT:
			return float(window_s)
	return base_window


## Parse data/bite_styles.json once into a Dictionary.
static func _load() -> Dictionary:
	if not _styles.is_empty():
		return _styles
	var parsed: Dictionary = load("res://game/scripts/data_loader.gd").load_json(_STYLES_PATH)
	if typeof(parsed) == TYPE_DICTIONARY:
		_styles = parsed as Dictionary
	return _styles
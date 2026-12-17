extends Node
# Living-world stock ecology (DESIGN.md "Living world" [Topher 2026-12-15]).
#
# Per area/species stock s in (0,1] scales that species' SHARE of bites in
# that water (never the overall bite frequency). Data lives in the area json
# "species_stock"; trophies stay out and keep their trophy-window rule.
#   release: s += k_rel * mul * (1-s)^2   (k_rel  = ecology_release_k)
#   keep:    s -= k_keep * mul * s        (k_keep = ecology_keep_k), floored > 0
# Away from a water the stock drifts back toward its starting level with a
# half-life in game days (ecology_drift_half_life_days); frozen while the
# player is present (set_present_area). The old count/logistic-regrowth model
# (species_caps + new_season regrowth) is retired; new_season stays as a hook.

const AREAS_DIR := "res://data/areas"
const STOCK_FLOOR := 0.0005

# ecology id -> {species: starting stock}
var _start_stock: Dictionary = {}
# ecology id -> {species: current stock}
var _stock: Dictionary = {}
# ecology id -> float Clock.day anchored at the last departure/entry
var _last_day: Dictionary = {}
# area_id -> ecology id, filled in by _ensure_area()/_eco_of().
var _eco_map: Dictionary = {}
var _present_area: String = ""


# Reads one area json by file name without ever push_error-ing on a missing file.
func _read_area_file(file_name: String) -> Dictionary:
	var f := FileAccess.open(AREAS_DIR.path_join(file_name), FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


# Scans the area jsons for the area that DECLARES eco_id (e.g. stream2.json
# carries "ecology_id": "stream"); returns {} when none does. Used when an
# ecology id has no area file of its own (the old stream.json is deleted) or
# when its file carries no species_stock (pond.json vs circumference_pond).
func _find_area_by_ecology(eco_id: String) -> Dictionary:
	var dir := DirAccess.open(AREAS_DIR)
	if dir == null:
		return {}
	var found := {}
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "" and found.is_empty():
		if not dir.current_is_dir() and fname.ends_with(".json") and not fname.ends_with("_height.json"):
			var d := _read_area_file(fname)
			if str(d.get("ecology_id", "")) == eco_id:
				found = d
		fname = dir.get_next()
	dir.list_dir_end()
	return found


# area_id -> ecology id WITHOUT going through DataLoader.ecology_id(), which
# push_errors on a missing area file: an area file that exists carries its own
# "ecology_id" field, and an id with no file of its own (a bare "stream") is
# its own ecology id. Cached, so repeats after _ensure_area are free.
func _eco_of(area_id: String) -> String:
	if _eco_map.has(area_id):
		return str(_eco_map[area_id])
	var eco_id := area_id
	if FileAccess.file_exists(AREAS_DIR.path_join(area_id + ".json")):
		eco_id = str(_read_area_file(area_id + ".json").get("ecology_id", area_id))
	_eco_map[area_id] = eco_id
	_eco_map[eco_id] = eco_id
	return eco_id


func _ensure_area(area_id: String) -> void:
	var eco_id := _eco_of(area_id)
	if _stock.has(eco_id):
		return
	var area := {}
	if FileAccess.file_exists(AREAS_DIR.path_join(area_id + ".json")):
		area = _read_area_file(area_id + ".json")
	else:
		# An ecology id with no area file of its own (like "stream"): load the
		# area that declares it (stream2.json), never a missing stream.json.
		area = _find_area_by_ecology(eco_id)
	var stock_src: Dictionary = area.get("species_stock", {})
	if stock_src.is_empty():
		# The file exists but carries no species_stock (e.g. the alias file
		# pond.json): fall back to the area that DECLARES this ecology id
		# (circumference_pond.json declares "pond").
		var alt := _find_area_by_ecology(eco_id)
		if not alt.is_empty():
			stock_src = alt.get("species_stock", {})
	var start := {}
	for k in stock_src.keys():
		start[str(k)] = clampf(float(stock_src[k]), 0.0, 1.0)
	_start_stock[eco_id] = start
	_stock[eco_id] = start.duplicate(true)


func _tuning() -> Dictionary:
	if get_tree() != null and get_tree().root.has_node("Game"):
		return get_tree().root.get_node("Game").tuning
	return DataLoader.load_tuning()


func _clock_day() -> float:
	if get_tree() != null and get_tree().root.has_node("Clock"):
		return float(get_tree().root.get_node("Clock").day)
	return 0.0


func reset() -> void:
	_start_stock.clear()
	_stock.clear()
	_last_day.clear()
	_eco_map.clear()
	_present_area = ""


## Current stock s in [0,1] for a species in an area (alias-resolved through
## the ecology id). Species not in the area's species_stock read as 0 (absent).
func stock(area_id: String, species_id: String) -> float:
	_ensure_area(area_id)
	area_id = _eco_of(area_id)
	return float((_stock[area_id] as Dictionary).get(species_id, 0.0))


## Catch-and-release: s += k_rel * mul * (1-s)^2 (diminishing, never past 1).
func release(area_id: String, species_id: String, mul: float = 1.0) -> void:
	_ensure_area(area_id)
	var eco_id := _eco_of(area_id)
	var t := _tuning()
	var k_rel := float(t.get("ecology_release_k", 0.08))
	var area_stock := _stock[eco_id] as Dictionary
	var s := float(area_stock.get(species_id, 0.0))
	area_stock[species_id] = clampf(s + k_rel * mul * (1.0 - s) * (1.0 - s), 0.0, 1.0)


## Stock label relative to the species' STARTING stock in that water
## (docs/design/2026-12-16-stock-labels.md): "thriving" when
## s >= start + gain*(1-start), "sparse" when s <= start*ratio, else
## "steady"; "" for species with no stock in the water (trophies, other
## water). Gains/thresholds: stock_label_thriving_gain / _sparse_ratio.
func stock_label(area_id: String, species_id: String) -> String:
	_ensure_area(area_id)
	var eco_id := _eco_of(area_id)
	var start := float((_start_stock[eco_id] as Dictionary).get(species_id, 0.0))
	var s := float((_stock[eco_id] as Dictionary).get(species_id, 0.0))
	if start <= 0.0 or s <= 0.0:
		return ""
	var t := _tuning()
	var gain := float(t.get("stock_label_thriving_gain", 0.15))
	var ratio := float(t.get("stock_label_sparse_ratio", 0.80))
	if s >= start + gain * (1.0 - start):
		return "thriving"
	if s <= start * ratio:
		return "sparse"
	return "steady"


## Catch-and-keep: s -= k_keep * mul * s, floored at a tiny positive value.
func keep(area_id: String, species_id: String, mul: float = 1.0) -> void:
	_ensure_area(area_id)
	var eco_id := _eco_of(area_id)
	var t := _tuning()
	var k_keep := float(t.get("ecology_keep_k", 0.055))
	var area_stock := _stock[eco_id] as Dictionary
	var s := float(area_stock.get(species_id, STOCK_FLOOR))
	area_stock[species_id] = maxf(STOCK_FLOOR, clampf(s, 0.0, 1.0) - k_keep * mul * clampf(s, 0.0, 1.0))


# Applies `days` game days of drift for one ecology: half-life toward the
# starting stock in BOTH directions.
func _apply_drift_days(eco_id: String, days: float) -> void:
	if days <= 0.0:
		return
	_ensure_area(eco_id)
	var t := _tuning()
	var half_life := float(t.get("ecology_drift_half_life_days", 2.0))
	if half_life <= 0.0:
		return
	var remain := pow(0.5, days / half_life)
	var start := _start_stock[eco_id] as Dictionary
	var area_stock := _stock[eco_id] as Dictionary
	for sp_id in area_stock.keys():
		var s := float(area_stock[sp_id])
		var s0 := float(start.get(sp_id, s))
		area_stock[sp_id] = clampf(s0 + (s - s0) * remain, 0.0, 1.0)


## Explicit drift for `days` game days in an area; frozen while the player is
## present there (only keep/release move stock in-area).
func apply_drift(area_id: String, days: float) -> void:
	_ensure_area(area_id)
	var eco_id := _eco_of(area_id)
	if _present_area != "" and _eco_of(_present_area) == eco_id:
		return
	_apply_drift_days(eco_id, days)


## The player is now in `area_id`: leaving records the departure day (days
## spent present never drift), entering applies the drift for the game days
## spent away.
func set_present_area(area_id: String) -> void:
	var cur_day := _clock_day()
	var old := _present_area
	_present_area = area_id
	if old != "" and old != area_id:
		_ensure_area(old)
		_last_day[_eco_of(old)] = cur_day
	if area_id != "":
		_ensure_area(area_id)
		var eco_id := _eco_of(area_id)
		if old == area_id:
			# Same water again (e.g. save/load re-entering the saved area):
			# still present, so frozen — just refresh the anchor, no drift.
			_last_day[eco_id] = cur_day
			return
		var last := float(_last_day.get(eco_id, cur_day))
		_last_day[eco_id] = cur_day
		var elapsed := maxf(0.0, cur_day - last)
		if elapsed > 0.0:
			_apply_drift_days(eco_id, elapsed)


## Save blob: stocks + drift anchor day per ecology (and the present area).
func to_dict() -> Dictionary:
	return {
		"stocks": _stock.duplicate(true),
		"last_day": _last_day.duplicate(true),
		"present_area": _present_area,
	}


func from_dict(d: Dictionary) -> void:
	_start_stock.clear()
	_stock.clear()
	_last_day.clear()
	_eco_map.clear()
	for eco_raw in (d.get("stocks", {}) as Dictionary).keys():
		var eco_id := str(eco_raw)
		_ensure_area(eco_id)
		# Start from the area's starting stock so species the save does not know
		# (roster grew after the save was written) keep their starting level,
		# then overlay the saved values.
		var restored: Dictionary = (_stock[eco_id] as Dictionary).duplicate(true)
		for sp_raw in (d["stocks"] as Dictionary)[eco_raw]:
			restored[str(sp_raw)] = clampf(float((d["stocks"] as Dictionary)[eco_raw][sp_raw]), 0.0, 1.0)
		_stock[eco_id] = restored
	for eco_raw in (d.get("last_day", {}) as Dictionary).keys():
		_last_day[str(eco_raw)] = float((d["last_day"] as Dictionary)[eco_raw])
	_present_area = str(d.get("present_area", ""))


## Season-start hook kept for other season-change work: the old logistic
## regrowth is retired (stock only moves via keep/release/drift now).
func new_season(_area_id: String) -> void:
	pass
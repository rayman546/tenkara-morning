extends RefCounted
# Data check (skeleton): pure static helpers over a plain state Dictionary the
# caller owns and serializes (JSON-safe values only; no autoloads, no scene
# access). problems() also reads the data/*.json files itself and returns one
# human-readable string per broken reference; the test asserts it is empty.
# All names, lines and prices are placeholders.

const BIZ_DIR := "res://data/businesses"
const ITEMS_PATH := "res://data/items.json"
const SPECIES_PATH := "res://data/species.json"
const INSECTS_PATH := "res://data/insects.json"
const RECIPES_PATH := "res://data/recipes.json"
const TYING_PATH := "res://data/tying.json"
const PETS_PATH := "res://data/pets.json"
const MUSEUM_PATH := "res://data/museum.json"
const OUTFITS_PATH := "res://data/outfits.json"
const AREAS_DIR := "res://data/areas"
const SEASONS_PATH := "res://data/seasons.json"
const HATCHES_PATH := "res://data/hatches.json"
const BITE_STYLES_PATH := "res://data/bite_styles.json"
const SPOOK_PATH := "res://data/spook.json"
const NPC_DIR := "res://data/npc"
const CHAR_DIR := "res://data/characters"

const _RECIPE_SELL := "recipe"       # the inn's sells tag (not an item type)
const _UNLOCKS := {"museum": true}   # pet unlock sources we know about
const _SPOOK_SOURCES := {"run": true, "wade": true, "shadow": true}  # source ids fishing.gd emits
const _FLY_CATEGORIES := {"kebari": true, "dry": true, "nymph": true, "subsurface": true, "caddis": true}


## Every broken cross-reference between data/*.json and the caller's state:
## business sells, recipe species, tying flies/insects, pet and museum unlock
## ids, plus any id the caller recorded in state. Empty when all resolve.
static func problems(state: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var items_cfg := _json(ITEMS_PATH)
	var outfits_cfg := _json(OUTFITS_PATH)
	var species_cfg := _json(SPECIES_PATH)
	var species_ids := _id_set(species_cfg, "species")
	var insect_ids := _id_set(_json(INSECTS_PATH), "insects")
	var recipes_cfg := _json(RECIPES_PATH)
	var pets_cfg := _json(PETS_PATH)
	var museum_cfg := _json(MUSEUM_PATH)
	var fly_ids := _type_ids(items_cfg, "fly")
	_check_businesses(out, _biz_records(), _field_set(items_cfg, "items", "type"), _field_set(outfits_cfg, "pieces", "slot"))
	_check_recipes(out, _rows(recipes_cfg, "recipes"), species_ids)
	_check_tying(out, _rows(_json(TYING_PATH), "recipes"), fly_ids, insect_ids)
	_check_pets(out, _rows(pets_cfg, "pets"), _rows(museum_cfg, "milestones"))
	_check_museum(out, museum_cfg, _id_set(pets_cfg, "pets"))
	_check_state(out, state, fly_ids, species_ids, insect_ids, _id_set(pets_cfg, "pets"), _id_set(outfits_cfg, "pieces"), _id_set(recipes_cfg, "recipes"))
	var area_rows := _area_records()
	var season_ids := _id_set(_json(SEASONS_PATH), "seasons")
	var hatch_rows := _rows(_json(HATCHES_PATH), "hatches")
	var species_rows := _rows(species_cfg, "species")
	_check_scenes(out, area_rows)
	_check_seasons(out, area_rows, hatch_rows, species_rows, season_ids)
	_check_hatch_insects(out, hatch_rows, insect_ids)
	_check_preferred_flies(out, species_rows, fly_ids, insect_ids)
	_check_keepers(out, _biz_records())
	_check_bite_styles(out, _json(BITE_STYLES_PATH), species_ids)
	_check_spook(out, _json(SPOOK_PATH))
	return out


## Every exit/signpost target_scene must be a scene file that exists.
static func _check_scenes(out: Array[String], area_rows: Array) -> void:
	for area in area_rows:
		if area is not Dictionary:
			continue
		var aid := str((area as Dictionary).get("id", ""))
		for key in ["exits", "signposts"]:
			for raw in _rows(area as Dictionary, key):
				if raw is not Dictionary:
					continue
				var scene := str((raw as Dictionary).get("target_scene", ""))
				if scene != "" and not FileAccess.file_exists(scene):
					out.append("%s %s target_scene %s does not exist" % [aid, key, scene])


## Every water ecology stocks species and, in every season, has a hatch and a
## non-trophy biter (a stocked species with a positive bite weight that season).
static func _check_seasons(out: Array[String], area_rows: Array, hatch_rows: Array,
		species_rows: Array, season_ids: Dictionary) -> void:
	var by_id := _id_map(species_rows)
	for area in area_rows:
		if area is not Dictionary:
			continue
		var eco := str((area as Dictionary).get("ecology_id", ""))
		if eco == "":
			continue
		var stock: Dictionary = _stock(area as Dictionary)
		if stock.is_empty():
			continue
		for s in season_ids.keys():
			var hatch := false
			for h in hatch_rows:
				if h is Dictionary and str((h as Dictionary).get("area_id", "")) == eco \
						and str((h as Dictionary).get("season_id", "")) == str(s):
					hatch = true
					break
			if not hatch:
				out.append("water %s has no hatch in %s" % [eco, str(s)])
			if not _has_biter(stock, by_id, str(s)):
				out.append("water %s has no biter in %s" % [eco, str(s)])


static func _has_biter(stock: Dictionary, by_id: Dictionary, season: String) -> bool:
	for k in stock.keys():
		var sp: Dictionary = by_id.get(str(k), {})
		if sp.is_empty() or bool(sp.get("trophy", false)):
			continue
		var w: Variant = (sp.get("bite", {}) as Dictionary).get("season", {}).get(season, null)
		if w is Array:
			for v in w as Array:
				if float(v) > 0.0:
					return true
	return false


## Every insect named by a hatch exists in data/insects.json.
static func _check_hatch_insects(out: Array[String], hatch_rows: Array, insect_ids: Dictionary) -> void:
	for h in hatch_rows:
		if h is not Dictionary:
			continue
		for ins in ((h as Dictionary).get("insects", []) as Array):
			if not insect_ids.has(str(ins)):
				out.append("hatch %s/%s names unknown insect %s" % [
					str((h as Dictionary).get("area_id", "")), str((h as Dictionary).get("season_id", "")), str(ins)])


## Every species preferred fly is a fly item, an insect, or a known fly category.
static func _check_preferred_flies(out: Array[String], species_rows: Array,
		fly_ids: Dictionary, insect_ids: Dictionary) -> void:
	for sp in species_rows:
		if sp is not Dictionary:
			continue
		for pf in ((sp as Dictionary).get("preferred_flies", []) as Array):
			var name := str(pf)
			if fly_ids.has(name) or insect_ids.has(name) or _FLY_CATEGORIES.has(name):
				continue
			out.append("species %s prefers unknown fly %s" % [str((sp as Dictionary).get("id", "")), name])


## Every business keeper resolves to an npc record with a built sprite and a voice.
static func _check_keepers(out: Array[String], biz_rows: Array) -> void:
	for biz in biz_rows:
		if biz is not Dictionary:
			continue
		var keeper := str((biz as Dictionary).get("keeper", ""))
		var npc_path := NPC_DIR.path_join(keeper + ".json")
		if keeper == "" or not FileAccess.file_exists(npc_path):
			out.append("business %s keeper %s has no npc record" % [str((biz as Dictionary).get("id", "")), keeper])
			continue
		var npc := _json(npc_path)
		var sprite := str(npc.get("character_sprite", ""))
		if sprite == "" or not FileAccess.file_exists(CHAR_DIR.path_join(sprite + ".json")):
			out.append("npc %s sprite %s is missing" % [keeper, sprite])
		if str(npc.get("voice", "")) == "":
			out.append("npc %s has no voice" % keeper)


## Bite-style species map names real species and the default style exists.
static func _check_bite_styles(out: Array[String], cfg: Dictionary, species_ids: Dictionary) -> void:
	var styles: Dictionary = cfg.get("styles", {}) as Dictionary
	if not styles.has(str(cfg.get("default_style", ""))):
		out.append("bite style default %s is not in the styles table" % str(cfg.get("default_style", "")))
	for k in (cfg.get("species", {}) as Dictionary).keys():
		if not species_ids.has(str(k)):
			out.append("bite style names unknown species %s" % str(k))


## Spook source ids are the ones the game emits.
static func _check_spook(out: Array[String], cfg: Dictionary) -> void:
	for k in (cfg.get("sources", {}) as Dictionary).keys():
		if not _SPOOK_SOURCES.has(str(k)):
			out.append("spook source %s is not a known source" % str(k))


## Area records under data/areas (height grids excluded).
static func _area_records() -> Array:
	var out: Array = []
	var dir := DirAccess.open(AREAS_DIR)
	if dir == null:
		return out
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json") and not fname.ends_with("_height.json"):
			var rec: Dictionary = _json(AREAS_DIR.path_join(fname))
			if str(rec.get("id", "")) != "":
				out.append(rec)
		fname = dir.get_next()
	dir.list_dir_end()
	return out


## id -> row map over a rows Array.
static func _id_map(rows: Array) -> Dictionary:
	var out := {}
	for row in rows:
		if row is Dictionary:
			out[str((row as Dictionary).get("id", ""))] = row as Dictionary
	return out


## species_stock, falling back to species_caps when absent.
static func _stock(area: Dictionary) -> Dictionary:
	var st: Variant = area.get("species_stock", {})
	if typeof(st) == TYPE_DICTIONARY and not (st as Dictionary).is_empty():
		return st as Dictionary
	var caps: Variant = area.get("species_caps", {})
	return caps if typeof(caps) == TYPE_DICTIONARY else {}


## Each business sells only tags the game can actually sell: an item type
## (items.json "type"), an outfit slot (outfits.json "slot") or "recipe".
static func _check_businesses(out: Array[String], biz_rows: Array, item_types: Dictionary, slots: Dictionary) -> void:
	for biz in biz_rows:
		if biz is not Dictionary:
			continue
		var biz_id := str((biz as Dictionary).get("id", ""))
		for s in ((biz as Dictionary).get("sells", []) as Array):
			var tag := str(s)
			if item_types.has(tag) or slots.has(tag) or tag == _RECIPE_SELL:
				continue
			out.append("business %s sells unknown tag %s" % [biz_id, tag])


## Every recipe's species list points at a species in data/species.json.
static func _check_recipes(out: Array[String], recipe_rows: Array, species_ids: Dictionary) -> void:
	for row in recipe_rows:
		if row is not Dictionary:
			continue
		var r := row as Dictionary
		for sp in (r.get("species", []) as Array):
			if not species_ids.has(str(sp)):
				out.append("recipe %s lists unknown species %s" % [str(r.get("id", "")), str(sp)])


## Every tying recipe names a fly item that exists and costs only known insects.
static func _check_tying(out: Array[String], tying_rows: Array, fly_ids: Dictionary, insect_ids: Dictionary) -> void:
	for row in tying_rows:
		if row is not Dictionary:
			continue
		var r := row as Dictionary
		var fly := str(r.get("fly", ""))
		if not fly_ids.has(fly):
			out.append("tying recipe names unknown fly %s" % fly)
		for ins in (r.get("cost", {}) as Dictionary).keys():
			if not insect_ids.has(str(ins)):
				out.append("tying %s costs unknown insect %s" % [fly, str(ins)])


## Pet unlock ids resolve, and museum pets are granted exactly by milestones.
static func _check_pets(out: Array[String], pet_rows: Array, milestone_rows: Array) -> void:
	var granted := {}
	for row in milestone_rows:
		if row is Dictionary:
			granted[str((row as Dictionary).get("pet", ""))] = true
	for row in pet_rows:
		if row is not Dictionary:
			continue
		var p := row as Dictionary
		var pid := str(p.get("id", ""))
		var unlock := str(p.get("unlock", ""))
		if unlock != "" and not _UNLOCKS.has(unlock):
			out.append("pet %s has unknown unlock %s" % [pid, unlock])
		if unlock == "museum" and not granted.has(pid):
			out.append("pet %s unlocks via museum but no milestone grants it" % pid)


## Museum: milestone pets exist, unknown_tier is a real tier_coins key.
static func _check_museum(out: Array[String], cfg: Dictionary, pet_ids: Dictionary) -> void:
	for row in (cfg.get("milestones", []) as Array):
		if row is not Dictionary:
			continue
		var pet := str((row as Dictionary).get("pet", ""))
		if not pet_ids.has(pet):
			out.append("museum milestone names unknown pet %s" % pet)
	var tiers: Dictionary = cfg.get("tier_coins", {}) as Dictionary
	if not tiers.is_empty() and not tiers.has(str(cfg.get("unknown_tier", ""))):
		out.append("museum unknown_tier %s is not a tier_coins key" % str(cfg.get("unknown_tier", "")))


## Ids the caller recorded must exist in data too (keys are optional).
static func _check_state(out: Array[String], state: Dictionary, fly_ids: Dictionary, species_ids: Dictionary, insect_ids: Dictionary, pet_ids: Dictionary, outfit_ids: Dictionary, recipe_ids: Dictionary) -> void:
	for key in ["pets"]:
		for id in _string_list(state, key):
			if not pet_ids.has(id):
				out.append("state[%s] holds unknown pet %s" % [key, id])
	for key in ["recipes_known"]:
		for id in _string_list(state, key):
			if not recipe_ids.has(id):
				out.append("state[%s] holds unknown recipe %s" % [key, id])
	for key in ["owned_outfits"]:
		for id in _string_list(state, key):
			if not outfit_ids.has(id):
				out.append("state[%s] holds unknown outfit %s" % [key, id])
	var flies: Dictionary = _dict(state, "flies")
	for id in flies.keys():
		if not fly_ids.has(str(id)):
			out.append("state['flies'] holds unknown fly %s" % str(id))
	var insects: Dictionary = _dict(state, "insects")
	for id in insects.keys():
		if not insect_ids.has(str(id)):
			out.append("state['insects'] holds unknown insect %s" % str(id))
	var donated: Dictionary = _dict(state, "by_species")
	for id in donated.keys():
		if not species_ids.has(str(id)):
			out.append("state['by_species'] holds unknown species %s" % str(id))


## Every *.json record in the businesses folder (same scan as businesses.gd).
static func _biz_records() -> Array:
	var out: Array = []
	var dir := DirAccess.open(BIZ_DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			var biz: Dictionary = _json(BIZ_DIR.path_join(fname))
			if str(biz.get("id", "")) != "":
				out.append(biz)
		fname = dir.get_next()
	dir.list_dir_end()
	return out


## Ids of the rows under cfg["items"] whose "type" is type_name.
static func _type_ids(cfg: Dictionary, type_name: String) -> Dictionary:
	var out := {}
	for row in _rows(cfg, "items"):
		if row is Dictionary and str((row as Dictionary).get("type", "")) == type_name:
			out[str((row as Dictionary).get("id", ""))] = true
	return out


## Rows under cfg[key] as Array ([] when absent/wrong type).
static func _rows(cfg: Dictionary, key: String) -> Array:
	var v: Variant = cfg.get(key, [])
	return v if typeof(v) == TYPE_ARRAY else []


## File as Dictionary ({} when missing/unparseable).
static func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


## Distinct "id" values of the rows under cfg[key] as a set.
static func _id_set(cfg: Dictionary, key: String) -> Dictionary:
	return _field_set(cfg, key, "id")


## Distinct values of field across the rows under cfg[key] as a set.
static func _field_set(cfg: Dictionary, key: String, field: String) -> Dictionary:
	var out := {}
	for row in _rows(cfg, key):
		if row is Dictionary:
			out[str((row as Dictionary).get(field, ""))] = true
	return out


## String-array state value as Array[String] (empty when absent/wrong type).
static func _string_list(state: Dictionary, key: String) -> Array[String]:
	var v: Variant = state.get(key, null)
	var out: Array[String] = []
	if typeof(v) == TYPE_ARRAY:
		for e in v as Array:
			out.append(str(e))
	return out


## Dict-typed state value ({} when absent/wrong type).
static func _dict(state: Dictionary, key: String) -> Dictionary:
	var v: Variant = state.get(key, {})
	return v if typeof(v) == TYPE_DICTIONARY else {}

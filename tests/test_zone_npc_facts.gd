extends RefCounted
# Zone-ecology truth test: with the three new zones on their own ecology ids
# (cascade_steps / reed_marsh / terraced_pool, docs/design/2026-12-25-zone-
# ecology.md), every NPC fact line that names a water may only name fish and
# insects that live in that water. Data-driven: nothing is hard-coded beyond
# the zone list, so the test stays true as stocks/trophies are tuned.

const FISHING_AREAS: Array[String] = ["stream2", "circumference_pond"]
const NEW_ZONES: Array[String] = ["cascade_steps", "reed_marsh", "terraced_pool"]
const ALL_ZONES: Array[String] = ["stream2", "circumference_pond", "cascade_steps", "reed_marsh", "terraced_pool"]
const NPC_IDS: Array[String] = ["old_ranger", "shopkeeper", "fishmonger"]
const ECONOMY: Script = preload("res://game/scripts/world/economy.gd")

var _species_cache: Dictionary = {}
var _insect_cache: Dictionary = {}
var _area_cache: Dictionary = {}


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node(node_name) if r.has_node(node_name) else null


func _species() -> Dictionary:
	if not _species_cache.is_empty():
		return _species_cache
	var d: Dictionary = DataLoader.load_json("res://data/species.json") as Dictionary
	for raw in d.get("species", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var sp := raw as Dictionary
		_species_cache[str(sp.get("id", ""))] = sp
	return _species_cache


func _zone_data(zone_id: String) -> Dictionary:
	if _area_cache.has(zone_id):
		return _area_cache[zone_id]
	var area := DataLoader.load_area(zone_id)
	_area_cache[zone_id] = area
	return area


func _zone_name(zone_id: String) -> String:
	return str(_zone_data(zone_id).get("name", zone_id))


func _trophy_species_id(zone_id: String) -> String:
	return str((_zone_data(zone_id).get("trophy", {}) as Dictionary).get("species_id", ""))


# Every species id that may legitimately be said to live in a zone: its stock,
# its caps, and its trophy species.
func _allowed_species_ids(zone_id: String) -> Array[String]:
	var area := _zone_data(zone_id)
	var out: Array[String] = []
	for key in (area.get("species_stock", {}) as Dictionary).keys():
		var sid := str(key)
		if not out.has(sid):
			out.append(sid)
	for key in (area.get("species_caps", {}) as Dictionary).keys():
		var sid2 := str(key)
		if not out.has(sid2):
			out.append(sid2)
	var trophy_id := _trophy_species_id(zone_id)
	if trophy_id != "" and not out.has(trophy_id):
		out.append(trophy_id)
	return out


func _allowed_fish_names(zone_id: String) -> Array[String]:
	var sp := _species()
	var out: Array[String] = []
	for sid in _allowed_species_ids(zone_id):
		var nm := str((sp.get(str(sid), {}) as Dictionary).get("name", ""))
		if nm != "" and not out.has(nm):
			out.append(nm)
	return out


func _hatch_insect_ids(zone_id: String) -> Array[String]:
	var eco := DataLoader.ecology_id(zone_id)
	var hd: Dictionary = DataLoader.load_json("res://data/hatches.json") as Dictionary
	var out: Array[String] = []
	for raw in hd.get("hatches", []):
		var h := raw as Dictionary
		if str(h.get("area_id", "")) != zone_id and str(h.get("area_id", "")) != eco:
			continue
		for ins in h.get("insects", []):
			var iid := str(ins)
			if not out.has(iid):
				out.append(iid)
	return out


func _insect_name(iid: String) -> String:
	if _insect_cache.is_empty():
		var d: Dictionary = DataLoader.load_json("res://data/insects.json") as Dictionary
		for raw in d.get("insects", []):
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var ins := raw as Dictionary
			_insect_cache[str(ins.get("id", ""))] = str(ins.get("name", ""))
	return str(_insect_cache.get(iid, iid))


func _allowed_insect_names(zone_id: String) -> Array[String]:
	var out: Array[String] = []
	for iid in _hatch_insect_ids(zone_id):
		var nm := _insect_name(iid)
		if not out.has(nm):
			out.append(nm)
	return out


## Every species display name that appears in a fact line (substring match on
## the full display name, so "Ito (Japanese Huchen)" never matches "Iwana Char").
func _fish_names_in(line: String) -> Array[String]:
	var out: Array[String] = []
	for sp_id in _species().keys():
		var nm := str((_species()[sp_id] as Dictionary).get("name", ""))
		if nm != "" and line.find(nm) >= 0 and not out.has(nm):
			out.append(nm)
	return out


func _insect_names_in(line: String) -> Array[String]:
	_insect_name("")  # warm the cache
	var out: Array[String] = []
	for iid in _insect_cache.keys():
		var nm := str(_insect_cache[iid])
		if nm != "" and line.find(nm) >= 0 and not out.has(nm):
			out.append(nm)
	return out


## Which zone display names appear in a fact line.
func _zones_named_in(line: String) -> Array[String]:
	var out: Array[String] = []
	for zone_id in ALL_ZONES:
		if line.find(_zone_name(zone_id)) >= 0:
			out.append(zone_id)
	return out


func _build_sheet(npc_id: String, season_id: String) -> Dictionary:
	var fs := _autoload("FactSheet")
	var clk := _autoload("Clock")
	if clk != null:
		clk.season_id = season_id
	return fs.build(npc_id, "free")


func _clear_journal() -> void:
	var jrnl := _autoload("Journal")
	if jrnl != null:
		jrnl.clear()


func _reset_season() -> void:
	var clk := _autoload("Clock")
	if clk != null:
		clk.season_id = "spring"


# --- Contract 1+2: a fact line that names Circumference Pond or Cedar Brook
# may only name fish that live in the waters it names (stock/caps/trophy). ---

func test_existing_zone_facts_name_only_stocked_fish(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	_clear_journal()
	for npc_id in NPC_IDS:
		for season_id in ["spring", "autumn"]:
			var sheet := _build_sheet(npc_id, season_id)
			for raw in sheet.get("facts", []):
				var line := str(raw)
				var named := _zones_named_in(line)
				var is_watched := false
				for zone_id in named:
					if FISHING_AREAS.has(zone_id):
						is_watched = true
				if not is_watched:
					continue
				var allowed: Array[String] = []
				for zone_id in named:
					for nm in _allowed_fish_names(zone_id):
						if not allowed.has(nm):
							allowed.append(nm)
				for fish_nm in _fish_names_in(line):
					t.assert_true(allowed.has(fish_nm),
						"%s %s fact names '%s' in a line about %s but it is not stocked/capped/trophy there: '%s'" % [
							npc_id, season_id, fish_nm, str(named), line])
	_reset_season()


# --- Contract 3: any fact naming a new zone (Heron Reach, Stairstep Falls,
# Cloudstep Pool) may only name fish and insects that live in that zone. ---

func test_new_zone_facts_name_only_local_life(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	_clear_journal()
	for npc_id in NPC_IDS:
		for season_id in ["spring", "autumn"]:
			var sheet := _build_sheet(npc_id, season_id)
			for raw in sheet.get("facts", []):
				var line := str(raw)
				var named := _zones_named_in(line)
				var touches_new := false
				for zone_id in named:
					if NEW_ZONES.has(zone_id):
						touches_new = true
				if not touches_new:
					continue
				var allowed_fish: Array[String] = []
				var allowed_insects: Array[String] = []
				for zone_id in named:
					for nm in _allowed_fish_names(zone_id):
						if not allowed_fish.has(nm):
							allowed_fish.append(nm)
					for nm in _allowed_insect_names(zone_id):
						if not allowed_insects.has(nm):
							allowed_insects.append(nm)
				for fish_nm in _fish_names_in(line):
					t.assert_true(allowed_fish.has(fish_nm),
						"%s %s fact names fish '%s' in a line about new zones %s but it does not live there: '%s'" % [
							npc_id, season_id, fish_nm, str(named), line])
				for ins_nm in _insect_names_in(line):
					t.assert_true(allowed_insects.has(ins_nm),
						"%s %s fact names insect '%s' in a line about new zones %s but it does not hatch there: '%s'" % [
							npc_id, season_id, ins_nm, str(named), line])
	_reset_season()


# --- Contract 4: no fact places a zone's trophy fish in another water. ---

func test_trophy_facts_never_place_trophy_in_another_water(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	_clear_journal()
	var sp := _species()
	for zone_id in ALL_ZONES:
		var trophy_id := _trophy_species_id(zone_id)
		if trophy_id == "":
			continue
		var trophy_nm := str((sp.get(trophy_id, {}) as Dictionary).get("name", ""))
		if trophy_nm == "":
			continue
		for npc_id in NPC_IDS:
			for season_id in ["spring", "autumn"]:
				var sheet := _build_sheet(npc_id, season_id)
				for raw in sheet.get("facts", []):
					var line := str(raw)
					if line.find(trophy_nm) < 0:
						continue
					for named_zone in _zones_named_in(line):
						t.assert_eq(named_zone, zone_id,
							"%s %s fact places trophy '%s' (home: %s) in another water '%s': '%s'" % [
								npc_id, season_id, trophy_nm, zone_id, _zone_name(named_zone), line])
	_reset_season()


# --- Contract 5: the most-valuable-fish answer is true for the current data. ---

func test_most_valuable_fish_is_true_for_current_data(t) -> void:
	var fs := _autoload("FactSheet")
	var game := _autoload("Game")
	t.assert_true(fs != null and game != null, "FactSheet/Game autoload missing")
	if fs == null or game == null:
		return
	_clear_journal()
	var sp := _species()
	var prices: Array = (game as Node).get("tuning").get("economy_tier_base_prices", [])
	t.assert_true(not prices.is_empty(), "tuning must define economy_tier_base_prices")
	if prices.is_empty():
		return
	# Highest tier across every water; a trophy at that tier wins ties.
	var max_tier := 0
	var any_trophy_at_max := false
	for zone_id in ALL_ZONES:
		for sid in _allowed_species_ids(zone_id):
			var s: Dictionary = sp.get(str(sid), {})
			var tier := int(s.get("tier", 0))
			if tier > max_tier:
				max_tier = tier
				any_trophy_at_max = bool(s.get("trophy", false))
			elif tier == max_tier and bool(s.get("trophy", false)):
				any_trophy_at_max = true
	for npc_id in NPC_IDS:
		var sheet := _build_sheet(npc_id, "spring")
		var mvf: Dictionary = sheet.get("most_valuable_fish", {}) as Dictionary
		t.assert_true(not mvf.is_empty(), "%s sheet must expose most_valuable_fish" % npc_id)
		if mvf.is_empty():
			continue
		var nm := str(mvf.get("name", ""))
		var tier := int(mvf.get("tier", -1))
		var price := int(mvf.get("price", -1))
		# The named fish must exist in the data with that tier...
		var found_id := ""
		for sp_id in sp.keys():
			if str((sp[sp_id] as Dictionary).get("name", "")) == nm:
				found_id = str(sp_id)
				break
		t.assert_true(found_id != "", "%s most-valuable fish '%s' must exist in species data" % [npc_id, nm])
		if found_id == "":
			continue
		var s: Dictionary = sp[found_id]
		t.assert_eq(int(s.get("tier", -1)), tier, "%s most-valuable tier must match data" % npc_id)
		# ...and it must live in at least one water.
		var lives := false
		for zone_id in ALL_ZONES:
			if _allowed_species_ids(zone_id).has(found_id):
				lives = true
				break
		t.assert_true(lives, "%s most-valuable fish '%s' must live in some water" % [npc_id, nm])
		# Tier and trophy-ness must match the documented rule: highest tier
		# across the valley, trophies at that tier win.
		t.assert_eq(tier, max_tier, "%s most-valuable fish must be the highest tier (%d) in the data" % [npc_id, max_tier])
		if any_trophy_at_max:
			t.assert_true(bool(s.get("trophy", false)),
				"%s most-valuable fish must be a trophy at the highest tier" % npc_id)
		# Price follows the market rule (Economy.tier_price) for that fish.
		var expect_price := int(ECONOMY.tier_price(tier, bool(s.get("trophy", false)), prices))
		t.assert_eq(price, expect_price, "%s most-valuable price must follow Economy.tier_price" % npc_id)
		# The fact line and the structured dict must agree.
		var line_ok := false
		for raw in sheet.get("facts", []):
			var line := str(raw)
			if line.begins_with("The most valuable fish in the valley: ") \
					and line.find(nm) >= 0 and line.find(str(price)) >= 0:
				line_ok = true
				break
		t.assert_true(line_ok, "%s facts must carry a most-valuable-fish line for '%s' at %d coins" % [npc_id, nm, price])
	_reset_season()
extends RefCounted
# Failing tests: trophy fish sell one tier up (docs/design/2026-12-16-trophy-price.md).
# Species with trophy:true in data/species.json price at the base price of tier+1,
# clamped to economy_tier_base_prices; everything else (size factor, Modifiers,
# release bounty = 35% of sell price) is unchanged. Economy.base_price(species_id)
# is the one rule, and the FactSheet's most-valuable-fish line must agree with it.
# Red now, green after the implementation job. No await anywhere; new APIs are
# reached via has_method so a missing method FAILS instead of raising a script
# error. State touched (Modifiers entries) is restored.


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _species() -> Array:
	var d := DataLoader.load_json("res://data/species.json") as Dictionary
	return d.get("species", [])


func _species_by_id() -> Dictionary:
	var out: Dictionary = {}
	for raw in _species():
		if typeof(raw) == TYPE_DICTIONARY:
			var sp := raw as Dictionary
			out[str(sp.get("id", ""))] = sp
	return out


# Backup/clear/restore of Modifiers so sell_price assertions run with no
# active modifiers (the existing economy tests assume a neutral Modifiers).
func _modifiers_backup() -> Array:
	var mods := _autoload("Modifiers")
	if mods == null:
		return []
	var saved: Array = mods.get("_entries").duplicate(true)
	mods.clear()
	return saved


func _modifiers_restore(saved: Array) -> void:
	var mods := _autoload("Modifiers")
	if mods == null:
		return
	mods.clear()
	for raw in saved:
		mods.add(str(raw.get("source_id", "")), str(raw.get("stat", "")),
				str(raw.get("op", "")), float(raw.get("value", 0.0)))


# A fish dictionary at a fraction of the species max length, from species.json.
func _fish_at(fish_id: String, frac_of_max: float) -> Dictionary:
	var sp: Dictionary = _species_by_id().get(fish_id, {})
	return {
		"species_id": fish_id,
		"name": str(sp.get("name", "")),
		"tier": int(sp.get("tier", 1)),
		"length_cm": float(sp.get("max_cm", 30.0)) * frac_of_max,
		"trophy": bool(sp.get("trophy", false)),
	}


func _joined(sheet: Dictionary) -> String:
	var parts: Array[String] = []
	for f in sheet.get("facts", []):
		parts.append(str(f))
	return "\n".join(parts)


# --- Economy.base_price: trophy species price one tier up ----------------------

# Economy.base_price(species_id) must exist and return the trophy prices:
# Golden Pond Koi (tier 4) -> 320, Old Cedar Char (tier 3) -> 140; non-trophy
# fish keep their own tier (Ito tier 4 -> 140, Minnow tier 1 -> 10).
func test_base_price_trophy_priced_one_tier_up(t) -> void:
	var eco := _autoload("Economy")
	if eco == null:
		t.assert_true(false, "Economy autoload missing")
		return
	if not eco.has_method("base_price"):
		t.assert_true(false, "Economy.base_price(species_id) must exist")
		return
	var by_id := _species_by_id()
	var char_id := ""
	for sp_id in by_id.keys():
		var sp := by_id[sp_id] as Dictionary
		if bool(sp.get("trophy", false)) and int(sp.get("tier", 0)) == 3:
			char_id = str(sp_id)
	t.assert_true(char_id != "", "species.json must have a trophy tier-3 species (Old Cedar Char)")
	var cases: Array = [
		["fish_koi_trophy_t4", 320],
		[char_id, 140],
		["fish_ito_t4", 140],
		["fish_minnow_t1", 10],
	]
	for case in cases:
		var expected: Variant = case[1]
		if str(case[0]) == "" or not eco.has_method("base_price"):
			continue
		t.assert_eq(int(eco.call("base_price", str(case[0]))), int(expected),
				"Economy.base_price('%s')" % str(case[0]))


# --- Economy.sell_price keeps size factor and tiers through the new base -------

# A Golden Pond Koi at max_cm sells for its tier+1 base (320); at half max_cm
# the size factor halves it (160). An Ito at max_cm keeps tier 4 (140).
func test_sell_price_uses_base_price(t) -> void:
	var eco := _autoload("Economy")
	if eco == null or not eco.has_method("sell_price"):
		t.assert_true(false, "Economy.sell_price(fish) must exist")
		return
	var saved := _modifiers_backup()
	t.assert_eq(int(eco.sell_price(_fish_at("fish_koi_trophy_t4", 1.0))), 320,
			"koi at max_cm must sell at base 320 (tier 4 one tier up)")
	t.assert_eq(int(eco.sell_price(_fish_at("fish_koi_trophy_t4", 0.5))), 160,
			"koi at half max_cm must sell at 160 (half of base 320)")
	t.assert_eq(int(eco.sell_price(_fish_at("fish_ito_t4", 1.0))), 140,
			"non-trophy ito at max_cm must keep its tier-4 base 140")
	_modifiers_restore(saved)


# --- Economy.release_bounty: 35 % of the NEW sell price -------------------------

# The koi release bounty is round(base * 0.35) = 112 on the tier-up base.
func test_release_bounty_on_tier_up_price(t) -> void:
	var eco := _autoload("Economy")
	if eco == null or not eco.has_method("release_bounty"):
		t.assert_true(false, "Economy.release_bounty(fish) must exist")
		return
	var saved := _modifiers_backup()
	t.assert_eq(int(eco.release_bounty(_fish_at("fish_koi_trophy_t4", 1.0))),
			roundi(320.0 * 0.35),
			"koi release bounty must be 35%% of the tier-up sell price (112)")
	_modifiers_restore(saved)


# --- FactSheet agrees with the market -------------------------------------------

# The most-valuable-fish line prices that fish at exactly Economy.base_price of
# the species it names, so the fact sheet can never contradict the market.
func test_factsheet_most_valuable_fish_matches_base_price(t) -> void:
	var fs := _autoload("FactSheet")
	var eco := _autoload("Economy")
	if fs == null or eco == null:
		t.assert_true(false, "FactSheet/Economy autoload missing")
		return
	if not fs.has_method("build") or not eco.has_method("base_price"):
		t.assert_true(false, "FactSheet.build / Economy.base_price must exist")
		return
	var sheet: Dictionary = fs.build("fishmonger", "free")
	var names_to_ids: Dictionary = {}
	for sp_id in _species_by_id().keys():
		names_to_ids[str((_species_by_id()[sp_id] as Dictionary).get("name", ""))] = str(sp_id)
	var best_line := ""
	for f in sheet.get("facts", []):
		var line := str(f)
		if line.to_lower().contains("most valuable fish"):
			best_line = line
			break
	t.assert_true(best_line != "", "fishmonger facts must have a most-valuable-fish line, got:\n%s" % _joined(sheet))
	if best_line == "":
		return
	var fish_name := ""
	var head := best_line.split(":")
	if head.size() >= 2:
		fish_name = str(head[-1]).strip_edges()
		if fish_name.contains(" ("):
			fish_name = fish_name.substr(0, fish_name.find(" ("))
	var sp_id := str(names_to_ids.get(fish_name, ""))
	t.assert_true(sp_id != "", "most-valuable-fish line must name a known species, got '%s'" % fish_name)
	if sp_id == "":
		return
	t.assert_eq(int(eco.call("base_price", sp_id)), 320,
			"sanity: the most-valuable fish base price must be 320")
	# The price stated on the line must be the market's base price for that fish.
	var price_token := -1
	for tok in best_line.replace(".", " ").split(" "):
		if tok.is_valid_int() and int(tok) >= 10:
			price_token = int(tok)
	t.assert_true(price_token >= 0, "most-valuable-fish line must state its price, got '%s'" % best_line)
	if price_token >= 0:
		t.assert_eq(price_token, int(eco.call("base_price", sp_id)),
				"most-valuable-fish price must equal Economy.base_price('%s')" % sp_id)


# One fact says trophy fish "sell one tier up" and names every trophy species
# from data/species.json (Golden Pond Koi, Old Cedar Char).
func test_factsheet_states_sell_one_tier_up_with_trophy_names(t) -> void:
	var fs := _autoload("FactSheet")
	if fs == null or not fs.has_method("build"):
		t.assert_true(false, "FactSheet.build(npc_id, kind) must exist")
		return
	var sheet: Dictionary = fs.build("fishmonger", "free")
	var trophy_names: Array[String] = []
	for sp_id in _species_by_id().keys():
		var sp := _species_by_id()[sp_id] as Dictionary
		if bool(sp.get("trophy", false)):
			trophy_names.append(str(sp.get("name", "")))
	t.assert_true(trophy_names.size() >= 2, "species.json must have the two trophy species")
	var found := false
	for f in sheet.get("facts", []):
		var line := str(f)
		if not line.to_lower().contains("sell one tier up"):
			continue
		var names_ok := true
		for nm in trophy_names:
			if line.find(nm) < 0:
				names_ok = false
				break
		if names_ok:
			found = true
			break
	t.assert_true(found,
			"a fishmonger fact must say trophy fish sell one tier up and name %s; facts were:\n%s" % [
				str(trophy_names), _joined(sheet)])
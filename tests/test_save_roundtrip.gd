extends RefCounted
# Save round-trip: push state into EVERY persisted system, write a real save
# file into a throwaway save dir (TENKARA_SAVE_DIR override in Save), reset
# everything, load it back and compare. Any system that does not survive the
# round trip fails here. Placeholder ids only; all values come from data/.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const Recipes := preload("res://game/scripts/features/recipes.gd")
const LoadoutsPresets := preload("res://game/scripts/features/loadouts.gd")
const MealBuffss := preload("res://game/scripts/features/meal_buffs.gd")
const FlyTying := preload("res://game/scripts/features/fly_tying.gd")
const Pets := preload("res://game/scripts/features/pets.gd")
const Outfits := preload("res://game/scripts/features/outfits.gd")
const Museum := preload("res://game/scripts/features/museum.gd")
const CatchRecords := preload("res://game/scripts/features/catch_records.gd")
const Spooking := preload("res://game/scripts/features/spooking.gd")
const CarryGear := preload("res://game/scripts/features/carry_gear.gd")

const DEFAULT_OWNED: Array[String] = ["rod_bamboo_t1", "line_level_t1", "tippet_4x_t1", "fly_kebari_t1"]

const BACKUP_SLOTS: Array[int] = [0, 1]
const BACKUP_SUFFIXES: Array[String] = ["", ".bak", ".tmp"]

var _tmp_dir := ""
var _old_xdg := ""
## Backups of the real slot files, taken before the first write of the test
## and restored in _cleanup(): user:// is resolved once at startup and may not
## follow the XDG switch, so the suite must put whatever it finds in the real
## folder back — never erase a player's save.
var _save_backups: Dictionary = {}


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node(node_name) if r.has_node(node_name) else null


## Point user:// at a throwaway XDG_DATA_HOME (the brief's temp data dir) so
## the real save slot is safe: save files land in the real
## user://save_0.json, just under the temp root. Backs the real slot files up
## FIRST: whatever lands in the real folder (if user:// ignores the switch)
## gets restored by _cleanup().
func _switch_to_temp_user_dir() -> void:
	_backup_real_saves()
	_old_xdg = OS.get_environment("XDG_DATA_HOME")
	_tmp_dir = OS.get_temp_dir().path_join("tenkara_save_rt_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(_tmp_dir)
	OS.set_environment("XDG_DATA_HOME", _tmp_dir)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://"))


func _cleanup() -> void:
	OS.set_environment("XDG_DATA_HOME", _old_xdg)
	if _tmp_dir != "" and DirAccess.dir_exists_absolute(_tmp_dir):
		_rmdir_recursive(_tmp_dir)
	_tmp_dir = ""
	# user:// may not follow the XDG switch (it is resolved once), so this
	# test's leftovers may be sitting in the real folder: restore the files
	# backed up before the test (deleting leftovers, then rewriting the
	# backups). A blind delete here would erase a player's real save.
	_restore_real_saves()


## Capture the real slot files before the first write of the test.
func _backup_real_saves() -> void:
	_save_backups.clear()
	for s in BACKUP_SLOTS:
		for suffix in BACKUP_SUFFIXES:
			var p := "user://save_%d.json%s" % [s, suffix]
			if FileAccess.file_exists(p):
				_save_backups[p] = FileAccess.get_file_as_string(p)


## Delete the slot leftovers and put the pre-test files back (the
## test_save_slot.gd pattern): the suite never erases what it found.
func _restore_real_saves() -> void:
	for s in BACKUP_SLOTS:
		for suffix in BACKUP_SUFFIXES:
			var p := "user://save_%d.json%s" % [s, suffix]
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	for p in _save_backups.keys():
		var f := FileAccess.open(str(p), FileAccess.WRITE)
		if f != null:
			f.store_string(str(_save_backups[p]))
			f.close()


## Recursive delete without DirAccess.remove_recursive (not available here).
func _rmdir_recursive(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	d.list_dir_begin()
	var fname := d.get_next()
	while fname != "":
		var full := path.path_join(fname)
		if d.current_is_dir():
			_rmdir_recursive(full)
		else:
			d.remove(full)
		fname = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(path)


## Wipe every persisted system back to a fresh-game state.
func _reset_all(game: Node) -> void:
	FeatureStore.clear()
	game.money = 0
	game.owned_items.clear()
	for id in DEFAULT_OWNED:
		game.owned_items.append(id)
	game.loadouts.clear()
	game.loadouts.append(Loadout.new())
	game.active_loadout_index = 0
	game.journal = {}
	game.populations = {}
	game.assists = {"relaxed_cast": false, "show_tension_meter": true, "auto_strike": false}
	game.current_area_id = ""
	var creel := _autoload("Creel")
	if creel != null:
		creel.call("clear")
	var clock := _autoload("Clock")
	if clock != null:
		clock.hour = 6.5
		clock.day = 1
		clock.season_index = 0
		clock.season_id = "spring"
	var eco := _autoload("Ecology")
	if eco != null:
		eco.call("reset")
	var economy := _autoload("Economy")
	if economy != null:
		economy.sold_today.clear()
		economy.yesterday_sold.clear()
	var mods := _autoload("Modifiers")
	if mods != null:
		# Only the sources this test adds: the equip_* entries belong to the
		# startup sync and are re-synced below after the loadout reset.
		mods.remove("meal")
		mods.remove("carry_gear")
	game.call("sync_loadout_modifiers")


## One test: every system survives save -> temp file -> reset -> load.
func test_every_system_survives_save_load(t) -> void:
	var game := _autoload("Game")
	var save := _autoload("Save")
	var creel := _autoload("Creel")
	var clock := _autoload("Clock")
	var eco := _autoload("Ecology")
	var economy := _autoload("Economy")
	var mods := _autoload("Modifiers")
	if game == null or save == null or creel == null or clock == null or eco == null or economy == null or mods == null:
		t.assert_true(false, "Game/Save/Creel/Clock/Ecology/Economy/Modifiers autoloads missing")
		return
	_switch_to_temp_user_dir()
	# Start from a clean slate too: never depend on earlier suite files.
	_reset_all(game)

	# ---- push state into every system ------------------------------------
	game.money = 4321
	for id in ["gear_creel_kaya", "gear_vest_waxed", "rod_carbon_t2", "fly_caddis_t2"]:
		if not game.owned_items.has(id):
			game.owned_items.append(id)
	game.journal = {"trip_notes": "held"}
	game.populations = {"stream2_fish_iwana_t1": 3}
	game.assists["relaxed_cast"] = true
	game.assists["auto_strike"] = true
	game.current_area_id = "stream2"
	eco.call("set_present_area", "stream2")
	# Ecology stock: keep one fish down so the round trip has a changed value.
	eco.call("keep", "stream2", "fish_iwana_t1", 1.0)
	var stock_before: float = eco.call("stock", "stream2", "fish_iwana_t1")
	# Clock: season/day/hour.
	clock.hour = 18.25
	clock.day = 3
	clock.season_index = 1
	clock.season_id = "summer"
	# Economy sales list.
	economy.sold_today.append("fish_iwana_t1")
	# Equipped gear through the one equip path.
	var eq: Dictionary = game.call("equip_item", "rod_carbon_t2")
	t.assert_true(bool(eq.get("ok", false)), "setup: equip rod_carbon_t2")
	# A second loadout + active index.
	game.loadouts.append(Loadout.new("rod_master_t3", "line_level_t1", "tippet_4x_t1", "fly_kebari_t1"))
	game.active_loadout_index = 1
	# Loadout presets (FeatureStore section).
	LoadoutsPresets.save_preset(FeatureStore.section("loadouts_presets"), 0,
			{"rod_id": "rod_bamboo_t1", "line_id": "line_level_t1", "tippet_id": "tippet_4x_t1", "fly_or_bait_id": "fly_kebari_t1"})
	# Recipes (inn section).
	var rec_state := FeatureStore.section("inn_recipes")
	var bought: Dictionary = Recipes.buy_recipe(rec_state, "shioyaki", float(game.money))
	t.assert_true(bool(bought.get("ok", false)), "setup: buy recipe shioyaki")
	# Meal (modifiers source "meal" on carry_capacity).
	var meal_res: Dictionary = MealBuffss.apply_meal(FeatureStore.section("meal"),
			{"name": "test meal", "mods": [{"stat": "carry_capacity", "op": "add", "value": 2.0}]}, mods)
	t.assert_true(bool(meal_res.get("ok", false)), "setup: apply meal")
	# Insects + tied flies (shared "insects" section: counts at ["insects"], flies at ["flies"]).
	var bug_state := FeatureStore.section("insects")
	bug_state["insects"] = {"caddis": 3, "midge": 2, "bwo": 2}
	var tied: Dictionary = FlyTying.tie(bug_state, "fly_bwo_t1")
	t.assert_true(bool(tied.get("ok", false)), "setup: tie fly_bwo_t1")
	# Pets + names.
	var pet_state := FeatureStore.section("pets")
	var pet_buy: Dictionary = Pets.buy(pet_state, "corgi", float(game.money), Museum.unlocked_pets(FeatureStore.section("museum")))
	t.assert_true(bool(pet_buy.get("ok", false)), "setup: buy corgi")
	Pets.set_active(pet_state, "corgi")
	Pets.rename(pet_state, "corgi", "Sir Wag")
	# Outfits.
	var outfit_state := FeatureStore.section("outfits")
	outfit_state["money"] = 1000
	t.assert_true(Outfits.buy(outfit_state, "hat_straw_t1"), "setup: buy hat_straw_t1")
	t.assert_true(Outfits.equip(outfit_state, "hat_straw_t1"), "setup: equip hat_straw_t1")
	# Museum: three donations unlock the tanuki milestone.
	var museum_state := FeatureStore.section("museum")
	Museum.donate(museum_state, "fish_iwana_t1", 25.0)
	Museum.donate(museum_state, "fish_ayu_t1", 18.0)
	Museum.donate(museum_state, "fish_yamame_t2", 30.0)
	# Catch records.
	var recs := FeatureStore.section("records")
	CatchRecords.record(recs, "fish_iwana_t1", 22.5)
	CatchRecords.record(recs, "fish_iwana_t1", 19.0)
	# Spooking.
	var spook_now := Time.get_ticks_msec() / 1000.0
	Spooking.apply(FeatureStore.section("spook"), "lane_a", "run", 0.5, spook_now)
	# Creel contents.
	creel.call("add", {"species_id": "fish_iwana_t1", "length_cm": 22.5, "tier": 1})
	creel.call("add", {"species_id": "fish_ayu_t1", "length_cm": 18.0, "tier": 1})
	# Carry gear + meal must already raise capacity live; the bonuses come from
	# data/items.json through CarryGear's cached gear records (no hard-coding).
	var base_cap := int(roundf(float(game.tuning.get("creel_base_capacity", 8.0))))
	var best_creel := 0.0
	var best_vest := 0.0
	for row in CarryGear.gear_items():
		var d := row as Dictionary
		if not game.owned_items.has(str(d.get("id", ""))):
			continue
		match str(d.get("slot", "")):
			"creel":
				best_creel = maxf(best_creel, float(d.get("carry_bonus", 0.0)))
			"vest":
				best_vest = maxf(best_vest, float(d.get("carry_bonus", 0.0)))
	var expect_cap := int(roundf(base_cap + best_creel + best_vest + 2.0))
	t.assert_eq(creel.call("capacity"), expect_cap, "live capacity = base + creel + vest + meal")

	# ---- write a real save file, reset, load, compare ---------------------
	var snap: Dictionary = game.serialize_state()
	t.assert_true(save.call("write", 0, snap), "setup: Save.write(0) succeeds")
	var save_file := ProjectSettings.globalize_path("user://save_0.json")
	t.assert_true(save.call("slot_path", 0) == "user://save_0.json", "slot path is the real user:// path")
	t.assert_true(FileAccess.file_exists(save_file), "real save file written at user://save_0.json under the temp XDG_DATA_HOME")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_file))
	t.assert_true(parsed is Dictionary and int((parsed as Dictionary).get("version", 0)) == int(save.CURRENT_VERSION),
			"save file is versioned JSON")
	var stock_saved: float = float(((snap.get("ecology", {}) as Dictionary).get("stocks", {}) as Dictionary)
			.get("stream", {}).get("fish_iwana_t1", -1.0))
	t.assert_near(stock_saved, stock_before, 0.0001, "snapshot carries the kept stock")

	_reset_all(game)
	t.assert_eq(creel.call("count"), 0, "reset: creel emptied")
	t.assert_eq(game.money, 0, "reset: money wiped")
	t.assert_true(FeatureStore.to_dict().is_empty(), "reset: feature store wiped")

	var loaded: Dictionary = save.call("read", 0)
	t.assert_true(not loaded.is_empty(), "Save.read returns the save")
	game.call("apply_state", loaded)

	# Coins / owned gear / equipped / loadouts.
	t.assert_eq(game.money, 4321, "money survives")
	t.assert_eq(game.owned_items, ["rod_bamboo_t1", "line_level_t1", "tippet_4x_t1", "fly_kebari_t1",
			"gear_creel_kaya", "gear_vest_waxed", "rod_carbon_t2", "fly_caddis_t2"], "owned_items survive")
	t.assert_eq(game.loadouts.size(), 2, "both loadouts survive")
	t.assert_eq(game.loadouts[1].rod_id, "rod_master_t3", "second loadout survives")
	t.assert_eq(game.active_loadout_index, 1, "active loadout index survives")
	t.assert_eq(game.loadouts[0].rod_id, "rod_carbon_t2", "equipped rod survives")
	# Loadout presets.
	var preset: Dictionary = LoadoutsPresets.get_preset(FeatureStore.section("loadouts_presets"), 0)
	t.assert_eq(preset.get("rod_id", ""), "rod_bamboo_t1", "loadout preset survives")
	# Recipes.
	t.assert_true(Recipes.is_known(FeatureStore.section("inn_recipes"), "shioyaki"), "recipe survives")
	# Meal: record + live modifier.
	t.assert_true(MealBuffss.is_active(FeatureStore.section("meal")), "meal record survives")
	t.assert_near(float(mods.get_stat("carry_capacity", 0.0)), 10.0, 0.001, "meal modifier re-applied after load")
	# Insects + tied flies.
	var bugs: Dictionary = FeatureStore.section("insects")
	t.assert_eq(int((bugs.get("insects", {}) as Dictionary).get("caddis", 0)), 3, "insect counts survive")
	t.assert_eq(int((bugs.get("flies", {}) as Dictionary).get("fly_bwo_t1", 0)), 1, "tied fly survives")
	# Pets + names.
	var pets: Dictionary = FeatureStore.section("pets")
	t.assert_eq(pets.get("pets", []), ["corgi"], "owned pet survives")
	t.assert_eq(str(pets.get("active_pet", "")), "corgi", "active pet survives")
	t.assert_eq((pets.get("pet_names", {}) as Dictionary).get("corgi", ""), "Sir Wag", "pet name survives")
	# Outfits.
	var outfits: Dictionary = FeatureStore.section("outfits")
	t.assert_eq(outfits.get("owned_outfits", []), ["hat_straw_t1"], "owned outfit survives")
	t.assert_eq((outfits.get("outfits", {}) as Dictionary).get("hat", ""), "hat_straw_t1", "equipped outfit survives")
	# Museum.
	var museum: Dictionary = FeatureStore.section("museum")
	t.assert_eq(Museum.donated_count(museum), 3, "museum donations survive")
	t.assert_near(Museum.best_cm(museum, "fish_iwana_t1"), 25.0, 0.001, "museum best length survives")
	t.assert_true(Museum.unlocked_pets(museum).has("tanuki"), "museum milestone pet survives")
	# Catch records.
	t.assert_eq(CatchRecords.count(recs_after_load(recs), "fish_iwana_t1"), 2, "catch counts survive")
	t.assert_near(CatchRecords.biggest(recs_after_load(recs), "fish_iwana_t1"), 22.5, 0.001, "catch biggest survives")
	# Spooking.
	t.assert_true(Spooking.multiplier(FeatureStore.section("spook"), "lane_a", spook_now) < 1.0,
			"spooking wariness survives")
	# Season/day/hour.
	t.assert_near(clock.hour, 18.25, 0.001, "hour survives")
	t.assert_eq(clock.day, 3, "day survives")
	t.assert_eq(clock.season_id, "summer", "season survives")
	# Ecology stock + present area.
	t.assert_near(eco.call("stock", "stream2", "fish_iwana_t1"), stock_before, 0.0001, "ecology stock survives")
	t.assert_eq(str(eco.get("_present_area")), "stream2", "ecology present area survives")
	# Economy sales list.
	t.assert_eq(economy.sold_today, ["fish_iwana_t1"], "economy sold_today survives")
	# Assists.
	t.assert_eq(bool(game.assists.get("relaxed_cast", false)), true, "assist relaxed_cast survives")
	t.assert_eq(bool(game.assists.get("auto_strike", false)), true, "assist auto_strike survives")
	# Current area.
	t.assert_eq(game.current_area_id, "stream2", "current area survives")
	# Carry gear capacity re-applied (gear + meal back on the stat).
	t.assert_eq(creel.call("capacity"), expect_cap, "carry gear capacity survives")
	# Creel contents.
	var creel_items: Array = creel.call("items")
	t.assert_eq(creel_items.size(), 2, "creel fish survive the round trip")
	if creel_items.size() == 2:
		t.assert_eq(str((creel_items[0] as Dictionary).get("species_id", "")), "fish_iwana_t1", "creel fish 0 survives")
		t.assert_near(float((creel_items[1] as Dictionary).get("length_cm", 0.0)), 18.0, 0.001, "creel fish 1 length survives")
	# Journal / populations / world seed / whole feature store blob.
	t.assert_true(_same(game.journal, {"trip_notes": "held"}), "journal survives")
	t.assert_true(_same(game.populations, {"stream2_fish_iwana_t1": 3}), "populations survive")
	t.assert_eq(game.world_seed, int(snap.get("world_seed", -1)), "world seed survives")
	t.assert_true(_same(FeatureStore.to_dict(), snap.get("features", {})), "whole feature store survives")

	# Leave no state behind for later tests (the suite runs in one process).
	_reset_all(game)
	_cleanup()


## JSON-round-trip equality: numbers compare loosely (3 == 3.0 after a
## serialize/parse cycle), strings/bools/containers compare structurally.
func _same(a: Variant, b: Variant) -> bool:
	if a is Dictionary and b is Dictionary:
		var da := a as Dictionary
		var db := b as Dictionary
		if da.size() != db.size():
			return false
		for k in da.keys():
			if not db.has(k) or not _same(da[k], db[k]):
				return false
		return true
	if a is Array and b is Array:
		var aa := a as Array
		var ab := b as Array
		if aa.size() != ab.size():
			return false
		for i in aa.size():
			if not _same(aa[i], ab[i]):
				return false
		return true
	if (a is int or a is float) and (b is int or b is float):
		return is_equal_approx(float(a), float(b))
	return a == b


## The records section object is replaced by FeatureStore.from_dict on load;
## re-fetch it so the comparison reads the post-load store.
func recs_after_load(_old: Dictionary) -> Dictionary:
	return FeatureStore.section("records")
extends RefCounted
# Idle loop vs DESIGN idle rules and the newer systems (test-first: red until
# idle.gd learns seasons, the loadout fly, catch records and creel-full
# auto-release). DESIGN "Core loop": idle fishes at ~1/3 the active bite rate,
# fish up to ~40% of species max size, no trophies, creel limit applies, default
# keep, stock effect 1/4, and idle NEVER out-earns active play (proven per
# season by simulation below). Newer systems idle must not ignore:
#   - four seasons: only species with a nonzero bite weight in the current
#     Clock season are fished (data/species.json bite.season);
#   - loadout fly: idle fish carry Game.active_loadout.fly_or_bait_id;
#   - catch records: idle fish land in CatchRecords (FeatureStore "records");
#   - carry gear + meal buffs: Modifiers stats carry_capacity / idle_rate_mul
#     move the creel cap and the idle rate;
#   - creel full: auto-release with a message, never a stuck state.
# All autoload state the tests touch is restored.


const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const CatchRecords := preload("res://game/scripts/features/catch_records.gd")
const IDLE_LANE := "deep_pool"
const IDLE_AREA := "stream2"
# Tier <= 2 non-trophy species with a zero winter bite weight (absent in winter).
const WINTER_ABSENT := ["fish_ayu_t1", "fish_kajika_t1", "fish_minnow_t1", "fish_bluegill_t2"]


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _node(node_name: String) -> Node:
	var r := _root()
	return r.get_node(node_name) if r.has_node(node_name) else null


func _idle() -> Node:
	return _node("Idle")


func _species_rows() -> Array:
	var d: Dictionary = DataLoader.load_dict("res://data/species.json", ["species"])
	return d.get("species", [])


func _pool_for_season(season: String) -> Array:
	# The species the DESIGN idle pool may fish in a season: tier <= 2, no
	# trophy, and a mean bite.season weight > 0 for that season.
	var out: Array = []
	for raw in _species_rows():
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var sp := raw as Dictionary
		if bool(sp.get("trophy", false)) or int(sp.get("tier", 1)) > 2:
			continue
		var bite: Variant = sp.get("bite", {})
		if typeof(bite) != TYPE_DICTIONARY:
			continue
		var row: Variant = (bite as Dictionary).get("season", {}).get(season, null)
		if typeof(row) != TYPE_ARRAY or (row as Array).is_empty():
			continue
		var total := 0.0
		for v in (row as Array):
			total += float(v)
		if total > 0.0:
			out.append(sp)
	return out


## Run the idle node for p_seconds of game time at 5 s steps, collecting fish.
## The creel is cleared first so each run starts from an empty session.
func _run_idle(p_seconds: float) -> Array:
	var idle := _idle()
	var cr := _node("Creel")
	if cr != null:
		cr.clear()
	idle.start(IDLE_AREA, IDLE_LANE, "keep")
	var produced: Array = []
	var t := 0.0
	while t < p_seconds:
		var batch: Array = idle.tick(5.0)
		for f in batch:
			produced.append(f)
		t += 5.0
	return produced


func _restore_creel_and_ecology() -> void:
	var cr := _node("Creel")
	var eco := _node("Ecology")
	if cr != null:
		cr.clear()
	if eco != null and eco.has_method("from_dict"):
		eco.from_dict(_eco_backup)
	_eco_backup = {}


var _eco_backup: Dictionary = {}


func _backup_ecology() -> void:
	var eco := _node("Ecology")
	_eco_backup = eco.to_dict() if eco != null and eco.has_method("to_dict") else {}


# The idle fly is the loadout's current fly, not a hard-coded one (DESIGN:
# "the camp chair fishes for you with the current fly"). Red while idle.gd
# stamps "fly_kebari_t1" no matter what the loadout says.
func test_idle_uses_loadout_fly(t) -> void:
	var g := _node("Game")
	var idle := _idle()
	t.assert_true(g != null and idle != null, "Game and Idle autoloads must exist")
	if g == null or idle == null:
		return
	var prev_fly: String = str(g.active_loadout.fly_or_bait_id)
	g.active_loadout.fly_or_bait_id = "fly_futsuu_kebari"
	_backup_ecology()
	var produced: Array = _run_idle(600.0)
	t.assert_true(not produced.is_empty(), "idle must produce at least one fish in 10 minutes")
	if not produced.is_empty():
		t.assert_eq(str((produced[0] as Dictionary).get("fly_id", "")), "fly_futsuu_kebari",
				"idle fish must carry the loadout fly")
	g.active_loadout.fly_or_bait_id = prev_fly
	idle.stop()
	_restore_creel_and_ecology()


# Idle keeps land in CatchRecords (FeatureStore "records"), the same store the
# notebook and NPC facts read. Red while idle.gd records nothing.
func test_idle_records_catches(t) -> void:
	var idle := _idle()
	t.assert_true(idle != null, "Idle autoload must exist")
	if idle == null:
		return
	FeatureStore.clear()
	_backup_ecology()
	var produced: Array = _run_idle(600.0)
	t.assert_true(not produced.is_empty(), "idle must produce at least one fish in 10 minutes")
	if not produced.is_empty():
		var sid := str((produced[0] as Dictionary).get("species_id", ""))
		t.assert_true(CatchRecords.count(FeatureStore.section("records"), sid) >= 1,
				"idle keep must be recorded in CatchRecords (got 0 for %s)" % sid)
	FeatureStore.clear()
	idle.stop()
	_restore_creel_and_ecology()


# Season filter: in winter only species with a nonzero winter bite weight are
# fished (data/species.json). Red while idle.gd fishes every tier <= 2
# species year-round.
func test_idle_respects_season(t) -> void:
	var clk := _node("Clock")
	var idle := _idle()
	t.assert_true(clk != null and idle != null, "Clock and Idle autoloads must exist")
	if clk == null or idle == null:
		return
	var prev_season: String = str(clk.season_id)
	clk.season_id = "winter"
	_backup_ecology()
	var produced: Array = _run_idle(1800.0)
	t.assert_true(not produced.is_empty(), "winter must still fish (iwana/crucian/... bite in winter)")
	for f in produced:
		var sid := str((f as Dictionary).get("species_id", ""))
		t.assert_true(not WINTER_ABSENT.has(sid),
				"winter idle must not fish %s (zero winter bite weight)" % sid)
	clk.season_id = prev_season
	idle.stop()
	_restore_creel_and_ecology()


# Creel full: the chair auto-releases with a message and KEEPS fishing
# (DESIGN "Creel": full creel auto-releases with a message; never stuck).
# Red while idle.gd stops() on a full creel.
func test_idle_creel_full_auto_releases(t) -> void:
	var cr := _node("Creel")
	var idle := _idle()
	t.assert_true(cr != null and idle != null, "Creel and Idle autoloads must exist")
	if cr == null or idle == null:
		return
	_backup_ecology()
	var cap := int(cr.capacity())
	for _i in cap:
		cr.add({"species_id": "fish_iwana_t1", "length_cm": 10.0})
	t.assert_true(cr.is_full(), "test setup: creel must be full")
	idle.start(IDLE_AREA, IDLE_LANE, "keep")
	var produced: Array = []
	var tt := 0.0
	while tt < 600.0:
		var batch: Array = idle.tick(5.0)
		for f in batch:
			produced.append(f)
		tt += 5.0
	t.assert_true(bool(idle.active), "idle must not stop on a full creel (never stuck)")
	t.assert_eq(int(cr.count()), cap, "creel must stay at capacity while full")
	t.assert_true(str(cr.last_message) != "", "creel-full auto-release must set a message")
	idle.stop()
	_restore_creel_and_ecology()


# Carry gear rides the Modifiers carry_capacity stat: a bigger creel means the
# idle session keeps more fish before auto-releasing. Regression guard for the
# shared Creel path (carry_gear.gd).
func test_idle_carry_gear_capacity(t) -> void:
	var cr := _node("Creel")
	var mods := _node("Modifiers")
	var idle := _idle()
	t.assert_true(cr != null and mods != null and idle != null, "Creel, Modifiers and Idle must exist")
	if cr == null or mods == null or idle == null:
		return
	_backup_ecology()
	var base_cap := int(cr.capacity())
	mods.add("test_idle_carry", "carry_capacity", "add", 4.0)
	var produced: Array = _run_idle(2400.0)  # 30 min: more fish than the base creel holds
	t.assert_true(int(cr.capacity()) == base_cap + 4, "carry gear stat must raise the creel capacity")
	t.assert_true(cr.count() > base_cap,
			"idle keeps must fill past the base capacity with carry gear (count %d)" % int(cr.count()))
	mods.remove("test_idle_carry")
	idle.stop()
	_restore_creel_and_ecology()


# Meal buffs ride the Modifiers idle_rate_mul stat: a doubled stat doubles the
# effective idle rate. Regression guard (meal_buffs.gd registers on Modifiers).
func test_idle_meal_buff_scales_rate(t) -> void:
	var mods := _node("Modifiers")
	var idle := _idle()
	t.assert_true(mods != null and idle != null, "Modifiers and Idle must exist")
	if mods == null or idle == null:
		return
	var base := float(idle.effective_rate_per_min())
	mods.add("test_idle_meal", "idle_rate_mul", "mul", 2.0)
	var boosted := float(idle.effective_rate_per_min())
	mods.remove("test_idle_meal")
	t.assert_near(boosted, base * 2.0, 0.01, "a meal buff on idle_rate_mul must double the rate")


# The headline proof: for EVERY season, simulating the real Idle node for 8
# game hours never out-earns active play (DESIGN: "Idle fishing never
# out-earns active play"). Idle income = sell prices of fish that stayed in
# the creel; active income = active_bite_rate_per_min x 480 min x the mean
# price of a representative active fish (the 0.55 size-roll midpoint of the
# same seasonal pool). Red if idle ever out-earns active in any season.
func test_idle_never_out_earns_active_each_season(t) -> void:
	var clk := _node("Clock")
	var cr := _node("Creel")
	var econ := _node("Economy")
	var idle := _idle()
	t.assert_true(clk != null and cr != null and econ != null and idle != null,
			"Clock, Creel, Economy and Idle must exist")
	if clk == null or cr == null or econ == null or idle == null:
		return
	var tuning: Dictionary = DataLoader.load_tuning()
	var active_rate := float(tuning.get("active_bite_rate_per_min", 1.5))
	var ladder: Array = tuning.get("economy_tier_base_prices", [10, 25, 60, 140, 320])
	var minutes := 480.0
	var prev_season: String = str(clk.season_id)
	_backup_ecology()
	var seasons: Array = DataLoader.load_dict("res://data/seasons.json", ["seasons"]).get("seasons", [])
	t.assert_true(not (seasons as Array).is_empty(), "seasons.json must list seasons")
	for raw in seasons:
		var season := str((raw as Dictionary).get("id", ""))
		clk.season_id = season
		cr.clear()
		# Idle side: the real node, real tick loop, real sell prices.
		var produced: Array = _run_idle(minutes * 60.0)
		t.assert_true(not produced.is_empty(), "%s: idle must produce fish" % season)
		var idle_income := 0
		for f in cr.items():
			idle_income += int(econ.sell_price(f))
		# Active side: same seasonal pool, 0.55 size-roll midpoint lengths.
		var pool := _pool_for_season(season)
		var total_price := 0.0
		for sp in pool:
			var max_cm := maxf(1.0, float(sp.get("max_cm", 30.0)))
			var mid_len := float(sp.get("min_cm", 0.0)) + 0.55 * (max_cm - float(sp.get("min_cm", 0.0)))
			total_price += float(Economy.tier_price(int(sp.get("tier", 1)), false, ladder)) \
					* clampf(mid_len / max_cm, 0.2, 1.5)
		var active_income := active_rate * minutes * (total_price / float(maxi(1, pool.size())))
		t.assert_true(float(idle_income) < active_income,
				"%s: idle out-earned active (%d >= %.1f)" % [season, idle_income, active_income])
	clk.season_id = prev_season
	idle.stop()
	_restore_creel_and_ecology()
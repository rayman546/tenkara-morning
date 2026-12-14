extends RefCounted


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func test_release_raises_population(t) -> void:
	var eco := _autoload("Ecology")
	t.assert_true(eco != null, "Ecology autoload missing")
	if eco == null:
		return
	eco.reset()
	eco.keep("stream", "fish_iwana_t1")
	eco.keep("stream", "fish_iwana_t1")
	var before: float = eco.population("stream", "fish_iwana_t1")
	eco.release("stream", "fish_iwana_t1")
	var after: float = eco.population("stream", "fish_iwana_t1")
	t.assert_near(after, before + 1.0, 0.001, "release should add 1 to population")


func test_keep_lowers_population_never_below_floor(t) -> void:
	var eco := _autoload("Ecology")
	t.assert_true(eco != null, "Ecology autoload missing")
	if eco == null:
		return
	eco.reset()
	for i in range(100):
		eco.keep("stream", "fish_iwana_t1")
	var fl: float = eco.floor_value("stream", "fish_iwana_t1")
	t.assert_near(eco.population("stream", "fish_iwana_t1"), fl, 0.001, "population should clamp at floor")
	t.assert_true(fl >= 2.0, "floor must be above zero")


func test_bite_rate_positive_at_floor(t) -> void:
	var eco := _autoload("Ecology")
	t.assert_true(eco != null, "Ecology autoload missing")
	if eco == null:
		return
	eco.reset()
	for i in range(100):
		eco.keep("stream", "fish_iwana_t1")
	var mul: float = eco.bite_multiplier("stream", "fish_iwana_t1")
	t.assert_true(mul > 0.0 and mul >= 0.15, "bite multiplier at floor must be positive >= 0.15, got %s" % str(mul))


func test_spawning_capped(t) -> void:
	var eco := _autoload("Ecology")
	t.assert_true(eco != null, "Ecology autoload missing")
	if eco == null:
		return
	eco.reset()
	var cap: float = eco.capacity("stream", "fish_iwana_t1")
	for i in range(10):
		eco.keep("stream", "fish_iwana_t1")
	var mid: float = eco.population("stream", "fish_iwana_t1")
	eco.new_season("stream")
	var grown: float = eco.population("stream", "fish_iwana_t1")
	t.assert_true(grown > mid, "logistic spawning should grow mid-range population")
	for i in range(30):
		eco.new_season("stream")
	t.assert_true(eco.population("stream", "fish_iwana_t1") <= cap + 0.001, "population must never exceed cap")


func test_hatch_schedule_by_season_and_hour(t) -> void:
	var h := _autoload("Hatch")
	t.assert_true(h != null, "Hatch autoload missing")
	if h == null:
		return
	var sp_morn: Array = h.active("stream", "spring", 7.0)
	t.assert_true(sp_morn.has("bwo") and sp_morn.has("midge"), "spring morning hatch should have bwo and midge")
	var au_morn: Array = h.active("stream", "autumn", 7.0)
	t.assert_true(au_morn.has("bwo") and au_morn.has("stonefly"), "autumn morning hatch should have bwo and stonefly")
	t.assert_true(h.fly_matches("fly_bwo_t1", "bwo"), "fly_bwo_t1 matches bwo")
	t.assert_true(not h.fly_matches("fly_bwo_t1", "caddis"), "fly_bwo_t1 does not match caddis")


func test_hatch_check_matches_active(t) -> void:
	var h := _autoload("Hatch")
	var clk := _autoload("Clock")
	t.assert_true(h != null and clk != null, "Hatch/Clock autoload missing")
	if h == null or clk == null:
		return
	clk.season_id = "spring"
	clk.hour = 7.0
	var expected: Array = h.active("stream", "spring", 7.0)
	var inspected: Array = h.inspect("stream", "flip_rock")
	t.assert_eq(inspected, expected, "Hatch.inspect must match Hatch.active")
	t.assert_true(clk.hour > 7.0, "Hatch.inspect should advance clock")


func test_idle_rate_is_third_of_active(t) -> void:
	var idl := _autoload("Idle")
	var g := _autoload("Game")
	t.assert_true(idl != null and g != null, "Idle/Game autoload missing")
	if idl == null or g == null:
		return
	var active_rate: float = float(g.tuning.get("active_bite_rate_per_min", 1.5))
	t.assert_near(idl.effective_rate_per_min(), active_rate / 3.0, 0.01, "idle rate should be ~1/3 active")


func test_idle_size_cap_40pct(t) -> void:
	var idl := _autoload("Idle")
	t.assert_true(idl != null, "Idle autoload missing")
	if idl == null:
		return
	idl.start("stream", "boulder_pocket", "release")
	var caught: Array = idl.tick(600.0)
	t.assert_true(caught.size() >= 2, "idle 600s should produce >=2 fish")
	for f in caught:
		var sp_id: String = str(f.get("species_id", ""))
		var max_cm: float = idl.species_max_cm(sp_id)
		t.assert_true(float(f.get("length_cm", 999.0)) <= max_cm * 0.4 + 0.05, "idle fish size must be <= 40% of species max")
	idl.stop()


func test_idle_never_trophy(t) -> void:
	var idl := _autoload("Idle")
	t.assert_true(idl != null, "Idle autoload missing")
	if idl == null:
		return
	idl.start("stream", "boulder_pocket", "release")
	var caught: Array = idl.tick(1800.0)
	for f in caught:
		t.assert_true(not bool(f.get("trophy", false)), "idle must never produce trophy fish")
	idl.stop()


func test_idle_stops_when_creel_full(t) -> void:
	var idl := _autoload("Idle")
	var cr := _autoload("Creel")
	t.assert_true(idl != null and cr != null, "Idle/Creel autoload missing")
	if idl == null or cr == null:
		return
	cr.clear()
	var cap: int = cr.capacity()
	for i in range(cap - 1):
		cr.add({"species_id": "fish_iwana_t1", "name": "Iwana Char", "tier": 1, "length_cm": 18.0})
	idl.start("stream", "boulder_pocket", "keep")
	idl.tick(600.0)
	t.assert_true(cr.is_full(), "creel should fill")
	t.assert_true(not idl.active, "idle must stop when creel is full")
	cr.clear()


func test_full_creel_releases_hooked_fish(t) -> void:
	var cr := _autoload("Creel")
	var fsh := _autoload("Fishing")
	var eco := _autoload("Ecology")
	var g := _autoload("Game")
	t.assert_true(cr != null and fsh != null and eco != null and g != null, "Creel/Fishing/Ecology/Game autoload missing")
	if cr == null or fsh == null or eco == null or g == null:
		return
	g.load_area("stream2")  # the old "stream" area is retired; its ecology id stays "stream".
	cr.clear()
	eco.reset()
	eco.keep("stream", "fish_iwana_t1")
	var pop_before: float = eco.population("stream", "fish_iwana_t1")
	for i in range(cr.capacity()):
		cr.add({"species_id": "fish_iwana_t1", "name": "Iwana Char", "tier": 1, "length_cm": 18.0})
	fsh.reset()
	fsh.cast("boulder_pocket", 0.7)
	fsh.trigger_rise("fish_iwana_t1", false)
	fsh.strike()
	fsh.complete_net()
	fsh.resolve_catch(true)
	t.assert_eq(cr.count(), cr.capacity(), "full creel count must stay at capacity")
	t.assert_near(eco.population("stream", "fish_iwana_t1"), pop_before + 1.0, 0.001, "auto-released fish adds to population")
	t.assert_true(cr.last_message != "", "auto-release sets Creel.last_message")
	t.assert_eq(fsh.get_state(), "IDLE", "Fishing returns cleanly to IDLE")
	cr.clear()


func test_idle_never_outearns_active(t) -> void:
	var idl := _autoload("Idle")
	var econ := _autoload("Economy")
	var cr := _autoload("Creel")
	t.assert_true(idl != null and econ != null and cr != null, "Idle/Economy/Creel autoload missing")
	if idl == null or econ == null or cr == null:
		return
	cr.clear()
	idl.start("stream", "boulder_pocket", "release")
	var idle_fish: Array = idl.tick(1800.0)
	idl.stop()
	var idle_earnings: int = 0
	for f in idle_fish:
		idle_earnings += econ.sell_price(f)

	# Active simulation for 30 in-game minutes at 1.5 bites/min -> 45 fish at 65% max size across T1/T2
	var active_earnings: int = 0
	for i in range(45):
		var sample := {"species_id": "fish_yamame_t2", "tier": 2, "length_cm": 28.0} if (i % 3 == 0) else {"species_id": "fish_iwana_t1", "tier": 1, "length_cm": 24.0}
		active_earnings += econ.sell_price(sample)
	t.assert_true(idle_earnings < active_earnings, "idle (%d) must never out-earn active (%d)" % [idle_earnings, active_earnings])


func test_journal_records_biggest(t) -> void:
	var j := _autoload("Journal")
	t.assert_true(j != null, "Journal autoload missing")
	if j == null:
		return
	j.clear()
	j.record({"species_id": "fish_iwana_t1", "name": "Iwana Char", "tier": 1, "length_cm": 18.0}, "stream")
	j.record({"species_id": "fish_yamame_t2", "name": "Yamame Trout", "tier": 2, "length_cm": 29.5}, "stream")
	var big: Dictionary = j.biggest("stream")
	t.assert_near(float(big.get("length_cm", 0.0)), 29.5, 0.01, "Journal.biggest should return 29.5 cm catch")

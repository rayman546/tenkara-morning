extends RefCounted
# Trophy bite share (docs/design/2026-12-25-zone-ecology.md "Trophies"): an
# active trophy gets its own trophy_bite_share roll (data/tuning.json) BEFORE
# the normal weighted draw, so its share of picks is the tuning value no
# matter how many species bite or how low the stock runs. The old fixed 1.0
# weight gave 18-50% and made trophies MORE likely when a water was fished
# out. Test-first: red until the share roll lands. Every autoload this file
# touches (area, clock, weather override, stock, tuning) is restored at the
# end of each test because all tests share one process.

const PICKS := 4000
const SEED := 20261230
const CATFISH := "fish_biwa_catfish_trophy_t4"
const KOI := "fish_koi_trophy_t4"
const TROPHY_IDS := ["fish_char_trophy_t3", "fish_koi_trophy_t4", "fish_biwa_catfish_trophy_t4", "fish_kunimasu_trophy_t4"]


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


# Snapshot of the autoload state a test may touch.
func _snapshot(g: Node, clk: Node, wx: Node) -> Dictionary:
	return {
		"area_id": str(g.current_area_id),
		"season": str(clk.season_id),
		"day": int(clk.day),
		"hour": float(clk.hour),
		"wx_override": str(wx.get("_override_id")),
	}


# Restore area, clock, weather override and stock. Call AFTER the asserts so a
# failing assert never leaves the process dirty.
func _restore(g: Node, clk: Node, wx: Node, eco: Node, snap: Dictionary) -> void:
	clk.season_id = str(snap["season"])
	clk.day = int(snap["day"])
	clk.hour = float(snap["hour"])
	wx.call("set_override", str(snap["wx_override"]))
	var area_id := str(snap["area_id"])
	if area_id != "":
		g.load_area(area_id)
	eco.reset()


# One seeded pick run: SEED once, then PICKS _pick_natural_species calls in
# area_id; returns how many came back as trophy_id.
func _run_picks(fsh: Node, area_id: String, trophy_id: String) -> int:
	fsh.set_seed(SEED)
	var hits := 0
	for i in range(PICKS):
		fsh.call("reset")
		if str(fsh.call("_pick_natural_species", area_id)) == trophy_id:
			hits += 1
	return hits


# Share of picks that are ANY trophy (not just one id).
func _run_picks_any_trophy(fsh: Node, area_id: String) -> int:
	fsh.set_seed(SEED)
	var hits := 0
	for i in range(PICKS):
		fsh.call("reset")
		if str(fsh.call("_pick_natural_species", area_id)) in TROPHY_IDS:
			hits += 1
	return hits


func _share(hits: int) -> float:
	return float(hits) / float(PICKS)


# (a) Inside the window an active trophy lands near trophy_bite_share: the
# catfish at reed_marsh (spring 22:00) and the koi at circumference_pond
# (spring 13:00) each between 0.02 and 0.04 of 4000 seeded picks.
func test_trophy_share_matches_tuning_inside_window(t) -> void:
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	var clk := _autoload("Clock")
	var wx := _autoload("Weather")
	var eco := _autoload("Ecology")
	t.assert_true(g != null and fsh != null and clk != null and wx != null and eco != null,
			"Game/Fishing/Clock/Weather/Ecology autoloads must exist")
	if g == null or fsh == null or clk == null or wx == null or eco == null:
		return
	var snap := _snapshot(g, clk, wx)
	eco.reset()
	wx.call("set_override", "clear")
	clk.season_id = "spring"
	clk.day = 3
	clk.hour = 22.0
	g.load_area("reed_marsh")
	var cat_share := _share(_run_picks(fsh, "reed_marsh", CATFISH))
	t.assert_true(cat_share >= 0.02 and cat_share <= 0.04,
			"reed_marsh catfish share must sit in [0.02, 0.04], got %s" % str(cat_share))
	clk.hour = 13.0
	g.load_area("circumference_pond")
	var koi_share := _share(_run_picks(fsh, "circumference_pond", KOI))
	t.assert_true(koi_share >= 0.02 and koi_share <= 0.04,
			"circumference_pond koi share must sit in [0.02, 0.04], got %s" % str(koi_share))
	_restore(g, clk, wx, eco, snap)


# (b) The share is its own roll: with the reed_marsh stock pushed to the floor
# the catfish share still sits in [0.02, 0.04] (overfishing no longer makes
# the trophy more likely).
func test_trophy_share_holds_when_stock_is_pushed_low(t) -> void:
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	var clk := _autoload("Clock")
	var wx := _autoload("Weather")
	var eco := _autoload("Ecology")
	t.assert_true(g != null and fsh != null and clk != null and wx != null and eco != null,
			"Game/Fishing/Clock/Weather/Ecology autoloads must exist")
	if g == null or fsh == null or clk == null or wx == null or eco == null:
		return
	var snap := _snapshot(g, clk, wx)
	eco.reset()
	wx.call("set_override", "clear")
	clk.season_id = "spring"
	clk.day = 3
	clk.hour = 22.0
	g.load_area("reed_marsh")
	var area: Dictionary = g.current_area_data
	var stock: Dictionary = area.get("species_stock", {})
	for sp_id in stock.keys():
		for i in range(300):
			eco.call("keep", "reed_marsh", str(sp_id))
	t.assert_true(float(eco.call("stock", "reed_marsh", "fish_medaka_t1")) <= 0.001,
			"setup: reed_marsh stock must be at the floor, got %s"
			% str(eco.call("stock", "reed_marsh", "fish_medaka_t1")))
	var cat_share := _share(_run_picks(fsh, "reed_marsh", CATFISH))
	t.assert_true(cat_share >= 0.02 and cat_share <= 0.04,
			"catfish share must stay in [0.02, 0.04] on a fished-out water, got %s" % str(cat_share))
	_restore(g, clk, wx, eco, snap)


# (c) Outside the trophy window no trophy is ever picked: reed_marsh at
# spring 10:00 and 22:00 in a summer season, circumference_pond at spring
# 21:00 — 4000 picks each, zero trophies.
func test_trophy_never_picked_outside_window(t) -> void:
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	var clk := _autoload("Clock")
	var wx := _autoload("Weather")
	var eco := _autoload("Ecology")
	t.assert_true(g != null and fsh != null and clk != null and wx != null and eco != null,
			"Game/Fishing/Clock/Weather/Ecology autoloads must exist")
	if g == null or fsh == null or clk == null or wx == null or eco == null:
		return
	var snap := _snapshot(g, clk, wx)
	eco.reset()
	wx.call("set_override", "clear")
	clk.day = 3
	clk.season_id = "spring"
	clk.hour = 10.0
	g.load_area("reed_marsh")
	t.assert_eq(_run_picks_any_trophy(fsh, "reed_marsh"), 0, "reed_marsh spring 10:00 must never pick a trophy")
	clk.season_id = "summer"
	clk.hour = 22.0
	t.assert_eq(_run_picks_any_trophy(fsh, "reed_marsh"), 0, "reed_marsh summer 22:00 must never pick a trophy")
	clk.season_id = "spring"
	clk.hour = 21.0
	g.load_area("circumference_pond")
	t.assert_eq(_run_picks_any_trophy(fsh, "circumference_pond"), 0, "circumference_pond spring 21:00 must never pick a trophy")
	_restore(g, clk, wx, eco, snap)


# (d) trophy_bite_share 0.0 gives no trophies at all inside the window; 1.0
# gives only the trophy. The tuning key is restored afterwards.
func test_trophy_share_tuning_bounds(t) -> void:
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	var clk := _autoload("Clock")
	var wx := _autoload("Weather")
	var eco := _autoload("Ecology")
	t.assert_true(g != null and fsh != null and clk != null and wx != null and eco != null,
			"Game/Fishing/Clock/Weather/Ecology autoloads must exist")
	if g == null or fsh == null or clk == null or wx == null or eco == null:
		return
	var snap := _snapshot(g, clk, wx)
	var had_key: bool = g.tuning.has("trophy_bite_share")
	var old_val: Variant = g.tuning.get("trophy_bite_share", null)
	eco.reset()
	wx.call("set_override", "clear")
	clk.season_id = "spring"
	clk.day = 3
	clk.hour = 22.0
	g.load_area("reed_marsh")
	g.tuning["trophy_bite_share"] = 0.0
	t.assert_eq(_run_picks_any_trophy(fsh, "reed_marsh"), 0, "trophy_bite_share 0.0 must give no trophies")
	g.tuning["trophy_bite_share"] = 1.0
	t.assert_eq(_run_picks(fsh, "reed_marsh", CATFISH), PICKS, "trophy_bite_share 1.0 must give only the catfish")
	if had_key:
		g.tuning["trophy_bite_share"] = old_val
	else:
		g.tuning.erase("trophy_bite_share")
	_restore(g, clk, wx, eco, snap)
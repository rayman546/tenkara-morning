extends RefCounted


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func test_shop_sell_and_buy_upgrade(t) -> void:
	var g := _autoload("Game")
	var cr := _autoload("Creel")
	var econ := _autoload("Economy")
	t.assert_true(g != null and cr != null and econ != null, "Game/Creel/Economy autoload missing")
	if g == null or cr == null or econ == null:
		return
	g.money = 0
	cr.clear()
	cr.add({"species_id": "fish_yamame_t2", "name": "Yamame Trout", "tier": 2, "length_cm": 32.0})
	cr.add({"species_id": "fish_char_trophy_t3", "name": "Old Cedar Char", "tier": 3, "length_cm": 46.0})
	var earned: int = econ.sell_all_creel()
	t.assert_true(earned > 0 and g.money == earned, "selling creel should add coins")
	t.assert_eq(cr.count(), 0, "selling clears creel")

	# Insufficient funds check
	g.money = 10
	var fail_res: Dictionary = econ.buy_item("rod_carbon_t2")
	t.assert_true(not bool(fail_res.get("ok", true)), "cannot buy rod without enough coins")

	# Buy upgrade
	g.money = 250
	var buy_rod: Dictionary = econ.buy_item("rod_carbon_t2")
	t.assert_true(bool(buy_rod.get("ok", false)), "buy rod_carbon_t2 should succeed")
	t.assert_eq(g.active_loadout.rod_id, "rod_carbon_t2", "bought rod should equip on active_loadout")
	t.assert_eq(g.money, 130, "120 coins deducted for rod_carbon_t2")

	var buy_tip: Dictionary = econ.buy_item("tippet_3x_t2")
	t.assert_true(bool(buy_tip.get("ok", false)), "buy tippet_3x_t2 should succeed")
	t.assert_eq(g.active_loadout.tippet_id, "tippet_3x_t2", "bought tippet should equip")


func test_soft_gating_pond_tier1_snaps_with_reason(t) -> void:
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	t.assert_true(g != null and fsh != null, "Game/Fishing autoload missing")
	if g == null or fsh == null:
		return
	g.active_loadout.rod_id = "rod_bamboo_t1"
	g.active_loadout.tippet_id = "tippet_4x_t1"
	g.load_area("pond")
	fsh.reset()
	var escaped_reasons: Array[String] = []
	var on_esc := func(r: String) -> void: escaped_reasons.append(r)
	fsh.escaped.connect(on_esc)

	fsh.cast("lily_pad_channel", 0.7)
	fsh.advance_time(0.4)
	fsh.trigger_rise("fish_koi_trophy_t4", false)
	fsh.strike()
	for i in range(40):
		if fsh.get_state() != "FIGHTING":
			break
		fsh.advance_time(0.1, 0.0)
	fsh.escaped.disconnect(on_esc)

	t.assert_true(escaped_reasons.has("snapped"), "tier-1 gear vs +2 tier pond koi must snap")
	var msg: String = str(fsh.last_escape_message)
	t.assert_true(msg.length() > 10, "player must see plain-English reason for snap")
	var rx := RegEx.new()
	rx.compile("\\b[a-z]+_[a-z0-9_]+\\b|_t\\d+")
	t.assert_true(rx.search(msg) == null, "escape message must not contain internal IDs: " + msg)


func test_soft_gating_after_upgrade_lands_pond_fish(t) -> void:
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	t.assert_true(g != null and fsh != null, "Game/Fishing autoload missing")
	if g == null or fsh == null:
		return
	g.active_loadout.rod_id = "rod_master_t3"
	g.active_loadout.tippet_id = "tippet_2x_t3"
	g.load_area("pond")
	fsh.reset()
	fsh.cast("lily_pad_channel", 0.7)
	fsh.advance_time(0.4)
	fsh.trigger_rise("fish_carp_t3", true)
	t.assert_true(fsh.strike(), "strike should hook carp")
	for i in range(400):
		if fsh.get_state() != "FIGHTING":
			break
		var rod := 0.0 if fsh.is_fish_surging() else -float(fsh.get_fish_run_dir())
		fsh.advance_time(0.1, rod)
	if fsh.get_state() == "NETTING":
		fsh.advance_time(0.7)
	t.assert_eq(fsh.get_state(), "CAUGHT", "upgraded gear should land tier-3 pond carp")
	fsh.resolve_catch(false)
	g.active_loadout.rod_id = "rod_bamboo_t1"
	g.active_loadout.tippet_id = "tippet_4x_t1"
	g.load_area("stream2")


func test_town_and_pond_load_from_json(t) -> void:
	var g := _autoload("Game")
	var h := _autoload("Hatch")
	t.assert_true(g != null and h != null, "Game/Hatch autoload missing")
	if g == null or h == null:
		return
	var hub: Dictionary = g.load_area("town")
	t.assert_eq(str(hub.get("id", "")), "town", "town area loads (the retired hub was replaced by town)")
	t.assert_true((hub.get("npcs", []) as Array).has("shopkeeper"), "town has shopkeeper NPC (Dot)")

	var pond: Dictionary = g.load_area("pond")
	t.assert_eq(str(pond.get("id", "")), "pond", "pond area loads")
	t.assert_true((pond.get("species_caps", {}) as Dictionary).has("fish_koi_trophy_t4"), "pond has koi trophy")
	var pond_hatches: Array = h.active("pond", "spring", 7.0)
	t.assert_true(not pond_hatches.is_empty(), "pond has its own hatch schedule")


func test_autoplay_full_campaign(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var verdict: Dictionary = g.autoplay("campaign", 1)
	t.assert_true(bool(verdict.get("finished", false)), "campaign autoplay must finish")
	t.assert_true(bool(verdict.get("upgraded", false)), "campaign autoplay must buy upgrade in hub")
	t.assert_true(bool(verdict.get("trophy_landed", false)), "campaign autoplay must land pond trophy")
	t.assert_true(bool(verdict.get("end_screen_reached", false)), "campaign autoplay must reach end screen")
	t.assert_eq((verdict.get("stuck", ["err"]) as Array).size(), 0, "campaign autoplay must have no stuck states")
	g.load_area("stream2")
	g.end_screen_reached = false
	g.free_play = false

extends RefCounted
# Living world economy (test-first: red until the Living world build lands).
# DESIGN.md "Living world": Hana's fish market keeps hours (~6 AM to 7 PM,
# close hour is an open tuning decision so it is DATA in data/npc/fishmonger.json),
# idle default policy is keep, and the keep/release prompt shows the sell price.
# New APIs are reached dynamically (has_method + assert) so a missing method
# FAILS the test instead of raising a script error. No await anywhere.

const SHOP_SCENE := "res://game/ui/shop_panel.tscn"
const HUD_SCENE := "res://game/ui/fishing_hud.tscn"
const MSG_LABEL_PATH := "ShopBox/VBox/MessageLabel"


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _fishmonger_data() -> Dictionary:
	var p := "res://data/npc/fishmonger.json"
	if not FileAccess.file_exists(p):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return parsed as Dictionary if parsed is Dictionary else {}


func _sample_fish() -> Dictionary:
	return {
		"species_id": "fish_iwana_t1",
		"name": "Iwana Char",
		"tier": 1,
		"length_cm": 22.0,
		"trophy": false,
	}


func _backup_state() -> Dictionary:
	var cr := _autoload("Creel")
	var g := _autoload("Game")
	var clk := _autoload("Clock")
	var idle := _autoload("Idle")
	var out := {
		"money": int(g.money) if g != null else 0,
		"hour": float(clk.hour) if clk != null else 0.0,
		"creel": cr.items().duplicate(true) if cr != null else [],
		"idle_policy": str(idle.policy) if idle != null else "",
	}
	return out


func _restore_state(saved: Dictionary) -> void:
	var cr := _autoload("Creel")
	var g := _autoload("Game")
	var clk := _autoload("Clock")
	var idle := _autoload("Idle")
	if g != null:
		g.money = int(saved.get("money", 0))
	if clk != null:
		clk.hour = float(saved.get("hour", 6.5))
	if idle != null:
		idle.stop()
		idle.policy = str(saved.get("idle_policy", "release"))
	if cr != null:
		cr.clear()
		for raw in saved.get("creel", []):
			cr.add(raw as Dictionary)


func _join_facts(sheet: Dictionary) -> String:
	var parts: Array[String] = []
	for f in sheet.get("facts", []):
		parts.append(str(f))
	return "\n".join(parts)


# --- HOURS DATA ---------------------------------------------------------------

# Hana's market hours live in her NPC data (close hour is an open tuning
# decision, so it is data, never hard-coded).
func test_hours_market_hours_in_fishmonger_data(t) -> void:
	var d := _fishmonger_data()
	t.assert_true(not d.is_empty(), "data/npc/fishmonger.json must exist and parse")
	if d.is_empty():
		return
	var mh: Variant = d.get("market_hours", null)
	t.assert_true(mh is Dictionary, "fishmonger.json needs a market_hours object")
	if not (mh is Dictionary):
		return
	var hours := mh as Dictionary
	t.assert_true(hours.has("open"), "market_hours needs an open hour")
	t.assert_true(hours.has("close"), "market_hours needs a close hour")
	if hours.has("open"):
		t.assert_near(float(hours["open"]), 6.0, 0.0001, "market opens at 6 AM")
	if hours.has("close"):
		t.assert_near(float(hours["close"]), 19.0, 0.0001, "market closes at 7 PM")


# Economy.is_market_open(hour) reads the data: open inside [open, close),
# closed outside (close hour itself is closed; the day wraps at 24).
func test_hours_is_market_open_boundaries(t) -> void:
	var eco := _autoload("Economy")
	if eco == null or not eco.has_method("is_market_open"):
		t.assert_true(false, "Economy.is_market_open(hour) must exist")
		return
	for h in [6.0, 12.0, 18.99]:
		t.assert_true(bool(eco.call("is_market_open", h)),
				"market must be open at hour %s" % str(h))
	for h in [5.99, 19.0, 23.0, 2.0]:
		t.assert_true(not bool(eco.call("is_market_open", h)),
				"market must be closed at hour %s" % str(h))


# --- CLOSED COUNTER (real path: open_mode + _on_sell_pressed) ------------------

func _shop_counter_case(t, hour: float, mode: String, expect_blocked: bool) -> void:
	var eco := _autoload("Economy")
	var saved := _backup_state()
	var shop_scene := load(SHOP_SCENE) as PackedScene
	t.assert_true(shop_scene != null, "shop_panel.tscn must load")
	if shop_scene == null or eco == null:
		_restore_state(saved)
		return
	var panel := shop_scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(panel)
	var clk := _autoload("Clock")
	var g := _autoload("Game")
	var cr := _autoload("Creel")
	clk.hour = hour
	cr.clear()
	var fish := _sample_fish()
	t.assert_true(bool(cr.add(fish)), "setup: creel must take the sample fish")
	var money_before: int = int(g.money)
	panel.call("open_mode", mode)
	panel.call("_on_sell_pressed")
	var msg_label := panel.get_node_or_null(MSG_LABEL_PATH) as Label
	t.assert_true(msg_label != null, "shop panel must carry a message label at %s" % MSG_LABEL_PATH)
	if expect_blocked:
		t.assert_eq(int(g.money), money_before, "closed counter: money must not change")
		t.assert_eq(cr.count(), 1, "closed counter: creel must keep its fish")
		var msg := msg_label.text.to_lower() if msg_label != null else ""
		t.assert_true(msg.contains("closed"), "closed message must say the market is closed, got '%s'" % msg_label.text)
		t.assert_true(msg.contains("6"), "closed message must state the opening hour 6, got '%s'" % msg_label.text)
	else:
		var expected_gain := int(eco.sell_price(fish))
		t.assert_eq(int(g.money), money_before + expected_gain,
				"open counter: money must rise by Economy.sell_price (%d)" % expected_gain)
		t.assert_eq(cr.count(), 0, "open counter: creel must be emptied by the sale")
	panel.get_parent().remove_child(panel)
	panel.free()
	_restore_state(saved)


# At 9 PM Hana's counter is shut: no sale, a message with "closed" and the
# opening hour 6; money and creel untouched.
func test_counter_closed_hour_blocks_the_sale(t) -> void:
	_shop_counter_case(t, 21.0, "fish_market", true)


# At 10 AM the same sale goes through: money up by Economy.sell_price, creel empty.
func test_counter_open_hour_completes_the_sale(t) -> void:
	_shop_counter_case(t, 10.0, "fish_market", false)


# Gear shops never sell (dot-beginner): Dot's mode (open_mode("full")) hides
# the Fish Market header + Sell All row, and a direct sell press is a no-op —
# money and creel stay untouched whatever the hour.
func test_counter_gear_shops_have_no_sell_row(t) -> void:
	var eco := _autoload("Economy")
	var saved := _backup_state()
	var shop_scene := load(SHOP_SCENE) as PackedScene
	t.assert_true(shop_scene != null, "shop_panel.tscn must load")
	if shop_scene == null or eco == null:
		_restore_state(saved)
		return
	var panel := shop_scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(panel)
	var clk := _autoload("Clock")
	var g := _autoload("Game")
	var cr := _autoload("Creel")
	clk.hour = 10.0  # an OPEN hour: the block must come from the mode, not hours
	cr.clear()
	cr.add(_sample_fish())
	var money_before: int = int(g.money)
	panel.call("open_mode", "full")
	var sell_row := panel.get_node_or_null("ShopBox/VBox/Body/LeftCol/SellRow") as CanvasItem
	t.assert_true(sell_row != null and not sell_row.visible,
			"Dot's gear shop must hide the Fish Market header / Sell All row")
	panel.call("_on_sell_pressed")
	t.assert_eq(int(g.money), money_before, "gear shop: money must not change")
	t.assert_eq(cr.count(), 1, "gear shop: the creel must keep its fish")
	panel.get_parent().remove_child(panel)
	panel.free()
	_restore_state(saved)


# --- NPC TRUTH ------------------------------------------------------------------

# Hana's FactSheet states her hours as "6 AM" and "7 PM" so her answers stay
# true (DESIGN "Market hours": the fact sheet includes her hours).
func test_npc_fishmonger_sheet_states_market_hours(t) -> void:
	var fs := _autoload("FactSheet")
	if fs == null or not fs.has_method("build"):
		t.assert_true(false, "FactSheet.build(npc_id, kind) must exist")
		return
	var sheet: Dictionary = fs.build("fishmonger", "free")
	var joined := _join_facts(sheet)
	t.assert_true(joined.contains("6 AM"), "fishmonger facts must state the 6 AM opening, got:\n%s" % joined)
	t.assert_true(joined.contains("7 PM"), "fishmonger facts must state the 7 PM closing, got:\n%s" % joined)
	# Sub-case "derived close hour (18.0 copy shows 6 PM)" skipped: the FactSheet
	# API offers no documented override for the NPC data it loads, so a second
	# close hour cannot be exercised without editing files outside this test.


# --- IDLE -----------------------------------------------------------------------

# Idle.start(area, lane) with no policy argument uses "keep" (DESIGN:
# default policy is keep, [Topher 2026-12-15]).
func test_idle_default_policy_is_keep(t) -> void:
	var idle := _autoload("Idle")
	t.assert_true(idle != null, "Idle autoload missing")
	if idle == null:
		return
	var saved := _backup_state()
	idle.call("start", "stream2", "deep_pool")
	t.assert_eq(str(idle.policy), "keep", "Idle.start(area, lane) must default to keep")
	t.assert_true(bool(idle.active), "Idle.start must mark the session active")
	_restore_state(saved)


# Idle keeps still move the stock at ¼ strength (tuning ecology_idle_stock_mul):
# one idle keep drops the stock by keep_k * mul * s.
func test_idle_keep_moves_stock_at_idle_mul(t) -> void:
	var idle := _autoload("Idle")
	var eco := _autoload("Ecology")
	var g := _autoload("Game")
	if idle == null or eco == null or g == null:
		t.assert_true(false, "Idle/Ecology/Game autoloads must exist")
		return
	var saved := _backup_state()
	var cr := _autoload("Creel")
	cr.clear()
	eco.call("reset")
	if eco.has_method("set_present_area"):
		eco.call("set_present_area", "stream2")
	idle.call("start", "stream2", "deep_pool")
	var idle_list: Array = idle.get("_species_list")
	t.assert_true(not idle_list.is_empty(), "Idle must have produced species loaded")
	if idle_list.is_empty():
		_restore_state(saved)
		return
	var sp_id := str((idle_list[0] as Dictionary).get("id", ""))
	var s0 := float(eco.call("stock", "stream2", sp_id))
	t.assert_true(s0 > 0.0, "setup: %s must have stock in stream2, got %s" % [sp_id, str(s0)])
	var mul := float(g.tuning.get("ecology_idle_stock_mul", 0.25))
	t.assert_near(mul, 0.25, 0.0001, "tuning ecology_idle_stock_mul default")
	var k_keep := float(g.tuning.get("ecology_keep_k", 0.055))
	var rate := float(idle.call("effective_rate_per_min"))
	var produced: Array = idle.call("tick", 60.0 / rate + 0.001)
	t.assert_true(produced.size() >= 1, "one idle tick at one interval must produce a fish")
	t.assert_eq(int(cr.count()), 1, "idle keep must put the fish in the creel")
	var s1 := float(eco.call("stock", "stream2", sp_id))
	t.assert_near(s1, s0 - k_keep * mul * s0, 0.0005,
			"idle keep must move stock at ecology_idle_stock_mul (s0 %s -> %s, expected ~%s)" % [
				str(s0), str(s1), str(s0 - k_keep * mul * s0)])
	_restore_state(saved)
	eco.call("reset")


# --- CATCH PANEL PRICE -----------------------------------------------------------

# The HUD CatchPanel (real CAUGHT path in fishing_hud.gd) shows the sell price
# next to the catch, and the release choice stays visible with neutral wording.
func test_panel_catch_shows_sell_price(t) -> void:
	var eco := _autoload("Economy")
	var fsh := _autoload("Fishing")
	if eco == null or fsh == null:
		t.assert_true(false, "Economy/Fishing autoloads must exist")
		return
	var hud_scene := load(HUD_SCENE) as PackedScene
	t.assert_true(hud_scene != null, "fishing_hud.tscn must load")
	if hud_scene == null:
		return
	var fish := _sample_fish()
	# Show a caught fish the way the game does: Fishing.resolve fills
	# current_catch and moves to CAUGHT, then the HUD refresh draws it.
	fsh.current_catch = fish
	fsh.state = "CAUGHT"
	var hud := hud_scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	hud.call("refresh")
	var catch_panel := hud.get_node_or_null("CatchPanel") as CanvasItem
	t.assert_true(catch_panel != null, "HUD must carry a CatchPanel")
	if catch_panel == null:
		fsh.reset()
		hud.get_parent().remove_child(hud)
		hud.free()
		return
	var price := int(eco.sell_price(fish))
	var texts: Array[String] = []
	var stack: Array[Node] = [catch_panel]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Label:
			texts.append((n as Label).text)
		for ch in n.get_children():
			stack.append(ch)
	var joined := "\n".join(texts)
	var found_price := false
	for txt in texts:
		if txt.contains(str(price)) and txt.to_lower().contains("coins"):
			found_price = true
			break
	t.assert_true(found_price,
			"CatchPanel must show the sell price (%d coins) somewhere; labels were:\n%s" % [price, joined])
	var rel_btn := hud.get_node_or_null("CatchPanel/VBox/Buttons/ReleaseButton") as Button
	t.assert_true(rel_btn != null, "CatchPanel must carry a release button")
	if rel_btn != null:
		t.assert_true(rel_btn.text.to_lower().contains("release"),
				"release button must offer the release choice, got '%s'" % rel_btn.text)
	fsh.reset()
	hud.get_parent().remove_child(hud)
	hud.free()
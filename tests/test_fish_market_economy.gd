extends RefCounted
# Fish-market economy tracking (test-first: red until fm-economy-impl lands).
# Design source: docs/design/2026-12-18-fish-market-install.md ("Ice bed:
# yesterday's sales to Hana"). Economy must track sold_today / yesterday_sold
# (species IDs, order + duplicates preserved), rotate them on day rollover
# (Economy.on_day_changed / Clock.day_changed), round-trip them through
# Economy.to_dict/from_dict (missing keys default to []), and persist them via
# Game.serialize_state()/Game.apply_state() (an older save without the
# "economy" blob defaults both lists to empty).
# New APIs are reached dynamically (has_method + assert) so a missing method
# FAILS the test instead of raising a script error. No await anywhere.


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _fish(id: String) -> Dictionary:
	return {"species_id": id, "name": "Test Fish %s" % id, "tier": 1, "length_cm": 15.0, "trophy": false}


func _has_prop(obj: Object, prop: String) -> bool:
	for p in obj.get_property_list():
		if str((p as Dictionary).get("name", "")) == prop:
			return true
	return false


# Godot 4.7 rejects an untyped Array when assigning to a typed Array[String]
# property, so every list we hand to Economy goes through this helper first.
func _str_list(items: Variant) -> Array[String]:
	var out: Array[String] = []
	if typeof(items) == TYPE_ARRAY:
		for raw in (items as Array):
			out.append(str(raw))
	return out


# Element-by-element string comparison so a typed Array[String] actual never
# fails against an untyped literal expected array (or vice versa).
func _assert_eq_str_list(t, actual: Variant, expected: Array, msg: String) -> void:
	if typeof(actual) != TYPE_ARRAY:
		t.assert_true(false, "%s: expected an Array, got %s" % [msg, type_string(typeof(actual))])
		return
	var got := actual as Array
	if got.size() != expected.size():
		t.assert_true(false, "%s: expected %s (%d entries), got %s (%d entries)" % [msg, str(expected), expected.size(), str(got), got.size()])
		return
	for i in got.size():
		if str(got[i]) != str(expected[i]):
			t.assert_true(false, "%s: entry %d expected <%s>, got <%s> (full: expected %s, got %s)" % [msg, i, str(expected[i]), str(got[i]), str(expected), str(got)])
			return
	t.assert_true(true, "")


func _set_lists(eco: Node, sold_today: Array, yesterday: Array) -> void:
	if eco.has_method("from_dict"):
		eco.call("from_dict", {"sold_today": sold_today, "yesterday_sold": yesterday} as Dictionary)
		return
	eco.set("sold_today", _str_list(sold_today))
	eco.set("yesterday_sold", _str_list(yesterday))


# Backs up every autoload field a test below mutates; _restore_state puts it back.
func _backup_state() -> Dictionary:
	var cr := _autoload("Creel")
	var g := _autoload("Game")
	var clk := _autoload("Clock")
	var eco := _autoload("Economy")
	var out := {
		"money": int(g.money) if g != null else 0,
		"day": int(clk.day) if clk != null else 1,
		"hour": float(clk.hour) if clk != null else 6.5,
		"creel": cr.items().duplicate(true) if cr != null else [],
		"sold_today": eco.get("sold_today") if eco != null else null,
		"yesterday_sold": eco.get("yesterday_sold") if eco != null else null,
		"owned_items": g.owned_items.duplicate(true) if g != null else [],
		"journal": g.journal.duplicate(true) if g != null else {},
		"populations": g.populations.duplicate(true) if g != null else {},
		"save_applied": g.get("_save_applied") if g != null else null,
	}
	return out


func _restore_state(saved: Dictionary) -> void:
	var cr := _autoload("Creel")
	var g := _autoload("Game")
	var clk := _autoload("Clock")
	var eco := _autoload("Economy")
	if g != null:
		g.money = int(saved.get("money", 0))
		g.owned_items = (saved.get("owned_items", []) as Array).duplicate(true)
		g.journal = (saved.get("journal", {}) as Dictionary).duplicate(true)
		g.populations = (saved.get("populations", {}) as Dictionary).duplicate(true)
		g.set("_save_applied", saved.get("save_applied", false))
	if clk != null:
		clk.day = int(saved.get("day", 1))
		clk.hour = float(saved.get("hour", 6.5))
	if cr != null:
		cr.clear()
		for raw in saved.get("creel", []):
			cr.add(raw as Dictionary)
	if eco != null and _has_prop(eco, "sold_today"):
		eco.set("sold_today", _str_list(saved.get("sold_today")))
	if eco != null and _has_prop(eco, "yesterday_sold"):
		eco.set("yesterday_sold", _str_list(saved.get("yesterday_sold")))


# A minimal Game state dict for apply_state(): no clock/weather/loadouts keys so
# the test only exercises the economy path (Game keeps its defaults elsewhere,
# which _backup_state restores).
func _slim_state(economy_blob: Variant) -> Dictionary:
	var g := _autoload("Game")
	var s: Dictionary = g.call("serialize_state")
	for k in ["clock", "weather", "loadouts", "owned_items", "area_id", "angler_pos"]:
		s.erase(k)
	if economy_blob == null:
		s.erase("economy")
	else:
		s["economy"] = economy_blob
	return s


# --- 1. sell_all_creel records species ------------------------------------------

# Selling the creel appends each fish's species_id to Economy.sold_today, in
# order and with duplicates kept, before the creel is emptied.
func test_sell_all_creel_records_sold_species(t) -> void:
	var eco := _autoload("Economy")
	var cr := _autoload("Creel")
	t.assert_true(eco != null and cr != null, "Economy and Creel autoloads must exist")
	if eco == null or cr == null:
		return
	t.assert_true(_has_prop(eco, "sold_today"), "Economy must expose a sold_today list")
	if not _has_prop(eco, "sold_today"):
		return
	var saved := _backup_state()
	cr.clear()
	for id in ["iwana", "yamame", "iwana"]:
		t.assert_true(bool(cr.add(_fish(id))), "setup: creel must take the sample fish %s" % id)
	var total := int(eco.call("sell_all_creel"))
	t.assert_true(total > 0, "selling 3 fish must earn coins (total %d)" % total)
	t.assert_eq(int(cr.count()), 0, "sell_all_creel must empty the creel")
	var recorded: Variant = eco.get("sold_today")
	_assert_eq_str_list(t, recorded, ["iwana", "yamame", "iwana"],
			"sold_today must list each sold species_id in order, duplicates kept")
	_restore_state(saved)


# --- 2. day rollover rotates the lists --------------------------------------------

# Economy.on_day_changed(day) rotates sold_today into yesterday_sold and clears
# sold_today; a further rollover with no sales leaves yesterday_sold empty.
func test_on_day_changed_rotates_sold_lists(t) -> void:
	var eco := _autoload("Economy")
	if eco == null or not eco.has_method("on_day_changed"):
		t.assert_true(false, "Economy.on_day_changed(day) must exist")
		return
	if not _has_prop(eco, "sold_today") or not _has_prop(eco, "yesterday_sold"):
		t.assert_true(false, "Economy must expose sold_today and yesterday_sold lists")
		return
	var saved := _backup_state()
	_set_lists(eco, ["iwana", "yamame"], ["ugui"])
	eco.call("on_day_changed", 2)
	_assert_eq_str_list(t, eco.get("yesterday_sold"), ["iwana", "yamame"],
			"day rollover must move sold_today into yesterday_sold")
	_assert_eq_str_list(t, eco.get("sold_today"), [], "day rollover must clear sold_today")
	eco.call("on_day_changed", 3)
	_assert_eq_str_list(t, eco.get("yesterday_sold"), [],
			"a rollover with no sales must leave yesterday_sold empty")
	_assert_eq_str_list(t, eco.get("sold_today"), [], "sold_today stays empty after a sales-free rollover")
	_restore_state(saved)


# Emitting Clock.day_changed rotates the lists too: Economy._ready() must be
# connected to the signal, not just the manual call.
func test_clock_day_changed_signal_rotates_sold_lists(t) -> void:
	var eco := _autoload("Economy")
	var clk := _autoload("Clock")
	if eco == null or clk == null:
		t.assert_true(false, "Economy and Clock autoloads must exist")
		return
	if not _has_prop(eco, "sold_today") or not _has_prop(eco, "yesterday_sold"):
		t.assert_true(false, "Economy must expose sold_today and yesterday_sold lists")
		return
	var saved := _backup_state()
	_set_lists(eco, ["oyaka"], [])
	clk.day_changed.emit(int(clk.day) + 1)
	_assert_eq_str_list(t, eco.get("yesterday_sold"), ["oyaka"],
			"Clock.day_changed must rotate sold_today into yesterday_sold")
	_assert_eq_str_list(t, eco.get("sold_today"), [], "Clock.day_changed must clear sold_today")
	_restore_state(saved)


# --- 3. to_dict / from_dict round-trip --------------------------------------------

# Economy.to_dict()/from_dict() carry both lists; missing keys default to [].
func test_to_dict_from_dict_round_trip(t) -> void:
	var eco := _autoload("Economy")
	if eco == null or not eco.has_method("to_dict") or not eco.has_method("from_dict"):
		t.assert_true(false, "Economy.to_dict()/from_dict() must exist")
		return
	if not _has_prop(eco, "sold_today") or not _has_prop(eco, "yesterday_sold"):
		t.assert_true(false, "Economy must expose sold_today and yesterday_sold lists")
		return
	var saved := _backup_state()
	_set_lists(eco, ["iwana", "iwana", "yamame"], ["ugui"])
	var d: Dictionary = eco.call("to_dict")
	t.assert_true(d.has("sold_today"), "to_dict must include a sold_today key")
	t.assert_true(d.has("yesterday_sold"), "to_dict must include a yesterday_sold key")
	_assert_eq_str_list(t, d.get("sold_today"), ["iwana", "iwana", "yamame"], "to_dict must carry sold_today verbatim")
	_assert_eq_str_list(t, d.get("yesterday_sold"), ["ugui"], "to_dict must carry yesterday_sold verbatim")
	eco.call("from_dict", {"sold_today": ["ochai"], "yesterday_sold": ["kawa"]} as Dictionary)
	_assert_eq_str_list(t, eco.get("sold_today"), ["ochai"], "from_dict must restore sold_today")
	_assert_eq_str_list(t, eco.get("yesterday_sold"), ["kawa"], "from_dict must restore yesterday_sold")
	# An older/partial save blob without the keys defaults both lists to [].
	eco.call("from_dict", {} as Dictionary)
	_assert_eq_str_list(t, eco.get("sold_today"), [], "from_dict({}) must default sold_today to []")
	_assert_eq_str_list(t, eco.get("yesterday_sold"), [], "from_dict({}) must default yesterday_sold to []")
	_restore_state(saved)


# --- 4. Game serialize/apply persistence ------------------------------------------

# Game.serialize_state() includes an "economy" blob and Game.apply_state()
# restores it; a save dict without "economy" (older save) defaults both lists
# to empty.
func test_game_serialize_round_trips_economy(t) -> void:
	var eco := _autoload("Economy")
	var g := _autoload("Game")
	if eco == null or g == null:
		t.assert_true(false, "Economy and Game autoloads must exist")
		return
	if not eco.has_method("to_dict") or not eco.has_method("from_dict"):
		t.assert_true(false, "Economy.to_dict()/from_dict() must exist")
		return
	if not _has_prop(eco, "sold_today") or not _has_prop(eco, "yesterday_sold"):
		t.assert_true(false, "Economy must expose sold_today and yesterday_sold lists")
		return
	var saved := _backup_state()
	_set_lists(eco, ["iwana", "yamame"], ["ugui"])
	var state: Dictionary = g.call("serialize_state")
	t.assert_true(state.has("economy"), "Game.serialize_state() must include an economy blob")
	var blob: Variant = state.get("economy")
	t.assert_true(typeof(blob) == TYPE_DICTIONARY, "the economy blob must be a Dictionary")
	if typeof(blob) == TYPE_DICTIONARY:
		_assert_eq_str_list(t, (blob as Dictionary).get("sold_today"), ["iwana", "yamame"],
				"the economy blob must carry sold_today")
		_assert_eq_str_list(t, (blob as Dictionary).get("yesterday_sold"), ["ugui"],
				"the economy blob must carry yesterday_sold")
	# Restore path: scramble the lists, then apply the saved state.
	_set_lists(eco, [], [])
	g.call("apply_state", _slim_state(blob))
	_assert_eq_str_list(t, eco.get("sold_today"), ["iwana", "yamame"],
			"Game.apply_state() must restore Economy.sold_today from the save")
	_assert_eq_str_list(t, eco.get("yesterday_sold"), ["ugui"],
			"Game.apply_state() must restore Economy.yesterday_sold from the save")
	# Older save: no "economy" key at all -> both lists default to [].
	_set_lists(eco, ["stale"], ["older"])
	g.call("apply_state", _slim_state(null))
	_assert_eq_str_list(t, eco.get("sold_today"), [], "an older save without economy must default sold_today to []")
	_assert_eq_str_list(t, eco.get("yesterday_sold"), [], "an older save without economy must default yesterday_sold to []")
	_restore_state(saved)
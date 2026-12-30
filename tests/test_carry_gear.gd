extends RefCounted
# Carry gear (skeleton): owned creels/vests raise creel capacity through the
# carry_capacity stat on Modifiers (source "carry_gear"), best creel plus best
# vest, stacking with meal buffs, re-applied after a save round trip, and sold
# by Rin's outfit panel section.

const CG := preload("res://game/scripts/features/carry_gear.gd")
const MB := preload("res://game/scripts/features/meal_buffs.gd")
const FS := preload("res://game/scripts/features/feature_store.gd")
const MODS := preload("res://game/scripts/modifiers.gd")
const CREAM := preload("res://game/scripts/world/creel.gd")
const PANEL_SCENE := "res://game/ui/outfit_panel.tscn"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	return _root().get_node_or_null("Game")


func _mods_node() -> Node:
	return (MODS as GDScript).new()


func _creel_node() -> Node:
	var n := Node.new()
	n.set_script(CREAM)
	return n


## Snapshot Game.owned_items + money so a test cannot leak into the suite.
func _guard() -> Dictionary:
	var g := _game()
	var owned: Array = []
	if g != null:
		owned = (g.get("owned_items") as Array).duplicate()
	return {"owned": owned, "money": int(g.get("money")) if g != null else 0}


func _unguard(snap: Dictionary) -> void:
	var g := _game()
	if g != null:
		g.owned_items.assign(snap.get("owned", []) as Array)
		g.money = int(snap.get("money", 0))
	# Drop any carry_gear entries this test left on the live node.
	if _root().has_node("Modifiers"):
		CG.apply(_root().get_node("Modifiers"), snap.get("owned", []) as Array)


func _gear_ids(slot: String) -> Array:
	var out: Array = []
	for row in CG.gear_items():
		if str((row as Dictionary).get("slot", "")) == slot:
			out.append(str((row as Dictionary).get("id", "")))
	return out


# --- 1. data/items.json carries 2 creels and 2 vests with carry bonuses ------

func test_gear_records_exist(t) -> void:
	var creels := _gear_ids("creel")
	var vests := _gear_ids("vest")
	t.assert_eq(creels.size(), 2, "two creel gear records")
	t.assert_eq(vests.size(), 2, "two vest gear records")
	for row in CG.gear_items():
		var d := row as Dictionary
		t.assert_true(float(d.get("carry_bonus", 0.0)) > 0.0, "%s needs a carry_bonus" % str(d.get("id", "")))
		t.assert_true(int(d.get("price", 0)) > 0, "%s needs a price" % str(d.get("id", "")))


# --- 2. Best creel plus best vest, owned extras ignored -----------------------

func test_best_only_applies(t) -> void:
	var mods := _mods_node()
	var creels := _gear_ids("creel")
	var vests := _gear_ids("vest")
	# Own every gear piece: only the best of each slot counts.
	CG.apply(mods, (creels + vests) as Array)
	var best_c := _best_of(creels)
	var best_v := _best_of(vests)
	t.assert_near(mods.get_stat("carry_capacity", 8.0), 8.0 + best_c + best_v, 0.001, "best creel + best vest")
	# Own nothing: no gear entries at all.
	CG.apply(mods, [] as Array)
	t.assert_near(mods.get_stat("carry_capacity", 8.0), 8.0, 0.001, "nothing owned")


# --- 3. Stacks with a meal buff on the same stat -----------------------------

func test_stacks_with_meal(t) -> void:
	var mods := _mods_node()
	var state := {}
	var creels := _gear_ids("creel")
	var vests := _gear_ids("vest")
	MB.apply_meal(state, {"name": "Smoked trout", "mods": [{"stat": "carry_capacity", "op": "add", "value": 2.0}]}, mods)
	CG.apply(mods, (creels + vests) as Array)
	t.assert_near(mods.get_stat("carry_capacity", 8.0), 8.0 + 2.0 + _best_of(creels) + _best_of(vests), 0.001,
			"meal + gear stack")


# --- 4. Creel capacity with and without gear ---------------------------------

func test_capacity_with_and_without(t) -> void:
	var snap := _guard()
	var g := _game()
	if g == null:
		_unguard(snap)
		return
	var creel := _creel_node()
	_root().add_child(creel)
	var base := int(g.tuning.get("creel_base_capacity", 8))
	t.assert_eq(creel.call("capacity"), base, "capacity without gear")
	g.owned_items.assign(_gear_ids("creel") + _gear_ids("vest"))
	var want := base + int(_best_of(_gear_ids("creel"))) + int(_best_of(_gear_ids("vest")))
	t.assert_eq(creel.call("capacity"), want, "capacity with gear")
	creel.free()
	_unguard(snap)


# --- 5. Real save/load path: serialize -> clear -> apply_state -> live stats --
# Asserts the Modifiers node directly after apply_state (not only through
# creel.capacity()) and covers a meal buff stacking with a single owned gear.

func test_round_trip_restores(t) -> void:
	var snap := _guard()
	var g := _game()
	if g == null:
		_unguard(snap)
		return
	var mods := _root().get_node("Modifiers")
	var id: String = _gear_ids("creel")[0]
	g.owned_items.assign([id])
	# A meal buff on the same stat must stack through the reload. Write it the
	# way kitchen_panel does (apply_meal into the store section): that nested
	# record is the only shape MealBuffss.restore() reads back, so a flat
	# {"name", "mods"} write here would silently vanish on load.
	MB.apply_meal(FS.section("meal"),
			{"name": "Smoked trout", "mods": [{"stat": "carry_capacity", "op": "add", "value": 2.0}]},
			mods)
	var blob: Dictionary = JSON.parse_string(JSON.stringify(g.serialize_state())) as Dictionary
	var creel := _creel_node()
	_root().add_child(creel)
	var base := int(g.tuning.get("creel_base_capacity", 8))
	var want := base + 2.0 + _best_of([id])
	# First load through the real path: clear the live node, apply_state, read
	# Modifiers directly (no manual restore call).
	mods.clear()
	g.apply_state(blob)
	t.assert_near(mods.get_stat("carry_capacity", base), want, 0.001, "modifiers live after the first load")
	t.assert_eq(creel.call("capacity"), int(roundf(want)), "capacity after the first load")
	# Same-bonus reload after the live node is cleared: the cache must not skip.
	mods.clear()
	g.apply_state(blob)
	t.assert_near(mods.get_stat("carry_capacity", base), want, 0.001, "modifiers live after the same-bonus reload")
	t.assert_eq(creel.call("capacity"), int(roundf(want)), "capacity after the same-bonus reload")
	MB.expire(FS.section("meal"), mods)
	creel.free()
	_unguard(snap)


# --- 6. Rin's panel section sells them and the bonus goes live ---------------

func test_panel_section_sells(t) -> void:
	var snap := _guard()
	var g := _game()
	if g == null:
		_unguard(snap)
		return
	g.money = 5000
	var scene: PackedScene = load(PANEL_SCENE) as PackedScene
	if scene == null:
		_unguard(snap)
		return
	var panel := scene.instantiate() as CanvasLayer
	_root().add_child(panel)
	panel.call("open", "outfit_shop")
	var id: String = str(_gear_ids("creel")[0])
	var btn := _gear_button(panel, id)
	t.assert_true(btn != null, "gear section lists %s" % id)
	if btn == null:
		panel.free()
		_unguard(snap)
		return
	btn.pressed.emit()
	var cb := _confirm_buy(panel)
	t.assert_true(cb != null, "the gear purchase must ask through the confirm dialog")
	if cb != null:
		cb.pressed.emit()
	t.assert_true((g.get("owned_items") as Array).has(id), "purchase recorded in owned_items")
	t.assert_near(_root().get_node("Modifiers").get_stat("carry_capacity", 8.0),
			8.0 + _best_of([id]), 0.001, "bonus live after purchase")
	panel.free()
	_unguard(snap)


# --- 7. Gear buttons ride the keyboard selection (hover/move/activate) -------

func test_gear_keyboard_reachable(t) -> void:
	var snap := _guard()
	var g := _game()
	if g == null:
		_unguard(snap)
		return
	g.money = 5000
	var scene: PackedScene = load(PANEL_SCENE) as PackedScene
	if scene == null:
		_unguard(snap)
		return
	var panel := scene.instantiate() as CanvasLayer
	_root().add_child(panel)
	panel.call("open", "outfit_shop")
	var all: Array = panel.call("all_buttons")
	t.assert_true(all.size() > 0 and (all[all.size() - 1] as Button).has_meta("gear_id"),
			"gear buttons are in the selection order")
	panel.call("move_selection", 999)
	var gid: String = str((panel.call("selected_button") as Button).get_meta("gear_id", ""))
	panel.call("activate_selection")
	var cb := _confirm_buy(panel)
	t.assert_true(cb != null, "the keyboard purchase must ask through the dialog")
	if cb != null:
		cb.pressed.emit()
	# The bought row becomes Carried/disabled and PanelNav skips it on rebind, so
	# only assert the purchase is recorded in owned_items.
	t.assert_true((g.get("owned_items") as Array).has(gid), "keyboard activation recorded the purchase")
	panel.free()
	_unguard(snap)


# --- 8. An unknown gear id is refused before any charge ----------------------

func test_unknown_gear_refused(t) -> void:
	var snap := _guard()
	var g := _game()
	if g == null:
		_unguard(snap)
		return
	g.money = 5000
	var scene: PackedScene = load(PANEL_SCENE) as PackedScene
	if scene == null:
		_unguard(snap)
		return
	var panel := scene.instantiate() as CanvasLayer
	_root().add_child(panel)
	panel.call("open", "outfit_shop")
	panel.call("_on_gear_pressed", "gear_not_a_record")
	t.assert_eq(int(g.get("money")), 5000, "money untouched for an unknown id")
	t.assert_true(not (g.get("owned_items") as Array).has("gear_not_a_record"), "nothing appended")
	panel.free()
	_unguard(snap)


## The gear button for an id in the panel's gear section.
func _gear_button(panel: CanvasLayer, id: String) -> Button:
	for ch in panel.get_children():
		var found := _scan_for_gear(ch, id)
		if found != null:
			return found
	return null


func _scan_for_gear(node: Node, id: String) -> Button:
	if node is Button and str(node.get_meta("gear_id", "")) == id:
		return node as Button
	for ch in node.get_children():
		var found := _scan_for_gear(ch, id)
		if found != null:
			return found
	return null


## The shared confirm dialog's Buy button (job "confirm-others": every purchase
## asks first, so a test that buys must confirm the dialog).
func _confirm_buy(panel: CanvasLayer) -> Button:
	var dlg := panel.get_node_or_null("ConfirmDialog") as Control
	if dlg == null:
		return null
	return dlg.get_node_or_null("VBox/Buttons/BuyButton") as Button


## Best carry_bonus among the given ids.
func _best_of(ids: Array) -> float:
	var best := 0.0
	for id in ids:
		for row in CG.gear_items():
			var d := row as Dictionary
			if str(d.get("id", "")) == str(id):
				best = maxf(best, float(d.get("carry_bonus", 0.0)))
	return best

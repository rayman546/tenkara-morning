extends RefCounted
# FAILING tests for docs/design/2026-12-18-gear-equip.md ("Tests", not the
# frame part): one equip path (Game.equip_item), buy_item through it, sync on
# every slot change, refusal while FIGHTING, save/load keeps the equipped set,
# the notebook Gear tab swaps rods by button, and the debug-only "own all
# gear" grant in the pause menu. Red today: Game.equip_item / loadout_changed
# / the Gear-tab equip buttons / the dev grant do not exist yet, so the tests
# fail on has_method/has_signal/missing-button asserts (never on a script
# error: every not-yet-existing member is probed with has_method/has_signal
# first).
#
# Leak guard (a leaked loadout broke the suite on 12-17): every test snapshots
# Game.money / owned_items / active_loadout / active_loadout_index /
# Fishing.state and restores them on EVERY exit path, and the window size is
# restored at the very start (before any measurement) so a mid-test abort
# cannot leak a resize into the next test - tests/test_ui_fit.gd pattern.


const GEAR_TYPES: Array[String] = ["rod", "line", "tippet", "fly"]
const EQUIP_WINDOW := Vector2i(936, 1020)  # tall-narrow from docs/design/2026-12-18-ui-fit.md


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node_or_null(node_name)


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _vp_rect() -> Rect2:
	var vp := _root().get_viewport()
	return vp.get_visible_rect() if vp != null else Rect2()


var _saved_root_size := Vector2i.ZERO


func _init() -> void:
	_saved_root_size = _root().size


func _restore_root() -> void:
	_root().size = _saved_root_size


# ---- Game state snapshot / restore (money, owned_items, active_loadout) ----

func _save_gear(g: Node) -> Dictionary:
	var f := _autoload("Fishing")
	return {
		"money": int(g.get("money")),
		"owned": (g.get("owned_items") as Array).duplicate(),
		"loadout": (g.get("active_loadout") as Loadout).to_dict(),
		"index": int(g.get("active_loadout_index")),
		"fishing_state": str(f.get("state")) if f != null else "IDLE",
	}


func _restore_gear(g: Node, saved: Dictionary) -> void:
	g.set("money", saved.get("money", 0))
	var owned: Array[String] = g.get("owned_items")
	owned.clear()
	for oid in saved.get("owned", []):
		owned.append(str(oid))
	var lo: Loadout = g.get("active_loadout")
	var d := saved.get("loadout", {}) as Dictionary
	lo.rod_id = str(d.get("rod_id", lo.rod_id))
	lo.line_id = str(d.get("line_id", lo.line_id))
	lo.tippet_id = str(d.get("tippet_id", lo.tippet_id))
	lo.fly_or_bait_id = str(d.get("fly_or_bait_id", lo.fly_or_bait_id))
	g.set("active_loadout_index", int(saved.get("index", 0)))
	var f := _autoload("Fishing")
	if f != null:
		f.set("state", str(saved.get("fishing_state", "IDLE")))
	g.call("sync_loadout_modifiers")


func _inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x \
			and inner.position.y >= outer.position.y \
			and inner.end.x <= outer.end.x \
			and inner.end.y <= outer.end.y


# Layout settle, copied from tests/test_ui_fit.gd: refresh every autowrap
# Label's minimum-size cache, propagate the engine's real container sort, and
# nudge the window size by a pixel and back so anchored sizes re-resolve
# synchronously. Afterwards every rect under root_node is engine-settled.
func _refresh_autowrap_min(node: Node) -> void:
	if node is Label and (node as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
		node.call("update_minimum_size")
	for c in node.get_children():
		_refresh_autowrap_min(c)


func _settle(root_node: Node, size: Vector2i) -> void:
	for _i in range(4):
		root_node.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
		_refresh_autowrap_min(root_node)
	var win := _root()
	win.size = size + Vector2i(1, 1)
	win.size = size
	root_node.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
	_refresh_autowrap_min(root_node)
	root_node.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)


func _find_button_containing(node: Node, needle: String) -> Button:
	for b in node.find_children("*", "Button", true, false):
		if str((b as Button).text).to_lower().contains(needle.to_lower()):
			return b as Button
	return null


# ---- 1. equip_item: owned / not-owned / wrong-type ----

func test_equip_item_checks_ownership_and_type(t) -> void:
	var g := _autoload("Game")
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved := _save_gear(g)
	t.assert_true(g.has_method("equip_item"), "Game.equip_item(item_id) must exist (one equip path)")
	if not g.has_method("equip_item"):
		_restore_gear(g, saved)
		return
	# Not owned -> refused, loadout untouched (baseline captured, not hard-coded).
	var baseline := (g.get("active_loadout") as Loadout).rod_id
	var r1: Dictionary = g.call("equip_item", "rod_carbon_t2")
	t.assert_eq(bool(r1.get("ok", false)), false, "equip of an unowned rod must be refused")
	t.assert_eq((g.get("active_loadout") as Loadout).rod_id, baseline, "refused equip must not change the loadout")
	# Owned but wrong type -> refused.
	if not (g.get("owned_items") as Array).has("gear_net"):
		(g.get("owned_items") as Array).append("gear_net")
	var r2: Dictionary = g.call("equip_item", "gear_net")
	t.assert_eq(bool(r2.get("ok", false)), false, "equip of a non-equippable type must be refused")
	# Owned + equippable -> equipped.
	(g.get("owned_items") as Array).append("rod_carbon_t2")
	var r3: Dictionary = g.call("equip_item", "rod_carbon_t2")
	t.assert_eq(bool(r3.get("ok", false)), true, "equip of an owned rod must succeed")
	t.assert_eq((g.get("active_loadout") as Loadout).rod_id, "rod_carbon_t2", "equip must set the rod slot")
	t.assert_true(str(r3.get("message", "")) != "", "equip must return a message")
	_restore_gear(g, saved)


# ---- 2. Every slot change calls sync_loadout_modifiers ----

func test_equip_item_syncs_every_slot(t) -> void:
	var g := _autoload("Game")
	var mods := _autoload("Modifiers")
	var reg := _autoload("Registry")
	if g == null or mods == null or reg == null:
		t.assert_true(false, "Game/Modifiers/Registry autoloads missing")
		return
	var saved := _save_gear(g)
	t.assert_true(g.has_method("equip_item"), "Game.equip_item(item_id) must exist")
	if not g.has_method("equip_item"):
		_restore_gear(g, saved)
		return
	t.assert_true(g.has_signal("loadout_changed"), "Game must emit a loadout_changed signal")
	var fired := [0]
	var on_loadout_changed := func() -> void: fired[0] += 1
	if g.has_signal("loadout_changed"):
		g.connect("loadout_changed", on_loadout_changed)
	# Rod: modifier readback - the equip_rod stat must match the NEW rod length.
	var owned: Array = g.get("owned_items")
	for id in ["rod_carbon_t2", "line_braided_t2", "tippet_3x_t2", "fly_caddis_t2"]:
		if not owned.has(id):
			owned.append(id)
	g.call("equip_item", "rod_carbon_t2")
	var rod_len := float((reg.get_item("rod_carbon_t2") as Dictionary).get("length_m", 0.0))
	t.assert_near(float(mods.get_stat("rod_length_m", 0.0)), rod_len, 0.0001,
			"equipping a rod must sync the rod-length modifier (spy readback)")
	# Line: same readback on the line stat.
	g.call("equip_item", "line_braided_t2")
	var line_len := float((reg.get_item("line_braided_t2") as Dictionary).get("length_m", 0.0))
	t.assert_near(float(mods.get_stat("line_length_m", 0.0)), line_len, 0.0001,
			"equipping a line must sync the line-length modifier")
	# Tippet and Fly: today's code skips sync for these slots; the design says
	# every slot change syncs. The signal alone does not prove sync ran, so the
	# spy is public state: drop the modifier first, then require the equip to
	# restore it (only sync_loadout_modifiers re-adds it).
	var before := [fired[0]]
	mods.call("remove", "equip_rod")
	t.assert_near(float(mods.get_stat("rod_length_m", 0.0)), 0.0, 0.0001, "spy setup: equip_rod modifier must be gone")
	g.call("equip_item", "tippet_3x_t2")
	t.assert_eq((g.get("active_loadout") as Loadout).tippet_id, "tippet_3x_t2", "equip must set the tippet slot")
	t.assert_near(float(mods.get_stat("rod_length_m", 0.0)), rod_len, 0.0001,
			"tippet equip must still run sync_loadout_modifiers (removed equip_rod must be restored)")
	t.assert_true(fired[0] > before[0], "tippet change must emit loadout_changed")
	before = [fired[0]]
	mods.call("remove", "equip_line")
	t.assert_near(float(mods.get_stat("line_length_m", 0.0)), 0.0, 0.0001, "spy setup: equip_line modifier must be gone")
	g.call("equip_item", "fly_caddis_t2")
	t.assert_eq((g.get("active_loadout") as Loadout).fly_or_bait_id, "fly_caddis_t2", "equip must set the fly slot")
	t.assert_near(float(mods.get_stat("line_length_m", 0.0)), line_len, 0.0001,
			"fly equip must still run sync_loadout_modifiers (removed equip_line must be restored)")
	t.assert_true(fired[0] > before[0], "fly change must emit loadout_changed")
	if g.has_signal("loadout_changed") and g.is_connected("loadout_changed", on_loadout_changed):
		g.disconnect("loadout_changed", on_loadout_changed)
	_restore_gear(g, saved)


# ---- 3. Refused while FIGHTING ----

func test_equip_item_refused_while_fighting(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if g == null or f == null:
		t.assert_true(false, "Game/Fishing autoloads missing")
		return
	var saved := _save_gear(g)
	t.assert_true(g.has_method("equip_item"), "Game.equip_item(item_id) must exist")
	if not g.has_method("equip_item"):
		_restore_gear(g, saved)
		return
	owned_items_append(g, "rod_carbon_t2")
	f.set("state", "FIGHTING")
	var baseline := (g.get("active_loadout") as Loadout).rod_id  # captured, not hard-coded
	var r: Dictionary = g.call("equip_item", "rod_carbon_t2")
	t.assert_eq(bool(r.get("ok", false)), false, "equip while FIGHTING must be refused")
	t.assert_true(str(r.get("message", "")).to_lower().contains("reel"),
			"refusal message must say to reel in (got '%s')" % str(r.get("message", "")))
	t.assert_eq((g.get("active_loadout") as Loadout).rod_id, baseline, "refused equip must not swap the rod")
	_restore_gear(g, saved)  # restores Fishing.state to IDLE


func owned_items_append(g: Node, item_id: String) -> void:
	var owned: Array = g.get("owned_items")
	if not owned.has(item_id):
		owned.append(item_id)


# ---- 4. buy_item equips via equip_item, refuses a second purchase ----

func test_buy_item_equips_and_refuses_second_purchase(t) -> void:
	var g := _autoload("Game")
	var econ := _autoload("Economy")
	var reg := _autoload("Registry")
	if g == null or econ == null or reg == null:
		t.assert_true(false, "Game/Economy/Registry autoloads missing")
		return
	var saved := _save_gear(g)
	# The rod must NOT already be owned: the refusal below must be about ownership.
	(g.get("owned_items") as Array).erase("rod_carbon_t2")
	t.assert_eq((g.get("owned_items") as Array).has("rod_carbon_t2"), false,
			"setup: rod_carbon_t2 must not be owned before the buy")
	# The rod slot must also start UNEQUIPPED with Carbon, so the "buy_item must
	# equip" assertion is not vacuous after a leak/prior state.
	(g.get("active_loadout") as Loadout).rod_id = "rod_bamboo_t1"
	t.assert_eq((g.get("active_loadout") as Loadout).rod_id, "rod_bamboo_t1",
			"setup: rod slot must not already be rod_carbon_t2 before the buy")
	var carbon: Dictionary = reg.get_item("rod_carbon_t2")
	var price := int(carbon.get("price", 0))
	g.set("money", price + 50)
	var r1: Dictionary = econ.call("buy_item", "rod_carbon_t2")
	t.assert_eq(bool(r1.get("ok", false)), true, "first buy must succeed")
	t.assert_eq(int(g.get("money")), 50, "first buy must charge the price once")
	t.assert_true((g.get("owned_items") as Array).has("rod_carbon_t2"), "bought rod must be owned")
	t.assert_eq((g.get("active_loadout") as Loadout).rod_id, "rod_carbon_t2", "buy_item must equip what it sold")
	# Top money back above the price so the second buy CAN be charged and the
	# refusal is due to ownership, not insufficient funds (otherwise the
	# "must not charge" assertion below is vacuous).
	g.set("money", price + 50)
	var r2: Dictionary = econ.call("buy_item", "rod_carbon_t2")
	t.assert_eq(bool(r2.get("ok", false)), false, "second buy of an owned item must be refused")
	t.assert_eq(int(g.get("money")), price + 50, "refused second purchase must not charge")
	t.assert_true(str(r2.get("message", "")).to_lower().contains("own"),
			"refusal must mention already owning the item (got '%s')" % str(r2.get("message", "")))
	t.assert_eq((g.get("active_loadout") as Loadout).rod_id, "rod_carbon_t2", "refused buy must not change the loadout")
	_restore_gear(g, saved)


# ---- 5. save/load keeps the equipped set ----

func test_save_load_keeps_equipped_set(t) -> void:
	var g := _autoload("Game")
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved := _save_gear(g)
	for id in ["rod_carbon_t2", "line_braided_t2", "tippet_3x_t2", "fly_caddis_t2"]:
		owned_items_append(g, id)
	var lo: Loadout = g.get("active_loadout")
	lo.rod_id = "rod_carbon_t2"
	lo.line_id = "line_braided_t2"
	lo.tippet_id = "tippet_3x_t2"
	lo.fly_or_bait_id = "fly_caddis_t2"
	g.set("money", 777)
	var state: Dictionary = g.call("serialize_state")
	# Wipe EVERYTHING the load must restore before round-tripping through
	# apply_state, so each restore assertion proves something: all four loadout
	# slots (sentinel t1 items), owned_items and money.
	lo.rod_id = "rod_bamboo_t1"
	lo.line_id = "line_level_t1"
	lo.tippet_id = "tippet_4x_t1"
	lo.fly_or_bait_id = "fly_kebari_t1"
	(g.get("owned_items") as Array).clear()
	g.set("money", 0)
	g.call("apply_state", state)
	t.assert_eq((g.get("active_loadout") as Loadout).rod_id, "rod_carbon_t2", "load must restore the equipped rod")
	t.assert_eq((g.get("active_loadout") as Loadout).line_id, "line_braided_t2", "load must restore the equipped line")
	t.assert_eq((g.get("active_loadout") as Loadout).tippet_id, "tippet_3x_t2", "load must restore the equipped tippet")
	t.assert_eq((g.get("active_loadout") as Loadout).fly_or_bait_id, "fly_caddis_t2", "load must restore the equipped fly")
	t.assert_true((g.get("owned_items") as Array).has("rod_carbon_t2"), "load must restore owned_items")
	t.assert_eq(int(g.get("money")), 777, "load must restore money")
	_restore_gear(g, saved)


# ---- 6. Notebook Gear tab: press the second owned rod's button ----

func test_notebook_gear_tab_swaps_rod_button(t) -> void:
	_restore_root()  # never inherit a leaked resize from a previous test
	var g := _autoload("Game")
	var nb_scene := load("res://game/ui/notebook_panel.tscn") as PackedScene
	if g == null or nb_scene == null:
		t.assert_true(false, "Game autoload or notebook_panel.tscn missing")
		_restore_root()
		return
	var saved := _save_gear(g)
	_restore_root()
	_root().size = EQUIP_WINDOW
	owned_items_append(g, "rod_carbon_t2")
	var nb := nb_scene.instantiate()
	_root().add_child(nb)
	nb.call("open")  # Gear tab is index 0
	# One row per slot, each owned item a button; find Carbon's button.
	var carbon_btn := _find_button_containing(nb, "Carbon")
	t.assert_true(carbon_btn != null, "Gear tab must list owned rods as buttons (Carbon Tenkara button missing)")
	if carbon_btn == null:
		nb.call("close")
		nb.queue_free()
		_restore_gear(g, saved)
		_restore_root()
		return
	carbon_btn.pressed.emit()
	t.assert_eq((g.get("active_loadout") as Loadout).rod_id, "rod_carbon_t2",
			"pressing the Carbon button must equip it (active_loadout.rod_id)")
	# Button states flip: equipped one disabled/marked, the other stays pressable.
	var carbon_btn2 := _find_button_containing(nb, "Carbon")
	var bamboo_btn := _find_button_containing(nb, "Bamboo")
	t.assert_true(carbon_btn2 != null and bamboo_btn != null, "Gear tab must show both owned rods after refresh")
	if carbon_btn2 != null:
		# Design: "the equipped one is marked ('Equipped') and disabled" - both.
		t.assert_true(carbon_btn2.disabled and carbon_btn2.text.contains("Equipped"),
				"the equipped rod's button must be marked 'Equipped' AND disabled (got disabled=%s text='%s')" % [carbon_btn2.disabled, carbon_btn2.text])
	if bamboo_btn != null:
		t.assert_true(not bamboo_btn.disabled, "the unequipped rod's button stays enabled")
	# Rows stay inside the viewport at 936x1020: settle the engine layout first
	# (test_ui_fit pattern), then require EVERY button rect nonzero and inside.
	_settle(nb, EQUIP_WINDOW)
	var vp := _vp_rect()
	for b in nb.find_children("*", "Button", true, false):
		var gr: Rect2 = (b as Button).get_global_rect()
		t.assert_true(gr.size.x > 0.0 and gr.size.y > 0.0,
				"gear tab button '%s' must have a settled nonzero rect (got %s at %dx%d)" % [(b as Button).text, str(gr), EQUIP_WINDOW.x, EQUIP_WINDOW.y])
		t.assert_true(_inside(gr, vp),
				"gear tab button '%s' rect %s must fit viewport %s at %dx%d" % [(b as Button).text, str(gr), str(vp), EQUIP_WINDOW.x, EQUIP_WINDOW.y])
	nb.call("close")
	nb.queue_free()
	_restore_gear(g, saved)
	_restore_root()


# ---- 7. Dev-only: grant all gear (debug builds only) ----

func test_dev_grant_all_gear_debug_only(t) -> void:
	var g := _autoload("Game")
	var reg := _autoload("Registry")
	var pause_scene := load("res://game/ui/pause_menu.tscn") as PackedScene
	if g == null or reg == null or pause_scene == null:
		t.assert_true(false, "Game/Registry autoloads or pause_menu.tscn missing")
		return
	var saved := _save_gear(g)
	var is_debug := OS.is_debug_build()
	# The seam: the pause menu gates its dev-only entries through
	# DevNotes.enabled(OS.is_debug_build()) - the SAME way the F1 notes entry is
	# gated (pause_menu.gd open()). The static seam is the release-vs-debug
	# lever the notes tests already use; no new pause-menu method is required.
	t.assert_eq(DevNotes.enabled(false), false, "DevNotes.enabled(false) must be false (release seam)")
	# Mirrors tests/test_playtest_notes.gd::test_enabled_seam exactly (an
	# ==OS.is_debug_build() assert would fail in a release build even with a
	# correct seam).
	t.assert_eq(DevNotes.enabled(true), true, "DevNotes.enabled(true) must be true")
	var pause := pause_scene.instantiate()
	_root().add_child(pause)
	pause.call("open")
	var grant_btn := _find_button_containing(pause, "own all gear")
	if DevNotes.enabled(is_debug):
		# This process runs as a debug build, so the grant entry must be present.
		t.assert_true(grant_btn != null, "a debug build must show a 'Dev: own all gear' button")
		if grant_btn != null:
			t.assert_true(grant_btn.visible, "the dev grant button must be visible in a debug build")
			var money_before := int(g.get("money"))
			grant_btn.pressed.emit()
			for itype in GEAR_TYPES:
				for raw in reg.call("items_of_type", itype):
					var item := raw as Dictionary
					t.assert_true((g.get("owned_items") as Array).has(str(item.get("id", ""))),
							"dev grant must own every %s item" % itype)
			t.assert_eq(int(g.get("money")), money_before, "dev grant must not touch money")
	else:
		# Release build: the seam is false, so the grant entry must be absent.
		t.assert_true(grant_btn == null, "when the dev seam is false the grant button must be absent")
	pause.call("close")
	pause.queue_free()
	_restore_gear(g, saved)
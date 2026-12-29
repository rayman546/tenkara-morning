extends RefCounted
# Confirm-others tests (job "confirm-others"): every purchase in the inn,
# outfit (pieces and carry gear) and pet panels asks first through
# game/ui/confirm_dialog, as the shop panel does. Nothing is charged until
# the Buy choice is confirmed; equipping or picking something already owned
# needs no confirm. New APIs are reached dynamically so a missing method
# FAILS instead of raising a script error.

const INN_SCENE := "res://game/ui/inn_panel.tscn"
const OUTFIT_SCENE := "res://game/ui/outfit_panel.tscn"
const PET_SCENE := "res://game/ui/pet_panel.tscn"
const RECIPES := preload("res://game/scripts/features/recipes.gd")
const FS := preload("res://game/scripts/features/feature_store.gd")
const CG := preload("res://game/scripts/features/carry_gear.gd")


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	return _root().get_node_or_null("Game")


func _make_inn(t, money: int) -> CanvasLayer:
	var scene := load(INN_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % INN_SCENE)
	if scene == null:
		return null
	var p := scene.instantiate() as CanvasLayer
	var g := _game()
	if g != null:
		g.set("money", money)
	_root().add_child(p)
	return p


func _make_outfit(t, money: int) -> CanvasLayer:
	var scene := load(OUTFIT_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % OUTFIT_SCENE)
	if scene == null:
		return null
	var p := scene.instantiate() as CanvasLayer
	var g := _game()
	if g != null:
		g.set("money", money)
	_root().add_child(p)
	return p


func _make_pet(t, money: int) -> CanvasLayer:
	var scene := load(PET_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % PET_SCENE)
	if scene == null:
		return null
	var p := scene.instantiate() as CanvasLayer
	var g := _game()
	if g != null:
		g.set("money", money)
	_root().add_child(p)
	return p


func _confirm_of(panel: CanvasLayer) -> Control:
	return panel.get_node_or_null("ConfirmDialog") as Control


func _drop(panel: CanvasLayer) -> void:
	if panel != null and panel.get_parent() != null:
		panel.get_parent().remove_child(panel)
		panel.free()


func _dish_button(panel: CanvasLayer, dish_id: String) -> Button:
	var list := panel.get_node_or_null("InnBox/VBox/RecipeScroll/RecipeList") as VBoxContainer
	if list == null:
		return null
	for ch in list.get_children():
		var b := ch as Button
		if b != null and str(b.get_meta("recipe_id", "")) == dish_id:
			return b
	return null


func _piece_button(panel: CanvasLayer, piece_id: String) -> Button:
	var list := panel.get_node_or_null("OutfitBox/VBox/CatalogScroll/CatalogList") as VBoxContainer
	if list == null:
		return null
	for ch in list.get_children():
		var b := ch as Button
		if b != null and str(b.get_meta("piece_id", "")) == piece_id:
			return b
	return null


func _gear_button(panel: CanvasLayer, gear_id: String) -> Button:
	var list := panel.get_node_or_null("OutfitBox/VBox/GearList") as VBoxContainer
	if list == null:
		return null
	for ch in list.get_children():
		var b := ch as Button
		if b != null and str(b.get_meta("gear_id", "")) == gear_id:
			return b
	return null


func _pet_button(panel: CanvasLayer, pet_id: String) -> Button:
	var list := panel.get_node_or_null("PetBox/VBox/Body/LeftCol/PetScroll/PetList") as VBoxContainer
	if list == null:
		return null
	for ch in list.get_children():
		var b := ch as Button
		if b != null and str(b.get_meta("pet_id", "")) == pet_id:
			return b
	return null


## 1) Inn: one click on a dish row opens the confirm dialog and charges
## nothing; the Buy button charges the price and records the dish.
func test_inn_purchase_asks_first(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload must exist")
	if g == null:
		return
	var saved := int(g.get("money"))
	var p := _make_inn(t, 400)
	if p == null:
		g.set("money", saved)
		FS.clear()
		return
	p.call("open", "unit_confirm_inn")
	var btn := _dish_button(p, "onigiri")
	t.assert_true(btn != null and not btn.disabled, "onigiri must be buyable at 400 coins")
	if btn == null:
		_drop(p)
		g.set("money", saved)
		FS.clear()
		return
	var price := int(RECIPES.recipe_of("onigiri").get("price", 0))
	btn.pressed.emit()
	var dlg := _confirm_of(p)
	t.assert_true(dlg != null and bool(dlg.visible), "an inn purchase must open the confirm dialog")
	if dlg == null:
		_drop(p)
		g.set("money", saved)
		FS.clear()
		return
	var msg := dlg.get_node_or_null("VBox/MessageLabel") as Label
	t.assert_true(msg != null and msg.text == "Buy Onigiri for %d coins?" % price,
			"dialog text must be 'Buy Onigiri for %d coins?' (got '%s')" % [price, msg.text if msg != null else ""])
	t.assert_eq(int(g.get("money")), 400, "nothing charged before confirm")
	t.assert_true(not RECIPES.is_known(FS.section("unit_confirm_inn"), "onigiri"),
			"the dish must not be recorded before confirm")
	var buy := dlg.get_node_or_null("VBox/Buttons/BuyButton") as Button
	t.assert_true(buy != null, "the dialog needs a BuyButton")
	if buy != null:
		buy.pressed.emit()
	t.assert_eq(int(g.get("money")), 400 - price, "confirming charges exactly the price")
	t.assert_true(RECIPES.is_known(FS.section("unit_confirm_inn"), "onigiri"),
			"confirming records the dish")
	t.assert_true(not bool(dlg.visible), "the dialog closes after Buy")
	_drop(p)
	g.set("money", saved)
	FS.clear()


## 2) Inn: Cancel closes the dialog and charges nothing.
func test_inn_cancel_charges_nothing(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload must exist")
	if g == null:
		return
	var saved := int(g.get("money"))
	var p := _make_inn(t, 400)
	if p == null:
		g.set("money", saved)
		FS.clear()
		return
	p.call("open", "unit_confirm_cancel")
	var btn := _dish_button(p, "onigiri")
	t.assert_true(btn != null, "onigiri must be listed")
	if btn == null:
		_drop(p)
		g.set("money", saved)
		FS.clear()
		return
	btn.pressed.emit()
	var dlg := _confirm_of(p)
	if dlg == null:
		_drop(p)
		g.set("money", saved)
		FS.clear()
		return
	var cancel := dlg.get_node_or_null("VBox/Buttons/CancelButton") as Button
	t.assert_true(cancel != null, "the dialog needs a CancelButton")
	if cancel != null:
		cancel.pressed.emit()
	t.assert_true(not bool(dlg.visible), "Cancel closes the dialog")
	t.assert_eq(int(g.get("money")), 400, "Cancel charges nothing")
	t.assert_true(not RECIPES.is_known(FS.section("unit_confirm_cancel"), "onigiri"),
			"Cancel records nothing")
	_drop(p)
	g.set("money", saved)
	FS.clear()


## 3) Outfit piece: one click opens the confirm dialog; Buy owns the piece and
## charges the price. Wearing an owned piece needs no confirm.
func test_outfit_piece_asks_first_and_owned_equip_is_free(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload must exist")
	if g == null:
		return
	var saved := int(g.get("money"))
	var p := _make_outfit(t, 1000)
	if p == null:
		g.set("money", saved)
		FS.clear()
		return
	p.call("open", "outfit_shop")
	var btn := _piece_button(p, "hat_straw_t1")
	t.assert_true(btn != null and not btn.disabled, "hat_straw_t1 must be buyable at 1000 coins")
	if btn == null:
		_drop(p)
		g.set("money", saved)
		FS.clear()
		return
	btn.pressed.emit()
	var dlg := _confirm_of(p)
	t.assert_true(dlg != null and bool(dlg.visible), "an outfit purchase must open the confirm dialog")
	if dlg == null:
		_drop(p)
		g.set("money", saved)
		FS.clear()
		return
	t.assert_eq(int(g.get("money")), 1000, "nothing charged before confirm")
	t.assert_true(not (FS.section("outfits").get("owned_outfits", []) as Array).has("hat_straw_t1"),
			"no ownership before confirm")
	var buy := dlg.get_node_or_null("VBox/Buttons/BuyButton") as Button
	if buy != null:
		buy.pressed.emit()
	t.assert_eq(int(g.get("money")), 880, "confirming charges the price")
	t.assert_true((FS.section("outfits").get("owned_outfits", []) as Array).has("hat_straw_t1"),
			"confirming owns the piece")
	# Now owned: wearing needs no confirm and charges nothing.
	var wear := _piece_button(p, "hat_straw_t1")
	t.assert_true(wear != null and not wear.disabled, "the owned piece becomes wearable")
	if wear != null:
		wear.pressed.emit()
	t.assert_eq(int(g.get("money")), 880, "wearing an owned piece charges nothing")
	t.assert_true(not bool(dlg.visible), "wearing must not open the dialog")
	var worn: Dictionary = FS.section("outfits").get("outfits", {}) as Dictionary
	t.assert_eq(str(worn.get("hat", "")), "hat_straw_t1", "wearing sets the hat slot")
	_drop(p)
	g.set("money", saved)
	FS.clear()


## 4) Carry gear: one click opens the confirm dialog; Buy records ownership.
func test_carry_gear_asks_first(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload must exist")
	if g == null:
		return
	var saved := int(g.get("money"))
	var p := _make_outfit(t, 5000)
	if p == null:
		g.set("money", saved)
		FS.clear()
		return
	p.call("open", "outfit_shop")
	var id := ""
	for row in CG.gear_items():
		id = str((row as Dictionary).get("id", ""))
		break
	var btn := _gear_button(p, id)
	t.assert_true(btn != null and not btn.disabled, "the first gear record must be buyable")
	if btn == null or id == "":
		_drop(p)
		g.set("money", saved)
		FS.clear()
		return
	var price := 0
	for row in CG.gear_items():
		if str((row as Dictionary).get("id", "")) == id:
			price = int((row as Dictionary).get("price", 0))
			break
	btn.pressed.emit()
	var dlg := _confirm_of(p)
	t.assert_true(dlg != null and bool(dlg.visible), "a carry-gear purchase must open the confirm dialog")
	if dlg == null:
		_drop(p)
		g.set("money", saved)
		FS.clear()
		return
	t.assert_eq(int(g.get("money")), 5000, "nothing charged before confirm")
	t.assert_true(not (g.get("owned_items") as Array).has(id), "no ownership before confirm")
	var buy := dlg.get_node_or_null("VBox/Buttons/BuyButton") as Button
	if buy != null:
		buy.pressed.emit()
	t.assert_eq(int(g.get("money")), 5000 - price, "confirming charges the price")
	t.assert_true((g.get("owned_items") as Array).has(id), "confirming records ownership")
	t.assert_true(not bool(dlg.visible), "the dialog closes after Buy")
	_drop(p)
	g.set("money", saved)
	FS.clear()


## 5) Pet: one click on a priced row opens the confirm dialog; Buy owns the
## pet and charges the price. Picking an owned pet needs no confirm.
func test_pet_purchase_asks_first_and_owned_pick_is_free(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload must exist")
	if g == null:
		return
	var saved := int(g.get("money"))
	var p := _make_pet(t, 500)
	if p == null:
		g.set("money", saved)
		FS.clear()
		return
	p.call("open", "pet_store")
	var btn := _pet_button(p, "corgi")
	t.assert_true(btn != null and not btn.disabled, "corgi must be buyable at 500 coins")
	if btn == null:
		_drop(p)
		g.set("money", saved)
		FS.clear()
		return
	btn.pressed.emit()
	var dlg := _confirm_of(p)
	t.assert_true(dlg != null and bool(dlg.visible), "a pet purchase must open the confirm dialog")
	if dlg == null:
		_drop(p)
		g.set("money", saved)
		FS.clear()
		return
	t.assert_eq(int(g.get("money")), 500, "nothing charged before confirm")
	t.assert_true(not (FS.section("pets").get("pets", []) as Array).has("corgi"),
			"no ownership before confirm")
	var buy := dlg.get_node_or_null("VBox/Buttons/BuyButton") as Button
	if buy != null:
		buy.pressed.emit()
	t.assert_eq(int(g.get("money")), 380, "confirming charges the price")
	t.assert_true((FS.section("pets").get("pets", []) as Array).has("corgi"), "confirming owns the pet")
	# Picking the owned pet needs no confirm and charges nothing.
	var pick := p.get_node_or_null("PetBox/VBox/Body/RightCol/PickButton") as Button
	t.assert_true(pick != null, "PickButton must exist")
	if pick != null:
		pick.pressed.emit()
	t.assert_eq(int(g.get("money")), 380, "picking an owned pet charges nothing")
	t.assert_true(not bool(dlg.visible), "picking must not open the dialog")
	t.assert_eq(str(FS.section("pets").get("active_pet", "")), "corgi", "picking marks the active pet")
	_drop(p)
	g.set("money", saved)
	FS.clear()

extends RefCounted
## Pet store (skeleton): the keeper_pets business record and its npc file, the
## pet panel scene contract open(id)/close()/is_open() on a plain 800x600 screen,
## buy / choose active / rename driven through FeatureStore.section("pets"),
## wild cards locked until the museum unlocks them, and pet_follower.spawn()
## placing a named marker that trails the angler. New APIs are reached
## dynamically so a missing method FAILS instead of raising a script error.

const PANEL_SCENE := "res://game/ui/pet_panel.tscn"
const FOLLOWER_SCRIPT := "res://game/scripts/features/pet_follower.gd"
const PETS_SCRIPT := "res://game/scripts/features/pets.gd"
const STORE_SCRIPT := "res://game/scripts/features/feature_store.gd"
const MUSEUM_SCRIPT := "res://game/scripts/features/museum.gd"
const BIZ_SCRIPT := "res://game/scripts/features/businesses.gd"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	return _root().get_node_or_null(node_name)


func _json(t, path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		t.assert_true(false, "%s must exist" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		t.assert_true(false, "%s must parse to a JSON object" % path)
		return {}
	return parsed as Dictionary


## 1) The shipped records: a pet-store business pointing at the panel scene and
## its keeper npc, and that npc's shop_role equals the business id.
func test_pet_store_records(t) -> void:
	var biz := _json(t, "res://data/businesses/keeper_pets.json")
	if biz.is_empty():
		return
	t.assert_eq(str(biz.get("keeper", "")), "keeper_pets", "pet business keeper")
	t.assert_true(str(biz.get("title", "")) != "", "pet business needs a title")
	t.assert_eq(str(biz.get("area_id", "")), "town", "pet store stands in town")
	t.assert_eq(str(biz.get("panel", "")), PANEL_SCENE, "pet business panel scene path")
	var npc := _json(t, "res://data/npc/keeper_pets.json")
	if npc.is_empty():
		return
	t.assert_true(str(npc.get("name", "")) != "", "keeper npc needs a name")
	t.assert_eq(str(npc.get("character_sprite", "")), "keeper_pets", "keeper sprite")
	t.assert_eq(str(npc.get("shop_role", "")), str(biz.get("id", "")),
			"keeper shop_role must equal the business id")
	t.assert_true((npc.get("persona", "") as String) != "", "keeper needs a persona")


## 2) The panel scene: it instantiates, fits 800x600, and satisfies
## open(id)/close()/is_open() with a title from the business record.
func test_pet_panel_contract(t) -> void:
	var scene := load(PANEL_SCENE) as PackedScene
	if scene == null:
		t.assert_true(false, "%s must load" % PANEL_SCENE)
		return
	var panel := scene.instantiate()
	if panel == null:
		t.assert_true(false, "pet panel must instantiate")
		return
	_root().add_child(panel)
	t.assert_true(panel.has_method("open"), "pet panel needs open(id)")
	t.assert_true(panel.has_method("close"), "pet panel needs close()")
	t.assert_true(panel.has_method("is_open"), "pet panel needs is_open()")
	t.assert_true(not bool(panel.call("is_open")), "panel starts closed")
	panel.call("open", "pet_store")
	t.assert_true(bool(panel.call("is_open")), "open(id) opens the panel")
	var box := panel.get_node_or_null("PetBox") as Control
	t.assert_true(box != null, "PetBox must exist")
	if box != null:
		t.assert_true(box.offset_right - box.offset_left <= 800.0
				and box.offset_bottom - box.offset_top <= 600.0
				and box.offset_right - box.offset_left > 0.0,
				"pet panel fits inside 800x600")
	var title := panel.get_node_or_null("PetBox/VBox/Header/TitleLabel") as Label
	t.assert_true(title != null and title.text != "", "title label must carry the keeper title")
	panel.call("close")
	t.assert_true(not bool(panel.call("is_open")), "close hides the panel")
	panel.free()


## 3) Buy through the panel: money leaves Game, the pet lands in
## FeatureStore.section("pets"), and a museum pet stays locked until unlocked.
func test_pet_buy_and_lock(t) -> void:
	var store: RefCounted = load(STORE_SCRIPT).new()
	store.call("clear")
	var state: Dictionary = store.call("section", "pets")
	var game := _autoload("Game")
	if game != null:
		game.money = 500
	var scene := load(PANEL_SCENE) as PackedScene
	var panel := scene.instantiate()
	_root().add_child(panel)
	panel.call("open", "pet_store")
	var list := panel.get_node_or_null("PetBox/VBox/Body/LeftCol/PetScroll/PetList")
	t.assert_true(list != null, "PetList must exist")
	if list == null:
		panel.free()
		return
	var owned_btn: Button = null
	var wild_btn: Button = null
	for ch in list.get_children():
		var btn := ch as Button
		if btn == null or not btn.has_meta("pet_id"):
			continue
		if str(btn.get_meta("pet_id")) == "corgi":
			owned_btn = btn
		elif str(btn.get_meta("pet_id")) == "tanuki":
			wild_btn = btn
	t.assert_true(owned_btn != null, "PetList must list the corgi")
	t.assert_true(wild_btn != null, "PetList must list the tanuki wild card")
	if owned_btn != null:
		t.assert_true(not owned_btn.disabled, "a pet row stays selectable")
		owned_btn.pressed.emit()
		var cb := _confirm_buy(panel)
		t.assert_true(cb != null, "the pet purchase must ask through the confirm dialog")
		if cb != null:
			cb.pressed.emit()
	t.assert_true((state.get("pets", []) as Array).has("corgi"), "corgi owned after the panel buy")
	if game != null:
		t.assert_eq(game.money, 380, "corgi costs 120 coins")
	if wild_btn != null:
		t.assert_true(not wild_btn.disabled, "a locked wild card row stays selectable")
		wild_btn.pressed.emit()
		t.assert_true(not (state.get("pets", []) as Array).has("tanuki"), "locked wild card stays unowned")
	t.assert_true(wild_btn.text.find("locked") >= 0, "a locked wild card reads as locked")
	panel.call("close")
	panel.free()
	store.call("clear")


## 4) Choose the active pet and rename it through the panel.
func test_pet_active_and_rename(t) -> void:
	var store: RefCounted = load(STORE_SCRIPT).new()
	store.call("clear")
	var state: Dictionary = store.call("section", "pets")
	var game := _autoload("Game")
	if game != null:
		game.money = 500
	var scene := load(PANEL_SCENE) as PackedScene
	var panel := scene.instantiate()
	_root().add_child(panel)
	panel.call("open", "pet_store")
	var list := panel.get_node_or_null("PetBox/VBox/Body/LeftCol/PetScroll/PetList")
	if list == null:
		panel.free()
		return
	var corgi_btn: Button = null
	for ch in list.get_children():
		var btn := ch as Button
		if btn != null and str(btn.get_meta("pet_id", "")) == "corgi":
			corgi_btn = btn
	if corgi_btn != null:
		corgi_btn.pressed.emit()
		var cb := _confirm_buy(panel)
		if cb != null:
			cb.pressed.emit()
	t.assert_true((state.get("pets", []) as Array).has("corgi"), "corgi owned")
	var pick := panel.get_node_or_null("PetBox/VBox/Body/RightCol/PickButton") as Button
	t.assert_true(pick != null and not pick.disabled, "PickButton must be usable once a pet is owned")
	if pick != null:
		pick.pressed.emit()
	t.assert_eq(str(state.get("active_pet", "")), "corgi", "PickButton marks the active pet")
	var field := panel.get_node_or_null("PetBox/VBox/Body/RightCol/RenameField") as LineEdit
	t.assert_true(field != null, "RenameField must exist")
	if field != null:
		field.text = "Biscuit"
		var ren := panel.get_node_or_null("PetBox/VBox/Body/RightCol/RenameButton") as Button
		t.assert_true(ren != null, "RenameButton must exist")
		if ren != null:
			ren.pressed.emit()
	t.assert_eq(str((state.get("pet_names", {}) as Dictionary).get("corgi", "")), "Biscuit",
			"RenameButton stores the name override")
	panel.call("close")
	panel.free()
	store.call("clear")


## 4b) Mouse selection: hovering a non-first row moves the selection there, and
## Pick/Rename then target that pet, not the default index.
func test_pet_mouse_selection(t) -> void:
	var store: RefCounted = load(STORE_SCRIPT).new()
	store.call("clear")
	var state: Dictionary = store.call("section", "pets")
	var game := _autoload("Game")
	if game != null:
		game.money = 500
	var scene := load(PANEL_SCENE) as PackedScene
	var panel := scene.instantiate()
	_root().add_child(panel)
	panel.call("open", "pet_store")
	var list := panel.get_node_or_null("PetBox/VBox/Body/LeftCol/PetScroll/PetList")
	if list == null:
		panel.free()
		return
	var shiba: Button = null
	for ch in list.get_children():
		var btn := ch as Button
		if btn != null and str(btn.get_meta("pet_id", "")) == "shiba_inu":
			shiba = btn
			break
	t.assert_true(shiba != null, "PetList must list the shiba")
	if shiba != null:
		shiba.emit_signal("mouse_entered")
		shiba.pressed.emit()
		var cb := _confirm_buy(panel)
		if cb != null:
			cb.pressed.emit()
		t.assert_true((state.get("pets", []) as Array).has("shiba_inu"), "the hovered row buys on click")
	var pick := panel.get_node_or_null("PetBox/VBox/Body/RightCol/PickButton") as Button
	if pick != null:
		pick.pressed.emit()
	t.assert_eq(str(state.get("active_pet", "")), "shiba_inu", "Pick targets the hovered pet")
	var field := panel.get_node_or_null("PetBox/VBox/Body/RightCol/RenameField") as LineEdit
	if field != null:
		field.text = "Mochi"
		var ren := panel.get_node_or_null("PetBox/VBox/Body/RightCol/RenameButton") as Button
		if ren != null:
			ren.pressed.emit()
	t.assert_eq(str((state.get("pet_names", {}) as Dictionary).get("shiba_inu", "")), "Mochi",
			"Rename targets the hovered pet")
	var intro := panel.get_node_or_null("PetBox/VBox/Body/LeftCol/KeeperLineScroll/KeeperLine") as Label
	t.assert_true(intro != null and intro.text.find("Corgi") >= 0,
			"the keeper line introduces the animals by name")
	panel.call("close")
	panel.free()
	store.call("clear")


## 4c) Museum donations unlock a wild card in the panel and it is acquired free.
func test_pet_museum_unlock(t) -> void:
	var store: RefCounted = load(STORE_SCRIPT).new()
	store.call("clear")
	var mus_state: Dictionary = store.call("section", "museum")
	var wild := ""
	for row in load(PETS_SCRIPT).call("load_rows"):
		var r := row as Dictionary
		if str(r.get("unlock", "")) != "":
			wild = str(r.get("id", ""))
			break
	mus_state["pets"] = [wild]  # a museum milestone grant lives in the museum section
	if wild == "":
		store.call("clear")
		return
	var game := _autoload("Game")
	if game != null:
		game.money = 0
	var scene := load(PANEL_SCENE) as PackedScene
	var panel := scene.instantiate()
	_root().add_child(panel)
	panel.call("open", "pet_store")
	var list := panel.get_node_or_null("PetBox/VBox/Body/LeftCol/PetScroll/PetList")
	var wild_btn: Button = null
	if list != null:
		for ch in list.get_children():
			var btn := ch as Button
			if btn != null and str(btn.get_meta("pet_id", "")) == wild:
				wild_btn = btn
				break
	t.assert_true(wild_btn != null, "the wild card must be listed")
	if wild_btn != null:
		wild_btn.pressed.emit()
	t.assert_true((store.call("section", "pets").get("pets", []) as Array).has(wild),
			"an unlocked wild card is acquired")
	if game != null:
		t.assert_eq(game.money, 0, "an unlocked wild card costs nothing")
	panel.call("close")
	panel.free()
	store.call("clear")


## 4d) The real business path: keeper npc shop_role -> business record ->
## AreaBase._open_business instances the pet panel scene and opens it, and the
## panel title comes from the record (not a bare panel.open call).
func test_pet_panel_via_area_business_path(t) -> void:
	var npc := _json(t, "res://data/npc/keeper_pets.json")
	if npc.is_empty():
		return
	var role := str(npc.get("shop_role", ""))
	t.assert_true(role != "", "keeper npc carries a shop_role")
	var bs := load(BIZ_SCRIPT) as GDScript
	var biz: Dictionary = bs.new().call("for_id", role)
	t.assert_true(not biz.is_empty(), "shop_role resolves to a business record")
	t.assert_eq(str(biz.get("panel", "")), PANEL_SCENE, "the business panel is the pet panel scene")
	var area := AreaBase.new()
	area.area_id = "no_such_pet_fixture_area"  # _ready fails fast (engine error, not a failure)
	_root().add_child(area)
	area.call("_open_business", biz)
	var panel := area.get_node_or_null("BusinessPanel_pet_store") as Node
	t.assert_true(panel != null, "_open_business instances the pet panel")
	if panel == null:
		area.free()
		return
	t.assert_true(panel.has_method("open") and panel.has_method("close") and panel.has_method("is_open"),
			"the pet panel honours the business panel contract")
	t.assert_true(bool(panel.call("is_open")), "the business path opens the panel")
	var title := panel.get_node_or_null("PetBox/VBox/Header/TitleLabel") as Label
	t.assert_true(title != null and title.text == str(biz.get("title", "")),
			"the panel title comes from the business record")
	area.call("_close_biz_panels")
	t.assert_true(not bool(panel.call("is_open")), "the business path closes the panel")
	area.free()


## 4e) Keyboard: move_up/move_down move the selection, ui_accept presses the
## selected row, ui_cancel closes the panel (the engine's input dispatch path).
func test_pet_keyboard(t) -> void:
	var store: RefCounted = load(STORE_SCRIPT).new()
	store.call("clear")
	var state: Dictionary = store.call("section", "pets")
	var game := _autoload("Game")
	if game != null:
		game.money = 500
	var scene := load(PANEL_SCENE) as PackedScene
	var panel := scene.instantiate()
	_root().add_child(panel)
	panel.call("open", "pet_store")
	var list := panel.get_node_or_null("PetBox/VBox/Body/LeftCol/PetScroll/PetList")
	t.assert_true(list != null and list.get_child_count() >= 2, "PetList must list several pets")
	if list == null or list.get_child_count() < 2:
		panel.free()
		store.call("clear")
		return
	var first := list.get_child(0) as Button
	var second := list.get_child(1) as Button
	_dispatch(panel, "move_down")
	t.assert_true(second.modulate.r > first.modulate.r, "move_down selects the second row")
	_dispatch(panel, "move_up")
	t.assert_true(first.modulate.r > second.modulate.r, "move_up selects the first row")
	_dispatch(panel, "ui_accept")
	var cb := _confirm_buy(panel)
	t.assert_true(cb != null, "the keyboard purchase must ask through the dialog")
	if cb != null:
		cb.pressed.emit()
	t.assert_true((state.get("pets", []) as Array).has("corgi"), "ui_accept buys the selected row")
	_dispatch(panel, "ui_cancel")
	t.assert_true(not bool(panel.call("is_open")), "ui_cancel closes the panel")
	panel.free()
	store.call("clear")


## Dispatch one action through the panel's _unhandled_input (the engine path).
func _dispatch(p: Node, action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	p.call("_unhandled_input", ev)


## The shared confirm dialog's Buy button (job "confirm-others": every purchase
## asks first, so a test that buys must confirm the dialog).
func _confirm_buy(panel: CanvasLayer) -> Button:
	var dlg := panel.get_node_or_null("ConfirmDialog") as Control
	if dlg == null:
		return null
	return dlg.get_node_or_null("VBox/Buttons/BuyButton") as Button


## 4f) Pick feedback: choosing an unowned/locked pet while another is active
## keeps the old active pet and the message says so, never "Active pet: none".
func test_pet_pick_feedback(t) -> void:
	var store: RefCounted = load(STORE_SCRIPT).new()
	store.call("clear")
	var state: Dictionary = store.call("section", "pets")
	var game := _autoload("Game")
	if game != null:
		game.money = 500
	var scene := load(PANEL_SCENE) as PackedScene
	var panel := scene.instantiate()
	_root().add_child(panel)
	panel.call("open", "pet_store")
	var list := panel.get_node_or_null("PetBox/VBox/Body/LeftCol/PetScroll/PetList")
	var corgi_btn: Button = null
	var tanuki_btn: Button = null
	if list != null:
		for ch in list.get_children():
			var btn := ch as Button
			if btn == null:
				continue
			if str(btn.get_meta("pet_id", "")) == "corgi":
				corgi_btn = btn
			elif str(btn.get_meta("pet_id", "")) == "tanuki":
				tanuki_btn = btn
	t.assert_true(corgi_btn != null and tanuki_btn != null, "PetList must list corgi and tanuki")
	if corgi_btn == null or tanuki_btn == null:
		panel.free()
		store.call("clear")
		return
	corgi_btn.pressed.emit()
	var cb := _confirm_buy(panel)
	if cb != null:
		cb.pressed.emit()
	var pick := panel.get_node_or_null("PetBox/VBox/Body/RightCol/PickButton") as Button
	t.assert_true(pick != null, "PickButton must exist")
	if pick != null:
		pick.pressed.emit()
	t.assert_eq(str(state.get("active_pet", "")), "corgi", "corgi is the active pet")
	tanuki_btn.pressed.emit()  # selects the locked, unowned row
	if pick != null:
		pick.pressed.emit()
	t.assert_eq(str(state.get("active_pet", "")), "corgi", "the old active pet remains")
	var msg := panel.get_node_or_null("PetBox/VBox/MessageScroll/MessageLabel") as Label
	t.assert_true(msg != null and msg.text.find("none") < 0,
			"Pick on an unowned pet must not report 'Active pet: none'")
	panel.free()
	store.call("clear")


## 4g) An empty rename must not store a name override and says "Nothing to rename.".
func test_pet_empty_rename(t) -> void:
	var store: RefCounted = load(STORE_SCRIPT).new()
	store.call("clear")
	var state: Dictionary = store.call("section", "pets")
	var game := _autoload("Game")
	if game != null:
		game.money = 500
	var scene := load(PANEL_SCENE) as PackedScene
	var panel := scene.instantiate()
	_root().add_child(panel)
	panel.call("open", "pet_store")
	var list := panel.get_node_or_null("PetBox/VBox/Body/LeftCol/PetScroll/PetList")
	var corgi_btn: Button = null
	if list != null:
		for ch in list.get_children():
			var btn := ch as Button
			if btn != null and str(btn.get_meta("pet_id", "")) == "corgi":
				corgi_btn = btn
	if corgi_btn != null:
		corgi_btn.pressed.emit()
	var cb := _confirm_buy(panel)
	if cb != null:
		cb.pressed.emit()
	var field := panel.get_node_or_null("PetBox/VBox/Body/RightCol/RenameField") as LineEdit
	var ren := panel.get_node_or_null("PetBox/VBox/Body/RightCol/RenameButton") as Button
	if field != null:
		field.text = "   "
	if ren != null:
		ren.pressed.emit()
	var names: Variant = state.get("pet_names", {})
	t.assert_true(not (names is Dictionary and (names as Dictionary).has("corgi")),
			"an empty rename must not store a name override")
	var msg := panel.get_node_or_null("PetBox/VBox/MessageScroll/MessageLabel") as Label
	t.assert_true(msg != null and msg.text.find("Nothing to rename") >= 0,
			"an empty rename says 'Nothing to rename.'")
	panel.free()
	store.call("clear")


## 5) pet_follower.spawn(): a named marker near the angler when a pet is active,
## nothing when no pet is active, and step() pulls the marker toward the target.
func test_pet_follower(t) -> void:
	var script := load(FOLLOWER_SCRIPT) as GDScript
	if script == null:
		t.assert_true(false, "%s must load" % FOLLOWER_SCRIPT)
		return
	var store: RefCounted = load(STORE_SCRIPT).new()
	store.call("clear")
	var state: Dictionary = store.call("section", "pets")
	state["pets"] = ["corgi"]
	state["active_pet"] = "corgi"
	var area := Node3D.new()
	var angler := Node3D.new()
	angler.name = "Angler"
	angler.position = Vector3(3.0, 0.0, 0.0)
	area.add_child(angler)
	_root().add_child(area)
	var marker: Node3D = script.call("spawn", area, angler)
	t.assert_true(marker != null, "spawn() must return a marker node when a pet is active")
	if marker != null:
		t.assert_true(marker.get_parent() == area, "the marker must parent to the area node")
		var label := marker.get_node_or_null("NameLabel") as Label3D
		t.assert_true(label != null and label.text != "", "marker needs a pet-name label")
		t.assert_true(marker.global_position.distance_to(angler.global_position) < 4.0,
				"the marker starts near the angler")
		script.call("step", marker, angler.global_position, 1.0)
		t.assert_true(marker.global_position.distance_to(angler.global_position) < 1.0,
				"step() pulls the marker onto the angler")
		marker.free()
	state["active_pet"] = ""
	var cleared: Node3D = script.call("spawn", area, angler)
	t.assert_true(cleared == null, "spawn() returns null with no active pet")
	state["active_pet"] = "corgi"
	state["pet_names"] = {"corgi": "Biscuit"}
	script.call("refresh", area)
	var refreshed := area.get_node_or_null("PetFollower")
	t.assert_true(refreshed != null, "refresh() respawns the marker after a rename")
	var lbl := refreshed.get_node_or_null("NameLabel") as Label3D
	t.assert_true(lbl != null and lbl.text == "Biscuit", "refresh() picks up the new name")
	t.assert_true(refreshed.global_position.distance_to(
			angler.global_position + Vector3(0.0, 0.1, 0.9)) < 0.01,
		"the trailing offset is applied once")
	area.free()
	store.call("clear")


## 6) The Pets helpers the panel rides still behave (buy, active, rename).
func test_pets_helpers_still_work(t) -> void:
	var pets: RefCounted = load(PETS_SCRIPT).new()
	if pets == null:
		t.assert_true(false, "pets.gd must instantiate")
		return
	var state := {"pets": [], "active_pet": ""}
	var res: Dictionary = pets.call("buy", state, "corgi", 200.0, [])
	t.assert_eq(bool(res.get("ok", false)), true, "corgi buy")
	t.assert_eq(pets.call("set_active", state, "corgi") as String, "corgi", "active pet")
	t.assert_eq(pets.call("rename", state, "corgi", "Biscuit") as String, "Biscuit", "rename")
	t.assert_true((pets.call("row_of", "tanuki") as Dictionary).get("unlock", "") == "museum",
			"tanuki is a museum wild card")
	var biz: RefCounted = load(BIZ_SCRIPT).new()
	var mus: RefCounted = load(MUSEUM_SCRIPT).new()
	t.assert_true(mus.call("unlocked_pets", {"pets": []} as Dictionary).is_empty(),
			"no museum pets without donations")

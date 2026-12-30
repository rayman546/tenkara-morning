extends RefCounted
# Save-slot contract: pause-menu Save must land in the slot the title Continue
# reads (slot 0), and area travel must autosave. Tests run against real
# user:// save files: back up save_0/save_1 (main + .bak + .tmp — Save.write()
# rotates the last good save to .bak, and a leftover .bak makes has_save() true
# for later tests), remove them, restore at the end.


const SLOTS: Array[int] = [0, 1]
const SUFFIXES: Array[String] = ["", ".bak", ".tmp"]


var _backups: Dictionary = {}


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node(node_name) if r.has_node(node_name) else null


func _slot_path(slot: int) -> String:
	return "user://save_%d.json" % slot


func _backup_and_clear() -> void:
	_backups.clear()
	for s in SLOTS:
		for suffix in SUFFIXES:
			var p := _slot_path(s) + suffix
			if FileAccess.file_exists(p):
				_backups[p] = FileAccess.get_file_as_string(p)
	_remove_slots()


func _remove_slots() -> void:
	for s in SLOTS:
		for suffix in SUFFIXES:
			var p := _slot_path(s) + suffix
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _restore_slots() -> void:
	_remove_slots()
	for p in _backups.keys():
		var f := FileAccess.open(str(p), FileAccess.WRITE)
		if f != null:
			f.store_string(str(_backups[p]))
			f.close()


# 1. Pause-menu Save must write the slot the title Continue reads (slot 0).
func test_pause_save_writes_slot0_title_reads_slot0(t) -> void:
	var menu_scene: PackedScene = load("res://game/ui/pause_menu.tscn")
	t.assert_true(menu_scene != null, "pause_menu.tscn should load")
	if menu_scene == null:
		return
	var save_node := _autoload("Save")
	var game := _autoload("Game")
	t.assert_true(save_node != null and game != null, "Save/Game autoloads missing")
	if save_node == null or game == null:
		return
	_backup_and_clear()
	var old_money: int = game.money
	game.money = 321
	var menu := menu_scene.instantiate()
	_root().add_child(menu)
	menu.call("open")
	var save_btn := menu.get_node_or_null("PauseBox/VBox/SaveButton") as Button
	t.assert_true(save_btn != null, "PauseBox/VBox/SaveButton missing")
	if save_btn != null:
		save_btn.pressed.emit()
	t.assert_true(save_node.call("has_save", 0), "title Continue reads slot 0: pause Save must write slot 0")
	t.assert_true(not save_node.call("has_save", 1), "pause Save must not only write slot 1 (title can never see it)")
	var loaded: Dictionary = save_node.call("read", 0)
	t.assert_eq(int(loaded.get("money", -1)), 321, "slot 0 save carries Game.money")
	t.assert_eq(int(loaded.get("version", -1)), int(save_node.CURRENT_VERSION), "slot 0 save version")
	var label := menu.get_node_or_null("PauseBox/VBox/StatusLabel") as Label
	t.assert_true(label != null and str(label.text).to_lower().contains("saved"),
			"StatusLabel should show a saved message, got: %s" % (label.text if label != null else "<no label>"))
	menu.call("close")
	_root().remove_child(menu)
	menu.free()
	game.money = old_money
	_restore_slots()


# 2. Title Continue visibility follows slot 0 (not slot 1).
func test_title_continue_follows_slot0(t) -> void:
	var title_scene: PackedScene = load("res://game/scenes/title.tscn")
	t.assert_true(title_scene != null, "title.tscn should load")
	if title_scene == null:
		return
	var save_node := _autoload("Save")
	if save_node == null:
		t.assert_true(false, "Save autoload missing")
		return
	_backup_and_clear()
	# Slot 0 present -> Continue visible.
	t.assert_true(save_node.call("write", 0, {"money": 42}), "setup: write slot 0")
	var title := title_scene.instantiate()
	_root().add_child(title)
	var cont := title.get_node_or_null("Buttons/ContinueButton") as Button
	t.assert_true(cont != null, "Buttons/ContinueButton missing")
	if cont != null:
		t.assert_true(cont.visible, "Continue visible with slot 0 present")
	_root().remove_child(title)
	title.free()
	# Slot 0 gone, slot 1 present only -> Continue hidden (slot 1 must not count).
	_remove_slots()
	t.assert_true(save_node.call("write", 1, {"money": 7}), "setup: write slot 1 only")
	title = title_scene.instantiate()
	_root().add_child(title)
	cont = title.get_node_or_null("Buttons/ContinueButton") as Button
	if cont != null:
		t.assert_true(not cont.visible, "Continue hidden when only slot 1 exists (title must read slot 0)")
	_root().remove_child(title)
	title.free()
	_restore_slots()


func _call_should_autosave(game: Node, from_path: String, to_path: String) -> bool:
	# Prefer the instance method: in Godot 4 static methods are also visible
	# via has_method, and calling one through an instance works fine. Only fall
	# back to the Script when the instance has no such method (e.g. the impl is
	# static-only on the attached script), so we never blind-call a script that
	# may not have the method.
	if game.has_method("should_autosave_travel"):
		return bool(game.call("should_autosave_travel", from_path, to_path))
	var script: Script = game.get_script()
	if script != null and script.has_method("should_autosave_travel"):
		return bool(script.call("should_autosave_travel", from_path, to_path))
	return false


# 3. Game.autosave() exists and writes slot 0.
func test_game_autosave_writes_slot0(t) -> void:
	var game := _autoload("Game")
	var save_node := _autoload("Save")
	t.assert_true(game != null and save_node != null, "Game/Save autoloads missing")
	if game == null or save_node == null:
		return
	t.assert_true(game.has_method("autosave"), "Game.autosave() must exist")
	if not game.has_method("autosave"):
		return
	_backup_and_clear()
	var old_money: int = game.money
	game.money = 654
	var ok: bool = bool(game.call("autosave"))
	t.assert_true(ok, "Game.autosave() returns true")
	t.assert_true(save_node.call("has_save", 0), "autosave writes slot 0")
	var loaded: Dictionary = save_node.call("read", 0)
	t.assert_eq(int(loaded.get("money", -1)), 654, "autosaved slot 0 carries Game.money")
	game.money = old_money
	_restore_slots()


# 4. should_autosave_travel(from, to): travel between areas autosaves; entering/
# leaving the title scene does not.
func test_should_autosave_travel(t) -> void:
	var game := _autoload("Game")
	if game == null:
		t.assert_true(false, "Game autoload missing")
		return
	var script: Script = game.get_script()
	var exists: bool = game.has_method("should_autosave_travel") or (script != null and script.has_method("should_autosave_travel"))
	t.assert_true(exists, "Game.should_autosave_travel(from_scene_path, to_scene_path) must exist")
	if not exists:
		return
	t.assert_true(_call_should_autosave(game, "res://game/scenes/town.tscn", "res://game/scenes/stream2.tscn"),
			"town -> stream2 travel should autosave")
	t.assert_true(_call_should_autosave(game, "res://game/scenes/stream2.tscn", "res://game/scenes/town.tscn"),
			"stream2 -> town travel should autosave")
	t.assert_true(_call_should_autosave(game, "res://game/scenes/town.tscn", "res://game/scenes/test_interior.tscn"),
			"town -> interior travel should autosave")
	t.assert_true(not _call_should_autosave(game, "res://game/scenes/title.tscn", "res://game/scenes/town.tscn"),
			"leaving title (New Game/Continue) must not autosave")
	t.assert_true(not _call_should_autosave(game, "res://game/scenes/town.tscn", "res://game/scenes/title.tscn"),
			"quitting to title must not autosave")
	t.assert_true(not _call_should_autosave(game, "", "res://game/scenes/town.tscn"),
			"empty from-scene must not autosave")


# 5. Round trip: autosave then apply_state restores money.
func test_autosave_roundtrip(t) -> void:
	var game := _autoload("Game")
	var save_node := _autoload("Save")
	t.assert_true(game != null and save_node != null, "Game/Save autoloads missing")
	if game == null or save_node == null:
		return
	t.assert_true(game.has_method("autosave"), "Game.autosave() must exist")
	if not game.has_method("autosave"):
		return
	_backup_and_clear()
	var old_money: int = game.money
	var old_area: String = game.current_area_id
	game.money = 654
	game.call("autosave")
	game.call("apply_state", save_node.call("read", 0))
	t.assert_eq(game.money, 654, "apply_state(Save.read(0)) restores money")
	var loaded_area := str(save_node.call("read", 0).get("area_id", ""))
	if loaded_area != "":
		t.assert_eq(game.current_area_id, loaded_area, "apply_state restores area_id")
	game.money = old_money
	game.current_area_id = old_area
	_restore_slots()
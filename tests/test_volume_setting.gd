extends RefCounted
# Pause-menu volume row (Volume < n >): the row exists in PauseBox/VBox, left/right
# change the value and stop at 0 and 10, and every change is applied+saved at once
# through GameSettings.set_volume. GameSettings.path points at a temp file and is
# restored afterwards. No await.

const MENU_PATH := "res://game/ui/pause_menu.tscn"
const TMP_PATH := "user://settings_test_volume_setting.json"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _fresh() -> void:
	GameSettings.path = TMP_PATH
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_PATH))
	GameSettings.set_volume(5)  # a known starting value for the key tests


func _cleanup(prev: String) -> void:
	GameSettings.path = prev
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_PATH))


func _menu() -> Node:
	var scene := load(MENU_PATH) as PackedScene
	if scene == null:
		return null
	var menu: Node = scene.instantiate()
	_root().add_child(menu)
	return menu


## Drives the real key path: an InputEventAction straight into _unhandled_input.
func _press(menu: Node, action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	menu.call("_unhandled_input", ev)


func _value(menu: Node) -> int:
	var lbl := menu.get_node_or_null("PauseBox/VBox/VolumeRow/VolumeValueLabel") as Label
	return int(lbl.text) if lbl != null else -1


func test_volume_row_exists(t) -> void:
	var prev := GameSettings.path
	_fresh()
	var menu := _menu()
	t.assert_true(menu != null, "pause_menu.tscn must load")
	if menu == null:
		_cleanup(prev)
		return
	var row := menu.get_node_or_null("PauseBox/VBox/VolumeRow") as HBoxContainer
	t.assert_true(row != null, "VolumeRow must exist in PauseBox/VBox")
	var down := menu.get_node_or_null("PauseBox/VBox/VolumeRow/VolumeDownButton") as Button
	var up := menu.get_node_or_null("PauseBox/VBox/VolumeRow/VolumeUpButton") as Button
	t.assert_true(down != null, "VolumeDownButton must exist")
	t.assert_true(up != null, "VolumeUpButton must exist")
	t.assert_eq(_value(menu), GameSettings.volume(), "row shows the saved volume")
	# Mouse path: the buttons change the value the same way the keys do.
	menu.call("open")
	down.pressed.emit()
	t.assert_eq(GameSettings.volume(), 4, "clicking < lowers the saved volume")
	up.pressed.emit()
	up.pressed.emit()
	t.assert_eq(GameSettings.volume(), 6, "clicking > raises the saved volume")
	menu.call("close")
	_root().remove_child(menu)
	menu.free()
	_cleanup(prev)


func test_left_right_change_value(t) -> void:
	var prev := GameSettings.path
	_fresh()
	var menu := _menu()
	t.assert_true(menu != null, "pause_menu.tscn must load")
	if menu == null:
		_cleanup(prev)
		return
	menu.call("open")
	t.assert_eq(_value(menu), 5, "row starts at the saved volume (5)")
	_press(menu, "ui_left")
	t.assert_eq(_value(menu), 4, "left lowers the volume to 4")
	t.assert_eq(GameSettings.volume(), 4, "left applies and saves through set_volume")
	_press(menu, "ui_right")
	_press(menu, "ui_right")
	t.assert_eq(_value(menu), 6, "right raises the volume back to 6")
	t.assert_eq(GameSettings.volume(), 6, "right applies and saves through set_volume")
	menu.call("close")
	_root().remove_child(menu)
	menu.free()
	_cleanup(prev)


func test_stops_at_zero_and_ten(t) -> void:
	var prev := GameSettings.path
	_fresh()
	var menu := _menu()
	t.assert_true(menu != null, "pause_menu.tscn must load")
	if menu == null:
		_cleanup(prev)
		return
	menu.call("open")
	for i in range(15):
		_press(menu, "ui_left")
	t.assert_eq(_value(menu), 0, "left stops at 0")
	t.assert_eq(GameSettings.volume(), 0, "0 is saved")
	for i in range(15):
		_press(menu, "ui_right")
	t.assert_eq(_value(menu), 10, "right stops at 10")
	t.assert_eq(GameSettings.volume(), 10, "10 is saved")
	menu.call("close")
	_root().remove_child(menu)
	menu.free()
	_cleanup(prev)
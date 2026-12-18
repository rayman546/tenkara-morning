extends CanvasLayer

@onready var _box: PanelContainer = $PauseBox
@onready var _status_label: Label = $PauseBox/VBox/StatusLabel
@onready var _notes_label: Label = $PauseBox/VBox/NotesLabel

var is_open: bool = false


func _ready() -> void:
	var res_btn := get_node_or_null("PauseBox/VBox/ResumeButton") as Button
	if res_btn != null:
		res_btn.pressed.connect(close)
	var save_btn := get_node_or_null("PauseBox/VBox/SaveButton") as Button
	if save_btn != null:
		save_btn.pressed.connect(_on_save)
	var relax_btn := get_node_or_null("PauseBox/VBox/RelaxedCastToggle") as CheckButton
	if relax_btn != null:
		relax_btn.toggled.connect(func(on: bool) -> void:
			if get_tree().root.has_node("Game"):
				get_tree().root.get_node("Game").assists["relaxed_cast"] = on
		)
	var steer_btn := get_node_or_null("PauseBox/VBox/MouseSteerToggle") as CheckButton
	if steer_btn != null:
		steer_btn.toggled.connect(_on_mouse_steer_toggled)
	var title_btn := get_node_or_null("PauseBox/VBox/TitleButton") as Button
	if title_btn != null:
		title_btn.pressed.connect(func() -> void:
			close()
			get_tree().root.get_node("Game").travel_to("res://game/scenes/title.tscn")
		)
	var quit_btn := get_node_or_null("PauseBox/VBox/QuitButton") as Button
	if quit_btn != null:
		quit_btn.pressed.connect(func() -> void: get_tree().quit(0))
	var gauge_btn := get_node_or_null("PauseBox/VBox/FightGaugeButton") as Button
	if gauge_btn != null:
		gauge_btn.pressed.connect(_on_fight_gauge_pressed)
	# Dev-only grant (docs/design/2026-12-18-gear-equip.md): same seam as the F1
	# notes entry, so release builds never get the button at all.
	if DevNotes.enabled(OS.is_debug_build()):
		var vbox := get_node_or_null("PauseBox/VBox") as VBoxContainer
		if vbox != null:
			var dev_btn := Button.new()
			dev_btn.name = "DevGrantGearButton"
			dev_btn.text = "Dev: Own All Gear"
			dev_btn.pressed.connect(_on_dev_grant_gear)
			vbox.add_child(dev_btn)


func toggle() -> void:
	if is_open:
		close()
	else:
		open()


func open() -> void:
	is_open = true
	if _box != null:
		_box.visible = true
	if _status_label != null:
		_status_label.text = ""
	if _notes_label != null:
		if DevNotes.enabled(OS.is_debug_build()):
			_notes_label.visible = true
			_notes_label.text = "Playtest notes: %d" % DevNotes.count_new_notes(DevNotes.notes_dir())
		else:
			# Dev-only feature: release builds never touch the notes dir.
			_notes_label.visible = false
	var relax_btn := get_node_or_null("PauseBox/VBox/RelaxedCastToggle") as CheckButton
	if relax_btn != null and get_tree() != null and get_tree().root.has_node("Game"):
		relax_btn.button_pressed = bool(get_tree().root.get_node("Game").assists.get("relaxed_cast", false))
	var steer_btn := get_node_or_null("PauseBox/VBox/MouseSteerToggle") as CheckButton
	if steer_btn != null and get_tree() != null and get_tree().root.has_node("Game"):
		var mode: String = str(get_tree().root.get_node("Game").tuning.get("fight_mouse_steer_mode", "relative"))
		steer_btn.set_pressed_no_signal(mode == "screen")
		steer_btn.text = steer_label(mode)
	var gauge_btn := get_node_or_null("PauseBox/VBox/FightGaugeButton") as Button
	if gauge_btn != null and get_tree() != null and get_tree().root.has_node("Game"):
		gauge_btn.text = gauge_label(str(get_tree().root.get_node("Game").tuning.get("fight_gauge", "arc")))
	if get_tree() != null and get_tree().root.has_node("Clock"):
		get_tree().root.get_node("Clock").paused = true


func close() -> void:
	is_open = false
	if _box != null:
		_box.visible = false
	if get_tree() != null and get_tree().root.has_node("Clock"):
		get_tree().root.get_node("Clock").paused = false


func _on_mouse_steer_toggled(on: bool) -> void:
	if get_tree() != null and get_tree().root.has_node("Game"):
		get_tree().root.get_node("Game").tuning["fight_mouse_steer_mode"] = "screen" if on else "relative"
	var steer_btn := get_node_or_null("PauseBox/VBox/MouseSteerToggle") as CheckButton
	if steer_btn != null:
		steer_btn.text = steer_label("screen" if on else "relative")


## The toggle names the mode in use (Topher 2026-12-16: a fixed "Screen" label
## read as the current mode while the switch was off).
static func steer_label(mode: String) -> String:
	return "Mouse Steering: Screen" if mode == "screen" else "Mouse Steering: Relative"


## The fight gauge button names the gauge in use (spec 3b: Arc / Full / Off).
static func gauge_label(mode: String) -> String:
	match mode:
		"full":
			return "Fight Gauge: Full"
		"off":
			return "Fight Gauge: Off"
	return "Fight Gauge: Arc"


## Cycle Arc -> Full -> Off -> Arc in Game.tuning (persists with the other
## fight settings for the session; data/tuning.json is not editable in-game).
func _on_fight_gauge_pressed() -> void:
	if get_tree() == null or not get_tree().root.has_node("Game"):
		return
	var g: Node = get_tree().root.get_node("Game")
	var mode := str(g.tuning.get("fight_gauge", "arc"))
	match mode:
		"arc":
			mode = "full"
		"full":
			mode = "off"
		_:
			mode = "arc"
	g.tuning["fight_gauge"] = mode
	var btn := get_node_or_null("PauseBox/VBox/FightGaugeButton") as Button
	if btn != null:
		btn.text = gauge_label(mode)


## "Own all gear" (debug builds only): adds every rod/line/tippet/fly to
## Game.owned_items without touching money, for playtesting per-rod flex.
func _on_dev_grant_gear() -> void:
	if get_tree() == null:
		return
	var g := get_tree().root.get_node_or_null("Game")
	var reg := get_tree().root.get_node_or_null("Registry")
	if g == null or reg == null:
		return
	var owned: Array = g.get("owned_items")
	var granted := 0
	for itype: String in ["rod", "line", "tippet", "fly"]:
		for raw in reg.items_of_type(itype):
			var iid := str((raw as Dictionary).get("id", ""))
			if iid != "" and not owned.has(iid):
				owned.append(iid)
				granted += 1
	if _status_label != null:
		_status_label.text = "Dev: now own all gear (+%d)." % granted


func _on_save() -> void:
	if get_tree() != null and get_tree().root.has_node("Save"):
		var save_node := get_tree().root.get_node("Save")
		var ok: bool = save_node.call("write", save_node.DEFAULT_SLOT)
		if _status_label != null:
			_status_label.text = "Progress saved!" if ok else "Save failed."

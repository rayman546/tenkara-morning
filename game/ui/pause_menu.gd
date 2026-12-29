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
	var auto_btn := get_node_or_null("PauseBox/VBox/AutoStrikeToggle") as CheckButton
	if auto_btn != null:
		auto_btn.toggled.connect(func(on: bool) -> void:
			if get_tree().root.has_node("Game"):
				get_tree().root.get_node("Game").assists["auto_strike"] = on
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
	# Volume row (Volume < n >): left/right keys and mouse clicks change the saved
	# master volume, applied and saved at once through GameSettings.set_volume.
	_build_volume_row()
	# One slider row per audio bus (Music/Ambience/Sfx/Voice), saved through
	# GameSettings.set_bus_volume.
	_build_bus_slider_rows()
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
			# Dev time skip (docs/design/2026-12-18-dev-time-skip.md): jump the
			# clock regardless of tiredness, to test weather/day-night transitions.
			var skip1h_btn := Button.new()
			skip1h_btn.name = "DevSkip1hButton"
			skip1h_btn.text = "Dev: +1 h"
			skip1h_btn.pressed.connect(_on_dev_skip_1h)
			vbox.add_child(skip1h_btn)
			var skip4h_btn := Button.new()
			skip4h_btn.name = "DevSkip4hButton"
			skip4h_btn.text = "Dev: +4 h"
			skip4h_btn.pressed.connect(_on_dev_skip_4h)
			vbox.add_child(skip4h_btn)
			var next_am_btn := Button.new()
			next_am_btn.name = "DevNextMorningButton"
			next_am_btn.text = "Dev: Next Morning"
			next_am_btn.pressed.connect(_on_dev_next_morning)
			vbox.add_child(next_am_btn)


## Builds the "Volume < n >" row under the pause menu's VBox, styled like the
## other rows: label + < / > buttons around the value, all in one HBoxContainer.
func _build_volume_row() -> void:
	var vbox := get_node_or_null("PauseBox/VBox") as VBoxContainer
	if vbox == null:
		return
	var row := HBoxContainer.new()
	row.name = "VolumeRow"
	var label := Label.new()
	label.name = "VolumeLabel"
	label.text = "Volume"
	var down_btn := Button.new()
	down_btn.name = "VolumeDownButton"
	down_btn.text = "<"
	var value_lbl := Label.new()
	value_lbl.name = "VolumeValueLabel"
	value_lbl.text = str(GameSettings.volume())
	var up_btn := Button.new()
	up_btn.name = "VolumeUpButton"
	up_btn.text = ">"
	row.add_child(label)
	row.add_child(down_btn)
	row.add_child(value_lbl)
	row.add_child(up_btn)
	down_btn.pressed.connect(func() -> void: change_volume(-1))
	up_btn.pressed.connect(func() -> void: change_volume(1))
	vbox.add_child(row)


## Changes the master volume by delta, clamped to 0..10, and saves+applies it
## at once (GameSettings.set_volume). 0 and 10 are the stops.
func change_volume(delta: int) -> void:
	var v := clampi(GameSettings.volume() + delta, 0, 10)
	GameSettings.set_volume(v)
	var lbl := get_node_or_null("PauseBox/VBox/VolumeRow/VolumeValueLabel") as Label
	if lbl != null:
		lbl.text = str(v)


## Builds the per-bus slider rows under the master volume row: two buses per row
## (Music+Ambience, then Sfx+Voice) so the menu stays inside 800x600 even with the
## dev buttons. Each slider (0..10, step 1) saves+applies through
## GameSettings.set_bus_volume.
func _build_bus_slider_rows() -> void:
	var vbox := get_node_or_null("PauseBox/VBox") as VBoxContainer
	if vbox == null:
		return
	for i in range(0, GameSettings.BUS_KEYS_ORDER.size(), 2):
		var row := HBoxContainer.new()
		row.name = "BusSliderRow%d" % (i / 2 + 1)
		for j in range(2):
			var key: String = GameSettings.BUS_KEYS_ORDER[i + j]
			var bus_name: String = GameSettings.BUS_NAMES[key]
			var label := Label.new()
			label.name = bus_name + "Label"
			label.text = bus_name
			var slider := HSlider.new()
			slider.name = bus_name + "Slider"
			slider.min_value = 0.0
			slider.max_value = 10.0
			slider.step = 1.0
			slider.value = float(GameSettings.bus_volume(key))
			slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(label)
			row.add_child(slider)
			slider.value_changed.connect(_on_bus_slider_changed.bind(key))
		vbox.add_child(row)


func _on_bus_slider_changed(value: float, key: String) -> void:
	GameSettings.set_bus_volume(key, int(round(value)))


## Left/right adjust the volume row while the menu is open.
func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_left"):
		change_volume(-1)
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		change_volume(1)
		if get_viewport() != null:
			get_viewport().set_input_as_handled()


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
	var auto_btn := get_node_or_null("PauseBox/VBox/AutoStrikeToggle") as CheckButton
	if auto_btn != null and get_tree() != null and get_tree().root.has_node("Game"):
		auto_btn.button_pressed = bool(get_tree().root.get_node("Game").assists.get("auto_strike", false))
	var steer_btn := get_node_or_null("PauseBox/VBox/MouseSteerToggle") as CheckButton
	if steer_btn != null and get_tree() != null and get_tree().root.has_node("Game"):
		var mode: String = str(get_tree().root.get_node("Game").tuning.get("fight_mouse_steer_mode", "relative"))
		steer_btn.set_pressed_no_signal(mode == "screen")
		steer_btn.text = steer_label(mode)
	var gauge_btn := get_node_or_null("PauseBox/VBox/FightGaugeButton") as Button
	if gauge_btn != null and get_tree() != null and get_tree().root.has_node("Game"):
		gauge_btn.text = gauge_label(str(get_tree().root.get_node("Game").tuning.get("fight_gauge", "arc")))
	var vol_lbl := get_node_or_null("PauseBox/VBox/VolumeRow/VolumeValueLabel") as Label
	if vol_lbl != null:
		vol_lbl.text = str(GameSettings.volume())
	for key: String in GameSettings.BUS_KEYS_ORDER:
		var bus_name: String = GameSettings.BUS_NAMES[key]
		var slider := find_child(bus_name + "Slider", true, false) as HSlider
		if slider != null:
			slider.set_value_no_signal(float(GameSettings.bus_volume(key)))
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


func _dev_skip_time(hours: float) -> void:
	if get_tree() == null or not get_tree().root.has_node("Clock"):
		return
	get_tree().root.get_node("Clock").call("advance_hours", hours)
	_dev_status_time()


func _on_dev_skip_1h() -> void:
	_dev_skip_time(1.0)


func _on_dev_skip_4h() -> void:
	_dev_skip_time(4.0)


## Jump to the NEXT morning wake hour, regardless of tiredness. Before the
## wake hour (00:00-wake) the day already rolled at midnight, so waking is
## same-day; from the wake hour onward the button always means the next day's
## wake, matching the label (and the 2 AM auto-sleep semantics).
func _on_dev_next_morning() -> void:
	if get_tree() == null or not get_tree().root.has_node("Clock"):
		return
	var clock: Node = get_tree().root.get_node("Clock")
	var h := float(clock.get("hour"))
	var wake := float(clock.get("_wake_hour"))
	var target := wake if h < wake else wake + 24.0
	clock.call("advance_hours", target - h)
	_dev_status_time()


## "Time -> Day N HH:MM" in the status label.
func _dev_status_time() -> void:
	if _status_label == null or get_tree() == null or not get_tree().root.has_node("Clock"):
		return
	var clock: Node = get_tree().root.get_node("Clock")
	var total_min := int(floor(float(clock.get("hour")) * 60.0))
	_status_label.text = "Time -> Day %d %02d:%02d" % [
		int(clock.get("day")), (total_min / 60) % 24, total_min % 60]


func _on_save() -> void:
	if get_tree() != null and get_tree().root.has_node("Save"):
		var save_node := get_tree().root.get_node("Save")
		var ok: bool = save_node.call("write", save_node.DEFAULT_SLOT)
		if _status_label != null:
			_status_label.text = "Progress saved!" if ok else "Save failed."

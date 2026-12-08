extends CanvasLayer

@onready var _status_label: Label = $TopLeftPanel/Margin/StatusLabel
@onready var _rise_banner: PanelContainer = $RiseBanner
@onready var _fight_panel: PanelContainer = $FightPanel
@onready var _tension_bar: ProgressBar = $FightPanel/VBox/TensionBar
@onready var _stamina_bar: ProgressBar = $FightPanel/VBox/StaminaBar
@onready var _catch_panel: PanelContainer = $CatchPanel
@onready var _catch_label: Label = $CatchPanel/VBox/CatchLabel


func _ready() -> void:
	_refresh()


func _process(_delta: float) -> void:
	_refresh()


func _refresh() -> void:
	if not get_tree().root.has_node("Fishing"):
		return
	var f := get_tree().root.get_node("Fishing")
	var st: String = f.get_state()
	var lane: String = f.active_lane_id if f.active_lane_id != "" else "-"
	var fly_id := "fly_kebari_t1"
	if get_tree().root.has_node("Game"):
		fly_id = get_tree().root.get_node("Game").active_loadout.fly_or_bait_id
	_status_label.text = "%s | Lane: %s | Fly: %s" % [st, lane, fly_id]

	_rise_banner.visible = (st == "RISING")
	_fight_panel.visible = (st == "FIGHTING")
	_catch_panel.visible = (st == "CAUGHT")

	if st == "FIGHTING":
		var ten: float = f.get_tension()
		var stam: float = f.get_stamina()
		_tension_bar.value = clampf(ten * 100.0, 0.0, 120.0)
		_stamina_bar.value = clampf(stam * 100.0, 0.0, 100.0)
		if ten > 0.9:
			_tension_bar.modulate = Color(1.0, 0.35, 0.3)
		elif ten > 0.65:
			_tension_bar.modulate = Color(1.0, 0.85, 0.3)
		else:
			_tension_bar.modulate = Color(0.45, 0.9, 0.55)
	elif st == "CAUGHT":
		var c: Dictionary = f.current_catch
		_catch_label.text = "Landed: %s (T%d, %.1f cm)\n[Keep / Release]" % [
			str(c.get("name", "Fish")),
			int(c.get("tier", 1)),
			float(c.get("length_cm", 20.0))
		]

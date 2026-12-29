extends CanvasLayer

@onready var _ask_box: PanelContainer = $AskBox
@onready var _npc_name: Label = $AskBox/VBox/NpcName
@onready var _reply_label: Label = $AskBox/VBox/ReplyLabel
@onready var _input: LineEdit = $AskBox/VBox/InputRow/QuestionInput
@onready var _subtitles: Subtitles = $Subtitles

var _shop_btn: Button = null
var _chip_defaults: Dictionary = {}

var current_npc_id: String = "old_ranger"
var tts_enabled: bool = false
var _player: AudioStreamPlayer = null
var _npc_voice: String = "af_heart"


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	add_child(_player)
	_chips_to_flow()
	if get_viewport() != null:
		get_viewport().size_changed.connect(_fit_box)
	if get_tree() != null and get_tree().root.has_node("TtsClient"):
		get_tree().root.get_node("TtsClient").audio_ready.connect(_on_audio_ready)
	if get_tree() != null and get_tree().root.has_node("NpcClient"):
		var client := get_tree().root.get_node("NpcClient")
		client.sentence.connect(_on_npc_sentence)
	for btn_name in ["Chip1", "Chip2", "Chip3", "Chip4"]:
		var btn := get_node_or_null("AskBox/VBox/Chips/" + btn_name) as Button
		if btn != null:
			_chip_defaults[btn_name] = btn.text
			btn.pressed.connect(func() -> void: submit_question(btn.text))
	var ask_btn := get_node_or_null("AskBox/VBox/InputRow/AskButton") as Button
	if ask_btn != null:
		ask_btn.pressed.connect(func() -> void: submit_question(_input.text if _input != null else ""))
	# Enter in the question line goes through the same route as the button
	# (docs/design/2026-12-18-npc-chat-enter.md); blank lines are ignored.
	if _input != null:
		_input.text_submitted.connect(_on_input_text_submitted)
	# Shop button: shown by open_for() only for NPCs with a shop_role.
	_shop_btn = Button.new()
	_shop_btn.name = "ShopButton"
	_shop_btn.text = "Open shop"
	_shop_btn.visible = false
	_shop_btn.pressed.connect(open_shop_from_talk)
	if _ask_box != null:
		var vbox := _ask_box.get_node_or_null("VBox")
		if vbox != null:
			vbox.add_child(_shop_btn)


func open_for(npc_id: String) -> void:
	current_npc_id = npc_id
	var shop_role := ""
	if get_tree() != null and get_tree().root.has_node("FactSheet"):
		var npc: Dictionary = get_tree().root.get_node("FactSheet").load_npc(npc_id)
		shop_role = str(npc.get("shop_role", ""))
		if _npc_name != null:
			_npc_name.text = str(npc.get("name", npc_id))
			_npc_voice = str(npc.get("voice", "af_heart"))
		_apply_suggested_chips(npc)
		_show_greeting(npc)
	if _shop_btn != null:
		_shop_btn.visible = shop_role != ""
		_shop_btn.text = _shop_button_label(shop_role)
	if _ask_box != null:
		_ask_box.visible = true
	# The greeting now lives in ReplyLabel; drop any subtitle left over from a
	# previous talk so the line never shows twice.
	if _subtitles != null:
		_subtitles.visible = false


## The four question chips live in an HFlowContainer under the same "Chips"
## name (path lookups keep working) so long suggested questions wrap to a
## second row instead of widening the panel past the window
## (docs/design/2026-12-18-ui-fit.md).
func _chips_to_flow() -> void:
	var vbox := get_node_or_null("AskBox/VBox") as Node
	if vbox == null:
		return
	var old := vbox.get_node_or_null("Chips") as HBoxContainer
	if old == null:
		return
	var idx := old.get_index()
	var flow := HFlowContainer.new()
	flow.name = "Chips"
	# HFlowContainer spaces with h_separation/v_separation, not "separation"
	# (a "separation" override on a FlowContainer is ignored).
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 6)
	vbox.remove_child(old)
	for k: Node in old.get_children():
		old.remove_child(k)
		flow.add_child(k)
	vbox.add_child(flow)
	vbox.move_child(flow, idx)
	old.queue_free()
	_fit_box()


## Box width = the natural (one-row) chip width when the viewport allows it,
## the viewport width when it does not (the flow then wraps); the original
## 544 px minimum and the bottom-left offsets stay, so 1600x900 keeps the
## one-row look (docs/design/2026-12-18-ui-fit.md).
func _fit_box() -> void:
	if _ask_box == null:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vs := vp.get_visible_rect().size
	var natural := 0.0
	var chips := _ask_box.get_node_or_null("VBox/Chips") as Container
	if chips != null:
		for c in chips.get_children():
			natural += (c as Control).get_combined_minimum_size().x
		# The flow's real gaps are h_separation ("separation" reads 0 on a
		# HFlowContainer); read the same constant the layout uses.
		natural += maxf(0.0, float(chips.get_child_count() - 1)) * chips.get_theme_constant("h_separation")
		var sb := _ask_box.get_theme_stylebox("panel")
		if sb != null:
			natural += sb.content_margin_left + sb.content_margin_right
	var w := clampf(maxf(544.0, natural), 320.0, maxf(320.0, vs.x - 32.0))
	_ask_box.anchor_left = 0.0
	_ask_box.anchor_right = 0.0
	_ask_box.anchor_top = 1.0
	_ask_box.anchor_bottom = 1.0
	_ask_box.offset_left = 16.0
	_ask_box.offset_right = 16.0 + w


## Fill the four question chips from the NPC's suggested_questions (data-driven);
## chips without a suggestion keep their scene text.
func _apply_suggested_chips(npc: Dictionary) -> void:
	var sugg: Array = npc.get("suggested_questions", [])
	for i in range(1, 5):
		var btn_name := "Chip%d" % i
		var btn := get_node_or_null("AskBox/VBox/Chips/" + btn_name) as Button
		if btn == null:
			continue
		# Suggested question when the NPC has one, otherwise the scene default
		# (never a stale chip left over from the previous NPC).
		if sugg.size() >= i:
			btn.text = str(sugg[i - 1])
		else:
			btn.text = str(_chip_defaults.get(btn_name, ""))
	# Suggested questions change the natural chip-row width; refit the box.
	_fit_box()


## Deterministic per-day greeting into ReplyLabel + subtitles (+ TTS when on).
func _show_greeting(npc: Dictionary) -> void:
	var greetings: Array = npc.get("greetings", [])
	if greetings.is_empty():
		# No greeting for this NPC: clear any stale reply and subtitle left
		# over from the previous NPC so nothing lingers on screen.
		if _reply_label != null:
			_reply_label.text = ""
		if _subtitles != null:
			_subtitles.visible = false
		return
	var idx := 0
	if get_tree() != null and get_tree().root.has_node("Clock"):
		var clk: Node = get_tree().root.get_node("Clock")
		var day := absi(int(clk.get("day")))
		idx = day % greetings.size()
	var greeting := str(greetings[idx])
	if _reply_label != null:
		_reply_label.text = greeting
	if tts_enabled and get_tree() != null and get_tree().root.has_node("TtsClient"):
		get_tree().root.get_node("TtsClient").say_async(greeting, _npc_voice)


## Per-kind talk button wording: a museum is not a shop, an inn is not one
## either; anything else gets the generic "Open shop".
func _shop_button_label(shop_role: String) -> String:
	match shop_role:
		"museum":
			return "Visit museum"
		"inn":
			return "See dishes"
		"pet_store":
			return "See pets"
		"outfit_shop":
			return "Browse outfits"
	return "Open shop"


func has_shop_button() -> bool:
	return _shop_btn != null and _shop_btn.visible


## Hand the talk over to the NPC's shop: close this panel, drop the talking
## NPC and open the area's ShopPanel in this NPC's shop mode.
func open_shop_from_talk() -> void:
	var shop_role := ""
	if get_tree() != null and get_tree().root.has_node("FactSheet"):
		var npc: Dictionary = get_tree().root.get_node("FactSheet").load_npc(current_npc_id)
		shop_role = str(npc.get("shop_role", ""))
	close()
	var area := get_parent()
	if area != null and area.has_method("set_talking_npc"):
		area.call("set_talking_npc", "")
	if area != null:
		var sp := area.get_node_or_null("ShopPanel")
		if sp != null:
			sp.call("open_mode", shop_role if shop_role != "" else "full")


func close() -> void:
	if _ask_box != null:
		_ask_box.visible = false


func _on_input_text_submitted(submitted: String) -> void:
	if submitted.strip_edges() == "":
		return
	submit_question(submitted)


func submit_question(text: String) -> void:
	if _reply_label != null:
		_reply_label.text = ""
	if get_tree() != null and get_tree().root.has_node("NpcClient"):
		get_tree().root.get_node("NpcClient").ask(current_npc_id, text)


func _on_npc_sentence(txt: String, _idx: int) -> void:
	_speak(txt, 4.5)
	if tts_enabled and get_tree() != null and get_tree().root.has_node("TtsClient"):
		get_tree().root.get_node("TtsClient").say_async(txt, _npc_voice)


## One place per line: while the AskBox is visible the sentence goes to
## ReplyLabel only (the panel already shows it); after the panel is closed the
## sentence goes to the subtitle instead.
func _speak(txt: String, seconds: float) -> void:
	if _ask_box != null and _ask_box.visible:
		if _reply_label != null:
			_reply_label.text = (_reply_label.text + " " + txt).strip_edges()
	else:
		show_subtitle(txt, seconds)


func _on_audio_ready(stream: AudioStreamWAV, _path: String) -> void:
	if _player != null and stream != null:
		_player.stream = stream
		_player.play()


func show_subtitle(text: String, seconds: float = 4.0) -> void:
	if _subtitles != null:
		_subtitles.show_line(text, seconds)


func get_subtitle_rect(viewport_size: Vector2 = Vector2(1280.0, 720.0)) -> Rect2:
	return Subtitles.get_subtitle_rect(viewport_size)


func get_water_rect(viewport_size: Vector2 = Vector2(1280.0, 720.0)) -> Rect2:
	return Subtitles.get_water_rect(viewport_size)

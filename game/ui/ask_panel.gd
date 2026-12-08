extends CanvasLayer

@onready var _ask_box: PanelContainer = $AskBox
@onready var _npc_name: Label = $AskBox/VBox/NpcName
@onready var _reply_label: Label = $AskBox/VBox/ReplyLabel
@onready var _input: LineEdit = $AskBox/VBox/InputRow/QuestionInput
@onready var _subtitles: Subtitles = $Subtitles

var current_npc_id: String = "old_ranger"
var tts_enabled: bool = false
var _player: AudioStreamPlayer = null
var _npc_voice: String = "af_heart"


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	add_child(_player)
	if get_tree() != null and get_tree().root.has_node("TtsClient"):
		get_tree().root.get_node("TtsClient").audio_ready.connect(_on_audio_ready)
	if get_tree() != null and get_tree().root.has_node("NpcClient"):
		var client := get_tree().root.get_node("NpcClient")
		client.sentence.connect(_on_npc_sentence)
	for btn_name in ["Chip1", "Chip2", "Chip3", "Chip4"]:
		var btn := get_node_or_null("AskBox/VBox/Chips/" + btn_name) as Button
		if btn != null:
			btn.pressed.connect(func() -> void: submit_question(btn.text))
	var ask_btn := get_node_or_null("AskBox/VBox/InputRow/AskButton") as Button
	if ask_btn != null:
		ask_btn.pressed.connect(func() -> void: submit_question(_input.text if _input != null else ""))


func open_for(npc_id: String) -> void:
	current_npc_id = npc_id
	if _npc_name != null and get_tree() != null and get_tree().root.has_node("FactSheet"):
		var npc: Dictionary = get_tree().root.get_node("FactSheet").load_npc(npc_id)
		_npc_name.text = str(npc.get("name", npc_id))
		_npc_voice = str(npc.get("voice", "af_heart"))
	if _ask_box != null:
		_ask_box.visible = true


func close() -> void:
	if _ask_box != null:
		_ask_box.visible = false


func submit_question(text: String) -> void:
	if _reply_label != null:
		_reply_label.text = ""
	if get_tree() != null and get_tree().root.has_node("NpcClient"):
		get_tree().root.get_node("NpcClient").ask(current_npc_id, text)


func _on_npc_sentence(txt: String, _idx: int) -> void:
	if _reply_label != null:
		_reply_label.text = (_reply_label.text + " " + txt).strip_edges()
	show_subtitle(txt, 4.5)
	if tts_enabled and get_tree() != null and get_tree().root.has_node("TtsClient"):
		get_tree().root.get_node("TtsClient").say_async(txt, _npc_voice)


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

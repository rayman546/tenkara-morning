extends RefCounted
# Failing-first tests: an NPC line must show ONCE. While the talk panel (AskBox)
# is visible the line goes to ReplyLabel only and the subtitle stays hidden; a
# sentence that arrives after the panel was closed goes to the subtitle instead.
# No await; all panel calls go through Object.call() (dynamic dispatch).


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node(node_name) if r.has_node(node_name) else null


func _fresh_panel() -> CanvasLayer:
	var scene: PackedScene = load("res://game/ui/ask_panel.tscn")
	if scene == null:
		return null
	var panel := scene.instantiate() as CanvasLayer
	_root().add_child(panel)
	return panel


func _reply_text(panel: Node) -> String:
	var lbl := panel.get_node_or_null("AskBox/VBox/ReplyLabel") as Label
	return str(lbl.text) if lbl != null else ""


func _subtitle(panel: Node) -> Node:
	return panel.get_node_or_null("Subtitles")


func _subtitle_text(panel: Node) -> String:
	var sub := _subtitle(panel)
	if sub == null:
		return "<missing>"
	var lbl := sub.get_node_or_null("Margin/SubtitleLabel") as Label
	return str(lbl.text) if lbl != null else "<no label>"


# --- 1. Greeting fills ReplyLabel only; subtitle must stay hidden -------------


func test_dedupe_greeting_goes_to_reply_label_only(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	var panel := _fresh_panel()
	t.assert_true(panel != null, "ask_panel.tscn should load and instantiate")
	if panel == null or fs == null:
		return
	panel.call("open_for", "fishmonger")
	var npc_data: Dictionary = fs.load_npc("fishmonger")
	var greetings: Array = npc_data.get("greetings", [])
	var reply := _reply_text(panel)
	t.assert_true(reply != "", "open_for should fill ReplyLabel with the greeting")
	t.assert_true(greetings.has(reply), "ReplyLabel must be one of the fishmonger greetings, got <%s>" % reply)
	var sub := _subtitle(panel)
	t.assert_true(sub != null and sub.visible == false,
			"while the panel is open the greeting must NOT also show in the subtitle (shows twice)")
	panel.call("close")
	_root().remove_child(panel)
	panel.free()


# --- 2. Sentence while the panel is open appends to ReplyLabel only -----------


func test_dedupe_sentence_while_panel_open_is_reply_only(t) -> void:
	var panel := _fresh_panel()
	t.assert_true(panel != null, "ask_panel.tscn should load and instantiate")
	if panel == null:
		return
	panel.call("open_for", "fishmonger")
	var before := _reply_text(panel)
	panel.call("_on_npc_sentence", "The olives are up.", 0)
	var after := _reply_text(panel)
	t.assert_true(after.ends_with("The olives are up."),
			"sentence should be appended to ReplyLabel, got <%s>" % after)
	t.assert_true(after.length() > before.length(), "ReplyLabel should have grown")
	var sub := _subtitle(panel)
	t.assert_true(sub != null and sub.visible == false,
			"a sentence while the panel is open must not also go to the subtitle (shows twice)")
	panel.call("close")
	_root().remove_child(panel)
	panel.free()


# --- 3. Sentence after close() goes to the subtitle ---------------------------


func test_dedupe_sentence_after_close_goes_to_subtitle(t) -> void:
	var panel := _fresh_panel()
	t.assert_true(panel != null, "ask_panel.tscn should load and instantiate")
	if panel == null:
		return
	panel.call("open_for", "fishmonger")
	panel.call("close")
	panel.call("_on_npc_sentence", "Try the riffle.", 1)
	var sub := _subtitle(panel)
	t.assert_true(sub != null and sub.visible == true,
			"a sentence after the panel closed must show in the subtitle")
	t.assert_eq(_subtitle_text(panel), "Try the riffle.", "subtitle should carry the late sentence")
	_root().remove_child(panel)
	panel.free()


# --- 4. show_subtitle itself keeps working (test_npc_systems uses it) ---------


func test_dedupe_show_subtitle_still_works(t) -> void:
	var panel := _fresh_panel()
	t.assert_true(panel != null, "ask_panel.tscn should load and instantiate")
	if panel == null:
		return
	panel.call("show_subtitle", "Blue-winged olives are hatching.", 3.0)
	var sub := _subtitle(panel)
	t.assert_true(sub != null and sub.visible == true, "show_subtitle must still display the line")
	t.assert_eq(_subtitle_text(panel), "Blue-winged olives are hatching.", "show_subtitle text")
	_root().remove_child(panel)
	panel.free()
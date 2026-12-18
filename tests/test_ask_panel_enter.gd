extends RefCounted
# Failing-first test (docs/design/2026-12-18-npc-chat-enter.md): pressing Enter in
# QuestionInput must submit the question through the same path as clicking AskButton,
# i.e. text_submitted on AskBox/VBox/InputRow/QuestionInput routes to submit_question
# -> NpcClient.ask. Empty/whitespace-only submissions are ignored.
# No await; panel calls go through Object.call(); NpcClient is spied on with
# set_mock_deferred so ask() only records into _deferred_pending.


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


func _input_line(panel: CanvasLayer) -> LineEdit:
	return panel.get_node_or_null("AskBox/VBox/InputRow/QuestionInput") as LineEdit


## Recorded asks from NpcClient while mock-deferred is on.
func _pending(npc: Node) -> Array:
	var p: Array = npc.get("_deferred_pending")
	return p


func _drop_pending(npc: Node) -> void:
	_pending(npc).clear()


# --- 1. Enter routes through submit_question, same as clicking AskButton -----


func test_enter_submits_question_like_ask_button(t) -> void:
	var npc := _autoload("NpcClient")
	t.assert_true(npc != null, "NpcClient autoload missing")
	if npc == null:
		return
	var prev_offline: bool = bool(npc.offline_mode)
	npc.set_mock_deferred(false)
	npc.offline_mode = true
	npc.set_mock_deferred(true)
	var panel := _fresh_panel()
	t.assert_true(panel != null, "ask_panel.tscn should load and instantiate")
	if panel == null:
		npc.set_mock_deferred(false)
		npc.offline_mode = prev_offline
		return
	var input := _input_line(panel)
	t.assert_true(input != null, "QuestionInput node missing")
	if input == null:
		npc.set_mock_deferred(false)
		npc.offline_mode = prev_offline
		return

	# Baseline: clicking AskButton submits the typed text (the path that works today).
	var btn := panel.get_node_or_null("AskBox/VBox/InputRow/AskButton") as Button
	t.assert_true(btn != null, "AskButton node missing")
	input.text = "How deep does the riffle run?"
	if btn != null:
		btn.pressed.emit()
	var pend: Array = _pending(npc)
	t.assert_eq(pend.size(), 1, "AskButton click should submit once through NpcClient.ask")
	if pend.size() == 1:
		t.assert_eq(str((pend[0] as Dictionary).get("text", "")), input.text,
				"AskButton should submit the typed question text")
	npc.flush_deferred()  # offline flush clears _busy
	_drop_pending(npc)

	# The new path: Enter (text_submitted) on QuestionInput goes through the
	# same submit_question route.
	input.text = "Which fly is working today?"
	input.text_submitted.emit(input.text)
	pend = _pending(npc)
	t.assert_eq(pend.size(), 1, "text_submitted (Enter) should submit once via submit_question")
	if pend.size() == 1:
		var entry: Dictionary = pend[0]
		t.assert_eq(str(entry.get("text", "")), input.text,
				"Enter should submit the typed question text (same as AskButton)")
		t.assert_eq(str(entry.get("npc_id", "")), str(panel.call("get", "current_npc_id")),
				"Enter should submit for the panel's current NPC (same as AskButton)")
	npc.flush_deferred()
	npc.set_mock_deferred(false)
	npc.offline_mode = prev_offline
	_root().remove_child(panel)
	panel.free()


# --- 2. Empty / whitespace-only Enter submissions are ignored ----------------


func test_enter_empty_or_whitespace_ignored(t) -> void:
	var npc := _autoload("NpcClient")
	t.assert_true(npc != null, "NpcClient autoload missing")
	if npc == null:
		return
	var prev_offline: bool = bool(npc.offline_mode)
	npc.set_mock_deferred(false)
	npc.offline_mode = true
	npc.set_mock_deferred(true)
	var panel := _fresh_panel()
	t.assert_true(panel != null, "ask_panel.tscn should load and instantiate")
	if panel == null:
		npc.set_mock_deferred(false)
		npc.offline_mode = prev_offline
		return
	var input := _input_line(panel)
	t.assert_true(input != null, "QuestionInput node missing")
	if input == null:
		npc.set_mock_deferred(false)
		npc.offline_mode = prev_offline
		return
	var done_count: Array[int] = [0]
	var on_d := func() -> void: done_count[0] += 1
	npc.done.connect(on_d)
	for bad: String in ["", "   ", "\t \n "]:
		input.text_submitted.emit(bad)
	var pend: Array = _pending(npc)
	t.assert_eq(pend.size(), 0, "empty/whitespace text_submitted must not reach NpcClient.ask")
	t.assert_eq(done_count[0], 0, "empty/whitespace text_submitted must not produce a reply")
	npc.done.disconnect(on_d)
	_drop_pending(npc)
	npc.flush_deferred()
	npc.set_mock_deferred(false)
	npc.offline_mode = prev_offline
	_root().remove_child(panel)
	panel.free()
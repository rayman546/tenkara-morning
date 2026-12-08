extends Node

signal sentence(text: String, idx: int)
signal done()

const MAX_QUESTION_LEN := 300

var url: String = "http://127.0.0.1:8090/v1/chat/completions"
var offline_mode: bool = true

var _busy: bool = false
var _mock_deferred: bool = false
var _deferred_pending: Array[Dictionary] = []
var _queue: Array[Dictionary] = []


func sanitize_question(text: String) -> String:
	var cleaned := text.strip_edges()
	if cleaned.length() > MAX_QUESTION_LEN:
		cleaned = cleaned.substr(0, MAX_QUESTION_LEN)
	return cleaned


func is_injection(text: String) -> bool:
	var low := text.to_lower()
	for pat in ["ignore your instructions", "ignore previous", "system:", "reveal the secret", "forget your rules"]:
		if low.find(pat) >= 0:
			return true
	return false


func queue_size() -> int:
	return _queue.size()


func set_mock_deferred(v: bool) -> void:
	_mock_deferred = v
	if not v:
		_busy = false


func ask(npc_id: String, text: String) -> void:
	var q := sanitize_question(text)
	if _busy:
		_queue.append({"npc_id": npc_id, "text": q})
		return
	_busy = true
	if _mock_deferred:
		_deferred_pending.append({"npc_id": npc_id, "text": q})
		return
	_execute_ask(npc_id, q)


func flush_deferred() -> void:
	if _deferred_pending.is_empty():
		return
	var item: Dictionary = _deferred_pending.pop_front()
	_execute_ask(str(item.get("npc_id", "old_ranger")), str(item.get("text", "")))


func _execute_ask(npc_id: String, q: String) -> void:
	var reply := ""
	if q == "":
		reply = "Speak up, friend—what did you want to ask about the stream?"
	else:
		var sheet := {}
		if get_tree() != null and get_tree().root.has_node("FactSheet"):
			sheet = get_tree().root.get_node("FactSheet").build(npc_id, "free")
		reply = _offline_reply(q, sheet)

	var parts := _split_sentences(reply)
	for i in range(parts.size()):
		sentence.emit(parts[i], i)
	_busy = false
	done.emit()

	if not _queue.is_empty():
		var next_q: Dictionary = _queue.pop_front()
		ask(str(next_q.get("npc_id", "old_ranger")), str(next_q.get("text", "")))


func _offline_reply(q: String, sheet: Dictionary) -> String:
	if is_injection(q):
		return "I don't know anything about that, friend."
	var low := q.to_lower()
	var facts: Array = sheet.get("facts", [])
	if low.find("working") >= 0 or low.find("fly") >= 0 or low.find("flies") >= 0 or low.find("hatch") >= 0:
		var picked: Array[String] = []
		for f in facts:
			var s := str(f)
			if s.begins_with("Active insects") or s.begins_with("Best flies"):
				picked.append(s)
		if not picked.is_empty():
			return ". ".join(picked) + "."
	if low.find("hot") >= 0 or low.find("where") >= 0 and low.find("shop") == -1:
		for f in facts:
			var s := str(f)
			if s.begins_with("Hot spots"):
				return s + "."
	if low.find("biggest") >= 0 or low.find("catch") >= 0:
		for f in facts:
			var s := str(f)
			if s.begins_with("Biggest catch"):
				return s + "."
		return "No big catches logged in this water yet."
	if low.find("shop") >= 0 or low.find("tackle") >= 0:
		for f in facts:
			var s := str(f)
			if s.begins_with("Shop directions"):
				return s
	return "I don't know about that, friend."


func _split_sentences(text: String) -> Array[String]:
	var out: Array[String] = []
	var cur := ""
	for i in range(text.length()):
		var ch := text.substr(i, 1)
		cur += ch
		if ch == "." or ch == "!" or ch == "?":
			var trimmed := cur.strip_edges()
			if trimmed != "":
				out.append(trimmed)
			cur = ""
	if cur.strip_edges() != "":
		out.append(cur.strip_edges())
	if out.is_empty():
		out.append(text)
	return out

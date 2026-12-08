extends Node

signal sentence(text: String, idx: int)
signal done()

const MAX_QUESTION_LEN := 300

var url: String = "http://127.0.0.1:8090/v1/chat/completions"
var offline_mode: bool = false
var last_reply: String = ""

var _busy: bool = false
var _mock_deferred: bool = false
var _deferred_pending: Array[Dictionary] = []
var _queue: Array[Dictionary] = []
var _http: HTTPRequest = null
var _pending_sheet: Dictionary = {}
var _pending_question: String = ""


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 8.0
	add_child(_http)
	_http.request_completed.connect(_on_http_completed)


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
	if q == "":
		_finish_reply("Speak up, friend—what did you want to ask about the stream?")
		return

	var sheet := {}
	if get_tree() != null and get_tree().root.has_node("FactSheet"):
		sheet = get_tree().root.get_node("FactSheet").build(npc_id, "free")

	if not offline_mode and _http != null:
		_pending_sheet = sheet
		_pending_question = q
		var sys_prompt: String = ""
		if get_tree() != null and get_tree().root.has_node("FactSheet"):
			sys_prompt = get_tree().root.get_node("FactSheet").format_system_prompt(sheet)
		var body := JSON.stringify({
			"messages": [
				{"role": "system", "content": sys_prompt},
				{"role": "user", "content": q}
			],
			"max_tokens": 120,
			"temperature": 0.1,
			"chat_template_kwargs": {"enable_thinking": false}
		})
		var headers := PackedStringArray(["Content-Type: application/json"])
		var err := _http.request(url, headers, HTTPClient.METHOD_POST, body)
		if err == OK:
			return

	_finish_reply(_offline_reply(q, sheet))


func _on_http_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var reply := ""
	if result == HTTPRequest.RESULT_SUCCESS and response_code == 200:
		var parsed = JSON.parse_string(body.get_string_from_utf8())
		if typeof(parsed) == TYPE_DICTIONARY:
			var choices: Array = (parsed as Dictionary).get("choices", [])
			if not choices.is_empty():
				var msg: Dictionary = (choices[0] as Dictionary).get("message", {})
				reply = str(msg.get("content", "")).strip_edges()
	if reply == "":
		reply = _offline_reply(_pending_question, _pending_sheet)
	_finish_reply(reply)


func _finish_reply(reply: String) -> void:
	last_reply = reply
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
		return "Save your breath, friend—I don't know anything about that."
	var low := q.to_lower()
	var insect_names: Array = sheet.get("insect_names", [])
	var flies: Array = sheet.get("matching_flies", [])
	if low.find("working") >= 0 or low.find("fly") >= 0 or low.find("flies") >= 0 or low.find("hatch") >= 0:
		if not insect_names.is_empty() and not flies.is_empty():
			return "Looks like %s are coming off right now. Tie on a %s and keep a quiet drift." % [", ".join(insect_names), " or ".join(flies)]
		if not insect_names.is_empty():
			return "I see %s on the water, though I couldn't say which fly's best." % ", ".join(insect_names)
		return "Water's quiet right now—nothing hatching that I can spot."
	if low.find("hot") >= 0 or (low.find("where") >= 0 and low.find("shop") == -1):
		var npc: Dictionary = sheet.get("npc", {})
		var spots: Array = npc.get("hot_spots", [])
		if not spots.is_empty():
			return "Try %s if you want steady rises." % str(spots[0])
	if low.find("biggest") >= 0 or low.find("catch") >= 0:
		var big: Dictionary = sheet.get("biggest", {})
		if not big.is_empty():
			return "Biggest I've seen pulled from %s lately was a %.1f cm %s." % [
				str(sheet.get("area_name", "these waters")),
				float(big.get("length_cm", 0.0)),
				str(big.get("name", "trout"))
			]
		return "Haven't seen a big one landed in this stretch yet today."
	if low.find("shop") >= 0 or low.find("tackle") >= 0:
		var npc2: Dictionary = sheet.get("npc", {})
		var sdir := str(npc2.get("shop_directions", ""))
		if sdir != "":
			return sdir
	return "I couldn't say, friend—ask me about the water or what's hatching."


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

extends Node

var _entries: Array[Dictionary] = []


func add(source_id: String, stat: String, op: String, value: float) -> void:
	_entries.append({
		"source_id": source_id,
		"stat": stat,
		"op": op,
		"value": value,
	})


func remove(source_id: String) -> void:
	var kept: Array[Dictionary] = []
	for e in _entries:
		if str(e.get("source_id", "")) != source_id:
			kept.append(e)
	_entries = kept


func clear() -> void:
	_entries.clear()


func get_stat(stat: String, base: float) -> float:
	var mul_product := 1.0
	var add_sum := 0.0
	for e in _entries:
		if str(e.get("stat", "")) != stat:
			continue
		var op := str(e.get("op", "add"))
		var val := float(e.get("value", 0.0))
		if op == "mul":
			mul_product *= val
		elif op == "add":
			add_sum += val
	return base * mul_product + add_sum

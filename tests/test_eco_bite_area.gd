extends RefCounted
# Living world bite-area tests: stock scales a species' SHARE of bites
# (bite_weight), never the overall bite frequency (_drift_bite_timer), and
# areas never react to another ecology's stock changes. Red until the Living
# world build lands; new APIs are reached dynamically (has_method + assert).


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _area_stock_species(area_id: String) -> Array:
	var d := DataLoader.load_area(area_id)
	var st: Variant = d.get("species_stock", d.get("species_caps", {}))
	var out: Array = []
	if st is Dictionary:
		for k in (st as Dictionary).keys():
			out.append(str(k))
	return out


func _deplete_area(eco: Node, area_id: String) -> void:
	for sp_id in _area_stock_species(area_id):
		for i in range(60):
			eco.call("keep", area_id, sp_id)


func _cleanup(eco: Node, g: Node) -> void:
	eco.reset()
	g.load_area("stream2")


func _sched_timer(fsh: Node) -> float:
	fsh.reset()
	fsh.set_seed(1234)
	fsh.call("_schedule_natural_bite")
	return float(fsh._drift_bite_timer)


# Depleting a water lowers its species' bite weight (their share of bites),
# never to zero while stock stays positive.
func test_depleting_area_lowers_bite_weight(t) -> void:
	var eco := _autoload("Ecology")
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	t.assert_true(eco != null and g != null and fsh != null, "Ecology/Game/Fishing autoload missing")
	if eco == null or g == null or fsh == null:
		return
	t.assert_true(eco.has_method("stock"), "Ecology.stock(area_id, species_id) must exist")
	t.assert_true(fsh.has_method("bite_weight"), "Fishing.bite_weight(...) must exist")
	if not eco.has_method("stock") or not fsh.has_method("bite_weight"):
		return
	eco.reset()
	g.load_area("circumference_pond")
	var before: float = float(fsh.call("bite_weight", "circumference_pond", "fish_crucian_t1", "spring", 7, 9.0))
	t.assert_true(before > 0.0, "fresh pond crucian bite weight must be positive, got %s" % str(before))
	_deplete_area(eco, "circumference_pond")
	var after: float = float(fsh.call("bite_weight", "circumference_pond", "fish_crucian_t1", "spring", 7, 9.0))
	t.assert_true(after > 0.0 and after < before * 0.5, "depleted pond crucian bite weight should be positive and less than half: before=%s after=%s" % [str(before), str(after)])
	_cleanup(eco, g)


# Stock only scales share: the overall bite wait must not react to depletion.
func test_pond_bite_wait_unaffected_by_stock(t) -> void:
	var eco := _autoload("Ecology")
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	t.assert_true(eco != null and g != null and fsh != null, "Ecology/Game/Fishing autoload missing")
	if eco == null or g == null or fsh == null:
		return
	t.assert_true(eco.has_method("stock"), "Ecology.stock(area_id, species_id) must exist")
	if not eco.has_method("stock"):
		return
	eco.reset()
	g.load_area("circumference_pond")
	var a: float = _sched_timer(fsh)
	t.assert_true(a > 0.0, "scheduled pond bite timer should be positive, got %s" % str(a))
	_deplete_area(eco, "circumference_pond")
	var b: float = _sched_timer(fsh)
	t.assert_true(absf(a - b) < 0.001, "overall bite wait must not depend on stock: a=%s b=%s" % [str(a), str(b)])
	_cleanup(eco, g)


# Pond bites must not react to stream iwana depletion (different ecology).
func test_pond_bites_ignore_stream_iwana(t) -> void:
	var eco := _autoload("Ecology")
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	t.assert_true(eco != null and g != null and fsh != null, "Ecology/Game/Fishing autoload missing")
	if eco == null or g == null or fsh == null:
		return
	t.assert_true(eco.has_method("stock"), "Ecology.stock(area_id, species_id) must exist")
	t.assert_true(fsh.has_method("bite_weight"), "Fishing.bite_weight(...) must exist")
	if not eco.has_method("stock") or not fsh.has_method("bite_weight"):
		return
	eco.reset()
	g.load_area("circumference_pond")
	var timer_a: float = _sched_timer(fsh)
	var weight_a: float = float(fsh.call("bite_weight", "circumference_pond", "fish_minnow_t1", "spring", 7, 9.0))
	for i in range(60):
		eco.call("keep", "stream", "fish_iwana_t1")
	var timer_b: float = _sched_timer(fsh)
	var weight_b: float = float(fsh.call("bite_weight", "circumference_pond", "fish_minnow_t1", "spring", 7, 9.0))
	t.assert_true(absf(timer_a - timer_b) < 0.001, "pond bites must not react to stream iwana depletion: a=%s b=%s" % [str(timer_a), str(timer_b)])
	t.assert_near(weight_b, weight_a, 0.0001, "pond bite weight must not react to stream iwana depletion")
	_cleanup(eco, g)
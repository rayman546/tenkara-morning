extends RefCounted


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _deplete_area(eco: Node, area_id: String) -> void:
	var caps: Dictionary = DataLoader.load_area(area_id).get("species_caps", {})
	for sp_id in caps.keys():
		for i in range(60):
			eco.keep(area_id, str(sp_id))


func _cleanup(eco: Node, g: Node) -> void:
	eco.reset()
	g.load_area("stream2")


func test_area_bite_multiplier_full_and_depleted(t) -> void:
	var eco := _autoload("Ecology")
	var g := _autoload("Game")
	t.assert_true(eco != null and g != null, "Ecology/Game autoload missing")
	if eco == null or g == null:
		return
	eco.reset()
	t.assert_true(eco.has_method("area_bite_multiplier"), "Ecology.area_bite_multiplier(area_id) must exist")
	if eco.has_method("area_bite_multiplier"):
		var full: float = float(eco.call("area_bite_multiplier", "pond"))
		t.assert_near(full, 1.0, 0.05, "fresh pond area bite multiplier should be ~1.0, got %s" % str(full))
		_deplete_area(eco, "pond")
		var low: float = float(eco.call("area_bite_multiplier", "pond"))
		t.assert_true(low < 0.5, "depleted pond area bite multiplier should be < 0.5, got %s" % str(low))
	_cleanup(eco, g)


func test_pond_bites_slow_when_pond_depleted(t) -> void:
	var eco := _autoload("Ecology")
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	t.assert_true(eco != null and g != null and fsh != null, "Ecology/Game/Fishing autoload missing")
	if eco == null or g == null or fsh == null:
		return
	eco.reset()
	g.load_area("pond")
	fsh.reset()
	fsh._rng.seed = 1234
	fsh._schedule_natural_bite()
	var a: float = fsh._drift_bite_timer
	t.assert_true(a > 0.0, "scheduled pond bite timer should be positive, got %s" % str(a))
	_deplete_area(eco, "pond")
	fsh._rng.seed = 1234
	fsh._schedule_natural_bite()
	var b: float = fsh._drift_bite_timer
	t.assert_true(b > a * 1.5, "pond bites should be >1.5x slower when the pond is depleted: a=%s b=%s" % [str(a), str(b)])
	_cleanup(eco, g)


func test_pond_bites_ignore_stream_iwana(t) -> void:
	var eco := _autoload("Ecology")
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	t.assert_true(eco != null and g != null and fsh != null, "Ecology/Game/Fishing autoload missing")
	if eco == null or g == null or fsh == null:
		return
	eco.reset()
	g.load_area("pond")
	fsh.reset()
	fsh._rng.seed = 1234
	fsh._schedule_natural_bite()
	var a: float = fsh._drift_bite_timer
	for i in range(60):
		eco.keep("stream", "fish_iwana_t1")
	fsh._rng.seed = 1234
	fsh._schedule_natural_bite()
	var b: float = fsh._drift_bite_timer
	t.assert_true(absf(a - b) < 0.001, "pond bites must not react to stream iwana depletion: a=%s b=%s" % [str(a), str(b)])
	_cleanup(eco, g)
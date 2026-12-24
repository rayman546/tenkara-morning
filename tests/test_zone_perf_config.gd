extends RefCounted
# Zone perf budget config test (crew job batch-drawcalls, docs/art/look-notes/zone-perf-audit.md).
# Pins the DESIGN.md "Budgets" light gate — 1 shadowed sun + <= 2 shadowed local lights — for
# every fishing zone (any data/areas/<id>.json with a non-empty "waters" list):
#   1) area data: every "lights" entry is a plain object and no entry declares a shadowed
#      light beyond the budget (AreaBase._build_lights builds them shadowless today, so a
#      "shadow": true entry in data would be the only way to breach this gate);
#   2) scene: the instantiated zone scene carries exactly one shadow-enabled, visible sun
#      and at most MAX_SHADOWED_LOCAL_LIGHTS shadow-enabled, visible local lights — the same
#      is_visible_in_tree() visibility rule tools/perf-probe uses per zone. Root-scoped
#      leftovers the area adds on _ready (FightCues) are freed again so the test leaves no
#      scene state behind.
# Also re-checks the terrain glb invariants of tests/test_terrain_budget.gd (tri budgets,
# grass/shore/rock/bed surfaces, heightmap sha) for the three heavy zones by running that
# test's own methods, and applies the same heightmap-sha + parse invariants to the
# remaining terrain glbs (stream2, town, circumference_pond) that the diet test does not
# budget.

const MAX_SHADOWED_LOCAL_LIGHTS := 2
# Mirrors tests/test_terrain_budget.gd: the three dieted zones carry the tri budgets.
const DIETED_ZONES := ["terraced_pool", "cascade_steps", "reed_marsh"]


# Assert sink compatible with run_tests.gd's TestAssert, so tests/test_terrain_budget.gd
# methods can be run against it and their failures propagated.
class BudgetRecorder:
	var failures: Array[String] = []

	func assert_true(cond: bool, msg: String = "expected true") -> void:
		if not cond:
			failures.append(msg)

	func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
		if actual != expected:
			var prefix := msg + ": " if msg != "" else ""
			failures.append("%sexpected <%s>, got <%s>" % [prefix, str(expected), str(actual)])

	func assert_near(actual: float, expected: float, eps: float = 0.001, msg: String = "") -> void:
		if absf(actual - expected) > eps:
			var prefix := msg + ": " if msg != "" else ""
			failures.append("%sexpected ~%s (+/- %s), got %s" % [prefix, str(expected), str(eps), str(actual)])


func _json_file(t, path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % path)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		t.assert_true(false, "%s must parse to a JSON object" % path)
		return {}
	return parsed as Dictionary


# Every area json under data/areas (height bakes excluded); zones with a non-empty
# "waters" list are the fishing zones.
func _area_files() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open("res://data/areas")
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.begins_with(".") == false \
				and fname.ends_with(".json") and not fname.ends_with("_height.json"):
			out.append("res://data/areas/" + fname)
		fname = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out


func _is_fishing_zone(data: Dictionary) -> bool:
	var waters: Variant = data.get("waters", null)
	return waters is Array and not (waters as Array).is_empty()


# 1) Area-data light budget: no fishing zone may declare more than the shadowed-local
# light budget, and every "lights" entry must be a plain object.
func test_fishing_zone_light_budget_in_data(t) -> void:
	var zones := 0
	for path in _area_files():
		var data := _json_file(t, path)
		if data.is_empty() or not _is_fishing_zone(data):
			continue
		zones += 1
		var zone := str(data.get("id", path.get_file()))
		var lights: Variant = data.get("lights", [])
		if not (lights is Array):
			t.assert_true(false, "%s: 'lights' must be an array (got %s)" % [zone, str(lights)])
			continue
		var shadowed := 0
		for raw in lights as Array:
			if not (raw is Dictionary):
				t.assert_true(false, "%s: every 'lights' entry must be an object" % zone)
				continue
			if (raw as Dictionary).get("shadow", false) == true:
				shadowed += 1
		t.assert_true(shadowed <= MAX_SHADOWED_LOCAL_LIGHTS,
			"%s: %d shadowed local lights in area data exceed the budget of %d"
				% [zone, shadowed, MAX_SHADOWED_LOCAL_LIGHTS])
	t.assert_true(zones >= 6, "expected at least the six perf-probe fishing zones (got %d)" % zones)


# 2) Scene light budget: the instantiated zone scene must carry exactly one shadowed
# sun and at most the shadowed-local budget (what tools/perf-probe counts per zone).
func test_fishing_zone_scene_shadow_lights(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var pre_existing: Array[Node] = root.get_children()
	var zones := 0
	for path in _area_files():
		var data := _json_file(t, path)
		if data.is_empty() or not _is_fishing_zone(data):
			continue
		var zone := str(data.get("id", path.get_file()))
		var scene := load("res://game/scenes/%s.tscn" % zone) as PackedScene
		t.assert_true(scene != null, "%s scene must load" % zone)
		if scene == null:
			continue
		var area := scene.instantiate() as Node3D
		t.assert_true(area != null, "%s scene must instantiate" % zone)
		if area == null:
			continue
		root.add_child(area)
		zones += 1
		# Same visibility rule as tools/perf-probe: is_visible_in_tree(), not the raw flag.
		var suns := 0
		var locals := 0
		var stack: Array[Node] = [area]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			for c in n.get_children():
				stack.append(c)
			if n is Node3D and not (n as Node3D).is_visible_in_tree():
				continue
			if n is DirectionalLight3D:
				if (n as DirectionalLight3D).shadow_enabled:
					suns += 1
			elif n is Light3D and (n as Light3D).shadow_enabled:
				locals += 1
		t.assert_eq(suns, 1, "%s: exactly one shadowed sun expected" % zone)
		t.assert_true(locals <= MAX_SHADOWED_LOCAL_LIGHTS,
			"%s: %d shadowed local lights exceed the budget of %d"
				% [zone, locals, MAX_SHADOWED_LOCAL_LIGHTS])
		root.remove_child(area)
		area.free()
		# Free root-scoped leftovers the area added on _ready (FightCues) so the test
		# leaves no scene state behind.
		for c in root.get_children():
			if not pre_existing.has(c):
				root.remove_child(c)
				c.free()
	t.assert_true(zones >= 6, "expected at least the six perf-probe fishing zones (got %d)" % zones)


# 3) Terrain glb invariants: run tests/test_terrain_budget.gd's own methods (tri budget,
# grass/shore/rock/bed surfaces, heightmap sha) for the three dieted zones and propagate
# any failure.
func test_dieted_terrain_budget_invariants(t) -> void:
	var scr = load("res://tests/test_terrain_budget.gd")
	t.assert_true(scr != null and (scr is GDScript) and scr.can_instantiate(),
		"tests/test_terrain_budget.gd must load")
	if scr == null or not (scr is GDScript) or not scr.can_instantiate():
		return
	var bt = scr.new()
	for mname in ["test_terrain_tri_budget", "test_terrain_surfaces_present", "test_height_sha_matches_glb"]:
		t.assert_true(bt.has_method(mname), "test_terrain_budget.gd must define %s" % mname)
		if not bt.has_method(mname):
			continue
		var rec := BudgetRecorder.new()
		bt.call(mname, rec)
		t.assert_true(rec.failures.is_empty(),
			"test_terrain_budget invariant %s failed: %s" % [mname, "; ".join(rec.failures)])


# 4) The remaining terrain glbs (the diet test does not budget them) stay parseable,
# non-empty, and their heightmap bake still matches the model file.
func test_remaining_terrain_glbs(t) -> void:
	var scr = load("res://tests/test_terrain_budget.gd")
	if scr == null or not (scr is GDScript):
		t.assert_true(false, "tests/test_terrain_budget.gd must load")
		return
	var bt = scr.new()
	var rec := BudgetRecorder.new()
	var checked := 0
	for path in _area_files():
		var data := _json_file(t, path)
		if data.is_empty():
			continue
		var zone := str(data.get("id", path.get_file()))
		if DIETED_ZONES.has(zone):
			continue
		var terr: Variant = data.get("terrain", null)
		if not (terr is Dictionary):
			continue
		var model := str((terr as Dictionary).get("model", ""))
		if model == "":
			continue
		checked += 1
		var glb: Dictionary = bt._glb_json(rec, model)
		t.assert_true(not glb.is_empty(), "%s terrain glb must parse" % zone)
		if glb.is_empty():
			continue
		t.assert_true(bt._tri_count(glb) > 0, "%s terrain glb must contain geometry" % zone)
		var height_path := str((terr as Dictionary).get("height", ""))
		if height_path == "":
			continue
		var hf := FileAccess.open(height_path, FileAccess.READ)
		t.assert_true(hf != null, "%s height json must exist" % zone)
		if hf == null:
			continue
		var parsed: Variant = JSON.parse_string(hf.get_as_text())
		if not (parsed is Dictionary):
			t.assert_true(false, "%s height json must parse" % zone)
			continue
		var want := str((parsed as Dictionary).get("glb_sha256", ""))
		var got := FileAccess.get_sha256(model)
		t.assert_eq(got, want, "%s: heightmap glb_sha256 must match the model file" % zone)
	t.assert_true(checked >= 3,
		"expected at least stream2/town/circumference_pond terrain glbs (checked %d)" % checked)
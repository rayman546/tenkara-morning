extends SceneTree

var _elapsed: float = 0.0
var _done: bool = false


class TestAssert:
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


func _initialize() -> void:
	call_deferred("_run_all")


func _process(delta: float) -> bool:
	_elapsed += delta
	if not _done and _elapsed >= 30.0:
		printerr("TEST RUNNER TIMEOUT after 30s")
		quit(2)
		return true
	return false


func _env_list(var_name: String) -> Array[String]:
	var out: Array[String] = []
	for part in OS.get_environment(var_name).split(",", false):
		var p := part.strip_edges().get_file()  # accept "tests/test_x.gd" or "test_x.gd"
		if p != "":
			out.append(p)
	return out


func _run_all() -> void:
	var dir := DirAccess.open("res://tests")
	if dir == null:
		printerr("Could not open res://tests")
		_done = true
		quit(1)
		return

	var files: Array[String] = []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.begins_with("test_") and fname.ends_with(".gd"):
			files.append(fname)
		fname = dir.get_next()
	dir.list_dir_end()
	files.sort()

	var passed := 0
	var failed := 0

	# TEST_ONLY=a.gd,b.gd runs just those files; TEST_SKIP=c.gd leaves files out. Crew checks use them so a
	# job is not failed by another job's deliberately red test (test-first pairs running in parallel).
	var only := _env_list("TEST_ONLY")
	var skip := _env_list("TEST_SKIP")
	for name in only:
		if not files.has(name):
			printerr("FAIL %s: TEST_ONLY names a test file that does not exist" % name)
			failed += 1
	if not only.is_empty():
		files = files.filter(func(f: String) -> bool: return only.has(f))
	files = files.filter(func(f: String) -> bool: return not skip.has(f))

	for f in files:
		var path := "res://tests/" + f
		var scr = load(path)
		if scr == null or not (scr is GDScript) or not scr.can_instantiate():
			printerr("FAIL %s: could not load or instantiate script" % f)
			failed += 1
			continue
		var inst = scr.new()
		if inst == null:
			printerr("FAIL %s: new() returned null" % f)
			failed += 1
			continue

		var methods: Array[String] = []
		for m in inst.get_method_list():
			var mname: String = m["name"]
			if mname.begins_with("test_"):
				methods.append(mname)
		methods.sort()

		for mname in methods:
			var t := TestAssert.new()
			inst.call(mname, t)
			if t.failures.is_empty():
				passed += 1
				print("PASS %s::%s" % [f, mname])
			else:
				failed += 1
				printerr("FAIL %s::%s" % [f, mname])
				for err in t.failures:
					printerr("  - " + err)

	print("%d passed, %d failed" % [passed, failed])
	_done = true
	quit(1 if failed > 0 else 0)

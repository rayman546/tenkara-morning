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


# Catches runtime errors raised while a test method runs. A GDScript runtime error (float(null), a bad
# index, a call on null) aborts the test method but leaves its TestAssert empty, so without this the
# runner printed PASS for a test that never finished. Script and shader errors fail the test; engine
# errors (push_error, missing resources) are only counted and printed, since some tests provoke them.
class ErrorTrap extends Logger:
	var _mutex := Mutex.new()
	var _script_errs: Array[String] = []
	var _engine_errs: Array[String] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var text := "%s (%s:%d in %s)" % [rationale if rationale != "" else code, file, line, function]
		_mutex.lock()
		if error_type == ERROR_TYPE_SCRIPT or error_type == ERROR_TYPE_SHADER:
			_script_errs.append(text)
		else:
			_engine_errs.append(text)
		_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass

	func take() -> Array:
		_mutex.lock()
		var out := [_script_errs.duplicate(), _engine_errs.duplicate()]
		_script_errs.clear()
		_engine_errs.clear()
		_mutex.unlock()
		return out


var _trap := ErrorTrap.new()


func _initialize() -> void:
	OS.add_logger(_trap)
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
	var engine_errors := 0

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
		_trap.take()  # errors from loading the script are reported by the load check above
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
			_trap.take()
			inst.call(mname, t)
			var errs: Array = _trap.take()
			for e in errs[0]:
				t.failures.append("SCRIPT ERROR: " + e)
			engine_errors += errs[1].size()
			for e in errs[1]:
				print("  note %s::%s engine error: %s" % [f, mname, e])
			if t.failures.is_empty():
				passed += 1
				print("PASS %s::%s" % [f, mname])
			else:
				failed += 1
				printerr("FAIL %s::%s" % [f, mname])
				for err in t.failures:
					printerr("  - " + err)

	if engine_errors > 0:
		print("%d engine error(s) logged during tests (not failures)" % engine_errors)
	print("%d passed, %d failed" % [passed, failed])
	_done = true
	quit(1 if failed > 0 else 0)

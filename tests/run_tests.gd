extends SceneTree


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


func _run_all() -> void:
	var dir := DirAccess.open("res://tests")
	if dir == null:
		printerr("Could not open res://tests")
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

	for f in files:
		var path := "res://tests/" + f
		var scr := load(path)
		if scr == null:
			printerr("FAIL %s: could not load script" % f)
			failed += 1
			continue
		var inst = scr.new()
		if inst == null:
			printerr("FAIL %s: could not instantiate" % f)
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
	quit(1 if failed > 0 else 0)

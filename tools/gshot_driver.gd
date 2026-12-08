extends Node
# gshot driver (autoload). Reads: -- <scenario.json> <outdir>. Does nothing when no scenario is passed (normal play).
# Scenario steps: {"wait":s} {"key":"Space","hold":s} {"action":"name","hold":s} {"shot":"name"} {"eval":"Game.method()"} {"scene":"res://x.tscn"}
var outdir := ""
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2: return
	outdir = args[1]
	_run.call_deferred(args[0])

func _fail(msg: String, code := 3) -> void:
	printerr("GSHOT ERROR: ", msg)
	get_tree().quit(code)

func _run(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return _fail("cannot open scenario " + path)
	var sc = JSON.parse_string(f.get_as_text())
	if typeof(sc) != TYPE_DICTIONARY: return _fail("bad scenario JSON")
	if sc.has("scene"):
		var e := get_tree().change_scene_to_file(sc["scene"])
		if e != OK: return _fail("cannot load scene " + str(sc["scene"]))
		await get_tree().process_frame
		await get_tree().process_frame
	for step in sc.get("steps", []):
		if step.has("wait"):
			await get_tree().create_timer(float(step["wait"])).timeout
		elif step.has("scene"):
			get_tree().change_scene_to_file(step["scene"]); await get_tree().process_frame; await get_tree().process_frame
		elif step.has("key") or step.has("action"):
			await _press(step)
		elif step.has("shot"):
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			DirAccess.make_dir_recursive_absolute(outdir)
			var p := outdir.path_join(str(step["shot"]) + ".png")
			if img.save_png(p) != OK: return _fail("cannot save " + p)
			print("SHOT ", p)
		elif step.has("eval"):
			print("EVAL ", JSON.stringify(_eval(str(step["eval"]))))
		else:
			return _fail("unknown step " + JSON.stringify(step))
	get_tree().quit(0)

func _press(step: Dictionary) -> void:
	var hold := float(step.get("hold", 0.1))
	if step.has("action"):
		Input.action_press(step["action"])
		await get_tree().create_timer(hold).timeout
		Input.action_release(step["action"])
	else:
		var ev := InputEventKey.new()
		ev.keycode = OS.find_keycode_from_string(step["key"])
		ev.physical_keycode = ev.keycode
		ev.pressed = true
		Input.parse_input_event(ev)
		await get_tree().create_timer(hold).timeout
		var up := ev.duplicate() as InputEventKey
		up.pressed = false
		Input.parse_input_event(up)
	await get_tree().process_frame

func _eval(src: String) -> Variant:
	# "Autoload.method(args)" -> evaluate against that autoload node.
	var dot := src.find(".")
	var base: Object = self
	if dot > 0 and get_tree().root.has_node(src.substr(0, dot)):
		base = get_tree().root.get_node(src.substr(0, dot))
		src = src.substr(dot + 1)
	var ex := Expression.new()
	if ex.parse(src) != OK: return {"error": ex.get_error_text()}
	var r = ex.execute([], base)
	return {"error": ex.get_error_text()} if ex.has_execute_failed() else r

extends Node
# gshot driver (autoload). Reads: -- <scenario.json> <outdir>. Does nothing when no scenario is passed (normal play).
# Scenario steps: {"wait":s} {"key":"Space","hold":s} {"action":"name","hold":s} {"shot":"name"} {"eval":"Game.method()"} {"scene":"res://x.tscn"}
#   {"model":"/abs/or/res/path.glb", "at":[[dx,dz], [dx,dz,rot_y_deg,scale], ...], "material":"rock"|"ground"|"gltf"}
#     loads a .glb at RUNTIME into the current area, one copy per "at" entry, placed relative to the angler's
#     feet (metres; +x right, +z toward the camera). "material" rock/ground puts the game's own shader on every
#     mesh (SceneLook.rock_material / ground_material), "gltf" (default) keeps the file's materials.
#     Used by tools/model-shot to see a Blender model in the real scene, light and camera.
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
		elif step.has("hide_area"):
			_hide_area()
			await get_tree().process_frame
		elif step.has("model"):
			var err := _place_model(step)
			if err != "": return _fail(err)
			await get_tree().process_frame
		else:
			return _fail("unknown step " + JSON.stringify(step))
	get_tree().quit(0)

func _place_model(step: Dictionary) -> String:
	var path := str(step["model"])
	var scene := get_tree().current_scene
	if scene == null: return "model step: no current scene"
	var origin := Vector3.ZERO
	var angler = scene.get("_angler")
	if angler is Node3D: origin = (angler as Node3D).global_position
	var mat: Material = null
	match str(step.get("material", "gltf")):
		"rock": mat = SceneLook.rock_material()
		"ground": mat = SceneLook.ground_material(Color(0.30, 0.52, 0.22))
		"gltf": mat = null
		var other: return "model step: unknown material " + str(other)
	var holder := Node3D.new()
	holder.name = "ModelPreview"
	scene.add_child(holder)
	for at in step.get("at", [[1.5, 0.0]]):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(path, st) != OK: return "model step: cannot load " + path
		var inst := doc.generate_scene(st) as Node3D
		if inst == null: return "model step: empty scene in " + path
		var a: Array = at
		inst.position = origin + Vector3(float(a[0]), float(step.get("dy", 0.0)), float(a[1]))
		if bool(step.get("snap", false)) and angler != null and angler.get("geo") != null and angler.geo.has_terrain():
			inst.position.y = angler.geo.ground_y(inst.position.x, inst.position.z)
		if a.size() > 2: inst.rotation_degrees.y = float(a[2])
		if a.size() > 3: inst.scale = Vector3.ONE * float(a[3])
		holder.add_child(inst)
		if bool(step.get("grounded", false)):
			var low := INF
			for mi in inst.find_children("*", "MeshInstance3D", true, false):
				var bb := (mi as MeshInstance3D).get_aabb()
				for c in 8:
					var corner := bb.position + bb.size * Vector3(c & 1, (c >> 1) & 1, (c >> 2) & 1)
					low = minf(low, ((mi as MeshInstance3D).global_transform * corner).y)
			if low < INF: inst.position.y += inst.position.y - low
		if mat != null:
			for mi in inst.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = mat
	return ""

## Hide the area's own world geometry (bank/water/far-bank boxes, rocks, trees, seams, mist, foreground, NPCs) so a
## terrain model can be previewed alone. Keeps the angler, the camera, lights, sky and anything already placed.
func _hide_area() -> void:
	var scene := get_tree().current_scene
	if scene == null: return
	var keep: Array[Node] = []
	var angler = scene.get("_angler")
	if angler is Node: keep.append(angler)
	var preview := scene.get_node_or_null("ModelPreview")
	if preview != null: keep.append(preview)
	for nm in ["ProceduralRod", "FishingLine"]:
		var k := scene.get_node_or_null(nm)
		if k != null: keep.append(k)
	for n in scene.find_children("*", "GeometryInstance3D", true, false):
		var kept := false
		for k in keep:
			if n == k or k.is_ancestor_of(n): kept = true; break
		if not kept: (n as GeometryInstance3D).visible = false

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

extends SceneTree
# perf-probe: windowed Forward+ per-area performance probe (crew job perf-probe).
# For each area scene (default: terraced_pool, reed_marsh, cascade_steps, stream2,
# circumference_pond, town) at 08:00 clear weather: warm up N frames, then sample M
# frames and report per zone:
#   - frame period avg / p95 (CPU+GPU sync, ms): wall time between consecutive
#     RenderingServer.force_sync() sample points (unbounded fps, vsync off). INFORMATIONAL
#     only (printed as a flag, not a hard gate): CPU submission + sync wait combined.
#   - gpu ms avg / p95: real GPU render time via
#     RenderingServer.viewport_set_measure_render_time / viewport_get_measured_render_time_gpu
#     on root.get_viewport_rid(), enabled before warm-up; every SubViewport whose
#     render_target_update_mode != SubViewport.UPDATE_DISABLED (none in the current scenes)
#     would also be enabled and their GPU time summed. Note: SubViewport is not a CanvasItem
#     or Node3D and has no is_visible_in_tree(); the update-mode flag is its on/off switch.
#     The HARD 12 ms gate (DESIGN.md) is judged on gpu_ms_p95. Samples lag a frame or more:
#     read only after warm-up, zeros ignored; if every GPU sample is 0, print ERROR and exit
#     non-zero.
#   - render size: the PERF_SIZE render target ('WxH', default 2560x1440) is forced on the
#     root viewport in _initialize() BEFORE any scene loads (content_scale_mode VIEWPORT,
#     aspect IGNORE, size = target), independent of the window size. After warm-up and again
#     after sampling, root.get_texture().get_size() is compared to the target; on mismatch an
#     ERROR line names both sizes, the zone is not reported, and the probe exits non-zero.
#   - RENDER_TOTAL_DRAW_CALLS_IN_FRAME / RENDER_TOTAL_PRIMITIVES_IN_FRAME /
#     RENDER_TOTAL_OBJECTS_IN_FRAME (Performance monitors, read after the forced sync).
#   - shadow-casting light count, split into shadowed suns (DirectionalLight3D) and
#     shadowed local lights (Omni/SpotLight3D); gates: <= 1 shadowed sun, <= 2 local.
#   - unique scene triangles summed over visible MeshInstance3D / MultiMeshInstance3D
#     (MultiMesh: visible_instance_count < 0 is treated as instance_count, never as -1;
#     zero-visible MultiMeshes are skipped), grouped by category (terrain, rock, trees,
#     flora, props, water, other) from node names (nearest named ancestor when the instance
#     itself is unnamed; the ancestor walk stops BEFORE the scene root, so root names like
#     "ReedMarsh" / "CircumferencePond" never categorize their own subtree). Visibility = Node3D.is_visible_in_tree() plus a
#     GeometryInstance3D.visible ancestor walk. NOTE: RENDER_TOTAL_* engine counters are
#     global per-frame totals (post-culling, no per-instance breakdown), so per-category
#     draw-call/primitive numbers are scene-geometry attribution (what the scene holds,
#     pre-culling), not exact engine attribution.
# Prints one "PERF <area> ..." line + one "PROBE_JSON {...}" line per zone, then a
# markdown table and gate flags (hard: 12 ms GPU p95, 450 draw calls, 1 sun + 2 local shadow
# lights; soft: 1M unique tris, 3M rendered prims; informational: frame period p95). Env: PERF_AREAS (csv),
# PERF_SIZE (render target 'WxH', default 2560x1440; forced via content scale, window-independent),
# PERF_WARMUP (60, orchestrator-approved; cold-start exclusion: shader compiles + GPU clock
# ramp), PERF_SAMPLES
# (30), PERF_TIMEOUT_S (420). Always quits on every path (watchdog + explicit quit).

const DEFAULT_AREAS := ["terraced_pool", "reed_marsh", "cascade_steps", "stream2",
		"circumference_pond", "town"]
const HARD_MS := 12.0
const HARD_DRAW_CALLS := 450
const SOFT_UNIQUE_TRIS := 1000000
const SOFT_RENDERED_PRIMS := 3000000

var _areas: Array[String] = []
var _size := Vector2i(2560, 1440)
var _warmup := 60
var _samples := 30
var _timeout_s := 420.0
var _elapsed := 0.0
var _done := false
var _results: Array[Dictionary] = []
var _measure_rids: Array[RID] = []
var _fatal_error := false


func _initialize() -> void:
	var env_size := OS.get_environment("PERF_SIZE")
	if env_size != "":
		var parts := env_size.to_lower().split("x")
		if parts.size() == 2:
			_size = Vector2i(int(parts[0]), int(parts[1]))
	# Force the render target independent of the window, BEFORE any scene loads
	# (proven: root.get_texture().get_size() then reports exactly the target).
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.content_scale_size = _size
	var env_areas := OS.get_environment("PERF_AREAS")
	if env_areas != "":
		for part in env_areas.split(","):
			var a := String(part).strip_edges()
			if a != "":
				_areas.append(a)
	else:
		_areas.assign(DEFAULT_AREAS)
	_warmup = int(OS.get_environment("PERF_WARMUP")) if OS.get_environment("PERF_WARMUP") != "" else 60
	_samples = int(OS.get_environment("PERF_SAMPLES")) if OS.get_environment("PERF_SAMPLES") != "" else 30
	_timeout_s = float(OS.get_environment("PERF_TIMEOUT_S")) if OS.get_environment("PERF_TIMEOUT_S") != "" else 420.0
	call_deferred("_run")


func _process(delta: float) -> bool:
	_elapsed += delta
	if not _done and _elapsed >= _timeout_s:
		printerr("PERF-PROBE TIMEOUT after %.0fs" % _timeout_s)
		_done = true
		quit(2)
		return true
	return false


func _run() -> void:
	for area_id in _areas:
		await _probe_area(area_id)
	_print_report()
	_done = true
	if _fatal_error:
		quit(1)
	else:
		quit(0)


func _probe_area(area_id: String) -> void:
	var path := "res://game/scenes/%s.tscn" % area_id
	if not ResourceLoader.exists(path):
		print("%s SKIP no scene %s" % [area_id, path])
		return
	# 08:00 clear: freeze the clock at 8 and force clear weather before the scene loads.
	var clock := root.get_node_or_null("Clock")
	if clock != null:
		clock.set("hour", 8.0)
		clock.set("paused", true)
	var weather := root.get_node_or_null("Weather")
	if weather != null and weather.has_method("set_override"):
		weather.call("set_override", "clear")
	var scene := load(path).instantiate() as Node
	if scene == null:
		print("%s SKIP cannot instantiate %s" % [area_id, path])
		return
	root.add_child(scene)
	# Settle: autoloads, scene _ready, NPC/prop spawns, first frames.
	for _i in 8:
		await process_frame
	# Enable GPU/CPU render-time measurement BEFORE warm-up: root viewport plus every
	# SubViewport with render_target_update_mode != UPDATE_DISABLED (summed into the
	# totals). SubViewport is not a CanvasItem or Node3D and has no is_visible_in_tree();
	# the update-mode flag is the on/off switch. Current game scenes contain no
	# SubViewports, so only the root RID is measured today.
	_measure_rids.assign([root.get_viewport_rid()])
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for sv in scene.find_children("*", "SubViewport", true, false):
		var svp := sv as SubViewport
		if svp != null and svp.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			RenderingServer.viewport_set_measure_render_time(svp.get_viewport_rid(), true)
			_measure_rids.append(svp.get_viewport_rid())
	# Warm up: shader compiles, occlusion state, GPU caches.
	for _i in _warmup:
		await process_frame
	RenderingServer.force_sync()  # discard the warm-up backlog so sample 1 is clean
	# Render-size guard: the forced content scale must have taken effect after warm-up.
	var size_warm := Vector2i(int(root.get_texture().get_size().x), int(root.get_texture().get_size().y))
	if size_warm != _size:
		printerr("ERROR %s: render target is %dx%d, expected %dx%d (PERF_SIZE) after warm-up; "
				+ "refusing to report a pass" % [area_id, size_warm.x, size_warm.y, _size.x, _size.y])
		_fatal_error = true
		root.remove_child(scene)
		scene.queue_free()
		return
	var t_prev := Time.get_ticks_usec()
	var ms_samples: Array[float] = []
	var gpu_samples: Array[float] = []
	var cpu_samples: Array[float] = []
	var draw_calls := 0
	var draw_max := 0
	var prims := 0
	var prims_max := 0
	var objects := 0
	var objects_max := 0
	for _i in _samples:
		await process_frame
		RenderingServer.force_sync()
		var t_now := Time.get_ticks_usec()
		ms_samples.append(float(t_now - t_prev) / 1000.0)
		t_prev = t_now
		# Measured render times lag the frame they describe by a frame or more, and
		# report 0 until the first post-enable frame completes: zeros are ignored.
		var gpu_ms := _viewport_ms(true)
		if gpu_ms > 0.0:
			gpu_samples.append(gpu_ms)
		var cpu_ms := _viewport_ms(false)
		if cpu_ms > 0.0:
			cpu_samples.append(cpu_ms)
		var dc: int = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		draw_calls += dc
		draw_max = maxi(draw_max, dc)
		var pr: int = Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		prims += pr
		prims_max = maxi(prims_max, pr)
		var ob: int = Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		objects += ob
		objects_max = maxi(objects_max, ob)
	# Render-size guard again after sampling (the window manager may resize mid-run).
	var size_final := Vector2i(int(root.get_texture().get_size().x), int(root.get_texture().get_size().y))
	if size_final != _size:
		printerr("ERROR %s: render target is %dx%d, expected %dx%d (PERF_SIZE) after sampling; "
				+ "refusing to report a pass" % [area_id, size_final.x, size_final.y, _size.x, _size.y])
		_fatal_error = true
		root.remove_child(scene)
		scene.queue_free()
		return
	var p95 := _p95(ms_samples)
	var gpu_p95 := _p95(gpu_samples)
	var cpu_p95 := _p95(cpu_samples)
	if gpu_samples.is_empty():
		printerr("ERROR %s: every GPU time sample was 0 - viewport render-time measurement "
				+ "unavailable; refusing to report a pass" % area_id)
		_fatal_error = true
		root.remove_child(scene)
		scene.queue_free()
		return
	var inst_by_cat := {"terrain": 0, "rock": 0, "trees": 0, "flora": 0, "props": 0, "water": 0, "other": 0}
	var shadow_lights := _count_shadow_lights(scene)
	var tris := _unique_tris_by_category(scene, inst_by_cat)
	root.remove_child(scene)
	scene.queue_free()
	for _i in 3:
		await process_frame
	var res := {
		"area": area_id,
		"render_w": size_final.x,
		"render_h": size_final.y,
		"gpu_ms_avg": _r2(_avg(gpu_samples)),
		"gpu_ms_p95": _r2(gpu_p95),
		"cpu_render_ms_avg": _r2(_avg(cpu_samples)),
		"cpu_render_ms_p95": _r2(cpu_p95),
		"frame_ms_avg": _r2(_avg(ms_samples)),
		"frame_ms_p95": _r2(p95),
		"draw_calls_avg": draw_calls / _samples,
		"draw_calls_max": draw_max,
		"prims_avg": prims / _samples,
		"prims_max": prims_max,
		"objects_avg": objects / _samples,
		"objects_max": objects_max,
		"shadow_sun": int(shadow_lights["sun"]),
		"shadow_local": int(shadow_lights["local"]),
		"tris": tris,
		"instances_by_cat": inst_by_cat,
		"tris_total": _sum_dict(tris),
	}
	_results.append(res)
	print("PERF %s render=%dx%d gpu_ms_avg=%.2f gpu_ms_p95=%.2f cpu_render_ms_avg=%.2f cpu_render_ms_p95=%.2f frame_ms_avg=%.2f frame_ms_p95=%.2f draw_avg=%d draw_max=%d prims_avg=%d prims_max=%d objects_avg=%d shadow_sun=%d shadow_local=%d tris_total=%d"
			% [area_id, res["render_w"], res["render_h"], res["gpu_ms_avg"], res["gpu_ms_p95"], res["cpu_render_ms_avg"], res["cpu_render_ms_p95"],
					res["frame_ms_avg"], res["frame_ms_p95"],
					res["draw_calls_avg"], res["draw_calls_max"], res["prims_avg"], res["prims_max"],
					res["objects_avg"], res["shadow_sun"], res["shadow_local"], res["tris_total"]])
	print("PROBE_JSON ", JSON.stringify(res))


func _viewport_ms(gpu: bool) -> float:
	var total := 0.0
	for rid in _measure_rids:
		if gpu:
			total += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		else:
			total += RenderingServer.viewport_get_measured_render_time_cpu(rid)
	return total


func _p95(samples: Array[float]) -> float:
	var sorted := samples.duplicate()
	sorted.sort()
	if sorted.is_empty():
		return 0.0
	return float(sorted[maxi(0, int(ceil(0.95 * float(sorted.size()))) - 1)])


func _count_shadow_lights(scene: Node) -> Dictionary:
	# Split per the DESIGN gate: 1 shadowed sun (DirectionalLight3D) + <= 2 shadowed
	# local lights (OmniLight3D / SpotLight3D), counted separately.
	var sun := 0
	var local := 0
	for l in scene.find_children("*", "Light3D", true, false):
		var light := l as Light3D
		# is_visible_in_tree(), not the raw .visible flag: a light under an invisible
		# ancestor is not rendered and must not be counted.
		if not (light.shadow_enabled and light.is_visible_in_tree()):
			continue
		if light is DirectionalLight3D:
			sun += 1
		else:
			local += 1
	return {"sun": sun, "local": local}


func _unique_tris_by_category(scene: Node, inst_by_cat: Dictionary) -> Dictionary:
	var out := {"terrain": 0, "rock": 0, "trees": 0, "flora": 0, "props": 0, "water": 0, "other": 0}
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not _visible_in_tree(m) or m.mesh == null:
			continue
		var cat := _category_of(m, scene)
		out[cat] = int(out[cat]) + _mesh_tris(m.mesh)
		# One MeshInstance3D ~= one draw call per surface: count surfaces as the
		# draw-call-contribution proxy (a MultiMeshInstance3D below is one call).
		inst_by_cat[cat] = int(inst_by_cat[cat]) + m.mesh.get_surface_count()
	for mmi in scene.find_children("*", "MultiMeshInstance3D", true, false):
		var mm_i := mmi as MultiMeshInstance3D
		if not _visible_in_tree(mm_i):
			continue
		var mm := mm_i.multimesh
		if mm == null:
			continue
		var per := 0
		var surfaces := 0
		if mm.mesh != null:
			per = _mesh_tris(mm.mesh)
			surfaces = mm.mesh.get_surface_count()
		# visible_instance_count < 0 means "render every instance" -> use instance_count;
		# never multiply triangle counts by the raw -1. Zero-visible MultiMeshes render
		# nothing, so they are skipped in both the tris and the draw-call proxy.
		var vis := mm.visible_instance_count
		if vis < 0:
			vis = mm.instance_count
		if vis == 0:
			continue
		var cat := _category_of(mm_i, scene)
		out[cat] = int(out[cat]) + per * vis
		inst_by_cat[cat] = int(inst_by_cat[cat]) + surfaces
	return out


func _mesh_tris(mesh: Mesh) -> int:
	var total := 0
	for i in mesh.get_surface_count():
		# surface_get_arrays works for every Mesh (primitives included):
		# element 12 is the index array when the surface is indexed.
		var arr: Array = mesh.surface_get_arrays(i)
		var n := 0
		if arr.size() > 12 and typeof(arr[12]) == TYPE_PACKED_INT32_ARRAY:
			n = arr[12].size()
		elif arr.size() > 0 and typeof(arr[0]) == TYPE_PACKED_VECTOR3_ARRAY:
			n = arr[0].size()
		total += n / 3
	return total


func _visible_in_tree(n: Node) -> bool:
	if not n.is_visible_in_tree():
		return false
	# Backstop: a GeometryInstance3D ancestor with visible=false hides its meshes too.
	var cur: Node = n
	while cur != null:
		if cur is GeometryInstance3D and not (cur as GeometryInstance3D).visible:
			return false
		cur = cur.get_parent()
	return true


const _CAT_WORDS := {
	"water": ["water", "pond", "fall", "foam", "wake", "ripple"],
	"rock": ["boulder", "stone", "rock"],
	"trees": ["tree"],
	"flora": ["fern", "flower", "reed", "grass", "lily", "cattail", "bush", "shrub", "stalk"],
	"props": ["prop", "stall", "cart", "sign", "lantern", "bridge", "lot", "door", "box",
			"counter", "crate", "barrel", "market", "shelf", "rack", "table", "chair"],
	"terrain": ["terrain", "bank", "ground", "bed"],
}


func _category_of(n: Node, stop: Node) -> String:
	# Stop the ancestor walk BEFORE the scene root: the root's own name (e.g.
	# "ReedMarsh", "CircumferencePond") must not categorize its whole subtree.
	var cur: Node = n
	while cur != null and cur != stop:
		var nm := cur.name.to_lower()
		for cat in _CAT_WORDS:
			for w in _CAT_WORDS[cat]:
				if nm.contains(String(w)):
					return cat
		cur = cur.get_parent()
	return "other"


func _top3(d: Dictionary) -> String:
	var items: Array = []
	for k in d:
		items.append({"k": String(k), "v": int(d[k])})
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["v"]) > int(b["v"]))
	var parts: Array[String] = []
	for i in mini(3, items.size()):
		parts.append("%s=%d" % [items[i]["k"], items[i]["v"]])
	return ", ".join(parts)


func _sum_dict(d: Dictionary) -> int:
	var t := 0
	for k in d:
		t += int(d[k])
	return t


func _avg(a: Array[float]) -> float:
	if a.is_empty():
		return 0.0
	var s := 0.0
	for v in a:
		s += v
	return s / float(a.size())


func _r2(v: float) -> float:
	return snappedf(v, 0.01)


func _print_report() -> void:
	print("")
	print("NOTE: gpu_ms = viewport_get_measured_render_time_gpu (root viewport + every "
			+ "SubViewport with render_target_update_mode != UPDATE_DISABLED, summed; the "
			+ "current scenes hold no SubViewports). The HARD 12 ms "
			+ "gate is judged on gpu_ms_p95. Frame period (force_sync-bracketed, CPU+GPU sync) "
			+ "is informational only.")
	print("")
	print("| zone | render | GPU ms avg | p95 | CPU render ms avg | p95 | frame period CPU+GPU sync (ms) avg | p95 | draw calls avg/max | rendered prims avg/max | objects avg/max | shadow sun/local | unique tris |")
	print("|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|")
	for res in _results:
		var tris: Dictionary = res["tris"]
		var parts: Array[String] = []
		for k in tris:
			parts.append(str(k) + "=" + str(int(tris[k])))
		var cat_txt := " ".join(parts)
		print("| %s | %dx%d | %.2f | %.2f | %.2f | %.2f | %.2f | %.2f | %d/%d | %d/%d | %d/%d | %d/%d | %d (%s) |" % [
				res["area"], res["render_w"], res["render_h"],
				res["gpu_ms_avg"], res["gpu_ms_p95"],
				res["cpu_render_ms_avg"], res["cpu_render_ms_p95"],
				res["frame_ms_avg"], res["frame_ms_p95"],
				res["draw_calls_avg"], res["draw_calls_max"], res["prims_avg"], res["prims_max"],
				res["objects_avg"], res["objects_max"],
				res["shadow_sun"], res["shadow_local"], res["tris_total"], cat_txt])
	print("")
	for res in _results:
		print("TOP3 %s (scene-geometry attribution) by draw-call proxy: %s | by unique tris: %s"
				% [res["area"], _top3(res["instances_by_cat"]), _top3(res["tris"])])
	print("")
	for res in _results:
		var flags: Array[String] = []
		if float(res["gpu_ms_p95"]) > HARD_MS:
			flags.append("HARD gpu_ms_p95 > 12")
		if float(res["frame_ms_p95"]) > HARD_MS:
			flags.append("INFO frame period p95 > 12 (not a hard gate)")
		if int(res["draw_calls_max"]) > HARD_DRAW_CALLS:
			flags.append("HARD draw calls > 450")
		if int(res["shadow_sun"]) > 1:
			flags.append("HARD shadowed suns > 1")
		if int(res["shadow_local"]) > 2:
			flags.append("HARD local shadowed lights > 2")
		if int(res["tris_total"]) > SOFT_UNIQUE_TRIS:
			flags.append("SOFT unique tris > 1M")
		if int(res["prims_avg"]) > SOFT_RENDERED_PRIMS:
			flags.append("SOFT rendered prims > 3M")
		print("GATE %s: %s" % [res["area"], ", ".join(flags) if not flags.is_empty() else "within all gates"])
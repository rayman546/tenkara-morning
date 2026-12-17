extends RefCounted

# Fight cues + fish loss, cues half (docs/design/2026-12-16-fight-cues-fish-loss.md,
# section "Cues"; research/fight-cues-rod-line.md). RED tests: fight_cues.gd and
# data/fight_cues.json do not exist yet, area_base has no fish-pull rod bend, the
# HUD has no TensionArc and the fight gauge setting/label do not exist. No `await`
# anywhere; new scripts/nodes/APIs are reached through load()/has_method()/
# get_node_or_null()/Variant.call() so a missing file is a FAIL line, never a
# SCRIPT ERROR. Contract pinned here (from the spec):
#   fight_cues.gd: static audio_for(tension: float, cfg: Dictionary) -> Dictionary
#       {hum_pitch, hum_db, creak_pitch, creak_db}; pitch 0.75->1.85 clamped >= 0.05;
#       hum -40 -> -14 dB; creak silent < 0.5 then -30 -> -8 dB.
#   static rumble_for(tension: float, over_time: float, surging: bool, cfg) -> Vector2
#       (weak, strong); zero below the sweet spot, weak-only 0.3-0.75, strong above.
#   A FightCues node with stop_all() + last_vibration_stopped seam.

const FC_SCRIPT := "res://game/scripts/fishing/fight_cues.gd"
const FC_CFG_PATH := "res://data/fight_cues.json"
const DT: float = 0.05


# --- helpers ----------------------------------------------------------------


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _fc_script(t) -> Variant:
	var script: Variant = load(FC_SCRIPT)
	if script == null or not (script is GDScript):
		t.assert_true(false, "game/scripts/fishing/fight_cues.gd must exist and load as a GDScript")
		return null
	return script


func _fc_cfg(t) -> Dictionary:
	if not FileAccess.file_exists(FC_CFG_PATH):
		t.assert_true(false, "data/fight_cues.json must exist (all 3b cue tunables)")
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FC_CFG_PATH))
	if not (parsed is Dictionary) or (parsed as Dictionary).is_empty():
		t.assert_true(false, "data/fight_cues.json must parse to a non-empty Dictionary")
		return {}
	var cfg: Dictionary = parsed
	# The mapping funcs read their curves from here: both cue sections must exist.
	for section in ["audio", "rumble"]:
		t.assert_true(cfg.has(section) and cfg.get(section) is Dictionary and not (cfg.get(section) as Dictionary).is_empty(),
				"data/fight_cues.json needs a non-empty '%s' section" % section)
	return cfg


# Deep-copy with every number scaled, so a mapping that ignores cfg is caught.
func _perturb_cfg(v: Variant) -> Variant:
	if v is float or v is int:
		return float(v) * 1.5 + 0.1
	if v is Dictionary:
		var out: Dictionary = {}
		for k in (v as Dictionary).keys():
			out[k] = _perturb_cfg((v as Dictionary)[k])
		return out
	if v is Array:
		var out2: Array = []
		for e in (v as Array):
			out2.append(_perturb_cfg(e))
		return out2
	return v


# Resolve a PURE MAPPING pinned static by the brief: assert it is defined and
# static on the script class (no instance fallback), and return the script for .call().
func _static_fn(t, script: Variant, name: String) -> Object:
	if script == null:
		return null
	var found := false
	var is_static := false
	for m in script.get_script_method_list():
		if str(m["name"]) == name:
			found = true
			is_static = bool(int(m["flags"]) & METHOD_FLAG_STATIC)
	if not found:
		t.assert_true(false, "fight_cues.gd must define %s(tension, ...)" % name)
		return null
	if not is_static:
		t.assert_true(false, "fight_cues.gd %s must be a static func (the brief pins it)" % name)
		return null
	return script


func _audio_for(t, fn: Object, tension: float, cfg: Dictionary) -> Dictionary:
	if fn == null:
		return {}
	var d: Variant = fn.call("audio_for", tension, cfg)
	if not (d is Dictionary):
		t.assert_true(false, "audio_for(%.2f) must return a Dictionary, got %s" % [tension, str(d)])
		return {}
	for k in ["hum_pitch", "hum_db", "creak_pitch", "creak_db"]:
		if not d.has(k) or not (d[k] is float or d[k] is int):
			t.assert_true(false, "audio_for(%.2f) must provide numeric '%s'" % [tension, k])
			return {}
	return d


func _rumble_for(t, fn: Object, tension: float, over_time: float, surging: bool, cfg: Dictionary) -> Vector2:
	if fn == null:
		return Vector2.ZERO
	var v: Variant = fn.call("rumble_for", tension, over_time, surging, cfg)
	if not (v is Vector2):
		t.assert_true(false, "rumble_for(%.2f) must return a Vector2(weak, strong), got %s" % [tension, str(v)])
		return Vector2.ZERO
	return v


func _start_fight(t) -> Node:
	# Real Fishing: cast, rise, strike, then freeze the fight (run/surge timers)
	# exactly like test_fight_hud_bar. Returns the Fishing autoload or null.
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if g == null or f == null:
		t.assert_true(false, "Game/Fishing autoload missing")
		return null
	g.load_area("stream2")
	f.set_seed(4)
	f.reset()
	f.natural_bites_enabled = false
	f.cast_to(Vector3(0.0, -0.04, -2.7))
	f.advance_time(0.4)
	f.trigger_rise("fish_iwana_t1", true)
	f.strike()
	f.fight.run_dir = 1
	f.fight.run_timer = 999.0
	f.fight.surge_cooldown = 999.0
	f.fight.is_surging = false
	f.fight.surge_timer = 0.0
	f.fight.rod_angle = 0.0
	return f


func _cleanup_fight(f: Node) -> void:
	if f != null:
		f.natural_bites_enabled = true
		f.reset()


# --- pure mapping: audio_for -------------------------------------------------


func test_fight_cues_script_and_data_exist(t) -> void:
	var script: Variant = _fc_script(t)
	if script == null:
		return
	var cfg := _fc_cfg(t)
	if cfg.is_empty():
		return
	var fn_a := _static_fn(t, script, "audio_for")
	var fn_r := _static_fn(t, script, "rumble_for")
	if fn_a == null or fn_r == null:
		return
	# One sane call with the shipped data proves the mapping runs.
	var d := _audio_for(t, fn_a, 0.6, cfg)
	if not d.is_empty():
		t.assert_true(true, "audio_for(0.6) ran")
	# The mappings must actually read cfg: perturb every number and re-run at the
	# SAME tension, so a differing result can only come from cfg.
	var pcfg: Dictionary = _perturb_cfg(cfg)
	var d2 := _audio_for(t, fn_a, 0.6, pcfg)
	if not d2.is_empty():
		var differs := false
		for k in d.keys():
			if d2.has(k) and d2[k] is float and d[k] is float and not is_equal_approx(float(d2[k]), float(d[k])):
				differs = true
		t.assert_true(differs, "audio_for must derive its curves from the cfg data (same tension 0.6, perturbing fight_cues.json changed nothing)")
	var r1 := _rumble_for(t, fn_r, 0.5, 0.0, false, cfg)
	var r2 := _rumble_for(t, fn_r, 0.5, 0.0, false, pcfg)
	t.assert_true(r1 != r2, "rumble_for must derive its curves from the cfg data (perturbing fight_cues.json changed nothing)")


func test_audio_pitches_monotonic_and_clamped_positive(t) -> void:
	var script: Variant = _fc_script(t)
	var cfg := _fc_cfg(t)
	if script == null or cfg.is_empty():
		return
	var fn := _static_fn(t, script, "audio_for")
	if fn == null:
		return
	var last_hp := -1.0
	var last_cp := -1.0
	var tension := 0.0
	while tension <= 1.2 + 1e-9:
		var d := _audio_for(t, fn, tension, cfg)
		if d.is_empty():
			return
		var hp: float = float(d["hum_pitch"])
		var cp: float = float(d["creak_pitch"])
		t.assert_true(hp >= 0.05 and is_finite(hp),
				"hum_pitch must be clamped >= 0.05 and finite (tension %.2f: %.4f)" % [tension, hp])
		t.assert_true(cp >= 0.05 and is_finite(cp),
				"creak_pitch must be clamped >= 0.05 and finite (tension %.2f: %.4f)" % [tension, cp])
		t.assert_true(hp >= last_hp,
				"hum_pitch must be non-decreasing with tension (tension %.2f: %.4f < %.4f)" % [tension, hp, last_hp])
		t.assert_true(cp >= last_cp,
				"creak_pitch must be non-decreasing with tension (tension %.2f: %.4f < %.4f)" % [tension, cp, last_cp])
		last_hp = hp
		last_cp = cp
		tension += 0.05
	# Any input, including negatives and beyond the curve: still >= 0.05, still finite.
	for extreme in [-10.0, -0.5, -0.001, 0.0, 1.5, 50.0]:
		var d2 := _audio_for(t, fn, extreme, cfg)
		if d2.is_empty():
			return
		for k in ["hum_pitch", "creak_pitch"]:
			var p: float = float(d2[k])
			t.assert_true(p >= 0.05 and is_finite(p),
					"audio_for pitch must stay >= 0.05 for tension %s (got %s %.4f)" % [str(extreme), k, p])


func test_creak_silent_below_onset(t) -> void:
	var script: Variant = _fc_script(t)
	var cfg := _fc_cfg(t)
	if script == null or cfg.is_empty():
		return
	var fn := _static_fn(t, script, "audio_for")
	if fn == null:
		return
	# Round 2 contract: the silent-below threshold is the DATA value
	# audio.creak_audible_onset (0.35), never hard-coded here.
	var aud_onset := float((cfg.get("audio", {}) as Dictionary).get("creak_audible_onset", 0.0))
	t.assert_true(aud_onset > 0.0,
			"data/fight_cues.json audio.creak_audible_onset must exist and be positive (got %.2f)" % aud_onset)
	var tension := 0.0
	while tension < aud_onset - 1e-9:
		var d := _audio_for(t, fn, tension, cfg)
		if d.is_empty():
			return
		var creak_db: float = float(d["creak_db"])
		var muted: bool = bool(d.get("creak_muted", false))
		t.assert_true(creak_db <= -60.0 or muted,
				"creak must be silent below creak_audible_onset %.2f (tension %.2f: creak_db %.1f, muted %s)" % [aud_onset, tension, creak_db, str(muted)])
		tension += 0.05
	# Audible above the onset: not muted and genuinely loud enough to hear.
	for t_above in [aud_onset, aud_onset + 0.15, 0.75, 1.0]:
		var da := _audio_for(t, fn, t_above, cfg)
		if da.is_empty():
			return
		var creak_db_a: float = float(da["creak_db"])
		var muted_a: bool = bool(da.get("creak_muted", false))
		t.assert_true(not muted_a and creak_db_a > -60.0,
				"creak must be audible at/above creak_audible_onset %.2f (tension %.2f: creak_db %.1f, muted %s)" % [aud_onset, t_above, creak_db_a, str(muted_a)])


func test_audio_no_db_steps_over_one_per_0_01_tension(t) -> void:
	var script: Variant = _fc_script(t)
	var cfg := _fc_cfg(t)
	if script == null or cfg.is_empty():
		return
	var fn := _static_fn(t, script, "audio_for")
	if fn == null:
		return
	# Hum runs the whole curve: no dB jump > 1 between samples 0.01 apart.
	var prev_hum := _audio_for(t, fn, 0.0, cfg)
	if prev_hum.is_empty():
		return
	var tension := 0.01
	while tension <= 1.2 + 1e-9:
		var d := _audio_for(t, fn, tension, cfg)
		if d.is_empty():
			return
		var step: float = absf(float(d["hum_db"]) - float(prev_hum["hum_db"]))
		t.assert_true(step <= 1.0,
				"hum_db must not step > 1 dB between tension samples 0.01 apart (tension %.2f: step %.2f dB)" % [tension, step])
		# Creak: same smoothness inside its audible range (>= 0.5); the silence
		# below 0.5 is tested separately and must not fade in late.
		if tension >= 0.5 and tension - 0.01 >= 0.5 - 1e-9:
			var prev_c: float = float(prev_hum["creak_db"])
			var cstep: float = absf(float(d["creak_db"]) - prev_c)
			t.assert_true(cstep <= 1.0,
					"creak_db must not step > 1 dB between tension samples 0.01 apart (tension %.2f: step %.2f dB)" % [tension, cstep])
		prev_hum = d
		tension += 0.01


# --- pure mapping: rumble_for -------------------------------------------------


func test_rumble_zero_outside_sweet_spot_and_strong_above_redline(t) -> void:
	var script: Variant = _fc_script(t)
	var cfg := _fc_cfg(t)
	if script == null or cfg.is_empty():
		return
	var fn := _static_fn(t, script, "rumble_for")
	if fn == null:
		return
	# Tension 0.1: no rumble at all.
	var low := _rumble_for(t, fn, 0.1, 0.0, false, cfg)
	t.assert_true(absf(low.x) <= 0.001 and absf(low.y) <= 0.001,
			"rumble must be zero at tension 0.1 (got weak %.3f strong %.3f)" % [low.x, low.y])
	# Sweet spot (0.3-0.75): weak motor only, no strong motor.
	for sweet in [0.4, 0.5, 0.6, 0.7]:
		var mid := _rumble_for(t, fn, sweet, 0.0, false, cfg)
		t.assert_true(mid.x > 0.0,
				"weak motor must run in the sweet spot (tension %.2f: weak %.3f)" % [sweet, mid.x])
		t.assert_true(mid.y <= 0.01,
				"strong motor must stay off in the sweet spot (tension %.2f: strong %.3f)" % [sweet, mid.y])
	# Above 0.8: strong motor above 0.4.
	var hot := _rumble_for(t, fn, 0.9, 0.0, false, cfg)
	t.assert_true(hot.y > 0.4,
			"strong motor must be > 0.4 above tension 0.8 (tension 0.9: strong %.3f)" % hot.y)
	# surging (spec 12-16 fix-up): while surging the strong motor gets +0.15
	# (clamped to 1.0) at ANY tension >= 0.3; below 0.3 a surge adds nothing.
	var surge_low := _rumble_for(t, fn, 0.1, 0.0, true, cfg)
	t.assert_true(absf(surge_low.x) <= 0.001 and absf(surge_low.y) <= 0.001,
			"a surge must not add rumble below tension 0.3 (tension 0.1: got weak %.3f strong %.3f)" % [surge_low.x, surge_low.y])
	var base_mid := _rumble_for(t, fn, 0.6, 0.0, false, cfg)
	var surge_mid := _rumble_for(t, fn, 0.6, 0.0, true, cfg)
	t.assert_near(surge_mid.y, clampf(base_mid.y + 0.15, 0.0, 1.0), 0.005,
			"surging must add +0.15 to the strong motor at tension 0.6 (base strong %.3f, surging strong %.3f)" % [base_mid.y, surge_mid.y])
	t.assert_true(absf(surge_mid.x - base_mid.x) <= 0.005,
			"surging must not change the weak motor (base %.3f, surging %.3f)" % [base_mid.x, surge_mid.x])
	var surge_hot := _rumble_for(t, fn, 0.9, 0.0, true, cfg)
	t.assert_near(surge_hot.y, clampf(hot.y + 0.15, 0.0, 1.0), 0.005,
			"surging must add +0.15 to the strong motor above 0.8 too (base %.3f, surging %.3f)" % [hot.y, surge_hot.y])
	# Over-tension accrual pulses the motors: pulse at an over-tension tension where
	# the strong motor is active (over-tension only accrues above 1.0 tension states).
	var still := _rumble_for(t, fn, 1.0, 0.0, false, cfg)
	var pulsing := _rumble_for(t, fn, 1.0, 0.5, false, cfg)
	t.assert_true(absf(pulsing.x - still.x) + absf(pulsing.y - still.y) > 0.01,
			"over-tension accrual must pulse the rumble at tension 1.0 (output unchanged at over_time 0.0 vs 0.5: %s vs %s)" % [str(still), str(pulsing)])


# --- FightCues node: stop_all + vibration seam --------------------------------


func test_fight_cues_node_stops_vibration_on_exit_signals(t) -> void:
	var script: Variant = _fc_script(t)
	if script == null:
		return
	var inst: Variant = script.new()
	if inst == null or not (inst is Node):
		t.assert_true(false, "fight_cues.gd must instantiate as a Node (FightCues)")
		return
	if not inst.has_method("stop_all"):
		t.assert_true(false, "FightCues must provide stop_all()")
		return
	if not ("last_vibration_stopped" in inst):
		t.assert_true(false, "FightCues must expose a last_vibration_stopped: bool test seam")
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(inst)
	var f := _autoload("Fishing")
	if f == null:
		t.assert_true(false, "Fishing autoload missing")
		return
	# stop_all() is the pause path (spec: always stop on pause) and must set the seam.
	inst.call("stop_all")
	t.assert_true(bool(inst.get("last_vibration_stopped")),
			"last_vibration_stopped must be true after stop_all()")
	# landed/escaped fight-exit signals must stop vibration too.
	for sig_name in ["landed", "escaped"]:
		inst.set("last_vibration_stopped", false)
		if sig_name == "landed":
			f.landed.emit({})
		else:
			f.escaped.emit("snapped")
		t.assert_true(bool(inst.get("last_vibration_stopped")),
				"last_vibration_stopped must be true after the Fishing.%s signal" % sig_name)
	# The real pause path: pause_menu.open() (what the pause key/toggle and the
	# menu button drive) pauses the world Clock; FightCues must stop vibration on
	# it too, not only on a direct stop_all().
	inst.set("last_vibration_stopped", false)
	var menu_scene := load("res://game/ui/pause_menu.tscn") as PackedScene
	if menu_scene == null:
		t.assert_true(false, "pause_menu.tscn must load for the pause path")
		return
	var menu: Node = menu_scene.instantiate()
	root.add_child(menu)
	menu.call("open")
	var clk: Node = root.get_node_or_null("Clock")
	t.assert_true(clk != null and bool(clk.get("paused")),
			"pause_menu.open() must pause the world Clock (the pause entry point)")
	# No await allowed: give FightCues its processing tick(s) by hand.
	for meth in ["_process", "_physics_process"]:
		if inst.has_method(meth):
			inst.call(meth, 0.016)
	t.assert_true(bool(inst.get("last_vibration_stopped")),
			"last_vibration_stopped must be true after the pause menu opens (the real pause path must be wired)")
	menu.call("close")
	root.remove_child(menu)
	menu.free()
	inst.queue_free()
	_cleanup_fight(f)


# --- integration: rod bends toward the running fish ---------------------------


func _make_area(t) -> Node:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if g == null or f == null:
		t.assert_true(false, "Game/Fishing autoload missing")
		return null
	g.load_area("stream2")
	f.reset()
	f.set_seed(4)
	var scene := load("res://game/scenes/stream2.tscn") as PackedScene
	if scene == null:
		t.assert_true(false, "stream2.tscn must load")
		return null
	var area: Node = scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(area)
	return area


func _cam_right(area: Node) -> Vector3:
	var cam := area.get("_camera") as Camera3D
	var cr := Vector3.RIGHT
	if cam != null:
		cr = cam.global_transform.basis.x
	cr.y = 0.0
	return cr.normalized() if cr.length_squared() > 0.0001 else Vector3.RIGHT


# The DRAWN rod tip: last vertex pair of the ProceduralRod ribbon brackets the
# polyline's final point, so their average is the tip the player sees.
func _drawn_rod_tip(t, area: Node) -> Vector3:
	var mi := area.get_node_or_null("ProceduralRod") as MeshInstance3D
	if mi == null or not (mi.mesh is ImmediateMesh):
		t.assert_true(false, "ProceduralRod must draw with an ImmediateMesh")
		return Vector3.ZERO
	var im := mi.mesh as ImmediateMesh
	if im.get_surface_count() == 0:
		t.assert_true(false, "ProceduralRod mesh must have surfaces while FIGHTING")
		return Vector3.ZERO
	var arrays: Array = im.surface_get_arrays(im.get_surface_count() - 1)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if verts.size() < 2:
		t.assert_true(false, "ProceduralRod ribbon must hold the drawn polyline")
		return Vector3.ZERO
	return (verts[verts.size() - 1] + verts[verts.size() - 2]) * 0.5


# Lateral deviation of a point from the hand->fish axis: the rod aiming along
# the fish contributes ~0 here, so only a real pull-side bend shows up.
func _lateral_off_axis(p: Vector3, hand: Vector3, fish: Vector3) -> Vector3:
	var rel := p - hand
	var axis := (fish - hand).normalized()
	return rel - axis * rel.dot(axis)


func test_rod_bends_toward_running_fish(t) -> void:
	var area := _make_area(t)
	if area == null:
		return
	var f := _start_fight(t)
	if f == null:
		return
	if f.get_state() != "FIGHTING":
		t.assert_true(false, "must be FIGHTING after a forced strike (got %s)" % f.get_state())
		_cleanup_fight(f)
		area.queue_free()
		return
	# FIGHTING fish at lateral offset -2 m, load 0.6, NO steering input.
	f.fight.fish_x = -2.0
	f.fight.tension = 0.6
	for _i in 30:
		area.call("_update_fishing_visuals", 0.016)
	var hand: Vector3 = (area.get("_angler") as Node).call("hand_position")
	var tip_left: Vector3 = _drawn_rod_tip(t, area)
	var lat_left := _lateral_off_axis(tip_left, hand, f.get_fish_world_pos())
	# Centred fish, same load, same spring state: the only difference is the pull.
	f.fight.fish_x = 0.0
	for _i in 30:
		area.call("_update_fishing_visuals", 0.016)
	var tip_centred: Vector3 = _drawn_rod_tip(t, area)
	var lat_centred := _lateral_off_axis(tip_centred, hand, f.get_fish_world_pos())
	var cr := _cam_right(area)
	var d_left := lat_left.dot(cr)
	var d_centred := lat_centred.dot(cr)
	t.assert_true(d_left <= d_centred - 0.10,
			"rod must bend toward a fish running left: the drawn tip's lateral offset from the hand->fish axis at fish_x -2 must be >= 0.10 m more camera-left than the centred case (%.3f vs %.3f)" % [d_left, d_centred])
	_cleanup_fight(f)
	area.queue_free()


# --- HUD: tension arc control + fight gauge setting/label ----------------------


func test_hud_tension_arc_default_and_fight_gauge_setting(t) -> void:
	var g := _autoload("Game")
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	# Mouse-steer mode persists through Game.tuning (data/tuning.json, edited by
	# pause_menu); fight_gauge lives with it and DEFAULTS IN DATA to "arc"
	# (Topher 12-16) — the key must be present, not just fall back here.
	var tuning: Dictionary = g.tuning if g.tuning is Dictionary else {}
	t.assert_true(tuning.has("fight_gauge"),
			"Game tuning (data/tuning.json) must define the fight_gauge key")
	t.assert_eq(str(tuning.get("fight_gauge", "")), "arc",
			"Game tuning key fight_gauge must be 'arc' by default")
	var hud_node: Node = load("res://game/ui/fishing_hud.tscn").instantiate()
	if hud_node == null:
		t.assert_true(false, "fishing_hud.tscn must instantiate")
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(hud_node)
	var arc: Node = hud_node.find_child("TensionArc", true, false)
	t.assert_true(arc != null, "fishing_hud must contain a TensionArc control")
	# FightPanel and its bars must still EXIST (Full mode uses them); in Arc mode
	# they are hidden, the arc shows.
	var panel := hud_node.get_node_or_null("FightPanel") as CanvasItem
	t.assert_true(panel != null, "FightPanel must still exist (Full mode needs it)")
	t.assert_true(hud_node.get_node_or_null("FightPanel/VBox/TensionBar") != null,
			"FightPanel/VBox/TensionBar must still exist")
	t.assert_true(hud_node.get_node_or_null("FightPanel/VBox/StaminaBar") != null,
			"FightPanel/VBox/StaminaBar must still exist")
	var f := _start_fight(t)
	if f == null:
		hud_node.queue_free()
		return
	t.assert_eq(f.get_state(), "FIGHTING", "must be FIGHTING for the HUD visibility checks")
	if f.get_state() != "FIGHTING":
		_cleanup_fight(f)
		hud_node.queue_free()
		return
	g.assists["show_tension_meter"] = true
	hud_node.call("refresh")
	if arc != null and arc is CanvasItem:
		t.assert_true(bool((arc as CanvasItem).visible), "TensionArc must be visible by default while fighting")
	else:
		t.assert_true(false, "TensionArc must be a CanvasItem control")
	if panel != null:
		t.assert_true(not panel.visible,
				"the old FightPanel bars must be hidden while the arc gauge is on (Full mode must stay one setting away)")
	hud_node.queue_free()
	_cleanup_fight(f)


func test_tension_arc_follows_the_angler_on_screen(t) -> void:
	# Frame review (tenkara-reference/review/2026-12-16-fight-cues/01_fight_sweetspot.png):
	# the arc sat high over the far bank, far from the angler. It must follow the
	# angler: with a live area in FIGHTING the arc's on-screen centre is within
	# 180 px of the player's projected position (angler + 1.9 m up, just above the hat).
	var area := _make_area(t)
	if area == null:
		return
	var g := _autoload("Game")
	if g == null:
		t.assert_true(false, "Game autoload missing")
		area.queue_free()
		return
	var f := _start_fight(t)
	if f == null or f.get_state() != "FIGHTING":
		t.assert_true(false, "must be FIGHTING for the arc placement check (got %s)" % ("null" if f == null else f.get_state()))
		_cleanup_fight(f)
		area.queue_free()
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	var hud_node: Node = load("res://game/ui/fishing_hud.tscn").instantiate()
	if hud_node == null:
		t.assert_true(false, "fishing_hud.tscn must instantiate")
		_cleanup_fight(f)
		area.queue_free()
		return
	root.add_child(hud_node)
	g.assists["show_tension_meter"] = true
	hud_node.call("refresh")
	var arc: CanvasItem = hud_node.find_child("TensionArc", true, false) as CanvasItem
	# Use exactly the nodes _place_tension_arc() resolves: the viewport camera
	# and the first "Angler" under root (an earlier test's stream2 may still be
	# queued for free, so area._angler is not necessarily the tracked one).
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	if cam == null:
		cam = area.get("_camera") as Camera3D
	var angler: Node3D = root.find_child("Angler", true, false) as Node3D
	if angler == null:
		angler = area.get("_angler") as Node3D
	if arc == null or cam == null or angler == null:
		t.assert_true(false, "HUD TensionArc, area camera and angler must all exist for the placement check")
	else:
		t.assert_true(arc.visible, "TensionArc must be visible while FIGHTING (arc gauge is the default)")
		var player_screen: Vector2 = cam.unproject_position(angler.global_position + Vector3(0.0, 1.9, 0.0))
		var arc_center: Vector2 = arc.get_global_rect().get_center()
		var d: float = arc_center.distance_to(player_screen)
		t.assert_true(d <= 180.0,
				"the tension arc must sit next to the angler: centre %.1f px from the projected player position at %s (arc at %s)" % [d, str(player_screen), str(arc_center)])
		# The DRAWN centre (what _draw paints around), exposed by tension_arc.gd
		# and returned in viewport/unproject space, must track the player: two
		# positions >= 300 px apart on screen, drawn centre within 180 px each.
		if not (arc as Node).has_method("drawn_center_global"):
			t.assert_true(false, "tension_arc.gd must expose drawn_center_global() -> Vector2 (the drawn centre in unproject space)")
		else:
			# The headless unit viewport is 64x64 px: too small for a 300 px
			# screen separation, so run the drawn-centre half at 1600x900.
			var win := root as Window
			var old_size: Vector2i = win.size
			win.size = Vector2i(1600, 900)
			var vp_size: Vector2 = root.get_viewport().get_visible_rect().size
			var base_p: Vector3 = angler.global_position
			# Position 1 at the real viewport size: refresh, then check.
			hud_node.call("refresh")
			var s1: Vector2 = cam.unproject_position(base_p + Vector3(0.0, 1.9, 0.0))
			var drawn1: Vector2 = (arc as Node).call("drawn_center_global")
			t.assert_true(drawn1.distance_to(s1) <= 180.0,
					"the drawn arc centre must sit next to the angler: %.1f px from the projected head at %s (drawn at %s)" % [drawn1.distance_to(s1), str(s1), str(drawn1)])
			var second_ok := false
			var found := false
			for off in [1.0, 2.0, 3.0, 5.0, 8.0]:
				for sgn in [1.0, -1.0]:
					var p2: Vector3 = base_p + cam.global_transform.basis.x * off * sgn
					var s2: Vector2 = cam.unproject_position(p2 + Vector3(0.0, 1.9, 0.0))
					# Keep the head well inside the frame so the 24 px placement
					# margin clamp cannot push the arc more than 180 px away.
					if s2.distance_to(s1) < 300.0 or s2.x < 120.0 or s2.x > vp_size.x - 120.0 \
							or s2.y < 120.0 or s2.y > vp_size.y - 120.0:
						continue
					angler.global_position = p2
					hud_node.call("refresh")
					var drawn2: Vector2 = (arc as Node).call("drawn_center_global")
					t.assert_true(drawn2.distance_to(s2) <= 180.0,
							"the drawn arc centre must follow the angler to a second position %.1f px away on screen: %.1f px from the projected head at %s (drawn at %s)" % [s2.distance_to(s1), drawn2.distance_to(s2), str(s2), str(drawn2)])
					second_ok = true
					found = true
					break
				if found:
					break
			t.assert_true(second_ok, "the check needs a second player position >= 300 px apart on screen (no camera-right offset produced one)")
			win.size = old_size
	hud_node.queue_free()
	_cleanup_fight(f)
	area.queue_free()


func test_pause_menu_gauge_label(t) -> void:
	var script: Variant = load("res://game/ui/pause_menu.gd")
	if script == null or not (script is GDScript):
		t.assert_true(false, "pause_menu.gd must load")
		return
	# The brief pins gauge_label as a static func: assert it, no instance fallback.
	var found := false
	var is_static := false
	for m in script.get_script_method_list():
		if str(m["name"]) == "gauge_label":
			found = true
			is_static = bool(int(m["flags"]) & METHOD_FLAG_STATIC)
	if not found:
		t.assert_true(false, "pause_menu must define static gauge_label(mode) -> String")
		return
	if not is_static:
		t.assert_true(false, "pause_menu gauge_label must be a static func (the brief pins it)")
		return
	var expects := {"arc": "Fight Gauge: Arc", "full": "Fight Gauge: Full", "off": "Fight Gauge: Off"}
	for mode in expects.keys():
		var label: String = str(script.call("gauge_label", mode))
		t.assert_eq(label, expects[mode], "gauge_label('%s') label" % mode)
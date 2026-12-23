extends RefCounted
# Fish-shadow bite integration tests (docs/design/2026-12-22-two-view-camera-fish-shadows.md).
# Shadows are real fish: a visible shadow within shadow_take_radius_m of the fly takes the
# hook with its own species and rolled length; otherwise a hidden fish takes with probability
# hidden_bite_chance; otherwise the bite timer restarts so a drift never goes dead.
# Red until the bite integration lands; new APIs are reached dynamically (has_method + get)
# so failures come through assertion lines, not parse errors.


const _TUNE_KEYS := ["shadow_take_radius_m", "hidden_bite_chance", "shadow_scare_s"]


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


# --- tuning helpers ---------------------------------------------------------

func _tuning_snapshot(g: Node) -> Dictionary:
	var snap := {}
	for k in _TUNE_KEYS:
		snap[k] = {"had": g.tuning.has(k), "val": g.tuning.get(k, null)}
	return snap


func _restore_tuning(g: Node, snap: Dictionary) -> void:
	for k in _TUNE_KEYS:
		var rec: Dictionary = snap[k]
		if bool(rec["had"]):
			g.tuning[k] = rec["val"]
		else:
			g.tuning.erase(k)


func _set_shadow_tuning(g: Node, hidden_chance: float) -> void:
	g.tuning["shadow_take_radius_m"] = 0.6
	g.tuning["hidden_bite_chance"] = hidden_chance
	g.tuning["shadow_scare_s"] = 11.0


# --- setup helpers ----------------------------------------------------------

# Snapshot of the area in use, so a test can restore it afterwards.
func _area_snapshot(g: Node) -> Dictionary:
	return {"id": str(g.current_area_id), "data": (g.current_area_data as Dictionary).duplicate(true)}


func _restore_area(g: Node, snap: Dictionary) -> void:
	if g == null or snap.is_empty():
		return
	var area_id := str(snap.get("id", ""))
	if area_id == "":
		return
	var area: Dictionary = snap.get("data", {})
	if area.is_empty():
		g.load_area(area_id)
		return
	g.current_area_id = area_id
	g.current_area_data = area


# The world point of a lane, taken from the area data (never hard-coded).
func _lane_pos(area: Dictionary, lane_id: String) -> Vector3:
	for raw in area.get("lanes", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var lane := raw as Dictionary
		if str(lane.get("id", "")) != lane_id:
			continue
		var p: Array = lane.get("pos", [])
		if p.size() >= 3:
			return Vector3(float(p[0]), float(p[1]), float(p[2]))
	return Vector3.ZERO


# Fishing.shadows is the FishShadows model (null when inactive); its shadow
# dicts live in model.shadows().
func _shadow_model(fsh: Node) -> Variant:
	return fsh.get("shadows")


func _shadow_list(fsh: Node) -> Array:
	var m: Variant = _shadow_model(fsh)
	if m == null:
		return []
	var arr: Variant = m.call("shadows")
	return arr if arr is Array else []


func _lane_shadows(fsh: Node) -> Array:
	var out: Array = []
	for s in _shadow_list(fsh):
		if str((s as Dictionary).get("lane_id", "")) == "willow_deep":
			out.append(s as Dictionary)
	return out


# Load the real reed_marsh (its json carries fish_shadows: true), force a fresh
# shadow model per test (clear Fishing.shadows and Fishing._shadow_area_id, so
# ensure_shadows rebuilds instead of keeping a previous test's model), ensure
# shadows and cast into the slow willow_deep lane at its data-defined position.
func _setup_shadow_area(t, fsh: Node, g: Node, seed_val: int = 20261222) -> bool:
	if fsh == null or g == null:
		t.assert_true(false, "Fishing/Game autoload missing")
		return false
	if not fsh.has_method("ensure_shadows"):
		t.assert_true(false, "Fishing.ensure_shadows(area) must exist")
		return false
	g.load_area("reed_marsh")
	var area: Dictionary = g.current_area_data
	fsh.reset()
	fsh.set_seed(seed_val)
	fsh.shadows = null
	fsh._shadow_area_id = ""
	fsh.call("ensure_shadows", area)
	if _shadow_model(fsh) == null:
		t.assert_true(false, "Fishing.shadows must be set when fish_shadows is true")
		return false
	if _lane_shadows(fsh).is_empty():
		t.assert_true(false, "fish_shadows area must carry shadows in its lanes")
		return false
	fsh.cast_to(_lane_pos(area, "willow_deep")) # willow_deep lane point, from data
	for i in range(80):
		fsh.advance_time(0.05)
		if fsh.get_state() == "DRIFTING":
			return true
	t.assert_true(false, "cast should reach DRIFTING, state is %s" % fsh.get_state())
	return false


# Step until the drift leaves DRIFTING (a rise) or the step budget runs out.
# pin (optional) is held at the fly's position while the bite timer is about to
# expire, so the shadow-bite check sees it within shadow_take_radius_m.
func _advance_to_decision(fsh: Node, pin: Dictionary = {}, max_steps: int = 1200) -> String:
	for i in range(max_steps):
		var timer := float(fsh._drift_bite_timer)
		if not pin.is_empty() and timer > 0.0 and timer <= 0.25:
			pin["pos"] = fsh.drift.fly_pos
		fsh.advance_time(0.05)
		if fsh.get_state() != "DRIFTING":
			return fsh.get_state()
	return fsh.get_state()


# From RISING: strike in the window, fight with opposite rod until landed, net it.
func _strike_and_land(fsh: Node, t) -> bool:
	if fsh.get_state() != "RISING":
		t.assert_true(false, "expected RISING before strike, got %s" % fsh.get_state())
		return false
	if not fsh.strike():
		t.assert_true(false, "strike inside the window should hook")
		return false
	for i in range(800):
		var st: String = fsh.get_state()
		if st == "CAUGHT":
			return true
		if st == "FIGHTING":
			fsh.advance_time(0.05, -float(fsh.get_fish_run_dir()))
		elif st == "IDLE":
			t.assert_true(false, "fight ended without landing (escaped or snapped)")
			return false
		else:
			fsh.advance_time(0.05)
	t.assert_true(false, "fight/net did not finish within the step budget")
	return false


func _cleanup(fsh: Node, g: Node, snap: Dictionary, area_snap: Dictionary) -> void:
	if snap != {} and g != null:
		_restore_tuning(g, snap)
	if fsh != null:
		fsh.natural_bites_enabled = true
		fsh.reset()
	if g != null:
		_restore_area(g, area_snap)


# --- tests ------------------------------------------------------------------

# A visible shadow within shadow_take_radius_m of the fly takes: its species and
# its rolled length land, and the catch is marked rolled.
func test_shadow_within_radius_lands_its_fish(t) -> void:
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	t.assert_true(g != null and fsh != null, "Fishing/Game autoload missing")
	if g == null or fsh == null:
		return
	var snap := _tuning_snapshot(g)
	var area_snap := _area_snapshot(g)
	_set_shadow_tuning(g, 0.333)
	if not _setup_shadow_area(t, fsh, g):
		_cleanup(fsh, g, snap, area_snap)
		return
	var lane_sh := _lane_shadows(fsh)
	var pinned: Dictionary = lane_sh[0]
	var pinned_id := int(pinned["id"])
	var park := _lane_pos(g.current_area_data, "marsh_edge")
	for s in lane_sh:
		if int(s["id"]) != pinned_id:
			s["pos"] = park # keep rivals out of radius
	pinned["species_id"] = "fish_crucian_t1"
	pinned["length_cm"] = 24.0
	var st := _advance_to_decision(fsh, pinned)
	t.assert_eq(st, "RISING", "a shadow within radius must rise as its own fish")
	if st != "RISING":
		_cleanup(fsh, g, snap, area_snap)
		return
	t.assert_eq(str(fsh.current_fish_id), "fish_crucian_t1", "the rising fish must be the shadow's species")
	if not _strike_and_land(fsh, t):
		_cleanup(fsh, g, snap, area_snap)
		return
	var cc: Dictionary = fsh.current_catch
	t.assert_eq(str(cc.get("species_id", "")), "fish_crucian_t1", "landed species must match the shadow")
	t.assert_near(float(cc.get("length_cm", 0.0)), 24.0, 0.11, "landed length must match the shadow's rolled length")
	t.assert_true(bool(cc.get("rolled", false)), "shadow-landed catch must set rolled = true")
	_cleanup(fsh, g, snap, area_snap)


# A hidden bite (no shadow in radius) fires with probability 1.0 and never with
# probability 0.0; the hidden fish comes from the normal picker.
func test_hidden_bite_chance_controls_rise(t) -> void:
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	t.assert_true(g != null and fsh != null, "Fishing/Game autoload missing")
	if g == null or fsh == null:
		return
	var snap := _tuning_snapshot(g)
	var area_snap := _area_snapshot(g)
	_set_shadow_tuning(g, 1.0)
	if not _setup_shadow_area(t, fsh, g):
		_cleanup(fsh, g, snap, area_snap)
		return
	# No visible shadow can take: hide them all far past any test duration.
	var m: Variant = _shadow_model(fsh)
	if m != null:
		for s in _shadow_list(fsh):
			m.call("scare", int((s as Dictionary)["id"]), 200.0)
	var st := _advance_to_decision(fsh)
	t.assert_eq(st, "RISING", "hidden_bite_chance 1.0 must produce a hidden rise")
	t.assert_true(str(fsh.current_fish_id) != "", "hidden rise must carry a species from the picker")
	# Chance 0.0 with no shadow near: no hidden rise ever (test_drift_never_goes_dead
	# covers the full never-dead guarantee); assert no rise within a long window.
	_set_shadow_tuning(g, 0.0)
	fsh.reset()
	fsh.set_seed(777)
	fsh.cast_to(_lane_pos(g.current_area_data, "willow_deep"))
	for i in range(80):
		fsh.advance_time(0.05)
		if fsh.get_state() == "DRIFTING":
			break
	st = _advance_to_decision(fsh, {}, 400) # 20 s: several timer periods
	t.assert_eq(st, "DRIFTING", "hidden_bite_chance 0.0 must never produce a hidden rise")
	_cleanup(fsh, g, snap, area_snap)


# REQUIRED: a failed hidden roll restarts the bite timer, so a drift never goes
# dead. Then chance 1.0 must produce a rise.
func test_drift_never_goes_dead(t) -> void:
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	t.assert_true(g != null and fsh != null, "Fishing/Game autoload missing")
	if g == null or fsh == null:
		return
	var snap := _tuning_snapshot(g)
	var area_snap := _area_snapshot(g)
	_set_shadow_tuning(g, 0.0)
	if not _setup_shadow_area(t, fsh, g):
		_cleanup(fsh, g, snap, area_snap)
		return
	var m: Variant = _shadow_model(fsh)
	if m != null:
		for s in _shadow_list(fsh):
			m.call("scare", int((s as Dictionary)["id"]), 300.0)
	t.assert_true(float(fsh._drift_bite_timer) > 0.0, "bite timer must be scheduled while drifting")
	var resets := 0
	var last_timer := float(fsh._drift_bite_timer)
	var went_dead := false
	for i in range(900): # ~45 s: several timer periods (base wait ~4.8 s)
		fsh.advance_time(0.05)
		var st: String = fsh.get_state()
		if st != "DRIFTING":
			t.assert_true(false, "drift went dead with hidden_bite_chance 0.0: state %s at step %d" % [st, i])
			went_dead = true
			break
		var timer := float(fsh._drift_bite_timer)
		t.assert_true(timer > 0.0, "bite timer must be positive after every expiry (step %d)" % i)
		if timer > last_timer + 0.05:
			resets += 1
		last_timer = timer
	if went_dead:
		_cleanup(fsh, g, snap, area_snap)
		return
	t.assert_true(resets >= 2, "expected several bite-timer restarts in 45 s, saw %d" % resets)
	# With chance 1.0 a hidden rise must follow.
	_set_shadow_tuning(g, 1.0)
	var rose := false
	for i in range(400):
		fsh.advance_time(0.05)
		if fsh.get_state() == "RISING":
			rose = true
			break
	t.assert_true(rose, "with hidden_bite_chance 1.0 a hidden rise must follow a restart")
	_cleanup(fsh, g, snap, area_snap)


# Keep removes the shadow fish from the lane; release scares it (hides it).
func test_keep_and_release_change_shadow(t) -> void:
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	t.assert_true(g != null and fsh != null, "Fishing/Game autoload missing")
	if g == null or fsh == null:
		return
	var snap := _tuning_snapshot(g)
	var area_snap := _area_snapshot(g)
	_set_shadow_tuning(g, 0.333)
	# --- keep: land the pinned shadow fish, keep it -> the shadow is gone.
	if not _setup_shadow_area(t, fsh, g):
		_cleanup(fsh, g, snap, area_snap)
		return
	var lane_sh := _lane_shadows(fsh)
	var pinned: Dictionary = lane_sh[0]
	var pinned_id := int(pinned["id"])
	var park := _lane_pos(g.current_area_data, "marsh_edge")
	for s in lane_sh:
		if int(s["id"]) != pinned_id:
			s["pos"] = park
	pinned["species_id"] = "fish_crucian_t1"
	pinned["length_cm"] = 24.0
	var st := _advance_to_decision(fsh, pinned)
	t.assert_eq(st, "RISING", "shadow bite must rise before the keep test")
	if st != "RISING" or not _strike_and_land(fsh, t):
		_cleanup(fsh, g, snap, area_snap)
		return
	fsh.resolve_catch(true)
	var kept_gone := true
	for s in _shadow_list(fsh):
		if int((s as Dictionary)["id"]) == pinned_id:
			kept_gone = false
	t.assert_true(kept_gone, "keeping a shadow fish must remove it (refill comes later)")
	# --- release: fresh model, land again, release -> the shadow is scared (hidden).
	if not _setup_shadow_area(t, fsh, g):
		_cleanup(fsh, g, snap, area_snap)
		return
	lane_sh = _lane_shadows(fsh)
	pinned = lane_sh[0]
	pinned_id = int(pinned["id"])
	for s in lane_sh:
		if int(s["id"]) != pinned_id:
			s["pos"] = park
	pinned["species_id"] = "fish_crucian_t1"
	pinned["length_cm"] = 24.0
	st = _advance_to_decision(fsh, pinned)
	t.assert_eq(st, "RISING", "shadow bite must rise before the release test")
	if st != "RISING" or not _strike_and_land(fsh, t):
		_cleanup(fsh, g, snap, area_snap)
		return
	fsh.resolve_catch(false)
	var scared := false
	for s in _shadow_list(fsh):
		if int((s as Dictionary)["id"]) == pinned_id and not bool((s as Dictionary)["visible"]):
			scared = true
	t.assert_true(scared, "releasing a shadow fish must scare it (hidden)")
	_cleanup(fsh, g, snap, area_snap)


# ensure_shadows builds once per area id: a second call with the same area does
# not rebuild (a moved shadow stays moved).
func test_ensure_shadows_once_per_area(t) -> void:
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	t.assert_true(g != null and fsh != null, "Fishing/Game autoload missing")
	if g == null or fsh == null:
		return
	var snap := _tuning_snapshot(g)
	var area_snap := _area_snapshot(g)
	_set_shadow_tuning(g, 0.333)
	if not fsh.has_method("ensure_shadows"):
		t.assert_true(false, "Fishing.ensure_shadows(area) must exist")
		_cleanup(fsh, g, snap, area_snap)
		return
	g.load_area("reed_marsh")
	var area: Dictionary = g.current_area_data
	fsh.reset()
	fsh.set_seed(31337)
	fsh.shadows = null
	fsh._shadow_area_id = ""
	fsh.call("ensure_shadows", area)
	if _shadow_model(fsh) == null:
		t.assert_true(false, "shadows must exist for a fish_shadows area")
		_cleanup(fsh, g, snap, area_snap)
		return
	var list := _shadow_list(fsh)
	var size_before := list.size()
	var first: Dictionary = list[0]
	var moved := Vector3(4.0, 0.0, -3.0)
	first["pos"] = moved
	fsh.call("ensure_shadows", area) # same area id: must not rebuild
	var list2 := _shadow_list(fsh)
	t.assert_eq(list2.size(), size_before, "ensure_shadows must not rebuild for the same area id")
	if not list2.is_empty():
		t.assert_true(Vector3(list2[0]["pos"]) == moved, "ensure_shadows must not reset existing shadows")
	_cleanup(fsh, g, snap, area_snap)


# Control: areas without fish_shadows behave exactly as before — shadows stay
# null and every fish keeps the fixed 0.55 size ratio.
func test_area_without_flag_keeps_default_size(t) -> void:
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	t.assert_true(g != null and fsh != null, "Fishing/Game autoload missing")
	if g == null or fsh == null:
		return
	var snap := _tuning_snapshot(g)
	var area_snap := _area_snapshot(g)
	g.load_area("stream2")
	fsh.reset()
	fsh.set_seed(99)
	if fsh.has_method("ensure_shadows"):
		fsh.call("ensure_shadows", g.current_area_data)
	t.assert_true(fsh.get("shadows") == null, "areas without fish_shadows must keep shadows null")
	fsh.natural_bites_enabled = false
	fsh.cast_to(Vector3(-2.2, -0.04, -2.3)) # boulder_pocket lane
	for i in range(80):
		fsh.advance_time(0.05)
		if fsh.get_state() == "DRIFTING":
			break
	t.assert_eq(fsh.get_state(), "DRIFTING", "stream2 cast should reach DRIFTING")
	fsh.trigger_rise("fish_iwana_t1", false)
	fsh.advance_time(0.3)
	if not _strike_and_land(fsh, t):
		_cleanup(fsh, g, snap, area_snap)
		return
	var cc: Dictionary = fsh.current_catch
	t.assert_true(not bool(cc.get("rolled", false)), "unshadowed waters must not mark catches rolled")
	t.assert_near(float(cc.get("length_cm", 0.0)), 22.8, 0.05, "unshadowed waters keep the fixed 0.55 size ratio")
	_cleanup(fsh, g, snap, area_snap)
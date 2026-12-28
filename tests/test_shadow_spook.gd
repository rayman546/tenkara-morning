extends RefCounted
# Shadow spook (R7): the angler's own shadow falling on a casting lane spooks
# it like the run/wade sources — reason on the HUD, ~11 s recovery, once per
# fresh spook (never a per-frame compounding of the bite timer). The sun gate
# lives in data/spook.json's shadow source (day window + blocked weather).

const Spooking := preload("res://game/scripts/features/spooking.gd")
const FeatureStore := preload("res://game/scripts/features/feature_store.gd")

const LANE := "cliff_seam"
const LANE_C := Vector2(-9.5, -4.0)   # a point on the cliff_seam line
const SIDE_M := 1.0                   # 1 m from the lane: inside the 2 m falloff

var _saved_hour: float = -1.0


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _begin(t, f: Node) -> bool:
	t.assert_true(f != null, "Fishing autoload missing")
	if f == null:
		return false
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return false
	g.load_area("stream2")
	f.natural_bites_enabled = false
	f.reset()
	# Isolate the spook section: the feature store is static and shared, so a
	# spook from an earlier test must not leak into this one.
	(FeatureStore.section("spook") as Dictionary).erase("spook")
	var c := _autoload("Clock")
	if c != null:
		_saved_hour = float(c.hour)
	c.hour = 10.0                      # daylight for the shadow tests
	var w := _autoload("Weather")
	if w != null:
		w.set_override("clear")        # sunny for the shadow tests
	return true


func _end(f: Node) -> void:
	f.natural_bites_enabled = true
	f.reset()
	var c := _autoload("Clock")
	if c != null and _saved_hour >= 0.0:
		c.hour = _saved_hour
	var w := _autoload("Weather")
	if w != null:
		w.set_override("")


## Stand 1 m from the lane on the shadow side (sun behind): the lane sits in
## the angler's shadow direction, inside the shadow falloff.
func _shadow_side_pos(f: Node) -> Vector3:
	var dir: Vector2 = f._shadow_dir_xz()
	var xz: Vector2 = LANE_C - dir * SIDE_M
	return Vector3(xz.x, 0.0, xz.y)


## Stand 1 m from the lane on the sun side: the lane is behind the angler,
## the shadow falls the other way.
func _sun_side_pos(f: Node) -> Vector3:
	var dir: Vector2 = f._shadow_dir_xz()
	var xz: Vector2 = LANE_C + dir * SIDE_M
	return Vector3(xz.x, 0.0, xz.y)


## The shadow direction the sun_path implies at `hour` (SceneLook.sun_rotation_at
## -> basis -> away-from-sun xz): the reference the implementation must match.
func _expected_shadow_xz(hour: float) -> Vector2:
	var g := _autoload("Game")
	var area: Dictionary = {}
	if g != null:
		area = g.current_area_data
	var look: Dictionary = area.get("look", {})
	var raw: Variant = look.get("sun_rotation_deg", [-48.0, 32.0, 0.0])
	var ra: Array = raw if raw is Array and (raw as Array).size() == 3 else [-48.0, 32.0, 0.0]
	var sr := SceneLook.sun_rotation_at(hour, Vector3(float(ra[0]), float(ra[1]), float(ra[2])))
	var basis := Basis.from_euler(Vector3(deg_to_rad(sr.x), deg_to_rad(sr.y), sr.z))
	var sun := basis * Vector3(0.0, 0.0, 1.0)
	var xz := Vector2(-sun.x, -sun.z)
	return xz.normalized() if xz.length_squared() > 0.0001 else Vector2.ZERO


# --- the shadow direction tracks the moving sun, not the static anchor ---

func test_shadow_dir_tracks_the_sun_path_hours(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	var c := _autoload("Clock")
	for h in [8.0, 12.0, 17.0]:
		if c != null:
			c.hour = h
		var exp := _expected_shadow_xz(h)
		var got: Vector2 = f._shadow_dir_xz()
		t.assert_near(got.x, exp.x, 0.02, "shadow dir at hour %s must track the sun path (got %s want %s)" % [h, got, exp])
		t.assert_near(got.y, exp.y, 0.02, "shadow dir at hour %s must track the sun path (got %s want %s)" % [h, got, exp])
	_end(f)


# --- lateral lane inside the falloff but off the ray must NOT spook ---

func test_off_axis_lane_within_range_does_not_spook(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	var c := _autoload("Clock")
	if c != null:
		c.hour = 12.0   # shadow points -Z: cliff_seam on the ray, upper_head lateral
	f.spook_shadow(Vector3(-11.5, 0.0, -2.5))
	t.assert_true(Spooking.multiplier(f.spook_state(), "cliff_seam", f._clock_s) < 1.0,
		"the lane the ray crosses must spook")
	t.assert_near(Spooking.multiplier(f.spook_state(), "upper_head", f._clock_s), 1.0, 0.001,
		"a lateral lane inside the falloff but off the ray must not spook")
	_end(f)


# --- a lane right under the angler lies on the ray (t=0) and spooks ---

func test_lane_under_the_angler_spooks(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	f.spook_shadow(Vector3(-9.5, 0.0, -4.0))
	t.assert_true(Spooking.multiplier(f.spook_state(), LANE, f._clock_s) < 1.0,
		"a lane under the angler lies on the shadow ray (t=0)")
	_end(f)


# --- sun behind: the shadow on the lane spooks it, reason names the shadow ---

func test_shadow_on_lane_spooks_it(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	f.spook_shadow(_shadow_side_pos(f))
	t.assert_true(Spooking.multiplier(f.spook_state(), LANE, f._clock_s) < 1.0,
		"a shadow on the lane must lower the bite chance")
	var why := Spooking.reason(f.spook_state(), LANE, f._clock_s)
	t.assert_true(why.contains("shadow"), "the shadow source names itself: %s" % why)
	_end(f)


# --- lane on the sun side: no shadow falls on it, no spook ---

func test_lane_on_sun_side_does_not_spook(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	f.spook_shadow(_sun_side_pos(f))
	t.assert_near(Spooking.multiplier(f.spook_state(), LANE, f._clock_s), 1.0, 0.001,
		"a lane behind the angler (sun side) must not spook")
	t.assert_eq(Spooking.reason(f.spook_state(), LANE, f._clock_s), "",
		"sun-side lane leaves no spook reason")
	_end(f)


# --- night: no sun, no shadow ---

func test_no_shadow_at_night(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	var c := _autoload("Clock")
	if c != null:
		c.hour = 2.0
	f.spook_shadow(_shadow_side_pos(f))
	t.assert_near(Spooking.multiplier(f.spook_state(), LANE, f._clock_s), 1.0, 0.001,
		"night must not cast a shadow spook")
	_end(f)


# --- overcast and rain block the sun: no shadow ---

func test_no_shadow_in_overcast(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	var w := _autoload("Weather")
	if w != null:
		w.set_override("overcast")
	f.spook_shadow(_shadow_side_pos(f))
	t.assert_near(Spooking.multiplier(f.spook_state(), LANE, f._clock_s), 1.0, 0.001,
		"overcast must not cast a shadow spook")
	_end(f)


func test_no_shadow_in_rain(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	var w := _autoload("Weather")
	if w != null:
		w.set_override("rain")
	f.spook_shadow(_shadow_side_pos(f))
	t.assert_near(Spooking.multiplier(f.spook_state(), LANE, f._clock_s), 1.0, 0.001,
		"rain must not cast a shadow spook")
	_end(f)


# --- once per fresh spook: the second standing frame must not compound ---

func test_shadow_does_not_compound_the_bite_timer(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	f.cast_to(Vector3(-9.5, -0.04, -4.0))
	for _i in range(60):
		f.advance_time(0.05)
		if f.get_state() == "DRIFTING":
			break
	t.assert_eq(f.get_state(), "DRIFTING", "cast into the lane must reach DRIFTING")
	f.spook_shadow(_shadow_side_pos(f))
	var once_s := float(f._drift_bite_timer)
	t.assert_true(once_s > 0.0, "the fresh shadow spook must stretch the wait")
	for _i in range(10):
		f.spook_shadow(_shadow_side_pos(f))
	t.assert_near(float(f._drift_bite_timer), once_s, 0.0001,
		"repeated standing shadow frames must not compound the stretch")
	_end(f)


# --- the shadow spook recovers in ~11 s like the other sources ---

func test_shadow_spook_recovers(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	f.spook_shadow(_shadow_side_pos(f))
	t.assert_true(f.last_escape_message != "", "the shadow spook must put its reason up")
	for _i in range(240):  # 12 s at 0.05 s steps, past the ~11 s window
		f.advance_time(0.05)
	t.assert_near(Spooking.multiplier(f.spook_state(), LANE, f._clock_s), 1.0, 0.001,
		"the shadow spook must recover within ~11 s")
	t.assert_eq(f.last_escape_message, "", "the recovered lane's notice must not linger")
	_end(f)


# --- the real standing angler path spooks and the HUD shows the reason ---

func test_standing_angler_shadow_spooks_and_hud_shows(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	var scene := load("res://game/scenes/stream2.tscn") as PackedScene
	t.assert_true(scene != null, "stream2.tscn must load")
	if scene == null:
		_end(f)
		return
	var area := scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(area)
	var angler := area.get_node_or_null("Angler") as Node3D
	var hud := area.get("_hud") as CanvasLayer
	t.assert_true(angler != null and hud != null, "stream2 must spawn the Angler and its HUD")
	if angler == null or hud == null:
		area.queue_free()
		_end(f)
		return
	angler.position = _shadow_side_pos(f)
	angler._physics_process(0.05)   # standing: the shadow branch, no motion input
	t.assert_true(Spooking.multiplier(f.spook_state(), LANE, f._clock_s) < 1.0,
		"the standing angler's shadow on the lane must spook it")
	hud.refresh()
	var notice := hud.get_node_or_null("NoticePanel") as CanvasItem
	t.assert_true(notice != null and notice.visible, "the HUD notice must show the shadow reason")
	var lbl := hud.get_node_or_null("NoticePanel/Label") as Label
	t.assert_true(lbl != null and lbl.text.contains("wary"),
		"the HUD notice must show the live reason: %s" % (lbl.text if lbl != null else ""))
	area.queue_free()
	_end(f)
extends RefCounted
# Wire-spooking (R7): running/wading near a lane spooks it — bite chance drops
# for ~11 s and the reason shows on the HUD. Exercises the real call paths:
# Angler._physics_process -> Fishing.spook_from_motion() (input-pressed angler
# motion), the real cast_to() flow for the pending bite-timer stretch, the real
# fishing_hud.tscn NoticePanel for the reason, and a real Game.serialize_state()
# / apply_state() roundtrip for the saved wariness (sanitized on a fresh clock).

const Spooking := preload("res://game/scripts/features/spooking.gd")
const FeatureStore := preload("res://game/scripts/features/feature_store.gd")

const LANE := "cliff_seam"
const NEAR := Vector3(-9.5, 0.0, -3.4)   # 0.6 m from the cliff_seam line
const FAR := Vector3(-9.5, 0.0, 1.0)     # 5 m away: outside every falloff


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
	return true


func _end(f: Node) -> void:
	f.natural_bites_enabled = true
	f.reset()


## Cast into the cliff_seam lane through the real cast flow and reach DRIFTING.
func _cast_into_lane(t, f: Node) -> bool:
	f.cast_to(Vector3(-9.5, -0.04, -4.0))
	for _i in range(60):
		f.advance_time(0.05)
		if f.get_state() == "DRIFTING":
			break
	t.assert_eq(f.get_state(), "DRIFTING", "cast into the lane must reach DRIFTING")
	t.assert_eq(f.active_lane_id, LANE, "cast must land in the cliff_seam lane")
	return f.active_lane_id == LANE


func _make_hud(t) -> Node:
	var scene := load("res://game/ui/fishing_hud.tscn") as PackedScene
	t.assert_true(scene != null, "fishing_hud.tscn must load")
	if scene == null:
		return null
	var hud := scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	return hud


## A real stream2 area (mounts the HUD, the AskPanel subtitle layer and the
## Angler); the caller queue_frees() it.
func _make_area(t) -> Node:
	var root := (Engine.get_main_loop() as SceneTree).root
	# Synchronous tests never pump a frame, so queue_free()ed panels from
	# earlier tests still sit in the tree; free every stale AskPanel (at any
	# depth) so the spook subtitle search finds THIS area's panel (real play
	# only ever has one area mounted).
	_free_stale_ask_panels(root)
	var scene := load("res://game/scenes/stream2.tscn") as PackedScene
	t.assert_true(scene != null, "stream2.tscn must load")
	if scene == null:
		return null
	var area := scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(area)
	return area


## Recursively free stale AskPanel nodes left in the tree by earlier tests
## (queue_free needs a frame the synchronous tests never run).
func _free_stale_ask_panels(node: Node) -> void:
	for child in node.get_children():
		if child.name == "AskPanel":
			child.free()
		elif child.get_child_count() > 0:
			_free_stale_ask_panels(child)


# --- run spooks the lane: multiplier drops, state is saved ---

func test_run_near_lane_spooks_it(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	t.assert_near(Spooking.multiplier(f.spook_state(), LANE, f._clock_s), 1.0, 0.001,
		"calm lane has no bite penalty")
	t.assert_eq(Spooking.reason(f.spook_state(), LANE, f._clock_s), "",
		"calm lane has no spook reason")
	f.spook_from_motion(NEAR, true, false)
	t.assert_true(Spooking.multiplier(f.spook_state(), LANE, f._clock_s) < 1.0,
		"running near the lane must lower the bite chance")
	_end(f)


# --- wade spooks too, with its own (weaker, closer) source ---

func test_wade_near_lane_spooks_it(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	f.spook_from_motion(NEAR, false, true)
	var why := Spooking.reason(f.spook_state(), LANE, f._clock_s)
	t.assert_true(why != "", "wading near the lane must show why")
	t.assert_true(why.contains("Wading"), "the wade source names wading: %s" % why)
	_end(f)


# --- distance falloff: far away, no spook at all ---

func test_far_from_lane_does_not_spook(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	f.spook_from_motion(FAR, true, false)
	t.assert_near(Spooking.multiplier(f.spook_state(), LANE, f._clock_s), 1.0, 0.001,
		"running far from the lane must not spook it")
	t.assert_eq(Spooking.reason(f.spook_state(), LANE, f._clock_s), "",
		"far away leaves no spook reason")
	_end(f)


# --- the HUD notice panel really shows the reason while IDLE ---

func test_hud_notice_shows_spook_reason(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	var hud := _make_hud(t)
	if hud == null:
		return
	# The normal pre-cast case: walking in IDLE next to the lane.
	f.spook_from_motion(NEAR, true, false)
	t.assert_eq(f.get_state(), "IDLE", "pre-cast walking stays IDLE (the HUD case)")
	hud.refresh()
	var notice := hud.get_node_or_null("NoticePanel") as CanvasItem
	t.assert_true(notice != null and notice.visible,
		"the HUD notice panel must be visible with a spook reason")
	var lbl := hud.get_node_or_null("NoticePanel/Label") as Label
	t.assert_true(lbl != null and lbl.text.contains("wary"),
		"the HUD notice must show the live reason: %s" % (lbl.text if lbl != null else ""))
	hud.queue_free()
	_end(f)


# --- the notice clears when the wariness recovers (no stale text) ---

func test_hud_notice_clears_on_recovery(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	f.spook_from_motion(NEAR, true, false)
	t.assert_true(f.last_escape_message != "", "the spook must put its reason up")
	for _i in range(240):  # 12 s at 0.05 s steps, past the ~11 s window
		f.advance_time(0.05)
	t.assert_eq(f.last_escape_message, "",
		"the recovered lane's notice must not linger as stale text")
	t.assert_near(Spooking.multiplier(f.spook_state(), LANE, f._clock_s), 1.0, 0.001,
		"the spook must recover within ~11 s")
	_end(f)


# --- the pending bite timer stretches: real cast_to flow, no private reschedule ---

func test_spook_stretches_pending_bite_timer(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	if not _cast_into_lane(t, f):
		return
	var clean_s := float(f._drift_bite_timer)
	t.assert_true(clean_s > 0.0, "the cast must schedule a bite wait")
	# Spook the fished lane mid-drift: the wait already running must stretch.
	f.spook_from_motion(NEAR, true, false)
	var spooked_s := float(f._drift_bite_timer)
	t.assert_true(spooked_s > clean_s,
		"spooking mid-drift must stretch the pending wait (%.3f -> %.3f)" % [clean_s, spooked_s])
	_end(f)


# --- save roundtrip: a spook survives a load and still recovers (~11 s) ---

func test_save_roundtrip_spook_recovers_after_load(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if not _begin(t, f) or g == null:
		return
	f.spook_from_motion(NEAR, true, false)
	f.advance_time(50.0)  # session clock runs ahead of the saved timestamp
	var blob: Dictionary = g.serialize_state()
	f._clock_s = 0.0          # a fresh session starts its clock at zero...
	f._spook_clock_seen_s = 0.0  # ... and has never seen the old clock: no
	# backwards jump to catch, only the future-timestamp scan can save this.
	g.apply_state(blob)
	t.assert_true(Spooking.multiplier(f.spook_state(), LANE, f._clock_s) < 1.0,
		"the saved spook must still bite after a load (sanitized to the new clock)")
	for _i in range(240):  # 12 s: past ~11 s, far short of a 50 s catch-up
		f.advance_time(0.05)
	t.assert_near(Spooking.multiplier(f.spook_state(), LANE, f._clock_s), 1.0, 0.001,
		"a loaded spook must recover in ~11 s, not stay frozen until the clock catches up")
	_end(f)


# --- the real Angler motion path spooks and the real HUD shows it ---

func test_angler_motion_spooks_and_hud_shows(t) -> void:
	var f := _autoload("Fishing")
	var g := _autoload("Game")
	if not _begin(t, f) or g == null:
		return
	var scene := load("res://game/scenes/stream2.tscn") as PackedScene
	t.assert_true(scene != null, "stream2.tscn must load")
	if scene == null:
		_end(f)
		return
	var area := scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(area)
	var angler := area.get_node_or_null("Angler") as Node3D
	t.assert_true(angler != null, "stream2 must spawn the Angler")
	var hud := area.get("_hud") as CanvasLayer
	if angler == null or hud == null:
		area.queue_free()
		_end(f)
		return
	angler.position = NEAR
	Input.action_press("move_up")
	angler._physics_process(0.05)  # the real per-frame motion branch
	Input.action_release("move_up")
	t.assert_true(Spooking.multiplier(f.spook_state(), LANE, f._clock_s) < 1.0,
		"angler motion near the lane must spook it through _physics_process")
	hud.refresh()
	var notice := hud.get_node_or_null("NoticePanel") as CanvasItem
	t.assert_true(notice != null and notice.visible,
		"the HUD must show the spook reason after angler motion")
	var lbl := hud.get_node_or_null("NoticePanel/Label") as Label
	t.assert_true(lbl != null and lbl.text.contains("wary"),
		"the HUD notice must show the live reason: %s" % (lbl.text if lbl != null else ""))
	area.queue_free()
	_end(f)

# --- a spook during CASTING stretches the pending wait and shows its reason ---

func test_spook_during_casting_stretches_wait_and_shows_reason(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	f.cast_to(Vector3(-9.5, -0.04, -4.0))
	t.assert_eq(f.get_state(), "CASTING", "a fresh cast starts in CASTING")
	var clean_s := float(f._drift_bite_timer)
	t.assert_true(clean_s > 0.0, "the cast must schedule a bite wait")
	f.spook_from_motion(NEAR, true, false)
	var spooked_s := float(f._drift_bite_timer)
	t.assert_true(spooked_s > clean_s,
		"a spook during CASTING must stretch the pending wait (%.3f -> %.3f)" % [clean_s, spooked_s])
	t.assert_true(f.last_escape_message != "", "the spook reason must ride while CASTING")
	for _i in range(20):
		f.advance_time(0.05)
		if f.get_state() == "DRIFTING":
			break
	t.assert_eq(f.get_state(), "DRIFTING", "the cast must reach DRIFTING")
	t.assert_true(Spooking.multiplier(f.spook_state(), LANE, f._clock_s) < 1.0,
		"the spook must still bite once the drift starts")
	_end(f)


# --- continued motion on an already-spooked lane must not compound the stretch ---

func test_repeated_spook_motion_does_not_compound(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	if not _cast_into_lane(t, f):
		return
	f.spook_from_motion(NEAR, true, false)
	var once_s := float(f._drift_bite_timer)
	t.assert_true(once_s > 0.0, "the fresh spook must stretch the wait")
	for _i in range(10):  # ten more physics frames of running right beside the lane
		f.spook_from_motion(NEAR, true, false)
	t.assert_near(float(f._drift_bite_timer), once_s, 0.0001,
		"repeated motion on a spooked lane must not compound the stretch")
	_end(f)


# --- steps of drift until the bite actually fires (RISING leaves DRIFTING) ---

func _steps_until_bite(f: Node) -> int:
	for i in range(20):  # CASTING -> DRIFTING first
		f.advance_time(0.05)
		if f.get_state() == "DRIFTING":
			break
	if f.get_state() != "DRIFTING":
		return -1
	for i in range(600):  # 30 s at 0.05 s steps
		f.advance_time(0.05)
		if f.get_state() != "DRIFTING":
			return i + 1
	return -1


# --- the spoked bite wait really arrives later: two identically-seeded runs ---

func test_spoked_bite_wait_really_arrives_later(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	f.natural_bites_enabled = true
	f.set_seed(4242)
	f.cast_to(Vector3(-9.5, -0.04, -4.0))
	var steps_clean := _steps_until_bite(f)
	t.assert_true(steps_clean > 0, "the clean drift must schedule a bite")
	f.reset()
	f.set_seed(4242)
	f.cast_to(Vector3(-9.5, -0.04, -4.0))
	f.spook_from_motion(NEAR, true, false)
	var steps_spooked := _steps_until_bite(f)
	t.assert_true(steps_spooked > steps_clean,
		"the spoked bite must arrive later for real (%d vs %d steps)" % [steps_spooked, steps_clean])
	_end(f)


# --- cast_to wipes a stale spook notice AND the subtitle it already showed ---

func test_cast_clears_stale_spook_notice(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	var area := _make_area(t)
	if area == null:
		_end(f)
		return
	var sub := area.get_node_or_null("AskPanel/Subtitles") as CanvasItem
	f.spook_from_motion(NEAR, true, false)
	t.assert_true(f.last_escape_message != "", "the spook must put its reason up")
	t.assert_true(sub != null and sub.visible,
		"the spook reason must show on the subtitle UI")
	f.cast_to(Vector3(-9.5, -0.04, -4.0))
	t.assert_eq(f.last_escape_message, "", "cast_to must wipe the notice message")
	t.assert_eq(f._spook_notice_lane, "", "cast_to must wipe the notice lane")
	t.assert_eq(f._spook_notice_text, "", "cast_to must wipe the notice text")
	t.assert_true(sub != null and not sub.visible,
		"cast_to must clear the already-shown spook subtitle")
	f.reset()
	t.assert_true(sub != null and not sub.visible,
		"reset must not leave the spook subtitle up either")
	area.queue_free()
	_end(f)


# --- the spook reason really shows on the UI during CASTING and DRIFTING,
#     reached through the angler motion path (not just last_escape_message) ---

func test_spook_reason_shows_on_ui_during_fishing_states(t) -> void:
	var f := _autoload("Fishing")
	var g := _autoload("Game")
	if not _begin(t, f) or g == null:
		return
	var area := _make_area(t)
	if area == null:
		_end(f)
		return
	var angler := area.get_node_or_null("Angler") as Node3D
	var sub := area.get_node_or_null("AskPanel/Subtitles") as CanvasItem
	var sub_lbl := area.get_node_or_null("AskPanel/Subtitles/Margin/SubtitleLabel") as Label
	t.assert_true(angler != null, "stream2 must spawn the Angler")
	t.assert_true(sub != null and sub_lbl != null, "the area must mount the subtitle layer")
	if angler == null or sub == null or sub_lbl == null:
		area.queue_free()
		_end(f)
		return
	angler.position = NEAR
	f.cast_to(Vector3(-9.5, -0.04, -4.0))
	t.assert_eq(f.get_state(), "CASTING", "the cast starts in CASTING")
	Input.action_press("move_up")
	angler._physics_process(0.05)  # the real per-frame motion branch, mid-CASTING
	Input.action_release("move_up")
	t.assert_true(sub.visible and sub_lbl.text.contains("wary"),
		"the spook reason must show on the subtitle UI during CASTING: %s" % sub_lbl.text)
	for _i in range(20):
		f.advance_time(0.05)
		if f.get_state() == "DRIFTING":
			break
	t.assert_eq(f.get_state(), "DRIFTING", "the cast must reach DRIFTING")
	Input.action_press("move_up")
	angler._physics_process(0.05)  # motion again, now mid-DRIFTING
	Input.action_release("move_up")
	t.assert_true(sub.visible and sub_lbl.text.contains("wary"),
		"the spook reason must still show on the subtitle UI during DRIFTING: %s" % sub_lbl.text)
	area.queue_free()
	_end(f)


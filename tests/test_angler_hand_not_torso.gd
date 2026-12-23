extends RefCounted
# Rod-anchored-at-the-torso-centre — narrowed hand test (2026-12-22 follow-up to
# docs/art/look-notes/rod-anchor-centre.md). The first version (2026-12-20) also
# checked the front/side views and cast/hookset, which is too strict: in side and
# front34 views the hand legitimately swings near the torso, and cast/hookset raise
# the rod overhead in back views (y ~ 1.3..1.6 m). This version asserts ONLY, for
# anims idle/wade/walk/drift (any that exist) and views back/back34: every hand_r
# frame keeps |x| >= MIN_OFF_AXIS m from the torso centre column (x = 0, manifest
# anchor x = 64 in the 128 px cell) and BACK_Y_MIN <= y <= BACK_Y_MAX m.
# "drift" is not a manifest anim (DRIFTING locks the body to the idle loop); it is
# checked only if it ever appears. Synchronous only; missing or malformed data
# surfaces as FAIL lines, never SCRIPT ERROR.

const MANIFEST_PATH := "res://game/assets/characters/angler/manifest.json"
const ANIMS: Array[String] = ["idle", "wade", "walk", "drift"]
const VIEWS: Array[String] = ["back", "back34"]
const MIN_OFF_AXIS := 0.03
const BACK_Y_MIN := 0.55
const BACK_Y_MAX := 1.20


func _load_manifest() -> Dictionary:
	var f := FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if f == null:
		return {}
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	return parsed if parsed is Dictionary else {}


## For every checked anim present in hand_r and views back/back34: hand_r[anim][view]
## must exist with one [x, y] frame per anim frame; every frame must keep
## |x| >= MIN_OFF_AXIS m and BACK_Y_MIN <= y <= BACK_Y_MAX m. All failures are
## collected and listed (anim/view/frame + values) in the single assertion message.
func test_hand_r_not_at_torso_centre(t) -> void:
	var manifest := _load_manifest()
	t.assert_true(not manifest.is_empty(),
			"%s must parse as a JSON object" % MANIFEST_PATH)
	if manifest.is_empty():
		return
	var hand_r = manifest.get("hand_r")
	t.assert_true(hand_r is Dictionary,
			"manifest must have a hand_r object (rod hand per [anim][view][frame] in metres)")
	if not (hand_r is Dictionary):
		return
	var anims = manifest.get("anims")
	if not (anims is Dictionary):
		anims = {}

	var failures: PackedStringArray = []
	for anim in ANIMS:
		if not hand_r.has(anim):
			continue  # e.g. "drift": not a manifest anim, DRIFTING reuses idle
		t.assert_true(anims.has(anim), "manifest anims must include '%s'" % anim)
		if not (hand_r.get(anim) is Dictionary):
			failures.append("%s: hand_r.%s must be an object of view rows" % [anim, anim])
			continue
		var views: Dictionary = hand_r.get(anim)
		var expected_frames := -1
		if anims.has(anim) and (anims[anim] is Dictionary) \
				and (anims[anim] as Dictionary).has("frames"):
			expected_frames = int((anims[anim] as Dictionary).get("frames"))

		for view in VIEWS:
			var where := "%s.%s" % [anim, view]
			if not views.has(view):
				failures.append("%s: hand_r row missing (view '%s' must have sockets)" % [where, view])
				continue
			var frames = views.get(view)
			if not (frames is Array):
				failures.append("%s: hand_r row must be an array of [x, y] sockets" % where)
				continue
			if expected_frames >= 0:
				t.assert_true((frames as Array).size() == expected_frames,
						"hand_r.%s must have %d frames to match the anim's frames entry (got %d)" %
						[where, expected_frames, (frames as Array).size()])
			for i in frames.size():
				var frame = (frames as Array)[i]
				if not (frame is Array) or (frame as Array).size() != 2:
					failures.append("%s frame %d: socket must be [x, y] (got %s)" % [where, i, str(frame)])
					continue
				var x := float((frame as Array)[0])
				var y := float((frame as Array)[1])
				if absf(x) < MIN_OFF_AXIS:
					failures.append("%s frame %d: |x|=%.4f m is below %.2f m from the torso centre column x=0 (got [%s, %s])" %
							[where, i, absf(x), MIN_OFF_AXIS, str(x), str(y)])
				if y < BACK_Y_MIN or y > BACK_Y_MAX:
					failures.append("%s frame %d: y=%.4f m outside %.2f..%.2f m (got [%s, %s])" %
							[where, i, y, BACK_Y_MIN, BACK_Y_MAX, str(x), str(y)])
	t.assert_true(failures.is_empty(),
			"back-view hand_r sockets must keep |x| >= %.2f m and y in %.2f..%.2f m; failing anim/view/frame: %s" %
			[MIN_OFF_AXIS, BACK_Y_MIN, BACK_Y_MAX,
			"; ".join(failures) if not failures.is_empty() else "(none)"])
extends RefCounted
# Failing tests for the 2026-12-20 rod-anchor diagnosis (idle/wade hand_r):
# the drawn rod butt follows manifest hand_r[anim][view][frame] = [x, y] metres
# from the feet anchor; on the idle loop and wade.back the hand does not move,
# but a few frames carry wrong sockets (idle back34 f3, idle back f3, wade back
# f0), so the rod hops once per second. For every view of "idle", plus
# "wade.back" (whose frames are constant by design): the median x and median y
# over the frames are the expected socket, and every frame must be within
# 0.10 m in x and 0.12 m in y of that median. The other wade views
# (front, front34, side, back34) are NOT checked: the wade animation
# legitimately bobs/swings the hand by 0.05-0.3 m across those rows, so a
# median-tolerance test over all wade views would force flattening real motion.
# Synchronous only; missing or malformed data surfaces as FAIL lines, never
# SCRIPT ERROR.

const MANIFEST_PATH := "res://game/assets/characters/angler/manifest.json"
const ANIMS: Array[String] = ["idle", "wade"]
const X_TOL := 0.10
const Y_TOL := 0.12


func _load_manifest() -> Dictionary:
	var f := FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if f == null:
		return {}
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	return parsed if parsed is Dictionary else {}


func _median(vals: Array) -> float:
	var s := vals.duplicate()
	s.sort()
	var n := s.size()
	if n == 0:
		return 0.0
	if n % 2 == 1:
		return float(s[n / 2])
	return (float(s[n / 2 - 1]) + float(s[n / 2])) * 0.5


## Both anims exist in the manifest, the checked view rows of hand_r (every
## view of idle, and wade.back only) each have the same frame count as the
## anim's `frames` entry (skipped when the manifest has no such entry), and
## every hand_r socket stays within X_TOL/Y_TOL of the per-view median (the
## hand does not move on these loops).
func test_01_hand_sockets_do_not_jump(t) -> void:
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

	for anim in ANIMS:
		t.assert_true(anims.has(anim), "manifest anims must include '%s'" % anim)
		if not anims.has(anim):
			continue
		t.assert_true(hand_r.has(anim), "manifest hand_r must include '%s'" % anim)
		if not (hand_r.get(anim) is Dictionary):
			continue
		var views: Dictionary = hand_r.get(anim)
		var expected_frames := -1
		if (anims[anim] is Dictionary) and (anims[anim] as Dictionary).has("frames"):
			expected_frames = int((anims[anim] as Dictionary).get("frames"))

		# Narrowed scope: only wade.back has constant hand_r frames; the other
		# wade views swing the hand by design (see file header comment).
		var check_views: Array = views.keys()
		if anim == "wade":
			check_views = ["back"]

		for view in check_views:
			var frames = views.get(view)
			if not (frames is Array):
				t.assert_true(false, "hand_r.%s.%s must be an array of [x, y] sockets" % [anim, view])
				continue
			if expected_frames >= 0:
				t.assert_true((frames as Array).size() == expected_frames,
						"hand_r.%s.%s must have %d frames to match the anim's frames entry (got %d)" %
						[anim, view, expected_frames, (frames as Array).size()])

			var xs: Array = []
			var ys: Array = []
			var shape_ok := true
			for frame in frames:
				if not (frame is Array) or (frame as Array).size() != 2:
					shape_ok = false
					break
				xs.append(float((frame as Array)[0]))
				ys.append(float((frame as Array)[1]))
			t.assert_true(shape_ok and not xs.is_empty(),
					"hand_r.%s.%s frames must each be [x, y] (got %s)" % [anim, view, str(frames)])
			if not shape_ok or xs.is_empty():
				continue

			var med_x := _median(xs)
			var med_y := _median(ys)
			for i in xs.size():
				var dx := absf(float(xs[i]) - med_x)
				var dy := absf(float(ys[i]) - med_y)
				t.assert_true(dx <= X_TOL and dy <= Y_TOL,
						"hand_r.%s.%s frame %d socket [%s, %s] must stay within %.2f m x / %.2f m y of the loop median [%s, %s] (got dx=%.4f, dy=%.4f; the rod must not hop between frames)" %
						[anim, view, i, str(xs[i]), str(ys[i]), X_TOL, Y_TOL,
						str(med_x), str(med_y), dx, dy])

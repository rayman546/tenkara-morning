extends RefCounted
# Failing tests for the Angler v2 sprite upgrade (MASTER.md queue item 1): the 128x128,
# ppu-64 build of game/assets/characters/angler/ with its manifest, hand_r wiring and
# CharacterSprite setup. These tests fail cleanly while the old 64x64 ppu-32 npc-sprite
# build is in place and pass once the chop/normalize/palette/manifest/wire job lands.

const DIR := "res://game/assets/characters/angler"
const MANIFEST := DIR + "/manifest.json"
const CELL := 128
const VIEWS := ["front", "front34", "side", "back34", "back"]
const ANIMS := {
	"idle": {"frames": 4, "fps": 4, "loop": true},
	"walk": {"frames": 6, "fps": 8, "loop": true},
	"run": {"frames": 6, "fps": 12, "loop": true},
	"wade": {"frames": 6, "fps": 6, "loop": true},
	"cast": {"frames": 12, "fps": 10, "loop": false},
	"hookset": {"frames": 4, "fps": 12, "loop": false},
	"fight": {"frames": 6, "fps": 8, "loop": true},
	"net": {"frames": 6, "fps": 8, "loop": false},
}


func _manifest(t) -> Dictionary:
	var f := FileAccess.open(MANIFEST, FileAccess.READ)
	t.assert_true(f != null, "%s must exist (the v2 build's manifest)" % MANIFEST)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		t.assert_true(false, "%s must parse to a JSON object" % MANIFEST)
		return {}
	return parsed as Dictionary


# 1) The v2 manifest: name, 128x128 cell, feet anchor y=127, ppu 64, the five views and
# the exact animation table (frames/fps/loop) for all eight anims.
func test_angler_v2_manifest(t) -> void:
	var m := _manifest(t)
	if m.is_empty():
		return
	t.assert_eq(str(m.get("name", "")), "angler", "manifest name must be 'angler'")
	var cell: Variant = m.get("cell")
	t.assert_true(cell is Array and (cell as Array).size() == 2, "manifest must carry a 2-entry 'cell'")
	if cell is Array and (cell as Array).size() == 2:
		t.assert_eq(int(cell[0]), CELL, "manifest cell must be %d px wide" % CELL)
		t.assert_eq(int(cell[1]), CELL, "manifest cell must be %d px tall" % CELL)
	var anchor: Variant = m.get("anchor")
	t.assert_true(anchor is Array and (anchor as Array).size() == 2, "manifest must carry a 2-entry 'anchor'")
	if anchor is Array and (anchor as Array).size() == 2:
		t.assert_eq(int(anchor[0]), 64, "manifest anchor x must be 64")
		t.assert_eq(int(anchor[1]), 127, "manifest anchor y must be 127 (feet on the anchor row)")
	t.assert_eq(int(m.get("ppu", 0)), 64, "manifest ppu must be 64")
	var views: Variant = m.get("views")
	if views is Array:
		t.assert_eq((views as Array).size(), VIEWS.size(), "manifest must list exactly %d views" % VIEWS.size())
		for i in VIEWS.size():
			if i < (views as Array).size():
				t.assert_eq(str((views as Array)[i]), str(VIEWS[i]), "manifest views[%d] must be '%s'" % [i, str(VIEWS[i])])
	else:
		t.assert_true(false, "manifest must carry a 'views' array")
	var anims: Variant = m.get("anims")
	if not (anims is Dictionary):
		t.assert_true(false, "manifest must carry an 'anims' object")
		return
	t.assert_eq((anims as Dictionary).size(), ANIMS.size(), "manifest anims must have exactly %d entries" % ANIMS.size())
	for a in ANIMS:
		var want: Dictionary = ANIMS[a]
		var got: Variant = (anims as Dictionary).get(a)
		t.assert_true(got is Dictionary, "manifest anims must have a '%s' entry" % a)
		if not (got is Dictionary):
			continue
		var g := got as Dictionary
		t.assert_eq(int(g.get("frames", -1)), int(want["frames"]), "'%s' must have %d frames" % [a, int(want["frames"])])
		t.assert_eq(int(g.get("fps", -1)), int(want["fps"]), "'%s' must run at %d fps" % [a, int(want["fps"])])
		t.assert_eq(bool(g.get("loop", false)), bool(want["loop"]), "'%s' loop must be %s" % [a, str(want["loop"])])


# 2)+3) Every <anim>_<view>_<i>.png (250 files) exists and is a hard-alpha 128x128 frame:
# alpha only 0 or 255, lowest opaque row on the anchor row 126, nothing above row 0, the
# upper-45% bbox centred on x 64 +/- 4, no flat magenta; per anim/view sheet the tallest
# opaque bbox is 112 +/- 2 px.
func test_angler_v2_frames_128_alpha_and_silhouette(t) -> void:
	var m := _manifest(t)
	if m.is_empty():
		return
	for a in ANIMS:
		var n := int(ANIMS[a]["frames"])
		for v in VIEWS:
			var sheet_max_h := 0
			for i in n:
				var path := "%s/%s_%s_%d.png" % [DIR, a, v, i]
				if not FileAccess.file_exists(path):
					t.assert_true(false, "v2 frame missing: %s" % path.get_file())
					continue
				var img := Image.load_from_file(path)
				if img == null:
					t.assert_true(false, "%s must load as an image" % path)
					continue
				if img.get_width() != CELL or img.get_height() != CELL:
					t.assert_true(false, "%s must be %dx%d (got %dx%d)" %
						[path, CELL, CELL, img.get_width(), img.get_height()])
					continue
				img.convert(Image.FORMAT_RGBA8)
				var data: PackedByteArray = img.get_data()
				var bad_alpha := 0
				var top_row := CELL
				var bottom_row := -1
				var tz_minx := CELL
				var tz_maxx := -1
				var magenta := 0
				for y in CELL:
					for x in CELL:
						var bi := (y * CELL + x) * 4
						var al := data[bi + 3]
						if al > 0 and al < 255:
							bad_alpha += 1
						if al >= 128:
							bottom_row = y
							top_row = mini(top_row, y)
						if data[bi] > 200 and data[bi + 1] < 60 and data[bi + 2] > 200:
							magenta += 1
				t.assert_eq(bad_alpha, 0, "%s alpha must be only 0 or 255 (got %d soft pixels)" % [path, bad_alpha])
				t.assert_eq(bottom_row, 126, "%s lowest opaque row must be 126 (feet on the anchor)" % path)
				t.assert_true(top_row >= 1, "%s top opaque row must be >= 1 (got %d)" % [path, top_row])
				# The upper 45% is measured on the frame's OWN opaque bbox, matching
				# tools/anim-chop / tools/char_build/build.py placement (not fixed cell rows).
				var y_end := top_row + maxi(1, int(float(bottom_row - top_row + 1) * 0.45))
				for y in range(top_row, y_end):
					for x in CELL:
						if data[(y * CELL + x) * 4 + 3] >= 128:
							tz_minx = mini(tz_minx, x)
							tz_maxx = maxi(tz_maxx, x)
				t.assert_true(tz_maxx >= tz_minx, "%s upper-45%% band must contain opaque pixels" % path)
				if tz_maxx >= tz_minx:
					var cx := float(tz_minx + tz_maxx) * 0.5
					t.assert_true(absf(cx - 64.0) <= 4.0,
						"%s upper-body bbox center x must be 64 +/- 4 (got %.1f)" % [path, cx])
				t.assert_eq(magenta, 0, "%s must contain no magenta background pixels (got %d)" % [path, magenta])
				if bottom_row >= 0 and top_row < CELL:
					sheet_max_h = maxi(sheet_max_h, bottom_row - top_row + 1)
			t.assert_near(float(sheet_max_h), 112.0, 2.0,
				"max opaque bbox height across the '%s'/'%s' sheet must be 112 +/- 2 (got %d)" % [a, v, sheet_max_h])


# 4) The per-character palette: union of opaque RGB colours over all 250 frames <= 40.
func test_angler_v2_palette_cap(t) -> void:
	var m := _manifest(t)
	if m.is_empty():
		return
	var colors := {}
	for a in ANIMS:
		for v in VIEWS:
			for i in int(ANIMS[a]["frames"]):
				var path := "%s/%s_%s_%d.png" % [DIR, a, v, i]
				var img := Image.load_from_file(path)
				if img == null or img.get_width() != CELL or img.get_height() != CELL:
					continue   # existence/size are asserted in test_angler_v2_frames_128_alpha_and_silhouette
				img.convert(Image.FORMAT_RGBA8)
				var data: PackedByteArray = img.get_data()
				for p in CELL * CELL:
					var j := p * 4
					if data[j + 3] < 255:
						continue
					var key := (data[j] << 16) | (data[j + 1] << 8) | data[j + 2]
					colors[key] = true
	t.assert_true(colors.size() <= 40,
		"the union of opaque colours across all 250 frames must be <= 40 (got %d)" % colors.size())


# 5) hand_r: every [anim][view] array has exactly `frames` [x, y] metre pairs, with
# |x| <= 0.8 and 0.2 <= y <= 1.9 (the rod hand near the body, between knee and head).
func test_angler_v2_hand_r(t) -> void:
	var m := _manifest(t)
	if m.is_empty():
		return
	var hands: Variant = m.get("hand_r")
	t.assert_true(hands is Dictionary, "manifest must carry a 'hand_r' object")
	if not (hands is Dictionary):
		return
	for a in ANIMS:
		var view_hands: Variant = (hands as Dictionary).get(a)
		t.assert_true(view_hands is Dictionary, "hand_r must have a '%s' entry" % a)
		if not (view_hands is Dictionary):
			continue
		for v in VIEWS:
			var arr: Variant = (view_hands as Dictionary).get(v)
			t.assert_true(arr is Array, "hand_r.%s.%s must be an array" % [a, v])
			if not (arr is Array):
				continue
			var n := int(ANIMS[a]["frames"])
			if (arr as Array).size() != n:
				t.assert_true(false, "hand_r.%s.%s must have %d entries (got %d)" % [a, v, n, (arr as Array).size()])
				continue
			for i in n:
				var e: Variant = (arr as Array)[i]
				if not (e is Array) or (e as Array).size() != 2:
					t.assert_true(false, "hand_r.%s.%s[%d] must be an [x, y] pair" % [a, v, i])
					continue
				var ex := float((e as Array)[0])
				var ey := float((e as Array)[1])
				t.assert_true(is_finite(ex) and is_finite(ey), "hand_r.%s.%s[%d] must be finite numbers" % [a, v, i])
				t.assert_true(absf(ex) <= 0.8, "hand_r.%s.%s[%d] abs(x) must be <= 0.8 (got %.3f)" % [a, v, i, ex])
				t.assert_true(ey >= 0.2 and ey <= 1.9, "hand_r.%s.%s[%d] y must be within [0.2, 1.9] (got %.3f)" % [a, v, i, ey])


# 6) CharacterSprite wiring: the v2 manifest must give pixel_size 1/64, a 2.0 m world
# height and feet on the node origin; facing left is the unflipped side view; hand_position()
# must place the rod hand from manifest hand_r (negated x when flipped).
func test_angler_v2_character_sprite(t) -> void:
	var m := _manifest(t)
	var root := (Engine.get_main_loop() as SceneTree).root
	t.assert_true(root != null, "SceneTree root missing")
	if root == null:
		return
	var c := CharacterSprite.new()
	root.add_child(c)
	c.setup("angler")
	t.assert_near(c.pixel_size, 1.0 / 64.0, 0.000001, "a ppu-64 manifest must give pixel_size 1/64")
	t.assert_near(c.get_world_height_m(), 2.0, 0.001, "a 128 px cell at ppu 64 must give a 2.0 m world height")
	t.assert_near(c.get_feet_world_y(), 0.0, 0.001, "the feet must sit on the node origin (world y ~0)")
	c.play("idle")
	c.set_facing(Vector2(-1.0, 0.0))
	t.assert_eq(c.view, "side", "facing left must use the 'side' view")
	t.assert_eq(c.flip_h, false, "the left-facing side view must not be flipped")
	c.set_process(false)   # freeze the clock; we drive frame_index by hand
	c.frame_index = 1
	var h: Array = []
	var hands: Dictionary = c.manifest.get("hand_r", {})
	if hands.has("idle") and hands["idle"] is Dictionary and (hands["idle"] as Dictionary).has("side"):
		var side_arr: Array = (hands["idle"] as Dictionary)["side"]
		if side_arr.size() > 1 and side_arr[1] is Array and (side_arr[1] as Array).size() == 2:
			h = side_arr[1]
	t.assert_true(h.size() == 2, "manifest hand_r.idle.side[1] must be an [x, y] pair for the hand test")
	if h.size() == 2:
		# No camera in the unit-test tree, so hand_position() uses Vector3.RIGHT.
		var want := c.global_position + Vector3.RIGHT * float(h[0]) + Vector3.UP * float(h[1])
		var got := c.hand_position()
		t.assert_near(got.x, want.x, 0.005, "hand_position() x must be global_position.x + h[0] (frame 1, side, unflipped)")
		t.assert_near(got.y, want.y, 0.005, "hand_position() y must be global_position.y + h[1]")
		t.assert_near(got.z, want.z, 0.005, "hand_position() z must equal the node's z")
		# Flip to face right: same side view, mirrored, so x becomes -h[0].
		c.set_facing(Vector2(1.0, 0.0))
		c.frame_index = 1
		t.assert_eq(c.view, "side", "facing right must still use the 'side' view")
		t.assert_eq(c.flip_h, true, "the right-facing side view must be flipped")
		var got2 := c.hand_position()
		t.assert_near(got2.x, c.global_position.x - float(h[0]), 0.005, "flipped hand x must be negated (-h[0])")
		t.assert_near(got2.y, c.global_position.y + float(h[1]), 0.005, "flipped hand y must be unchanged (+h[1])")
	c.free()
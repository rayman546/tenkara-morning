class_name CharacterSprite
extends Sprite3D
## Plays a character built by tools/npc-sprite. Node origin = the character's feet. Usage:
##   var c := CharacterSprite.new(); add_child(c); c.setup("angler"); c.play("walk"); c.set_facing(Vector2(1, 0))
## Facing is a SCREEN-space direction (x right, y down). Side views face LEFT in the art, so facing right mirrors them.
const ROOT := "res://game/assets/characters/"
## Walking-view camera pitch (DESIGN "Look & camera canon"); the identity for set_view_pitch().
const WALK_PITCH_DEG := 13.3
var manifest: Dictionary = {}
var anim: String = "idle"
var view: String = "front"
var frame_index: int = 0
var finished: bool = false
var _t: float = 0.0
var _cache: Dictionary = {}
var _char: String = ""
var _base_dir: String = ""
var _view_pitch_deg: float = WALK_PITCH_DEG
var _view_pitch_mode: String = "stretch"
## Camera yaw (deg) the tilt mode turns to; the billboard is off there, so nothing else faces it.
var _view_cam_yaw_deg: float = 0.0
signal anim_finished(anim_name: String)

func setup(char_name: String) -> void:
	_char = char_name
	setup_from_dir(ROOT + char_name)


func setup_from_dir(dir_path: String) -> void:
	_base_dir = dir_path.trim_suffix("/")
	if _char == "":
		_char = _base_dir.get_file()
	_cache.clear()
	var txt := FileAccess.get_file_as_string(_base_dir + "/manifest.json")
	var m = JSON.parse_string(txt)
	assert(typeof(m) == TYPE_DICTIONARY, "bad or missing manifest in " + _base_dir)
	manifest = m
	var cell: Array = manifest.get("cell", [64, 64])
	if manifest.has("pixel_size"):
		pixel_size = float(manifest["pixel_size"])
	elif manifest.has("world_height_m"):
		var art_h := float(manifest.get("art_height_px", cell[1]))
		pixel_size = float(manifest["world_height_m"]) / maxf(1.0, art_h)
	else:
		pixel_size = 1.0 / float(manifest.get("ppu", 32))
	billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	shaded = true
	double_sided = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# The tone pass (sun_energy 6.2) overexposes shaded sprites into white
	# washes; data/look.json sprite_light_scale tints them back to their
	# painted colours (SceneLook.sprite_light_scale, default 1.0).
	var ls := SceneLook.sprite_light_scale()
	modulate = Color(ls, ls, ls, 1.0)
	var anchor: Array = manifest.get("anchor", [float(cell[0]) * 0.5, float(cell[1])])
	offset = Vector2(0, float(anchor[1]) - float(cell[1]) / 2.0)   # lift so the feet sit on the node origin
	play(anim)


## Vertical stretch applied to the sprite body at the current view pitch: 1/cos(pitch) relative
## to the 13.3 deg walking pitch (1.0 there), clamped so an almost-vertical camera cannot explode.
func _view_stretch_factor() -> float:
	var c := cos(deg_to_rad(clampf(_view_pitch_deg, -80.0, 80.0)))
	return clampf(cos(deg_to_rad(WALK_PITCH_DEG)) / maxf(c, 0.05), 0.25, 8.0)

## Overhead-view correction (docs/design/2026-12-22-two-view-camera-fish-shadows.md): a
## BILLBOARD_FIXED_Y sprite loses height as the camera swings overhead.
## mode "stretch": scale.y = cos(13.3)/cos(pitch) about the node origin — the origin IS the feet
## (bottom pixel row), so the feet and the wading waterline stay at the same world point; the
## drawn hand scales by the same factor in hand_position().
## mode "tilt": scale 1, the billboard is dropped; the sprite leans its top AWAY from a camera
## above (negative X rotation about the feet takes +Y toward -Z, away from the +z camera side)
## by (pitch - 13.3) deg and turns to the camera yaw (the billboard no longer does); cam_yaw_deg
## is the camera azimuth in degrees (0 = straight ahead). hand_position() applies the same
## transform to the drawn hand. Non-finite pitch falls back to the walking pitch.
func set_view_pitch(pitch_deg: float, mode: String, cam_yaw_deg: float = 0.0) -> void:
	if not is_finite(pitch_deg):
		pitch_deg = WALK_PITCH_DEG
	_view_pitch_deg = pitch_deg
	_view_pitch_mode = mode
	_view_cam_yaw_deg = cam_yaw_deg if is_finite(cam_yaw_deg) else 0.0
	if mode == "tilt":
		billboard = BaseMaterial3D.BILLBOARD_DISABLED
		scale = Vector3.ONE
		transform.basis = _tilt_basis()
	else:
		billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		rotation = Vector3.ZERO
		scale = Vector3(1.0, _view_stretch_factor(), 1.0)

## The tilt-mode transform: lean by (13.3 - pitch) deg about the feet (the top moves away from
## the camera), then yaw to the camera azimuth (yaw * lean: lean first, then turn).
func _tilt_basis() -> Basis:
	return (Basis(Vector3.UP, deg_to_rad(_view_cam_yaw_deg)) * Basis(Vector3.RIGHT, deg_to_rad(WALK_PITCH_DEG - _view_pitch_deg))).orthonormalized()

func get_world_height_m() -> float:
	var cell: Array = manifest.get("cell", [64, 64])
	return float(cell[1]) * pixel_size


func get_feet_world_y() -> float:
	var cell: Array = manifest.get("cell", [64, 64])
	var anchor: Array = manifest.get("anchor", [float(cell[0]) * 0.5, float(cell[1])])
	# Sprite3D centers texture around offset*pixel_size; anchor[1] measured from top of cell sits at:
	var anchor_from_center_px: float = float(cell[1]) * 0.5 - float(anchor[1])
	return global_position.y + (offset.y + anchor_from_center_px) * pixel_size

func has_anim(a: String) -> bool:
	return manifest.get("anims", {}).has(a)

func play(a: String) -> void:
	if not has_anim(a):
		push_warning("%s has no animation '%s'" % [_char, a]); return
	if a != anim or finished:
		anim = a; frame_index = 0; _t = 0.0; finished = false
	_apply()

func set_facing(dir: Vector2) -> void:
	## 8 directions from 5 rendered views (front, front34, side, back34, back); the right-facing half is mirrored.
	## Older 3-view builds fall back to front/side/back.
	if dir.length() < 0.01: return
	var sector := int(round(atan2(dir.y, dir.x) / (PI / 4.0))) % 8   # 0 right, 1 down-right, 2 down, 3 down-left, 4 left, -1 up-right, -2 up, -3 up-left
	if sector < 0: sector += 8                                       # 5 up-left, 6 up, 7 up-right
	var table := {0: ["side", true], 1: ["front34", true], 2: ["front", false], 3: ["front34", false], 4: ["side", false], 5: ["back34", false], 6: ["back", false], 7: ["back34", true]}
	var pick: Array = table[sector]
	var v: String = pick[0]
	var views: Array = manifest.get("views", ["front", "back", "side"])
	if not views.has(v):
		v = "front" if v == "front34" else "back"
		pick = [v, false]
	view = v; flip_h = bool(pick[1])
	_apply()

func _process(delta: float) -> void:
	if manifest.is_empty() or finished: return
	var info: Dictionary = manifest["anims"][anim]
	_t += delta
	var n := int(info["frames"])
	var f := int(_t * float(info["fps"]))
	if bool(info["loop"]): f = f % n
	elif f >= n:
		f = n - 1; finished = true; anim_finished.emit(anim)
	if f != frame_index:
		frame_index = f; _apply()

func _apply() -> void:
	if manifest.is_empty(): return
	var key := "%s_%s_%d" % [anim, view, frame_index]
	if not _cache.has(key):
		var path := _base_dir + "/" + key + ".png"
		if ResourceLoader.exists(path):
			_cache[key] = load(path)   # imported texture: works in exported builds (import keeps it lossless, see project.godot importer_defaults)
		else:
			var img := Image.load_from_file(path)   # fallback for freshly built, not yet imported frames (dev only)
			_cache[key] = ImageTexture.create_from_image(img) if img != null else null
	texture = _cache[key]

## World position of the rod hand (right hand) in the CURRENT frame, for attaching a procedural rod/line.
## Uses manifest "hand_r" (built by tools/npc-sprite); falls back to a hip-height guess for older builds.
func hand_position() -> Vector3:
	var right := Vector3.RIGHT
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		right = cam.global_transform.basis.x; right.y = 0.0
		right = right.normalized() if right.length() > 0.001 else Vector3.RIGHT
	var h := [0.2, 0.95]
	var hands: Dictionary = manifest.get("hand_r", {})
	if hands.has(anim) and hands[anim].has(view) and frame_index < hands[anim][view].size():
		h = hands[anim][view][frame_index]
	var x: float = -float(h[0]) if flip_h else float(h[0])
	var off := right * x + Vector3.UP * float(h[1])
	if _view_pitch_mode == "tilt":
		off = _tilt_basis() * off
	else:
		off.y *= _view_stretch_factor()
	var p := global_position + off
	if not is_finite(p.x) or not is_finite(p.y) or not is_finite(p.z):
		return global_position
	return p

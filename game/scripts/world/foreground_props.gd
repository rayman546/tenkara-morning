class_name ForegroundProps
extends Node3D

## The blurred foreground strip (docs/archive/art/hd2d-look-target.md trait 1,
## Octopath zoom_106): small 3D props — grass clumps, ferns, reeds, logs,
## rocks — spaced along the bottom of the frame between the camera and the
## angler, where the near depth-of-field band melts them. The strip is a
## plain Node3D named "Foreground": area_base only moves its global z to
## `Camera3D.global_position.z - look.foreground_depth_m` at the end of
## _process, so the children keep their world x and slide past the angler
## when he walks sideways.
##
## Layout is fully seeded (SEED below): the same area always builds the same
## strip. Props sit at y = 0 (the bank top) with a small z jitter; nothing
## here is collidable and nothing is rebuilt per frame. Leaf colours come
## from the season's foliage tone darkened by look.foreground_leaf_darken
## (they are near and against the light, so darker than the bank).
##
## Geometry budget (never-cover rule, see tests/test_look_foreground.gd):
## the tallest prop is a reed stem + head <= ~1.2 m, and the strip sits
## ~foreground_depth_m (>= 6 m) from the camera under a 30-degree-down
## camera, so every prop corner stays well below the angler's feet on screen.

const SEED := 20261214

## Leaf materials tinted from the season foliage (updated by apply_foliage):
## each entry keeps its per-kind tint factor (Color.WHITE for grass, a cool
## lift for fern) so re-tinting never erases the per-kind differences.
var _leaf_mats: Array[StandardMaterial3D] = []
var _leaf_tints: Array[Color] = []
var _leaf_darken: float = 0.55


## Build the strip for one area. `data` is the area json (needs "foreground"
## {kinds, spacing_m} and "bounds"), `look` is data/look.json, `foliage` is
## the season's foliage colour. No colliders, no per-frame work.
static func build(data: Dictionary, look: Dictionary, foliage: Color) -> ForegroundProps:
	var strip := ForegroundProps.new()
	strip.name = "Foreground"
	var fg_cfg: Dictionary = data.get("foreground", {})
	var kinds: Array = fg_cfg.get("kinds", [])
	if kinds.is_empty():
		return strip
	var spacing := maxf(0.4, float(fg_cfg.get("spacing_m", 1.2)))
	var bounds: Dictionary = data.get("bounds", {})
	var min_x := float(bounds.get("min_x", -7.5)) - 3.0
	var max_x := float(bounds.get("max_x", 7.5)) + 3.0
	var jitter := absf(float(look.get("foreground_z_jitter_m", 0.3)))
	strip._leaf_darken = clampf(float(look.get("foreground_leaf_darken", 0.55)), 0.1, 1.0)

	# Leaf colours are correct from the first build (the season path may be
	# absent); apply_foliage() only re-tints them on a season change.
	var leaf_base := foliage * strip._leaf_darken
	var grass_mat := strip._leaf_material(leaf_base, Color.WHITE)
	var fern_mat := strip._leaf_material(leaf_base, Color(0.9, 1.05, 0.9))
	var stem_mat := StandardMaterial3D.new()
	stem_mat.albedo_color = Color(0.16, 0.26, 0.11)
	stem_mat.roughness = 0.9
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.22, 0.14, 0.07)
	head_mat.roughness = 0.95
	var bark_mat := StandardMaterial3D.new()
	bark_mat.albedo_color = Color(0.19, 0.12, 0.07)
	bark_mat.roughness = 0.95
	var rock_mat := SceneLook.rock_material()

	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var x := min_x
	while x <= max_x + 0.001:
		if rng.randf() > 0.86:
			# A gap: the strip reads as clumps, never a wall.
			x += spacing * rng.randf_range(1.2, 2.0)
			continue
		var kind := str(kinds[rng.randi_range(0, kinds.size() - 1)])
		var base := Vector3(x, 0.0, rng.randf_range(-jitter, jitter))
		match kind:
			"grass":
				strip._add_grass(base, rng, grass_mat)
			"fern":
				strip._add_fern(base, rng, fern_mat)
			"reeds":
				strip._add_reeds(base, rng, stem_mat, head_mat)
			"log":
				strip._add_log(base, rng, bark_mat)
			"rock":
				strip._add_rock(base, rng, rock_mat)
		x += spacing * rng.randf_range(0.85, 1.25)
	return strip


## Re-tint the leaf materials for a new season colour (darker than the bank),
## keeping each material's per-kind tint factor.
func apply_foliage(foliage: Color) -> void:
	for i in range(_leaf_mats.size()):
		_leaf_mats[i].albedo_color = foliage * _leaf_darken * _leaf_tints[i]


func _leaf_material(base: Color, tint: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = base * tint
	m.roughness = 0.9
	_leaf_mats.append(m)
	_leaf_tints.append(tint)
	return m


## A clump of 5-9 thin tapered leaning blades around `base`.
func _add_grass(base: Vector3, rng: RandomNumberGenerator, mat: StandardMaterial3D) -> void:
	var clump := Node3D.new()
	clump.name = "Grass"
	clump.position = base
	add_child(clump)
	var blades := rng.randi_range(5, 9)
	for i in range(blades):
		var h := rng.randf_range(0.3, 0.55)
		var pivot := Node3D.new()
		pivot.position = Vector3(rng.randf_range(-0.09, 0.09), 0.0, rng.randf_range(-0.09, 0.09))
		pivot.rotation_degrees = Vector3(rng.randf_range(-22.0, 22.0), rng.randf_range(0.0, 360.0), rng.randf_range(-22.0, 22.0))
		clump.add_child(pivot)
		var blade := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = rng.randf_range(0.012, 0.02)
		cm.height = h
		cm.radial_segments = 5
		blade.mesh = cm
		blade.material_override = mat
		blade.position = Vector3(0.0, h * 0.5, 0.0)
		pivot.add_child(blade)


## A few flattened, tilted ellipsoid fronds fanning out of `base`.
func _add_fern(base: Vector3, rng: RandomNumberGenerator, mat: StandardMaterial3D) -> void:
	var fern := Node3D.new()
	fern.name = "Fern"
	fern.position = base
	add_child(fern)
	var fronds := rng.randi_range(4, 7)
	for i in range(fronds):
		var len := rng.randf_range(0.4, 0.6)
		var fan := Node3D.new()
		fan.rotation_degrees = Vector3(0.0, rng.randf_range(0.0, 360.0), 0.0)
		fern.add_child(fan)
		var tilt := Node3D.new()
		tilt.rotation_degrees = Vector3(rng.randf_range(38.0, 62.0), 0.0, 0.0)
		fan.add_child(tilt)
		var frond := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 8
		sm.rings = 4
		frond.mesh = sm
		frond.material_override = mat
		frond.scale = Vector3(0.16, len, 0.06)
		frond.position = Vector3(0.0, len * 0.5, 0.0)
		tilt.add_child(frond)


## 3-5 tall thin stems with a brown cattail head at the top.
func _add_reeds(base: Vector3, rng: RandomNumberGenerator, stem_mat: StandardMaterial3D, head_mat: StandardMaterial3D) -> void:
	var reeds := Node3D.new()
	reeds.name = "Reeds"
	reeds.position = base
	add_child(reeds)
	var stems := rng.randi_range(3, 5)
	for i in range(stems):
		var h := rng.randf_range(0.78, 1.08)
		var stem_node := Node3D.new()
		stem_node.position = Vector3(rng.randf_range(-0.12, 0.12), 0.0, rng.randf_range(-0.08, 0.08))
		stem_node.rotation_degrees = Vector3(rng.randf_range(-7.0, 7.0), 0.0, rng.randf_range(-7.0, 7.0))
		reeds.add_child(stem_node)
		var stem := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.012
		cm.bottom_radius = 0.022
		cm.height = h
		cm.radial_segments = 6
		stem.mesh = cm
		stem.material_override = stem_mat
		stem.position = Vector3(0.0, h * 0.5, 0.0)
		stem_node.add_child(stem)
		var head := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.035
		hm.bottom_radius = 0.035
		hm.height = 0.14
		hm.radial_segments = 6
		head.mesh = hm
		head.material_override = head_mat
		head.position = Vector3(0.0, h + 0.05, 0.0)
		stem_node.add_child(head)


## A lying bark-brown cylinder log on the ground.
func _add_log(base: Vector3, rng: RandomNumberGenerator, bark_mat: StandardMaterial3D) -> void:
	var log := MeshInstance3D.new()
	log.name = "Log"
	var r := rng.randf_range(0.09, 0.13)
	var cm := CylinderMesh.new()
	cm.top_radius = r * 0.85
	cm.bottom_radius = r
	cm.height = rng.randf_range(0.9, 1.5)
	cm.radial_segments = 8
	log.mesh = cm
	log.material_override = bark_mat
	log.rotation_degrees = Vector3(0.0, rng.randf_range(0.0, 360.0), 90.0)
	log.position = base + Vector3(0.0, r * 0.9, 0.0)
	add_child(log)


## A small rock sharing the area's rock shader material (unit sphere, like
## the boulders: instance scale carries the real size).
func _add_rock(base: Vector3, rng: RandomNumberGenerator, rock_mat: ShaderMaterial) -> void:
	var rock := MeshInstance3D.new()
	rock.name = "Rock"
	var r := rng.randf_range(0.10, 0.18)
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	rock.mesh = sm
	rock.material_override = rock_mat
	rock.scale = Vector3(2.0 * r, 1.3 * r, 2.0 * r)
	rock.position = base + Vector3(0.0, 0.42 * r, 0.0)
	add_child(rock)
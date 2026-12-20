extends RefCounted
# Tests for AreaBase._build_signposts (omni-part signposts): a signpost dict
# with a "model" must load the GLB into a "SignPost_<id>" node instead of the
# two placeholder BoxMesh nodes, while a dict without "model" keeps the
# placeholder fallback. Synchronous, no await; every created node is freed
# before returning.

const SIGNPOST_MODEL := "res://game/assets/models/signpost.glb"


func _signpost_data(extra: Dictionary) -> Dictionary:
	var sp := {"id": "test1", "label": "Test", "pos": [1.0, 0.0, 2.0]}
	for k in extra.keys():
		sp[k] = extra[k]
	return {"signposts": [sp]}


# 1) With "model" + "target_height_m" the builder must create a real model
# node named "SignPost_<id>" (not the two placeholder boxes) holding at least
# one non-BoxMesh MeshInstance3D.
func test_model_signpost_builds_glb(t) -> void:
	t.assert_true(ResourceLoader.exists(SIGNPOST_MODEL),
			"%s must exist on disk" % SIGNPOST_MODEL)
	var area := AreaBase.new()
	var data := _signpost_data({"model": SIGNPOST_MODEL, "target_height_m": 2.1})
	area._build_signposts(data)
	var node := area.get_node_or_null("SignPost_test1")
	t.assert_true(node != null,
			"_build_signposts must create a node named SignPost_test1 for a signpost with a model")
	t.assert_true(area.get_node_or_null("SignBoard_test1") == null,
			"a signpost with a model must not keep the SignBoard_test1 placeholder box")
	var found_glb_mesh := false
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null \
			and not ((node as MeshInstance3D).mesh is BoxMesh):
		found_glb_mesh = true
	if node != null:
		for n in node.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			if mi.mesh is BoxMesh:
				continue
			found_glb_mesh = true
			break
	t.assert_true(found_glb_mesh,
			"SignPost_test1 must contain at least one non-BoxMesh MeshInstance3D (the GLB)")
	t.assert_eq((area.get("_signposts") as Array).size(), 1,
			"the signpost entry must still be registered in _signposts")
	area.free()


# 2) Without "model" the builder falls back to the placeholder boxes.
func test_placeholder_signpost_fallback(t) -> void:
	var area := AreaBase.new()
	var data := _signpost_data({})
	area._build_signposts(data)
	var post := area.get_node_or_null("SignPost_test1")
	var board := area.get_node_or_null("SignBoard_test1")
	t.assert_true(post != null, "the placeholder fallback must create SignPost_test1")
	t.assert_true(board != null, "the placeholder fallback must create SignBoard_test1")
	var found_box_post := post is MeshInstance3D and (post as MeshInstance3D).mesh is BoxMesh
	var found_box_board := board is MeshInstance3D and (board as MeshInstance3D).mesh is BoxMesh
	t.assert_true(found_box_post, "the placeholder SignPost_test1 must be a BoxMesh MeshInstance3D")
	t.assert_true(found_box_board, "the placeholder SignBoard_test1 must be a BoxMesh MeshInstance3D")
	t.assert_eq((area.get("_signposts") as Array).size(), 1,
			"the signpost entry must still be registered in _signposts")
	area.free()

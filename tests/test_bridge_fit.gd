extends RefCounted
# Bridge fit-to-length check: when a "bridges" entry carries "fit_length": true,
# AreaBase._build_bridges scales the Bridge_<id> holder along its local z by
# length / 6.02 (the native length of p_footbridge_walk.glb), leaving x/y at 1.
# Without the flag nothing changes: the holder scale stays Vector3.ONE.

const BRIDGE_MODEL := "res://game/assets/models/p_footbridge_walk.glb"
const NATIVE_LENGTH := 6.02


func _make_area_with_bridges(t, bridges: Array) -> AreaBase:
	var area := AreaBase.new()
	area.area_id = "bridge_fit_probe"
	area.call("_build_bridges", {"bridges": bridges})
	return area


func _bridge_holder(t, area: AreaBase) -> Node3D:
	var holder := area.get_node_or_null("Bridge_fit_probe") as Node3D
	t.assert_true(holder != null, "the Bridge_fit_probe holder must be built by _build_bridges")
	return holder


# With "fit_length": true and length 3.4 the holder is stretched to
# 3.4 / 6.02 along local z; x and y stay 1.
func test_fit_length_scales_holder_along_z(t) -> void:
	var bridges: Array = [
		{"id": "fit_probe", "model": BRIDGE_MODEL, "pos": [0.0, 0.0, 0.0],
			"fit_length": true, "length": 3.4},
	]
	var area := _make_area_with_bridges(t, bridges)
	var holder := _bridge_holder(t, area)
	if holder != null:
		t.assert_near(holder.scale.z, 3.4 / NATIVE_LENGTH, 0.001,
			"fit_length holder scale.z must be length / native length")
		t.assert_eq(holder.scale.x, 1.0, "fit_length holder scale.x must stay 1")
		t.assert_eq(holder.scale.y, 1.0, "fit_length holder scale.y must stay 1")
	area.free()


# Without "fit_length" the holder keeps its default scale of 1 on every axis.
func test_without_fit_length_scale_stays_one(t) -> void:
	var bridges: Array = [
		{"id": "fit_probe", "model": BRIDGE_MODEL, "pos": [0.0, 0.0, 0.0]},
	]
	var area := _make_area_with_bridges(t, bridges)
	var holder := _bridge_holder(t, area)
	if holder != null:
		t.assert_eq(holder.scale, Vector3.ONE, "no fit_length flag must leave the holder scale at 1")
	area.free()
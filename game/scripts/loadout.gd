class_name Loadout
extends RefCounted

var rod_id: String = ""
var line_id: String = ""
var tippet_id: String = ""
var fly_or_bait_id: String = ""


func _init(p_rod: String = "rod_bamboo_t1", p_line: String = "line_level_t1", p_tippet: String = "tippet_4x_t1", p_fly: String = "fly_kebari_t1") -> void:
	rod_id = p_rod
	line_id = p_line
	tippet_id = p_tippet
	fly_or_bait_id = p_fly


func to_dict() -> Dictionary:
	return {
		"rod_id": rod_id,
		"line_id": line_id,
		"tippet_id": tippet_id,
		"fly_or_bait_id": fly_or_bait_id,
	}


static func from_dict(d: Dictionary) -> Loadout:
	return Loadout.new(
		str(d.get("rod_id", "rod_bamboo_t1")),
		str(d.get("line_id", "line_level_t1")),
		str(d.get("tippet_id", "tippet_4x_t1")),
		str(d.get("fly_or_bait_id", "fly_kebari_t1"))
	)

class_name FishingNet
extends RefCounted


static func build_catch(species: Dictionary, fly_id: String, lane_id: String, size_ratio: float = 0.5) -> Dictionary:
	var min_cm: float = float(species.get("min_cm", 15.0))
	var max_cm: float = float(species.get("max_cm", 30.0))
	var r: float = clampf(size_ratio, 0.0, 1.0)
	var len_cm: float = snappedf(lerpf(min_cm, max_cm, r), 0.1)
	return {
		"species_id": str(species.get("id", "fish_iwana_t1")),
		"name": str(species.get("name", "Iwana Char")),
		"tier": int(species.get("tier", 1)),
		"length_cm": len_cm,
		"trophy": bool(species.get("trophy", false)),
		"fly_id": fly_id,
		"lane_id": lane_id,
	}

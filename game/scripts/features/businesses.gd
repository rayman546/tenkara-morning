extends RefCounted
# Data-driven businesses (business-framework job): one JSON record per
# business in data/businesses/<file>.json:
#   {id, title, keeper (data/npc/<id>.json id), area_id, panel, sells}
# panel is "shop" (the shared shop panel) or a res:// scene path whose scene
# implements open(id), close() and is_open(). A keeper's
# data/npc/<id>.json "shop_role" equals the business id, so the existing
# shop-role gates keep working untouched.
#
# No autoload and no class_name: callers preload this script and keep one
# instance (see area_base.gd / shop_panel.gd). Pure data access — nothing
# here touches the scene tree.

const BIZ_DIR := "res://data/businesses"

## Cache of business id -> record ("" results cached too), keyed "<dir>|<id>".
var _cache: Dictionary = {}


## Folder scan: every *.json in dir that parses to a Dictionary with a
## non-empty "id". Malformed or id-less files are skipped silently.
func load_all(dir: String = BIZ_DIR) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var d := DirAccess.open(dir)
	if d == null:
		return out
	d.list_dir_begin()
	var fname := d.get_next()
	while fname != "":
		if not d.current_is_dir() and fname.ends_with(".json"):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(fname)))
			if parsed is Dictionary:
				var biz := parsed as Dictionary
				if str(biz.get("id", "")) != "":
					out.append(biz)
		fname = d.get_next()
	d.list_dir_end()
	return out


## The business whose "id" is biz_id ({} when none). shop_role == business id.
func for_id(biz_id: String, dir: String = BIZ_DIR) -> Dictionary:
	var key := dir + "|" + biz_id
	if _cache.has(key):
		return _cache[key] as Dictionary
	var found: Dictionary = {}
	if biz_id != "":
		for biz in load_all(dir):
			if str(biz.get("id", "")) == biz_id:
				found = biz
				break
	_cache[key] = found
	return found


## The business run by an NPC (keeper == npc_id), {} when the NPC runs none.
func for_keeper(npc_id: String, dir: String = BIZ_DIR) -> Dictionary:
	for biz in load_all(dir):
		if str(biz.get("keeper", "")) == npc_id:
			return biz
	return {}


## Keeper ids of every business whose area_id is area_id (deduplicated,
## order = folder scan order). area_base spawns these next to the area's
## own npcs list, so adding a business edits no shared file.
func keepers_for_area(area_id: String, dir: String = BIZ_DIR) -> Array[String]:
	var out: Array[String] = []
	for biz in load_all(dir):
		if str(biz.get("area_id", "")) != area_id:
			continue
		var keeper := str(biz.get("keeper", ""))
		if keeper != "" and not out.has(keeper):
			out.append(keeper)
	return out
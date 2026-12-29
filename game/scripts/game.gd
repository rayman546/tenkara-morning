extends Node
# Global game singleton (autoload "Game"). Phase-1 foundations grow here.

## Emitted whenever an equipped slot changes through equip_item() (docs/design/
## 2026-12-18-gear-equip.md): the notebook, HUD and drawn rod all follow.
signal loadout_changed()

## Feature store (skeleton): static per-save sections, saved under "features".
const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
## Meal hooks (skeleton): static day-changed expiry + post-load re-apply.
const MealHooks := preload("res://game/scripts/features/meal_hooks.gd")
## Carry gear (skeleton): owned creels/vests re-applied after a load.
const CarryGear := preload("res://game/scripts/features/carry_gear.gd")

var tuning: Dictionary = {}
var loadouts: Array[Loadout] = []
var active_loadout_index: int = 0
var active_loadout: Loadout:
	get:
		if loadouts.is_empty():
			loadouts.append(Loadout.new())
			active_loadout_index = 0
		return loadouts[clampi(active_loadout_index, 0, loadouts.size() - 1)]

var money: int = 0
var owned_items: Array[String] = ["rod_bamboo_t1", "line_level_t1", "tippet_4x_t1", "fly_kebari_t1"]
var end_screen_reached: bool = false
var last_trophy_catch: Dictionary = {}
var free_play: bool = false
var journal: Dictionary = {}
var populations: Dictionary = {}
var current_area_id: String = ""
var current_area_data: Dictionary = {}
var assists: Dictionary = {"relaxed_cast": false, "show_tension_meter": true, "auto_strike": false}
var is_traveling: bool = false
## Set by a signpost with a "target_spawn" field before travel_to(): the next
## area's _spawn_angler() consumes it (and clears it) to place the angler.
var pending_spawn: Variant = null
## Persistent world seed (docs/design/2026-12-16-weather-core.md): created for
## new games, kept in the save; old saves without one get a fixed default
## (Save.migrate). Handed to Weather so the same save replays the same weather.
var world_seed: int = 0
## Set by apply_state(): a save was loaded in this process, so the next travel
## out of the title scene is a Continue (keep the save's seed), not a new game.
var _save_applied: bool = false
var _fade_layer: CanvasLayer = null
var _fade_rect: ColorRect = null


func _ready() -> void:
	tuning = DataLoader.load_tuning()
	# Saved master volume (pause-menu Volume row): apply at game start. gshot's
	# muting lives in Sfx.muted and is independent of the bus volume, so it keeps
	# working when a volume is applied here.
	GameSettings.apply_volume(GameSettings.volume())
	# Weather core: a new game gets a fresh world seed; apply_state() replaces
	# it with the save's seed on Continue.
	if world_seed == 0:
		_fresh_world_seed()
	else:
		_sync_weather_seed()
	# Fight gauge default (spec 3b, Topher 12-16): the minimal tension Arc is
	# ON by default; the pause menu cycles Arc / Full / Off in this same dict.
	if not tuning.has("fight_gauge"):
		tuning["fight_gauge"] = "arc"
	if loadouts.is_empty():
		loadouts.append(Loadout.new())
	sync_loadout_modifiers()
	# Meal hooks: wire the day-changed expiry once per process (autoload order
	# puts Modifiers/Clock before Game, so both nodes exist here).
	MealHooks.attach(get_tree().root.get_node_or_null("Clock"), get_tree().root.get_node_or_null("Modifiers"))
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_fade_rect)
	add_child(_fade_layer)
	# F1 playtest notes (dev builds only): capture frame, pin spots, save JSON + png.
	if DevNotes.enabled(OS.is_debug_build()):
		var notes_scene: PackedScene = load("res://game/ui/dev_notes.tscn")
		if notes_scene != null:
			add_child(notes_scene.instantiate())


func _sync_weather_seed() -> void:
	if get_tree() != null and get_tree().root.has_node("Weather"):
		get_tree().root.get_node("Weather").set_seed(world_seed)


## New-game seed: randomize world_seed and hand it to Weather.
func _fresh_world_seed() -> void:
	var seed_rng := RandomNumberGenerator.new()
	seed_rng.randomize()
	world_seed = seed_rng.randi()
	_sync_weather_seed()


## Writes the current state to save slot 0. Pure side effect on disk: does not
## move the player, change scenes or reset anything.
func autosave() -> bool:
	if get_tree() != null and get_tree().root.has_node("Save"):
		var save_node := get_tree().root.get_node("Save")
		return bool(save_node.call("write", save_node.DEFAULT_SLOT))
	return false


## Whether a scene change from -> to should autosave: not on empty source and
## never when leaving/entering the title scene (New Game/Continue/Quit must not
## overwrite the save).
static func should_autosave_travel(from_scene_path: String, to_scene_path: String) -> bool:
	if from_scene_path == "":
		return false
	if from_scene_path.ends_with("title.tscn"):
		return false
	if to_scene_path.ends_with("title.tscn"):
		return false
	return true


func travel_to(scene_path: String) -> void:
	if is_traveling:
		return
	_begin_travel(scene_path)
	is_traveling = true
	if _fade_rect != null and get_tree() != null:
		var tw_out := get_tree().create_tween()
		tw_out.tween_property(_fade_rect, "color:a", 1.0, 0.14)
		await tw_out.finished
	if get_tree() != null:
		if get_tree().root.has_node("Fishing"):
			get_tree().root.get_node("Fishing").reset()
		get_tree().change_scene_to_file(scene_path)
		await get_tree().process_frame
	if _fade_rect != null and get_tree() != null:
		var tw_in := get_tree().create_tween()
		tw_in.tween_property(_fade_rect, "color:a", 0.0, 0.14)
		await tw_in.finished
	is_traveling = false


## Shared travel side effects (world-seed rules + autosave) for both travel
## paths, extracted from travel_to() so travel_to_seamless() keeps them.
func _begin_travel(scene_path: String) -> void:
	var prev_path := ""
	if get_tree() != null and get_tree().current_scene != null:
		prev_path = get_tree().current_scene.scene_file_path
	# New game after a save was loaded earlier in this process: the title runs
	# apply_state (Continue) before its own travel_to, so the flag is set for
	# the Continue travel; a later title travel with the flag clear is a New
	# Game and must get a fresh world seed instead of the old save's.
	if prev_path.ends_with("title.tscn") and not _save_applied:
		_fresh_world_seed()
		FeatureStore.clear()
	_save_applied = false
	if should_autosave_travel(prev_path, scene_path):
		autosave()


## Seamless-edge travel (the walk-off edge guard and the E-at-signpost
## fallback): the scene swap rides the lazily attached TransitionManager's fade
## (ensure_instance attaches one on the tree root when missing, so an E before
## the guard's first _process tick or an area without exits still gets the TM
## path). travel_to()'s side effects (seed rules + autosave via _begin_travel)
## are kept and Game.pending_spawn is left for the caller to set (the walk-off
## path fills it from the exit's target_spawn). Travel is IGNORED while the TM
## is mid-fade, and is_traveling is held for the whole TM fade, so a second
## E/door/walk-off cannot double-travel. Falls back to the legacy travel_to()
## only when the tree is unavailable.
func travel_to_seamless(scene_path: String) -> void:
	if is_traveling:
		return
	if get_tree() == null:
		travel_to(scene_path)
		return
	var tm := TransitionManager.ensure_instance(get_tree())
	if tm == null:
		travel_to(scene_path)
		return
	if tm.is_transitioning:
		return # the TM fade owns the screen: this travel is ignored
	_begin_travel(scene_path)
	is_traveling = true
	if get_tree() != null and get_tree().root.has_node("Fishing"):
		get_tree().root.get_node("Fishing").reset()
	tm.fade_to_area({"scene": scene_path})
	# Hold is_traveling until the fade-in completes (the TM releases its own
	# is_transitioning guard on the same frame the fade-in tween ends).
	while is_instance_valid(tm) and tm.is_transitioning and get_tree() != null:
		await get_tree().process_frame
	is_traveling = false


var _species_cache: Array = []
var _species_by_id_cache: Dictionary = {}
var _species_tex_cache: Dictionary = {}
var _species_swim_cache: Dictionary = {}
var _item_tex_cache: Dictionary = {}


func _ensure_species_loaded() -> void:
	if not _species_cache.is_empty():
		return
	var d := DataLoader.load_dict("res://data/species.json", ["species"])
	for raw in d.get("species", []):
		if typeof(raw) == TYPE_DICTIONARY:
			var sp := (raw as Dictionary).duplicate(true)
			_species_cache.append(sp)
			_species_by_id_cache[str(sp.get("id", ""))] = sp


func get_species_list() -> Array:
	_ensure_species_loaded()
	return _species_cache.duplicate(true)


func get_species_data(species_id: String) -> Dictionary:
	_ensure_species_loaded()
	return (_species_by_id_cache.get(species_id, {}) as Dictionary).duplicate(true)


func get_species_texture(species_id: String) -> Texture2D:
	if _species_tex_cache.has(species_id):
		return _species_tex_cache[species_id] as Texture2D
	var sp := get_species_data(species_id)
	var path := str(sp.get("sprite", ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	if tex != null:
		_species_tex_cache[species_id] = tex
	return tex


## Swim-loop data for a species: {"frames": Array[Texture2D] (each 176x104),
## "fps": float}, sliced from res://game/assets/fish/swim/<id>_swim.png. {}
## when the species has no swim strip. Cached per id (same Array instance).
func get_species_swim(species_id: String) -> Dictionary:
	if _species_swim_cache.has(species_id):
		return _species_swim_cache[species_id]
	var result: Dictionary = {}
	var base := "res://game/assets/fish/swim/%s_swim" % species_id
	var json_path := base + ".json"
	var png_path := base + ".png"
	if ResourceLoader.exists(json_path) and ResourceLoader.exists(png_path):
		var f := FileAccess.open(json_path, FileAccess.READ)
		if f != null:
			var spec: Variant = JSON.parse_string(f.get_as_text())
			if spec is Dictionary:
				var strip := load(png_path) as Texture2D
				if strip != null:
					var fw: int = int((spec as Dictionary).get("frame_w", 176))
					var fh: int = int((spec as Dictionary).get("frame_h", 104))
					var n: int = int((spec as Dictionary).get("frames", 0))
					var frames: Array[Texture2D] = []
					for i in n:
						var at := AtlasTexture.new()
						at.atlas = strip
						at.region = Rect2(float(i * fw), 0.0, float(fw), float(fh))
						frames.append(at)
					result = {"frames": frames, "fps": float((spec as Dictionary).get("fps", 10.0))}
	_species_swim_cache[species_id] = result
	return result


func get_item_texture(item_id: String) -> Texture2D:
	if item_id == "":
		return null
	if _item_tex_cache.has(item_id):
		return _item_tex_cache[item_id] as Texture2D
	if get_tree() == null or not get_tree().root.has_node("Registry"):
		return null
	var item: Dictionary = get_tree().root.get_node("Registry").get_item(item_id)
	var path := str(item.get("icon", ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	if tex != null:
		_item_tex_cache[item_id] = tex
	return tex


func load_area(area_id: String) -> Dictionary:
	current_area_id = area_id
	current_area_data = DataLoader.load_area(area_id)
	SceneLook.set_area_look(current_area_data.get("look", {}))
	# Living world: entering an area anchors the ecology drift (frozen while
	# present; away days apply on the next entry).
	if get_tree() != null and get_tree().root.has_node("Ecology"):
		var eco := get_tree().root.get_node("Ecology")
		if eco.has_method("set_present_area"):
			eco.set_present_area(area_id)
	return current_area_data


## Scene path for an area id: the area's own scene when it exists, else Cedar Town.
func scene_path_for_area(area_id: String) -> String:
	if area_id != "" and ResourceLoader.exists("res://game/scenes/%s.tscn" % area_id):
		return "res://game/scenes/%s.tscn" % area_id
	return "res://game/scenes/town.tscn"


func serialize_state() -> Dictionary:
	var lo_dicts: Array = []
	for lo in loadouts:
		lo_dicts.append(lo.to_dict())
	var clk_dict := {}
	if get_tree().root.has_node("Clock"):
		clk_dict = get_tree().root.get_node("Clock").to_dict()
	var version := 2
	if get_tree() != null and get_tree().root.has_node("Save"):
		version = int(get_tree().root.get_node("Save").CURRENT_VERSION)
	var state := {
		"version": version,
		"world_seed": world_seed,
		"money": money,
		"owned_items": owned_items.duplicate(),
		"loadouts": lo_dicts,
		"active_loadout_index": active_loadout_index,
		"journal": journal.duplicate(true),
		"populations": populations.duplicate(true),
		"assists": assists.duplicate(true),
		"features": FeatureStore.to_dict(),
		"clock": clk_dict,
		"area_id": current_area_id if current_area_id != "" else "town",
	}
	if get_tree() != null and get_tree().root.has_node("Creel"):
		state["creel"] = (get_tree().root.get_node("Creel") as Node).call("items")
	if get_tree() != null and get_tree().root.has_node("Ecology"):
		state["ecology"] = get_tree().root.get_node("Ecology").to_dict()
	if get_tree() != null and get_tree().root.has_node("Economy"):
		state["economy"] = get_tree().root.get_node("Economy").to_dict()
	if get_tree() != null and get_tree().root.has_node("Weather"):
		state["weather"] = get_tree().root.get_node("Weather").to_dict()
	if get_tree() != null and get_tree().current_scene != null and get_tree().current_scene.has_node("Angler"):
		var p: Vector3 = get_tree().current_scene.get_node("Angler").global_position
		state["angler_pos"] = [p.x, p.y, p.z]
	return state


func apply_state(d: Dictionary) -> void:
	_save_applied = true
	var m := d
	if get_tree().root.has_node("Save"):
		m = get_tree().root.get_node("Save").migrate(d)
	# Feature store: restore the save's sections; old saves without the key
	# start this session cleared.
	if m.has("features") and typeof(m["features"]) == TYPE_DICTIONARY:
		FeatureStore.from_dict(m["features"] as Dictionary)
	else:
		FeatureStore.clear()
	# Meal hooks: re-apply the stored meal record now (the Modifiers node starts
	# empty on a load); idempotent attach keeps the day_changed wiring alive.
	MealHooks.attach(get_tree().root.get_node_or_null("Clock"), get_tree().root.get_node_or_null("Modifiers"))
	MealHooks.restore_after_load()
	var saved_area := str(m.get("area_id", ""))
	if saved_area != "":
		current_area_id = saved_area
	if m.has("angler_pos") and typeof(m["angler_pos"]) == TYPE_ARRAY and (m["angler_pos"] as Array).size() == 3:
		var ap: Array = m["angler_pos"]
		pending_spawn = Vector3(float(ap[0]), float(ap[1]), float(ap[2]))
	money = int(m.get("money", 0))
	if m.has("world_seed"):
		world_seed = int(m["world_seed"])
	_sync_weather_seed()
	if get_tree().root.has_node("Weather") and m.has("weather") and typeof(m["weather"]) == TYPE_DICTIONARY and not (m["weather"] as Dictionary).is_empty():
		get_tree().root.get_node("Weather").from_dict(m["weather"] as Dictionary)
	if m.has("owned_items"):
		owned_items.clear()
		for oid in m["owned_items"]:
			owned_items.append(str(oid))
	# Carry gear: re-apply owned creels/vests now, like MealHooks above (the
	# Modifiers node starts empty on a load).
	var mods: Node = get_tree().root.get_node_or_null("Modifiers")
	if mods != null:
		CarryGear.restore_after_load(mods, owned_items)
	# Creel contents: the save is the only source of truth for the net (a save
	# without the key means the creel was empty when it was written).
	if get_tree().root.has_node("Creel"):
		var creel_node := get_tree().root.get_node("Creel")
		creel_node.call("clear")
		for raw in m.get("creel", []):
			if typeof(raw) == TYPE_DICTIONARY:
				creel_node.call("add", (raw as Dictionary).duplicate(true))
	loadouts.clear()
	for raw in m.get("loadouts", []):
		if typeof(raw) == TYPE_DICTIONARY:
			loadouts.append(Loadout.from_dict(raw as Dictionary))
	if loadouts.is_empty():
		loadouts.append(Loadout.new())
	active_loadout_index = clampi(int(m.get("active_loadout_index", 0)), 0, loadouts.size() - 1)
	journal = (m.get("journal", {}) as Dictionary).duplicate(true)
	populations = (m.get("populations", {}) as Dictionary).duplicate(true)
	if get_tree().root.has_node("Ecology"):
		var eco := get_tree().root.get_node("Ecology")
		if m.has("ecology") and typeof(m["ecology"]) == TYPE_DICTIONARY and not (m["ecology"] as Dictionary).is_empty():
			eco.from_dict(m["ecology"] as Dictionary)
		else:
			# v1 saves carry no ecology blob: stocks fall back to the starting defaults.
			eco.reset()
	if get_tree().root.has_node("Economy"):
		var eco_blob: Variant = m.get("economy", {})
		if typeof(eco_blob) != TYPE_DICTIONARY:
			eco_blob = {}
		get_tree().root.get_node("Economy").from_dict(eco_blob)
	assists = {"relaxed_cast": false, "show_tension_meter": true, "auto_strike": false}
	if m.has("assists") and typeof(m["assists"]) == TYPE_DICTIONARY:
		for k in (m["assists"] as Dictionary).keys():
			assists[k] = m["assists"][k]
	if get_tree().root.has_node("Clock") and m.has("clock"):
		get_tree().root.get_node("Clock").from_dict(m["clock"] as Dictionary)
	sync_loadout_modifiers()


## The one equip path (docs/design/2026-12-18-gear-equip.md): refuses items you
## do not own, non-equippable types, and anything while Fishing is not IDLE;
## sets the slot by item type, syncs the modifiers for EVERY slot change (rod,
## line, tippet and fly) and emits loadout_changed only when the target slot
## actually changes (re-equipping the already-equipped item is a no-op).
func equip_item(item_id: String) -> Dictionary:
	if get_tree() == null:
		return {"ok": false, "message": "Reel in first."}
	if get_tree().root.has_node("Fishing"):
		var f_state := str(get_tree().root.get_node("Fishing").get("state"))
		if f_state != "IDLE":
			return {"ok": false, "message": "Reel in first."}
	var reg := get_tree().root.get_node_or_null("Registry")
	if reg == null:
		return {"ok": false, "message": "Reel in first."}
	if not owned_items.has(item_id):
		return {"ok": false, "message": "You don't own that yet."}
	var item: Dictionary = reg.get_item(item_id)
	if item.is_empty():
		return {"ok": false, "message": "Item not found."}
	var prev_id: String
	match str(item.get("type", "")):
		"rod":
			prev_id = active_loadout.rod_id
			active_loadout.rod_id = item_id
		"line":
			prev_id = active_loadout.line_id
			active_loadout.line_id = item_id
		"tippet":
			prev_id = active_loadout.tippet_id
			active_loadout.tippet_id = item_id
		"fly":
			prev_id = active_loadout.fly_or_bait_id
			active_loadout.fly_or_bait_id = item_id
		_:
			return {"ok": false, "message": "That can't be equipped."}
	sync_loadout_modifiers()
	# Only announce real changes: re-equipping the already-equipped item must
	# not fire loadout_changed.
	if prev_id != item_id:
		loadout_changed.emit()
	return {"ok": true, "message": "Equipped %s." % str(item.get("name", item_id))}


func sync_loadout_modifiers() -> void:
	if get_tree() == null or not get_tree().root.has_node("Modifiers") or not get_tree().root.has_node("Registry"):
		return
	var mods := get_tree().root.get_node("Modifiers")
	var reg := get_tree().root.get_node("Registry")
	mods.remove("equip_rod")
	mods.remove("equip_line")
	var rod: Dictionary = reg.get_item(active_loadout.rod_id)
	var line: Dictionary = reg.get_item(active_loadout.line_id)
	var rod_len := float(rod.get("length_m", float(tuning.get("default_rod_length_m", 3.3))))
	var line_len := float(line.get("length_m", float(tuning.get("default_line_length_m", 3.0))))
	mods.add("equip_rod", "rod_length_m", "add", rod_len)
	mods.add("equip_line", "line_length_m", "add", line_len)


func open_ask_panel(npc_id: String) -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("set_talking_npc"):
		scene.call("set_talking_npc", npc_id)
	if scene != null and scene.has_node("AskPanel"):
		scene.get_node("AskPanel").call("open_for", npc_id)


func ask_npc(npc_id: String, text: String) -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("set_talking_npc"):
		scene.call("set_talking_npc", npc_id)
	if scene != null and scene.has_node("AskPanel"):
		var ap := scene.get_node("AskPanel")
		ap.call("open_for", npc_id)
		ap.call("submit_question", text)


func lane_display_name(lane_id: String) -> String:
	if lane_id == "":
		return "-"
	for raw in current_area_data.get("lanes", []):
		if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("id", "")) == lane_id:
			return str((raw as Dictionary).get("name", lane_id.replace("_", " ").capitalize()))
	return lane_id.replace("_", " ").capitalize()


func open_shop() -> void:
	var scene := get_tree().current_scene
	if scene != null and scene.has_node("ShopPanel"):
		scene.get_node("ShopPanel").call("open")


func show_end_screen(trophy_fish: Dictionary = {}) -> void:
	end_screen_reached = true
	last_trophy_catch = trophy_fish.duplicate(true)
	var scene := get_tree().current_scene
	if scene != null and scene.has_node("EndScreen"):
		scene.get_node("EndScreen").call("open_with", trophy_fish)


func is_trophy_active(area_id: String, season_id: String, hour: float) -> bool:
	var area: Dictionary = DataLoader.load_area(area_id)
	var trophy: Dictionary = area.get("trophy", {})
	if trophy.is_empty():
		return false
	if trophy.has("seasons"):
		var s_arr: Array = trophy["seasons"]
		if not s_arr.has(season_id):
			return false
	elif str(trophy.get("season_id", "")) != season_id:
		return false
	var s_hr := float(trophy.get("start_hour", 0.0))
	var e_hr := float(trophy.get("end_hour", 24.0))
	return hour >= s_hr and hour <= e_hr


func set_season(season_id: String) -> void:
	if get_tree().root.has_node("Clock"):
		var clk := get_tree().root.get_node("Clock")
		clk.season_id = season_id
		clk.season_index = 1 if season_id == "autumn" else 0
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("apply_season_palette"):
		scene.call("apply_season_palette")


func autoplay(area_id: String, seed_val: int = 1, policy: String = "balanced") -> Dictionary:
	return Autoplay.run(area_id, seed_val, policy)


func debug_fps() -> Dictionary:
	return {"fps": Engine.get_frames_per_second(), "frames": Engine.get_frames_drawn(), "process_frames": Engine.get_process_frames(), "msec": Time.get_ticks_msec()}


func state_summary() -> Dictionary:
	var scene := get_tree().current_scene
	var scene_name: String = str(scene.name) if scene != null else ""
	var angler_pos := []
	if scene != null and scene.has_node("Angler"):
		var angler_node := scene.get_node("Angler") as Node3D
		if angler_node != null:
			var p: Vector3 = angler_node.global_position
			angler_pos = [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]
	var season := ""
	var hour := 0.0
	if get_tree().root.has_node("Clock"):
		var clk := get_tree().root.get_node("Clock")
		season = clk.season_id
		hour = snappedf(clk.hour, 0.01)
	var weather_id := ""
	var snow_cover := 0.0
	if get_tree().root.has_node("Weather"):
		var wn := get_tree().root.get_node("Weather")
		weather_id = str(wn.current_id())
		snow_cover = snappedf(float(wn.get("snow_cover")), 0.01)
	var fishing_state := ""
	var tension := 0.0
	if get_tree().root.has_node("Fishing"):
		var f := get_tree().root.get_node("Fishing")
		fishing_state = f.get_state()
		tension = snappedf(f.get_tension(), 0.01)
	return {
		"scene": scene_name,
		"area_id": current_area_id,
		"season_id": season,
		"hour": hour,
		"angler_pos": angler_pos,
		"fishing_state": fishing_state,
		"tension": tension,
		"weather": weather_id,
		"snow_cover": snow_cover,
		"frame": Engine.get_frames_drawn(),
	}

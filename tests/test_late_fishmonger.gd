extends RefCounted
# Late-night fishmonger (DESIGN.md "Late-night fishmonger"): one business in
# Cedar Town that buys fish ONLY while Hana's market is shut, pays LESS than
# Hana (a data multiplier, never below 1 coin per fish), and stays hidden
# behind a museum unlock whose species count lives in DATA. New APIs are
# reached dynamically so a missing method FAILS instead of raising. Every
# mutation (FeatureStore, Clock, Creel, Economy lists) is backed up and
# restored so the full suite stays order-free.

const BIZ_PATH := "res://data/businesses/keeper_night.json"
const NPC_PATH := "res://data/npc/keeper_night.json"
const NM_PATH := "res://game/scripts/features/night_market.gd"
const FS_PATH := "res://game/scripts/features/feature_store.gd"
const SHOP_SCENE := "res://game/ui/shop_panel.tscn"
const NPC_DIR := "res://data/npc"

const FeatureStoreScript := preload("res://game/scripts/features/feature_store.gd")


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node_or_null(node_name)


func _json(t, path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		t.assert_true(false, "%s must exist" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		t.assert_true(false, "%s must parse to a JSON object" % path)
		return {}
	return parsed as Dictionary


## The NightMarket helper instance (dynamic: a missing script fails, not errors).
func _nm(t) -> RefCounted:
	var s := load(NM_PATH) as GDScript
	if s == null:
		t.assert_true(false, "%s must load" % NM_PATH)
		return null
	var inst: RefCounted = s.new()
	if inst == null:
		t.assert_true(false, "%s must instantiate" % NM_PATH)
		return null
	return inst


## The market-open window from Hana's data (the same rule Economy uses),
## re-derived here from the record so the test never trusts the code twice.
func _window_from_data() -> Dictionary:
	var d := _json(self, "res://data/npc/fishmonger.json")
	var mh: Variant = d.get("market_hours", null)
	if mh is Dictionary and (mh as Dictionary).has("open") and (mh as Dictionary).has("close"):
		return {"open": float((mh as Dictionary)["open"]), "close": float((mh as Dictionary)["close"])}
	return {"open": 6.0, "close": 19.0}


func _in_window(hour: float, win: Dictionary) -> bool:
	var o := float(win["open"])
	var c := float(win["close"])
	if o <= c:
		return hour >= o and hour < c
	return hour >= o or hour < c


func _feature_backup() -> Dictionary:
	return FeatureStoreScript.to_dict()


func _restore_features(saved: Dictionary) -> void:
	FeatureStoreScript.from_dict(saved)


## Write n fake donated species into the live museum section (placeholder
## ids; the count is what the unlock gate reads).
func _seed_museum_donations(n: int) -> void:
	var by: Dictionary = {}
	for i in n:
		by["fake_species_%d" % i] = {"best_cm": 10.0}
	FeatureStoreScript.section("museum")["by_species"] = by


# --- 1. The business record: sell-only, town, with a data unlock + discount ---

func test_business_record(t) -> void:
	var biz := _json(t, BIZ_PATH)
	if biz.is_empty():
		return
	var biz_id := str(biz.get("id", ""))
	t.assert_eq(biz_id, "keeper_night", "business id")
	t.assert_eq(str(biz.get("keeper", "")), "keeper_night", "keeper id")
	t.assert_eq(str(biz.get("area_id", "")), "town", "the night market is a town business")
	t.assert_eq(str(biz.get("panel", "shop")), "shop", "panel must be the shared shop panel")
	t.assert_true(biz.get("sells") is Array and (biz.get("sells") as Array).is_empty(),
			"the night market sells nothing: an empty sells list (sell-only counter)")
	var mult: Variant = biz.get("price_multiplier", null)
	t.assert_true(mult is float or mult is int, "price_multiplier must be a number in data")
	var mv := float(mult) if mult != null else 0.0
	t.assert_true(mv > 0.0 and mv < 1.0,
			"the night market must pay LESS than Hana (0 < multiplier < 1, got %.3f)" % mv)
	var unlock: Variant = biz.get("unlock", null)
	t.assert_true(unlock is Dictionary, "the business must carry an unlock record in data")
	var count: Variant = (unlock as Dictionary).get("museum_species", null) if unlock is Dictionary else null
	t.assert_true(count is int or count is float, "unlock.museum_species must be a number")
	t.assert_true(int(count) >= 1, "the unlock count must be at least 1 species (placeholder: 6)")


# --- 2. The keeper NPC: distinct voice, reused sprite, shop_role == business id ---

func test_npc_record_voice_and_sprite(t) -> void:
	var biz := _json(t, BIZ_PATH)
	var npc := _json(t, NPC_PATH)
	if npc.is_empty():
		return
	t.assert_eq(str(npc.get("shop_role", "")), str(biz.get("id", "keeper_night")),
			"shop_role must equal the business id")
	var voice := str(npc.get("voice", ""))
	t.assert_true(voice != "", "the keeper needs a non-empty voice")
	# Distinct: no other data/npc record may use it.
	var dir := DirAccess.open(NPC_DIR)
	if dir != null:
		dir.list_dir_begin()
		var fname := dir.get_next()
		while fname != "":
			if not dir.current_is_dir() and fname.ends_with(".json"):
				var path := NPC_DIR.path_join(fname)
				if path != NPC_PATH:
					var other := _json(t, path)
					t.assert_true(str(other.get("voice", "")) != voice,
							"voice '%s' is already used by %s" % [voice, path])
			fname = dir.get_next()
		dir.list_dir_end()
	# Reuse an existing sprite: the character record must already ship.
	var sprite := str(npc.get("character_sprite", ""))
	t.assert_true(sprite != "", "the keeper needs a character_sprite")
	t.assert_true(FileAccess.file_exists("res://data/characters/%s.json" % sprite),
			"character_sprite '%s' must be an existing sprite record" % sprite)
	t.assert_true(FileAccess.file_exists("res://data/characters/%s.json" % "fishmonger")
			and sprite == "fishmonger",
			"the job reuses an existing sprite (fishmonger)")


# --- 3. The unlock gate reads its threshold from data and the museum state ---

func test_unlock_gate_reads_data(t) -> void:
	var nm := _nm(t)
	if nm == null:
		return
	if not nm.has_method("unlock_species_count") or not nm.has_method("is_unlocked"):
		t.assert_true(false, "NightMarket must expose unlock_species_count() and is_unlocked()")
		return
	var biz := _json(t, BIZ_PATH)
	var want := int((biz.get("unlock", {}) as Dictionary).get("museum_species", 0))
	t.assert_eq(int(nm.call("unlock_species_count")), want,
			"unlock_species_count() must read the data count (%d)" % want)
	var saved := _feature_backup()
	_restore_features(saved)  # wipes every section: a clean museum
	t.assert_true(not bool(nm.call("is_unlocked")),
			"the night market must stay locked with zero donated species")
	_seed_museum_donations(want - 1)
	t.assert_true(not bool(nm.call("is_unlocked")),
			"one species short of the data count must stay locked")
	_seed_museum_donations(want)
	t.assert_true(bool(nm.call("is_unlocked")),
			"reaching the data count must unlock the night market")
	_restore_features(saved)


# --- 4. Open exactly when Hana is closed (the complement of her window) ---

func test_open_only_when_market_closed(t) -> void:
	var nm := _nm(t)
	if nm == null:
		return
	if not nm.has_method("is_open"):
		t.assert_true(false, "NightMarket must expose is_open(hour)")
		return
	var win := _window_from_data()
	for hour in [4.0, float(win["open"]), 12.0, float(win["close"]) - 0.5,
			float(win["close"]), 23.5]:
		var want_open: bool = not _in_window(hour, win)
		t.assert_eq(bool(nm.call("is_open", hour)), want_open,
				"NightMarket.is_open(%.1f) must be the complement of Hana's window %s" % [hour, str(win)])


# --- 5. Economy pays the data multiplier when the night counter sells ---

func test_sell_all_creel_price_multiplier(t) -> void:
	var eco := _autoload("Economy")
	var cr := _autoload("Creel")
	t.assert_true(eco != null and cr != null, "Economy and Creel autoloads must exist")
	if eco == null or cr == null:
		return
	if not eco.has_method("sell_all_creel"):
		t.assert_true(false, "Economy must expose sell_all_creel()")
		return
	var saved_creel: Array = (cr.call("items") as Array).duplicate(true)
	var saved_sold: Array = (eco.get("sold_today") as Array).duplicate()
	var fish := {"species_id": "iwana", "name": "Test Iwana", "tier": 1,
			"length_cm": 15.0, "trophy": false}
	cr.call("clear")
	t.assert_true(bool(cr.call("add", fish)), "setup: creel must take the sample fish")
	var full := int(eco.call("sell_all_creel"))
	t.assert_eq(full, int(eco.call("sell_price", fish)),
			"the default multiplier (1.0) must pay exactly the market price")
	cr.call("clear")
	t.assert_true(bool(cr.call("add", fish)), "setup: creel must take the sample fish again")
	var biz := _json(t, BIZ_PATH)
	var mult := float(biz.get("price_multiplier", 0.5))
	var half := int(eco.call("sell_all_creel", mult))
	t.assert_eq(half, maxi(1, int(roundf(float(eco.call("sell_price", fish)) * mult))),
			"selling with the night multiplier must pay the discounted price (>= 1 coin)")
	t.assert_true(half < full, "the night multiplier must pay less than Hana's price")
	t.assert_eq(int(cr.call("count")), 0, "sell_all_creel must empty the creel")
	cr.call("clear")
	for raw in saved_creel:
		cr.call("add", raw as Dictionary)
	eco.set("sold_today", saved_sold)


# --- 6. The shared panel: locked message, night hours, night prices ---

func test_shop_panel_night_counter(t) -> void:
	var scene := load(SHOP_SCENE) as PackedScene
	if scene == null:
		t.assert_true(false, "%s must load" % SHOP_SCENE)
		return
	var panel := scene.instantiate()
	if panel == null:
		t.assert_true(false, "shop panel must instantiate")
		return
	_root().add_child(panel)
	var biz := _json(t, BIZ_PATH)
	var biz_id := str(biz.get("id", "keeper_night"))
	var saved := _feature_backup()
	var saved_hour := 6.5
	var clk := _autoload("Clock")
	if clk != null:
		saved_hour = float(clk.get("hour"))
	var msg := panel.get_node_or_null("ShopBox/VBox/MessageLabel") as Label
	var sell_btn := panel.get_node_or_null("ShopBox/VBox/Body/LeftCol/SellRow/SellButton") as Button
	var title := panel.get_node_or_null("ShopBox/VBox/Header/TitleLabel") as Label
	t.assert_true(msg != null and sell_btn != null and title != null, "panel nodes must exist")
	# Locked (fresh store): the panel still opens (the town smoke path) but
	# shows the unlock line and keeps the sell button greyed.
	FeatureStoreScript.clear()
	panel.call("open_business", biz_id)
	t.assert_true(bool(panel.call("is_open")), "the night counter must open (smoke-safe)")
	t.assert_eq(str(title.text), str(biz.get("title", "")), "the record's title rides the panel")
	t.assert_true(not bool(panel.call("_market_open")), "locked: the counter must be shut")
	t.assert_true(sell_btn.disabled, "locked: the sell button must be disabled")
	t.assert_true(str(msg.text).contains("museum"),
			"locked: the message must point at the museum unlock (got '%s')" % str(msg.text))
	# Unlocked, deep night: open; while Hana trades: shut again.
	_seed_museum_donations(int(biz.get("unlock", {}).get("museum_species", 6)))
	if clk != null:
		clk.set("hour", 23.0)
	panel.call("refresh")
	t.assert_true(bool(panel.call("_market_open")), "unlocked at night: the counter must trade")
	t.assert_true(not sell_btn.disabled, "unlocked at night: the sell button must work")
	if clk != null:
		clk.set("hour", 10.0)  # Hana's market is open: the night stall waits
	panel.call("refresh")
	t.assert_true(not bool(panel.call("_market_open")),
			"while Hana trades, the night market must stay shut")
	# Restore everything this test touched.
	panel.call("close")
	_root().remove_child(panel)
	panel.free()
	if clk != null:
		clk.set("hour", saved_hour)
	_restore_features(saved)
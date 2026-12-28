extends CanvasLayer

@onready var _top_left_panel: PanelContainer = $TopLeftPanel
@onready var _top_right_panel: PanelContainer = $TopRightPanel
@onready var _status_label: Label = $TopLeftPanel/HBox/StatusLabel
@onready var _coin_label: Label = $TopLeftPanel/HBox/CoinLabel
@onready var _season_icon: TextureRect = $TopRightPanel/HBox/SeasonIcon
@onready var _time_icon: TextureRect = $TopRightPanel/HBox/TimeIcon
@onready var _weather_icon: TextureRect = get_node_or_null("TopRightPanel/HBox/WeatherIcon") as TextureRect
@onready var _time_label: Label = $TopRightPanel/HBox/TimeLabel
@onready var _creel_label: Label = $TopRightPanel/HBox/CreelLabel
@onready var _world_label: Label = $TopRightPanel/HBox/WorldLabel
@onready var _rise_banner: PanelContainer = $RiseBanner
@onready var _fight_panel: PanelContainer = $FightPanel
@onready var _struggle_track: Control = $FightPanel/VBox/StruggleTrack
@onready var _track_bg: ColorRect = $FightPanel/VBox/StruggleTrack/TrackBg
@onready var _track_center_tick: ColorRect = $FightPanel/VBox/StruggleTrack/CenterTick
@onready var _track_fish_marker: ColorRect = $FightPanel/VBox/StruggleTrack/FishMarker
@onready var _track_rod_marker: ColorRect = $FightPanel/VBox/StruggleTrack/RodMarker
@onready var _tension_bar: ProgressBar = $FightPanel/VBox/TensionBar
@onready var _stamina_bar: ProgressBar = $FightPanel/VBox/StaminaBar
@onready var _line_label: Label = $FightPanel/VBox/LineLabel
@onready var _line_bar: ProgressBar = $FightPanel/VBox/LineBar
@onready var _catch_panel: PanelContainer = $CatchPanel
@onready var _catch_sprite: SwimIcon = $CatchPanel/VBox/FishSprite
@onready var _catch_label: Label = $CatchPanel/VBox/CatchLabel
@onready var _catch_price_label: Label = $CatchPanel/VBox/PriceLabel
@onready var _notice_panel: PanelContainer = get_node_or_null("NoticePanel") as PanelContainer
@onready var _notice_label: Label = get_node_or_null("NoticePanel/Label") as Label
## Persistent spook hint: stays up for the WHOLE spook window during the
## fishing states (CASTING/DRIFTING), where the IDLE-only NoticePanel never
## shows and the transient subtitle would vanish long before recovery.
@onready var _spook_hint_panel: PanelContainer = get_node_or_null("SpookHintPanel") as PanelContainer
@onready var _spook_hint_label: Label = get_node_or_null("SpookHintPanel/Label") as Label
@onready var _hint_panel: PanelContainer = get_node_or_null("ContextHintPanel") as PanelContainer
@onready var _hint_notebook_icon: TextureRect = get_node_or_null("ContextHintPanel/HBox/NotebookIcon") as TextureRect
@onready var _hint_label: Label = get_node_or_null("ContextHintPanel/HBox/Label") as Label
@onready var _hatch_popup: PanelContainer = get_node_or_null("HatchPopup") as PanelContainer
@onready var _hatch_row: HBoxContainer = get_node_or_null("HatchPopup/VBox/HatchRow") as HBoxContainer
@onready var _tip_gauge: PanelContainer = get_node_or_null("RodTipGauge") as PanelContainer
@onready var _tip_gauge_track: Control = get_node_or_null("RodTipGauge/Track") as Control
@onready var _tip_gauge_zone: ColorRect = get_node_or_null("RodTipGauge/Track/SweetZone") as ColorRect
@onready var _tip_gauge_marker: ColorRect = get_node_or_null("RodTipGauge/Track/TipMarker") as ColorRect
@onready var _tension_arc: Control = get_node_or_null("TensionArc") as Control

# Cache counters for the hot-path caching in refresh() (observable by tests).
var _status_writes: int = 0
var _hatch_resolves: int = 0

# Cached inputs for the status label (no per-frame string work while unchanged).
var _status_cache_ready: bool = false
var _status_cache_state: String = ""
var _status_cache_lane: String = ""
var _status_cache_fly: String = ""
var _status_cache_area: int = 0
# Cached coins, clock time/season, creel and hatch label inputs.
var _coin_cache: int = -1
var _season_cache: String = ""
var _time_cache_minute: int = -1
var _time_icon_ready: bool = false
var _time_is_day_cache: bool = false
## Weather icon: keyed on Weather.current_id() so refresh() re-loads the
## texture only when the weather id changes ("__unset__" forces first paint).
var _weather_icon_cache: String = "__unset__"
var _creel_cache_count: int = -1
var _creel_cache_cap: int = -1
var _hatch_cache_area: String = ""
var _hatch_cache_season: String = ""
var _hatch_cache_minute: int = -1
# Cached inputs for the top-bar relayout (hud-coins): viewport width plus
# every label text that feeds the panel widths. refresh() runs every frame, so
# the layout only re-runs when one of these changed.
var _topbar_cache_ready: bool = false
var _topbar_cache_w: int = -1
var _topbar_cache_status: String = ""
var _topbar_cache_world: String = ""
var _topbar_cache_coin: String = ""
var _topbar_cache_time: String = ""
var _topbar_cache_creel: String = ""
## Sentinel, not "": a caught fish with an empty species_id must still
## re-run set_species() so the previous fish's texture is not kept visible.
var _catch_species_cache: String = "__unset__"
## Last text painted into the spook hint: refresh() runs every frame, so the
## label write and the visibility flip only happen when the reason changed.
var _spook_hint_cache: String = "__unset__"

var _hatch_popup_timer: float = 0.0
var _tex_spring: Texture2D = null
var _tex_autumn: Texture2D = null
var _tex_sunrise: Texture2D = null
var _tex_moon: Texture2D = null
var _tex_notebook: Texture2D = null


func _ready() -> void:
	_tex_spring = load("res://game/assets/ui/icon_spring.png") as Texture2D
	_tex_autumn = load("res://game/assets/ui/icon_autumn.png") as Texture2D
	_tex_sunrise = load("res://game/assets/ui/icon_sunrise.png") as Texture2D
	_tex_moon = load("res://game/assets/ui/icon_moon.png") as Texture2D
	_tex_notebook = load("res://game/assets/ui/icon_notebook.png") as Texture2D
	if _hint_notebook_icon != null:
		_hint_notebook_icon.texture = _tex_notebook

	var kbtn := get_node_or_null("CatchPanel/VBox/Buttons/KeepButton") as Button
	if kbtn != null:
		kbtn.pressed.connect(func() -> void:
			if get_tree().root.has_node("Fishing"):
				get_tree().root.get_node("Fishing").resolve_catch(true)
		)
	var rbtn := get_node_or_null("CatchPanel/VBox/Buttons/ReleaseButton") as Button
	if rbtn != null:
		rbtn.pressed.connect(func() -> void:
			if get_tree().root.has_node("Fishing"):
				get_tree().root.get_node("Fishing").resolve_catch(false)
		)
	var h := get_tree().root.get_node_or_null("Hatch") if get_tree() != null else null
	if h != null and h.has_signal("hatch_inspected"):
		h.connect("hatch_inspected", Callable(self, "_on_hatch_inspected"))


func _on_hatch_inspected(insect_ids: Array) -> void:
	if _hatch_popup == null or _hatch_row == null:
		return
	for ch in _hatch_row.get_children():
		_hatch_row.remove_child(ch)
		ch.queue_free()
	var h := get_tree().root.get_node_or_null("Hatch") if get_tree() != null else null
	if insect_ids.is_empty() or h == null:
		var none_lbl := Label.new()
		none_lbl.theme_type_variation = &"DarkLabel"
		none_lbl.text = "No active hatch right now."
		_hatch_row.add_child(none_lbl)
	else:
		for raw_id in insect_ids:
			var iid := str(raw_id)
			var card := VBoxContainer.new()
			var tex: Texture2D = h.insect_texture(iid)
			var icon := TextureRect.new()
			icon.name = "Icon"
			icon.texture = tex
			icon.custom_minimum_size = tex.get_size() if tex != null else Vector2(160, 112)
			icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			card.add_child(icon)
			var lbl := Label.new()
			lbl.theme_type_variation = &"DarkLabel"
			lbl.text = h.insect_name(iid)
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			card.add_child(lbl)
			_hatch_row.add_child(card)
	_hatch_popup.visible = true
	_hatch_popup_timer = 4.0


func set_context_hint(text: String) -> void:
	if _hint_panel == null or _hint_label == null:
		return
	if text == "":
		_hint_panel.visible = false
	else:
		_hint_label.text = text
		if _hint_notebook_icon != null:
			_hint_notebook_icon.visible = text.to_lower().contains("notebook")
		_hint_panel.visible = true


func _process(delta: float) -> void:
	if _hatch_popup != null and _hatch_popup.visible:
		_hatch_popup_timer -= delta
		if _hatch_popup_timer <= 0.0:
			_hatch_popup.visible = false
	refresh()


func get_hatch_text() -> String:
	_hatch_resolves += 1
	if not get_tree().root.has_node("Hatch"):
		return "none"
	var h := get_tree().root.get_node("Hatch")
	var area_id := "stream2"
	var season_id := "spring"
	var hr := 6.5
	if get_tree().root.has_node("Game"):
		var aid: String = get_tree().root.get_node("Game").current_area_id
		if aid != "":
			area_id = aid
	if get_tree().root.has_node("Clock"):
		var clk := get_tree().root.get_node("Clock")
		season_id = clk.season_id
		hr = clk.hour
	var names: Array = h.active_display_names(area_id, season_id, hr)
	return ", ".join(names) if not names.is_empty() else "none"


## hud-coins: the top-bar relayout. TopRightPanel takes the width its content
## needs (full hatch name included) when there is room; TopLeftPanel ends
## TOPBAR_GAP px before it. StatusLabel ellipsizes first (clip_text in the
## scene); when that is not enough, WorldLabel ellipsizes too (clip_text +
## TRIM_ELLIPSIS + shrink flags in the scene). The season/time/weather/clock
## and creel items keep their minimum sizes and never disappear. Called from
## refresh() whenever a cached input changes, and directly by tests via
## relayout_topbar().
const TOPBAR_MARGIN: float = 12.0
const TOPBAR_GAP: float = 12.0

func relayout_topbar() -> void:
	if get_tree() == null:
		return
	var vp := get_viewport()
	if vp == null:
		return
	# The controls live in the VIEWPORT, which is narrower than the window
	# whenever content scaling is on (gshot forces 1600x900 content in a
	# smaller window); measuring the window over-allocates the top bar.
	_relayout_topbar(int(vp.get_visible_rect().size.x))

func _relayout_topbar(win_w: int) -> void:
	if _top_left_panel == null or _top_right_panel == null or _status_label == null \
			or _world_label == null or _coin_label == null:
		return
	var r_hbox := _top_right_panel.get_node("HBox") as HBoxContainer
	var l_hbox := _top_left_panel.get_node("HBox") as HBoxContainer
	if r_hbox == null or l_hbox == null:
		return
	var r_fixed := 0.0
	for child in r_hbox.get_children():
		if child == _world_label:
			continue
		r_fixed += (child as Control).get_combined_minimum_size().x
	var l_fixed := 0.0
	for child in l_hbox.get_children():
		if child == _status_label:
			continue
		l_fixed += (child as Control).get_combined_minimum_size().x
	var r_full: float = _panel_h_margin(_top_right_panel) + r_fixed + _label_text_width(_world_label) \
			+ float(r_hbox.get_child_count() - 1) * r_hbox.get_theme_constant("separation")
	var l_floor: float = _panel_h_margin(_top_left_panel) + l_fixed \
			+ _status_label.get_combined_minimum_size().x \
			+ float(l_hbox.get_child_count() - 1) * l_hbox.get_theme_constant("separation")
	var avail: float = float(win_w) - 2.0 * TOPBAR_MARGIN - TOPBAR_GAP
	# The right panel takes only the width its content needs while room exists;
	# TopLeftPanel keeps the rest, so StatusLabel ellipsises before WorldLabel
	# (clip_text) ever has to give up width. Only when the left panel's own
	# floor does not fit does WorldLabel shrink, so the coins always win.
	var rw: float = minf(r_full, maxf(avail - l_floor, 0.0))
	_top_right_panel.offset_left = -(TOPBAR_MARGIN + rw)
	_top_left_panel.offset_right = -(TOPBAR_MARGIN + TOPBAR_GAP + rw)

func _panel_h_margin(panel: PanelContainer) -> float:
	var sb: StyleBox = panel.get_theme_stylebox("panel")
	if sb == null:
		return 0.0
	return sb.get_margin(SIDE_LEFT) + sb.get_margin(SIDE_RIGHT)

func _label_text_width(label: Label) -> float:
	var font: Font = label.get_theme_font("font")
	if font == null:
		return 0.0
	return font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, \
			label.get_theme_font_size("font_size")).x

func _cache_topbar_inputs(win_w: int) -> void:
	_topbar_cache_ready = true
	_topbar_cache_w = win_w
	_topbar_cache_status = _status_label.text if _status_label != null else ""
	_topbar_cache_world = _world_label.text if _world_label != null else ""
	_topbar_cache_coin = _coin_label.text if _coin_label != null else ""
	_topbar_cache_time = _time_label.text if _time_label != null else ""
	_topbar_cache_creel = _creel_label.text if _creel_label != null else ""

func refresh() -> void:
	if not get_tree().root.has_node("Fishing"):
		return
	var f := get_tree().root.get_node("Fishing")
	var st: String = f.get_state()
	var lane_id: String = f.active_lane_id
	var coins := 0
	var fly_id := ""
	var area_hash := 0

	if get_tree().root.has_node("Game"):
		var g := get_tree().root.get_node("Game")
		coins = g.money
		fly_id = g.active_loadout.fly_or_bait_id
		area_hash = g.current_area_data.hash()

	# Status label: recompute only when one of its inputs changed. The area is
	# content-hashed so in-place mutations to Game.current_area_data invalidate.
	if _status_cache_ready and _status_cache_state == st and _status_cache_lane == lane_id \
			and _status_cache_fly == fly_id and _status_cache_area == area_hash:
		pass
	else:
		var st_display: String = st.capitalize()
		var lane_display := "-"
		var fly_display := "Sakasa Kebari"
		if get_tree().root.has_node("Game"):
			var g := get_tree().root.get_node("Game")
			lane_display = g.lane_display_name(lane_id)
			if get_tree().root.has_node("Registry"):
				var item: Dictionary = get_tree().root.get_node("Registry").get_item(fly_id)
				fly_display = str(item.get("name", fly_display))
		_status_label.text = "%s · %s · %s" % [st_display, lane_display, fly_display]
		_status_writes += 1
		_status_cache_ready = true
		_status_cache_state = st
		_status_cache_lane = lane_id
		_status_cache_fly = fly_id
		_status_cache_area = area_hash

	if _coin_label != null and coins != _coin_cache:
		_coin_label.text = "%d" % coins
		_coin_cache = coins

	if get_tree().root.has_node("Clock"):
		var clk := get_tree().root.get_node("Clock")
		if _season_cache != clk.season_id:
			_season_cache = clk.season_id
			if _season_icon != null:
				_season_icon.texture = _tex_autumn if clk.season_id == "autumn" else _tex_spring
		if _time_cache_minute != int(floorf(clk.hour * 60.0)):
			# Quantise to the in-game minute: hour advances every frame, but the
			# displayed time only changes once per minute.
			var minute_of_day: int = int(floorf(clk.hour * 60.0))
			_time_cache_minute = minute_of_day
			var is_day: bool = clk.hour >= 5.0 and clk.hour < 18.5
			if not _time_icon_ready or is_day != _time_is_day_cache:
				_time_icon_ready = true
				_time_is_day_cache = is_day
				if _time_icon != null:
					_time_icon.texture = _tex_sunrise if is_day else _tex_moon
			if _time_label != null:
				var hr: int = minute_of_day / 60
				var mn: int = minute_of_day - hr * 60
				_time_label.text = "%02d:%02d" % [hr, mn]
	# Weather icon: per-weather-id work, not per-frame work. The scene ships the
	# clear icon; refresh() swaps it whenever Weather.current_id() changes.
	if _weather_icon != null and get_tree().root.has_node("Weather"):
		var weather_id := str(get_tree().root.get_node("Weather").current_id())
		if weather_id != _weather_icon_cache:
			_weather_icon_cache = weather_id
			var icon_path := WeatherFx.icon_path_for(weather_id)
			if icon_path != "":
				_weather_icon.texture = load(icon_path)
	if _creel_label != null and get_tree().root.has_node("Creel"):
		var cr := get_tree().root.get_node("Creel")
		var cnt: int = cr.count()
		var cap: int = cr.capacity()
		if cnt != _creel_cache_count or cap != _creel_cache_cap:
			_creel_label.text = "%d/%d" % [cnt, cap]
			_creel_cache_count = cnt
			_creel_cache_cap = cap
	if _world_label != null:
		var area_id := "stream2"
		var season_id := "spring"
		var hr := 6.5
		if get_tree().root.has_node("Game"):
			var aid: String = get_tree().root.get_node("Game").current_area_id
			if aid != "":
				area_id = aid
		if get_tree().root.has_node("Clock"):
			var clk := get_tree().root.get_node("Clock")
			season_id = clk.season_id
			hr = clk.hour
		# Quantise to the in-game minute so a continuously advancing hour does not
		# re-resolve the hatch text every frame (hatch windows are hour-granular).
		var hatch_minute: int = int(floorf(hr * 60.0))
		if area_id != _hatch_cache_area or season_id != _hatch_cache_season or hatch_minute != _hatch_cache_minute:
			_world_label.text = get_hatch_text()
			_hatch_cache_area = area_id
			_hatch_cache_season = season_id
			_hatch_cache_minute = hatch_minute

	var end_up := false
	var show_meter := true
	if get_tree().root.has_node("Game"):
		var g := get_tree().root.get_node("Game")
		end_up = g.end_screen_reached and not g.free_play
		show_meter = bool(g.assists.get("show_tension_meter", true))
	_rise_banner.visible = ((st == "RISING") or (st == "FIGHTING" and f.is_fish_surging())) and not end_up
	if _rise_banner.visible and _rise_banner.has_node("Label"):
		(_rise_banner.get_node("Label") as Label).text = "SURGE! Ease rod to center!" if (st == "FIGHTING" and f.is_fish_surging()) else "Rise! Strike!"
	# Fight gauge (spec 3b / Topher 12-16): "arc" (default) shows the minimal
	# tension arc and hides the old FightPanel bars; "full" keeps the bars; "off"
	# shows neither. FightPanel and its bars stay in the scene for Full mode.
	var gauge_mode := "arc"
	if get_tree().root.has_node("Game"):
		gauge_mode = str(get_tree().root.get_node("Game").tuning.get("fight_gauge", "arc"))
	var fight_up: bool = (st == "FIGHTING") and show_meter and not end_up
	_fight_panel.visible = fight_up and gauge_mode != "arc"
	if _tension_arc != null:
		_tension_arc.visible = fight_up and gauge_mode == "arc"
		if _tension_arc.visible and _tension_arc.has_method("set_values"):
			var fight_node: Variant = f.get("fight")
			var accruing: bool = fight_node != null and float(fight_node.over_tension_time) > 0.0
			_tension_arc.call("set_values", f.get_tension(), f.get_line_out_ratio(), accruing, f.is_fish_surging())
		_place_tension_arc()
	_catch_panel.visible = (st == "CAUGHT") and not end_up
	if _notice_panel != null and _notice_label != null:
		var esc_msg: String = str(f.last_escape_message)
		_notice_panel.visible = (st == "IDLE" and esc_msg != "")
		if _notice_panel.visible:
			_notice_label.text = esc_msg
	# Persistent spook hint during the fishing states: the notice the spook
	# rides lives as long as the wariness, so the reason stays visible until
	# recovery (or the cast/reset wipe), not just for the 4 s subtitle.
	if _spook_hint_panel != null and _spook_hint_label != null:
		var spook_txt := ""
		if st == "CASTING" or st == "DRIFTING":
			spook_txt = str(f.get_spook_notice())
		if _spook_hint_cache != spook_txt:
			_spook_hint_cache = spook_txt
			_spook_hint_label.text = spook_txt
			_spook_hint_panel.visible = spook_txt != ""

	# Rod-tip gauge: only while drifting with a clean (non-end-screen) session.
	if _tip_gauge != null:
		_tip_gauge.visible = (st == "DRIFTING") and not end_up
		if _tip_gauge.visible and _tip_gauge_track != null and _tip_gauge_zone != null and _tip_gauge_marker != null:
			var track_h: float = maxf(_tip_gauge_track.size.y, 1.0)
			var lo: float = float(Game.tuning.get("drag_tip_band_low", 0.55))
			var hi: float = float(Game.tuning.get("drag_tip_band_high", 0.85))
			_tip_gauge_zone.position = Vector2(0.0, track_h * (1.0 - hi))
			_tip_gauge_zone.size = Vector2(maxf(_tip_gauge_track.size.x, 2.0), track_h * (hi - lo))
			var tip_h: float = clampf(float(f.get_rod_tip_height()), 0.0, 1.0)
			_tip_gauge_marker.position = Vector2(0.0, track_h * (1.0 - tip_h) - _tip_gauge_marker.size.y * 0.5)

	if st == "FIGHTING":
		var ten: float = f.get_tension()
		var stam: float = f.get_stamina()
		_tension_bar.value = clampf(ten * 100.0, 0.0, 120.0)
		_stamina_bar.value = clampf(stam * 100.0, 0.0, 100.0)
		if ten > 0.9:
			_tension_bar.modulate = Color(1.0, 0.35, 0.3)
		elif ten > 0.65:
			_tension_bar.modulate = Color(1.0, 0.85, 0.3)
		else:
			_tension_bar.modulate = Color(0.45, 0.9, 0.55)
		if _line_bar != null:
			var line_ratio: float = f.get_line_out_ratio() if f.has_method("get_line_out_ratio") else 0.0
			_line_bar.value = clampf(line_ratio * 100.0, 0.0, 100.0)
			if line_ratio <= 0.5:
				_line_bar.modulate = Color(0.45, 0.9, 0.55)
			elif line_ratio <= 0.8:
				_line_bar.modulate = Color(1.0, 0.85, 0.3)
			else:
				_line_bar.modulate = Color(1.0, 0.35, 0.3)
		_update_struggle_track(f)
	elif st == "CAUGHT":
		var c: Dictionary = f.current_catch
		if _catch_sprite != null:
			var sid: String = str(c.get("species_id", ""))
			if sid != _catch_species_cache:
				_catch_species_cache = sid
				_catch_sprite.set_species(sid)
			_catch_sprite.visible = _catch_sprite.texture != null
		_catch_label.text = "Landed: %s (Tier %d, %.1f cm)" % [
			str(c.get("name", "Fish")),
			int(c.get("tier", 1)),
			float(c.get("length_cm", 20.0))
		]
		# Travel-journal note: what the counter would pay, no floating numbers.
		if _catch_price_label != null and get_tree().root.has_node("Economy"):
			_catch_price_label.text = "Sells for %d coins." % int(get_tree().root.get_node("Economy").sell_price(c))

	# Top-bar layout (hud-coins): re-run only when the viewport width or one of
	# the cached label inputs changed - refresh() runs every frame from
	# _process(), so the comparison below is what keeps it off the hot path.
	var vp_w: int = int(get_viewport().get_visible_rect().size.x)
	if _topbar_cache_ready and _topbar_cache_w == vp_w \
			and _topbar_cache_status == (_status_label.text if _status_label != null else "") \
			and _topbar_cache_world == (_world_label.text if _world_label != null else "") \
			and _topbar_cache_coin == (_coin_label.text if _coin_label != null else "") \
			and _topbar_cache_time == (_time_label.text if _time_label != null else "") \
			and _topbar_cache_creel == (_creel_label.text if _creel_label != null else ""):
		pass
	else:
		_relayout_topbar(vp_w)
		_cache_topbar_inputs(vp_w)


## The tension arc follows the angler (frame review 2026-12-16): project a
## point just above the hat through the active camera and place the arc there,
## offset to the screen-left (rod/line go up-right) and clamped inside the
## viewport with a 24 px margin.
const ARC_HEAD_Y_M: float = 1.9
const ARC_MARGIN_PX: float = 24.0
const ARC_LEFT_OFFSET_PX: float = 76.0

func _place_tension_arc() -> void:
	if _tension_arc == null or not _tension_arc.visible:
		return
	var angler: Node = get_tree().root.find_child("Angler", true, false)
	if angler == null or not (angler is Node3D):
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		var area := angler.get_parent()
		if area != null:
			cam = area.get("_camera") as Camera3D
	if cam == null:
		return
	var p3: Vector3 = (angler as Node3D).global_position + Vector3(0.0, ARC_HEAD_Y_M, 0.0)
	if cam.is_position_behind(p3):
		return
	var sp: Vector2 = cam.unproject_position(p3)
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var c: Vector2 = sp + Vector2(-ARC_LEFT_OFFSET_PX, 0.0)
	var max_x: float = maxf(ARC_MARGIN_PX, vp_size.x - ARC_MARGIN_PX - _tension_arc.size.x)
	var max_y: float = maxf(ARC_MARGIN_PX, vp_size.y - ARC_MARGIN_PX - _tension_arc.size.y)
	_tension_arc.position = Vector2(
			clampf(c.x - _tension_arc.size.x * 0.5, ARC_MARGIN_PX, max_x),
			clampf(c.y - _tension_arc.size.y * 0.5, ARC_MARGIN_PX, max_y))


func _place_track_marker(marker: Control, track_w: float, value: float) -> void:
	var marker_w: float = marker.size.x
	if marker_w <= 0.0:
		marker_w = marker.custom_minimum_size.x
	var center_x: float = track_w * 0.5
	var usable: float = track_w - marker_w
	marker.position = Vector2(center_x + value * usable * 0.5 - marker_w * 0.5, marker.position.y)


func _update_struggle_track(f: Node) -> void:
	if _struggle_track == null or _track_fish_marker == null or _track_rod_marker == null:
		return
	var track_w: float = _struggle_track.size.x
	if track_w <= 0.0:
		track_w = 300.0
	if _track_center_tick != null and _track_center_tick.size.x > 0.0:
		_track_center_tick.position = Vector2(track_w * 0.5 - _track_center_tick.size.x * 0.5, _track_center_tick.position.y)
	var rod_val: float = clampf(f.get_rod_angle(), -1.0, 1.0) if f.has_method("get_rod_angle") else 0.0
	_place_track_marker(_track_rod_marker, track_w, rod_val)
	var fish_val: float = 0.0
	if f.has_method("get_fish_pull"):
		fish_val = clampf(f.get_fish_pull(), -1.0, 1.0)
	_place_track_marker(_track_fish_marker, track_w, fish_val)
	var surging: bool = f.has_method("is_fish_surging") and f.is_fish_surging()
	_track_fish_marker.color = Color(1.0, 0.28, 0.22, 1.0) if surging else Color(0.35, 0.78, 0.95, 1.0)
	_track_rod_marker.color = Color(1.0, 0.82, 0.35, 1.0)


func get_visible_strings() -> Array[String]:
	var out: Array[String] = [_status_label.text, _world_label.text, _catch_label.text]
	if _coin_label != null:
		out.append(_coin_label.text)
	if _time_label != null:
		out.append(_time_label.text)
	if _creel_label != null:
		out.append(_creel_label.text)
	if _hint_label != null and _hint_panel != null and _hint_panel.visible:
		out.append(_hint_label.text)
	return out

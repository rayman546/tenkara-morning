extends CanvasLayer

const _BusinessesScript := preload("res://game/scripts/features/businesses.gd")
const _NightMarketScript := preload("res://game/scripts/features/night_market.gd")


## The shop's PanelNav subclass: every selection change (including the ones
## bind()/select() cause) is reported to the owner so the panel syncs its
## _sel, scrolls the catalog to keep the row in view and refreshes the
## preview (game/ui/panel_nav.gd owns ui_up/ui_down/ui_accept/ui_cancel,
## which already carry the joypad d-pad and stick).
class _ShopNav extends PanelNav:
	## The owning shop panel (notified on every selection change).
	var owner_panel: Node = null

	func _refresh() -> void:
		super._refresh()
		if owner_panel != null and is_instance_valid(owner_panel):
			owner_panel.call("_on_nav_moved")

@onready var _panel: PanelContainer = $ShopBox
@onready var _coins_label: Label = $ShopBox/VBox/Header/CoinsLabel
@onready var _creel_label: Label = $ShopBox/VBox/Body/LeftCol/SellRow/CreelLabel
@onready var _sell_row: HBoxContainer = $ShopBox/VBox/Body/LeftCol/SellRow
@onready var _sell_btn: Button = $ShopBox/VBox/Body/LeftCol/SellRow/SellButton
@onready var _catalog_scroll: ScrollContainer = $ShopBox/VBox/Body/LeftCol/CatalogScroll
@onready var _catalog_list: VBoxContainer = $ShopBox/VBox/Body/LeftCol/CatalogScroll/CatalogList
@onready var _msg_label: Label = $ShopBox/VBox/MessageLabel
@onready var _preview_panel: PanelContainer = $ShopBox/VBox/Body/PreviewPanel
@onready var _preview_icon: TextureRect = $ShopBox/VBox/Body/PreviewPanel/PreviewScroll/VBox/PreviewIcon
@onready var _preview_name: Label = $ShopBox/VBox/Body/PreviewPanel/PreviewScroll/VBox/PreviewName
@onready var _preview_meta: Label = $ShopBox/VBox/Body/PreviewPanel/PreviewScroll/VBox/PreviewMeta
@onready var _preview_desc: Label = $ShopBox/VBox/Body/PreviewPanel/PreviewScroll/VBox/PreviewDesc
## The shared confirm dialog (game/ui/confirm_dialog.tscn): every purchase
## asks first, so a stray click never charges coins.
@onready var _confirm: PanelContainer = get_node_or_null("ConfirmDialog") as PanelContainer

var _sel: int = 0
## The scene rect of ShopBox (full tackle-shop size); the sell-only mode
## shrinks the panel to a fraction of it so it reads as a counter, not an
## empty window.
var _box_full := Rect2()
## True while open_mode() shows a sell-only shop; refresh() grows the compact
## panel when creel icons make it taller.
var _sell_only := false
## The open_mode() mode string ("full" | "tackle" | "fish_market" | a business
## id); only the fish_market counter obeys Hana's market hours.
var _mode := "full"
## Item types the current business sells (business-mode catalog filter); in
## business mode an empty list means no stock (sell-only counter). Legacy
## open_mode() callers keep the unfiltered catalog (_in_business false).
var _sells: Array[String] = []
## True while the panel shows a business record (open_business / open_mode
## routing); legacy open_mode() resets it so "full"/"tackle" stay unfiltered.
var _in_business := false
## Per-type tier ceilings from the business record's "tier_caps" (type -> max
## tier; dot-beginner: Dot caps rod/line/fly at tier 1, tippet carries no cap).
## Business mode only; the legacy unfiltered path keeps it empty.
var _tier_caps: Dictionary = {}
## Scaled-down catalog icons (ui_shop review: a 128 px icon overrode the 72 px
## row minimum and made every row ~140 px tall, overflowing the 800x600 fit).
var _row_icons: Dictionary = {}
## The selection helper (game/ui/panel_nav.gd) bound to all_buttons(): owns
## the ui_up/ui_down/ui_accept/ui_cancel handling (joypad d-pad + stick ride
## the built-in actions), so a controller can work the whole shop. Created in
## _ready under ShopBox; _sel stays the programmatic mirror for keybot and
## the move_selection()/selected_button()/activate_selection() API.
var _nav: PanelNav = null


## The Businesses data helper (data/businesses folder-scan records).
func _businesses() -> RefCounted:
	var inst: RefCounted = get_meta("_biz_data") if has_meta("_biz_data") else null
	if inst == null:
		inst = _BusinessesScript.new()
		set_meta("_biz_data", inst)
	return inst


## True while the panel is visible (the custom-panel modal contract: the
## shared shop panel doubles as any business's open(id)/close()/is_open()).
func is_open() -> bool:
	return _panel != null and _panel.visible


## Open the shared panel as the business with this id: its title, and a
## catalog limited to the types in its "sells" (an empty sells list is the
## sell-only counter — no catalog, no stock). Unknown ids fall back to the
## legacy open_mode path.
func open_business(biz_id: String) -> void:
	var biz: Dictionary = _businesses().for_id(biz_id)
	if biz.is_empty():
		open_mode(biz_id)
		return
	_apply_business(biz)


## Apply a business record: business mode on, sells filter from the record,
## empty sells = sell-only counter, then the shared open body + the record's
## title.
func _apply_business(biz: Dictionary) -> void:
	_in_business = true
	_sells.clear()
	_tier_caps.clear()
	var sells_raw: Variant = biz.get("sells", [])
	if sells_raw is Array:
		for s in sells_raw as Array:
			_sells.append(str(s))
	var caps_raw: Variant = biz.get("tier_caps", {})
	if caps_raw is Dictionary:
		for key in (caps_raw as Dictionary).keys():
			_tier_caps[str(key)] = int((caps_raw as Dictionary)[key])
	_open(str(biz.get("id", "")), _sells.is_empty())
	var title := str(biz.get("title", ""))
	var title_label := get_node_or_null("ShopBox/VBox/Header/TitleLabel") as Label
	if title_label != null and title != "":
		title_label.text = title
	refresh()


## True when the current mode is Hana's fish-market counter AND the market
## is shut at the in-game hour (hours are data; Dot's tackle shop never
## closes). The night counter (business mode of the late-night fishmonger)
## is open only when unlocked AND Hana is shut; Economy missing => open, so
## a bare harness cannot soft-lock.
func _hour_now() -> float:
	var root := get_tree().root if get_tree() != null else null
	if root != null and root.has_node("Clock"):
		return float(root.get_node("Clock").hour)
	return 6.5


func _is_night_mode() -> bool:
	return _mode == _NightMarketScript.biz_id()


func _market_open() -> bool:
	if _is_night_mode():
		return _NightMarketScript.is_unlocked() and _NightMarketScript.is_open(_hour_now())
	if _mode != "fish_market":
		return true
	var root := get_tree().root if get_tree() != null else null
	if root == null or not root.has_node("Economy"):
		return true
	return bool(root.get_node("Economy").is_market_open(_hour_now()))


## The closed-counter line, with the opening hour read from the NPC data
## and rendered on the 12-hour clock ("...opens at 6 AM.").
func _closed_message() -> String:
	var root := get_tree().root if get_tree() != null else null
	var econ := root.get_node_or_null("Economy") as Node
	if econ == null:
		return "The market is closed."
	var who := str(econ.fishmonger_name())
	var open_label := str(econ.call("format_12h", float(econ.market_hours()["open"])))
	return "The market is closed. %s opens at %s." % [who, open_label]


## The night counter's shut line: the museum unlock hint while locked
## (placeholder prose), the "waits for the day market" line while open.
func _night_closed_message() -> String:
	if not _NightMarketScript.is_unlocked():
		return "The night counter is still shuttered. Donate %d species to the museum to earn its trade." \
				% _NightMarketScript.unlock_species_count()
	return "The night counter trades only when the day market is shut."


func _ready() -> void:
	if _sell_btn != null:
		_sell_btn.pressed.connect(_on_sell_pressed)
	var close_btn := get_node_or_null("ShopBox/VBox/Header/CloseButton") as Button
	if close_btn != null:
		close_btn.pressed.connect(close)
	if _panel != null:
		_box_full = Rect2(_panel.offset_left, _panel.offset_top,
				_panel.offset_right - _panel.offset_left, _panel.offset_bottom - _panel.offset_top)
		if _nav == null:
			_nav = _ShopNav.new()
			_nav.name = "PanelNav"
			_nav.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_nav.owner_panel = self
			_panel.add_child(_nav)
			_nav.accepted.connect(_on_nav_accepted)
			_nav.cancelled.connect(_on_nav_cancelled)
	if _confirm != null:
		_confirm.confirmed.connect(_rebind_nav)
		_confirm.cancelled.connect(_rebind_nav)
	if get_viewport() != null:
		get_viewport().size_changed.connect(_fit_box)
	_fit_box()
	refresh()


## Open the panel: no argument keeps the legacy full trading post; a business
## id opens that business (the custom-panel contract is open(id)/close()/
## is_open(), and this panel satisfies it too).
func open(biz_id: String = "") -> void:
	if biz_id != "":
		open_business(biz_id)
	else:
		open_mode("full")


## Open the shop panel. "full" and "tackle" open Dot's tackle shop
## (catalog + sell); the "fish_market" shop_role opens the compact
## sell-only counter: no catalog, no buy preview. A mode that names a
## business record rides that record instead (title + sells filter for the
## shared panel; the area's open path for a custom panel scene) — this is
## the path the talk button uses, so talk never bypasses business records.
func open_mode(mode: String = "full") -> void:
	var biz: Dictionary = _businesses().for_id(mode)
	if not biz.is_empty():
		var kind := str(biz.get("panel", "shop"))
		if kind == "" or kind == "shop":
			_apply_business(biz)
			return
		var area := get_parent()
		if area != null and area.has_method("_open_business"):
			area.call("_open_business", biz)
		else:
			# No area to instance the custom panel (bare harness): never fall
			# through to the legacy path, which would show the wrong catalog.
			push_warning("ShopPanel: business '%s' needs panel '%s' but no area opener" % [mode, kind])
		return
	_in_business = false
	_sells.clear()
	_tier_caps.clear()
	_open(mode, mode == "fish_market")


## Shared open body: compact sell-only counter vs full trading post.
func _open(mode: String, sell_only: bool) -> void:
	_mode = mode
	_sell_only = sell_only
	if _panel != null:
		_panel.visible = true
	if _panel != null and _box_full.size != Vector2.ZERO:
		# Sell-only: a compact counter panel; full: the scene's own rect.
		if sell_only:
			# Compact sell counter: a short slab, not a big empty window.
			# refresh() grows it only while creel icons are visible.
			_panel.offset_left = _box_full.position.x
			_panel.offset_top = _box_full.position.y
			_panel.offset_right = _box_full.position.x + 520.0
			_panel.offset_bottom = _box_full.position.y + 128.0
		else:
			_panel.offset_left = _box_full.position.x
			_panel.offset_top = _box_full.position.y
			_panel.offset_right = _box_full.position.x + _box_full.size.x
			_panel.offset_bottom = _box_full.position.y + _box_full.size.y
	_fit_box()
	# The Fish Market header + Sell All row belong to the sell-only counter
	# (Hana's fish market); a gear shop and the legacy full post are buy-only.
	if _sell_row != null:
		_sell_row.visible = sell_only
	if _catalog_scroll != null:
		_catalog_scroll.visible = not sell_only
	var catalog_label := get_node_or_null("ShopBox/VBox/Body/LeftCol/CatalogLabel") as Label
	if catalog_label != null:
		catalog_label.visible = not sell_only
	var title := get_node_or_null("ShopBox/VBox/Header/TitleLabel") as Label
	if title != null:
		title.text = "Cedar Town Fish Market" if sell_only else "Dot's Tackle Shop"
	if _preview_panel != null:
		_preview_panel.visible = not sell_only
	refresh()


## Closed market: the sell button greys out and the counter carries the
## closed message (opening hour straight from the NPC data). Dot's modes
## (full/tackle) never close: a reused panel re-enables the sell button and
## drops a stale closed line whenever the mode switches away.
func _closed_line() -> String:
	return _night_closed_message() if _is_night_mode() else _closed_message()


func _refresh_market_hours() -> void:
	var closed: bool = _sell_only and not _market_open()
	if _sell_btn != null:
		_sell_btn.disabled = closed
	if _msg_label != null:
		if closed:
			_msg_label.text = _closed_line()
		elif _msg_label.text == _closed_message() or _msg_label.text == _night_closed_message():
			# Reopened (or Dot's mode): drop the stale closed line (a sale or
			# purchase message stays as-is).
			_msg_label.text = ""


func close() -> void:
	if _panel != null:
		_panel.visible = false
	if _confirm != null and _confirm.visible and _confirm.has_method("cancel"):
		_confirm.call("cancel")


func all_buttons() -> Array:
	var out: Array = []
	# The sell button only joins keyboard selection while its row is visible
	# (Hana's counter): a gear shop never offers a hidden Sell All.
	if _sell_btn != null and (_sell_row == null or _sell_row.visible):
		out.append(_sell_btn)
	if _catalog_list != null:
		for ch in _catalog_list.get_children():
			if ch is Button:
				out.append(ch)
	return out


func _update_selection_highlight() -> void:
	var btns: Array = all_buttons()
	for i in btns.size():
		var b := btns[i] as Button
		b.modulate = Color(1.25, 1.25, 1.05) if i == _sel else Color(0.78, 0.78, 0.78)
	var sel_b := selected_button()
	if sel_b != null and _catalog_scroll != null and _catalog_list != null and sel_b.get_parent() == _catalog_list:
		# The real ScrollContainer scrolls the selected row into view.
		_catalog_scroll.ensure_control_visible(sel_b)
	_update_preview()


func move_selection(delta: int) -> void:
	var n: int = all_buttons().size()
	if n == 0:
		_sel = 0
		return
	_sel = clampi(_sel + delta, 0, n - 1)
	_sync_nav_to_sel()
	_update_selection_highlight()


## Push _sel into the PanelNav. PanelNav is the source of truth when it lands
## on a row (it skips owned/disabled rows), so _sel follows where it lands;
## with nothing selectable (index -1, e.g. rows unbound behind the dialog)
## _sel is left alone.
func _sync_nav_to_sel() -> void:
	if _nav == null:
		return
	_nav.select(_sel)
	var landed := _nav.selected_index()
	if landed >= 0:
		_sel = landed


## PanelNav-driven movement: _sel follows the nav selection (the nav always
## lands on an enabled row), then the catalog scrolls and the preview updates.
## A nav with no selection (-1: rows unbound, e.g. while the confirm dialog is
## open) leaves _sel, the highlight and the preview untouched.
func _on_nav_moved() -> void:
	if _nav == null:
		return
	var idx := _nav.selected_index()
	if idx < 0:
		return
	_sel = idx
	_update_selection_highlight()


## ui_accept on the shop's selection: same as a click (catalog rows ask the
## confirm dialog first). The press is consumed here: PanelNav deliberately
## does not consume ui_accept/ui_cancel, and an unconsumed ui_accept would
## reach the freshly opened confirm dialog in the same event (resolving it
## immediately).
func _on_nav_accepted(_index: int) -> void:
	var vp := get_viewport()
	if vp != null:
		vp.set_input_as_handled()
	if _confirm != null and _confirm.visible:
		return
	activate_selection()


## ui_cancel: close the shop (close() cancels a visible confirm dialog first).
## Consumed here so the press never falls through to AreaBase's pause action
## (Esc also maps to pause, which would open the pause menu behind the shop).
func _on_nav_cancelled() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.set_input_as_handled()
	close()


## Re-bind the shop's nav rows (the dialog resolved and the shop is again the
## only keyboard/controller surface).
func _rebind_nav() -> void:
	if _nav == null:
		return
	_nav.bind(all_buttons())
	_sync_nav_to_sel()
	_update_selection_highlight()


func selected_button() -> Button:
	var btns: Array = all_buttons()
	if btns.is_empty():
		return null
	return btns[clampi(_sel, 0, btns.size() - 1)] as Button


func activate_selection() -> void:
	var b := selected_button()
	if b != null and not b.disabled:
		b.pressed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if _panel == null or not _panel.visible:
		return
	# ui_up/ui_down/ui_accept/ui_cancel ride the PanelNav child (joypad-ready);
	# the WASD/stick move_up/move_down aliases keep the clamping API here.
	if event.is_action_pressed("move_up"):
		move_selection(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_down"):
		move_selection(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		# Fallback for when PanelNav cannot answer ui_cancel (zero-button
		# catalog / unbound rows: it returns early): close the shop anyway
		# (close() cancels a visible confirm dialog first) and consume, so the
		# press never reaches AreaBase's pause action.
		close()
		get_viewport().set_input_as_handled()


func refresh() -> void:
	var g := get_tree().root.get_node_or_null("Game") if get_tree() != null else null
	var cr := get_tree().root.get_node_or_null("Creel") if get_tree() != null else null
	var econ := get_tree().root.get_node_or_null("Economy") if get_tree() != null else null
	if _coins_label != null and g != null:
		_coins_label.text = "Coins: %d" % g.money
	if _creel_label != null and cr != null:
		_creel_label.text = "Fish Market (%d fish in creel)" % cr.count()
	_refresh_creel_icons(cr, g)
	_refresh_market_hours()
	_apply_sell_height()
	if _catalog_list != null and econ != null and g != null:
		for ch in _catalog_list.get_children():
			_catalog_list.remove_child(ch)
			ch.queue_free()
		# Catalog rows sit AFTER the sell button in all_buttons() only while the
		# sell row is actually shown (Hana's counter); a gear shop hides it, so
		# its rows start at index 0 and hover must not skip a row.
		var sell_shown := _sell_btn != null and (_sell_row == null or _sell_row.visible)
		var btn_idx: int = 1 if sell_shown else 0
		for raw in econ.shop_catalog():
			var item := raw as Dictionary
			var itype := str(item.get("type", ""))
			if _in_business and not _sells.has(itype):
				continue
			# tier_caps: a capped type only stocks items at or below its ceiling
			# (Dot's tier 1 beginner counter); an uncapped type sells every tier.
			if _in_business and _tier_caps.has(itype) \
					and int(item.get("tier", 0)) > int(_tier_caps[itype]):
				continue
			var iid := str(item.get("id", ""))
			var owned: bool = g.owned_items.has(iid)
			var row_text := "%s (Tier %d) — %s" % [
				str(item.get("name", "")),
				int(item.get("tier", 1)),
				"Owned" if owned else ("%d coins" % int(item.get("price", 0)))
			]
			var btn := Button.new()
			btn.focus_mode = Control.FOCUS_NONE  # keyboard rides move_up/move_down, not focus
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.expand_icon = false
			btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var itex: Texture2D = g.get_item_texture(iid)
			itex = _compact_icon(itex)
			btn.icon = itex
			# Button text does not wrap and clips at the scroll edge on narrow
			# viewports (prices vanish); an autowrapping Label child placed right
			# of the icon keeps every row fully readable (ui_shop pass, 800x600).
			var row_label := Label.new()
			row_label.text = row_text
			row_label.theme_type_variation = &"DarkLabel"
			row_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row_label.set_anchors_preset(Control.PRESET_FULL_RECT)
			row_label.offset_left = (itex.get_size().x if itex != null else 0.0) + 34.0
			row_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.add_child(row_label)
			btn.custom_minimum_size = Vector2(0, 72)
			# With the icon capped at 48 px the 72 px minimum is the real row
			# height again, so the catalog column stays inside the 800x600 fit.
			btn.set_meta("item_id", iid)
			btn.disabled = owned
			var captured_idx := btn_idx
			btn.mouse_entered.connect(func() -> void:
				_sel = captured_idx
				_sync_nav_to_sel()
				_update_selection_highlight()
			)
			btn.pressed.connect(func() -> void: _request_buy(iid))
			_catalog_list.add_child(btn)
			btn_idx += 1
	_sel = clampi(_sel, 0, maxi(0, all_buttons().size() - 1))
	if _nav != null:
		_nav.bind(all_buttons())
		_sync_nav_to_sel()
	_update_selection_highlight()


func _update_preview() -> void:
	if _preview_icon == null:
		return
	var g := get_tree().root.get_node_or_null("Game") if get_tree() != null else null
	var reg := get_tree().root.get_node_or_null("Registry") if get_tree() != null else null
	if g == null or reg == null:
		return
	var iid := ""
	var sel_b := selected_button()
	if sel_b != null and sel_b.has_meta("item_id"):
		iid = str(sel_b.get_meta("item_id"))
	elif _catalog_list != null and _catalog_list.get_child_count() > 0:
		var first_b := _catalog_list.get_child(0) as Button
		if first_b != null and first_b.has_meta("item_id"):
			iid = str(first_b.get_meta("item_id"))
	if iid == "":
		_preview_icon.texture = null
		_preview_name.text = ""
		_preview_meta.text = ""
		_preview_desc.text = ""
		return
	var item: Dictionary = reg.get_item(iid)
	var tex: Texture2D = g.get_item_texture(iid)
	_preview_icon.texture = tex
	if tex != null:
		# The preview icon stays an exact 2x of its texture (test_art2_ui);
		# the tall/wide content lives in PreviewScroll, so the 256 px column
		# scrolls instead of forcing the PanelPanel minimum past the window.
		var ts := tex.get_size()
		_preview_icon.custom_minimum_size = ts * 2.0
	var owned: bool = g.owned_items.has(iid)
	_preview_name.text = str(item.get("name", ""))
	_preview_meta.text = "Tier %d · %s" % [
		int(item.get("tier", 1)),
		"Owned" if owned else ("%d coins" % int(item.get("price", 0)))
	]
	_preview_desc.text = str(item.get("description", ""))


func _on_sell_pressed() -> void:
	# Selling exists only at the sell-only counter (Hana's fish market);
	# a gear shop's hidden Sell All can never be charged, even if called
	# directly.
	if not _sell_only:
		return
	if not _market_open():
		if _msg_label != null:
			_msg_label.text = _closed_line()
		refresh()
		return
	if get_tree().root.has_node("Economy"):
		# The night counter pays its data discount; Hana's counter pays 1.0.
		var mult := _NightMarketScript.price_multiplier() if _is_night_mode() else 1.0
		var earned: int = get_tree().root.get_node("Economy").sell_all_creel(mult)
		if _msg_label != null:
			_msg_label.text = "Sold catch for %d coins!" % earned if earned > 0 else "No fish in your creel to sell."
	refresh()


## Ask-first purchase (job "confirm-buy"): a catalog click opens the shared
## confirm dialog ("Buy <name> for <price> coins?"); coins are only charged
## when the choice is confirmed. Without a dialog node (bare harness) the
## direct path runs, so no caller can get stuck.
func _request_buy(item_id: String) -> void:
	if _confirm != null and _confirm.has_method("ask"):
		var reg := get_tree().root.get_node_or_null("Registry") if get_tree() != null else null
		var item_name := item_id
		var price := 0
		if reg != null:
			var item: Dictionary = reg.call("get_item", item_id)
			if not item.is_empty():
				item_name = str(item.get("name", item_id))
				price = int(item.get("price", 0))
		_confirm.call("ask", "Buy %s for %d coins?" % [item_name, price],
				_on_buy_pressed.bind(item_id))
		# While the dialog waits, the shop's nav goes silent (no rows bound):
		# the dialog resolves ui_accept/ui_cancel itself, and a stray shop
		# movement must not move the hidden selection out from under it.
		# bind([]) reports no selection (-1): _on_nav_moved leaves _sel alone.
		if _nav != null:
			_nav.bind([])
		return
	_on_buy_pressed(item_id)


## Direct purchase (unchanged entry point): callers and tests can buy without
## the confirm dialog; the catalog rows ride _request_buy() instead.
func _on_buy_pressed(item_id: String) -> void:
	if get_tree().root.has_node("Economy"):
		var res: Dictionary = get_tree().root.get_node("Economy").buy_item(item_id)
		if _msg_label != null:
			_msg_label.text = str(res.get("message", ""))
	refresh()


## Throttled watch so the counter reacts when the clock crosses Hana's
## opening/closing hour while the panel stays open (no per-frame lookups).
var _hours_watch := 0.0


func _process(delta: float) -> void:
	if _panel == null or not _panel.visible or (_mode != "fish_market" and not _is_night_mode()):
		return
	_hours_watch += delta
	if _hours_watch < 0.5:
		return
	_hours_watch = 0.0
	_refresh_market_hours()


## Panel stays inside the viewport: the full shop is centred at its scene size
## capped at the window; the sell-only counter keeps its ORIGINAL offsets
## relative to the full-box rect (the 1600x900 look), clamped only when the
## window is too small (docs/design/2026-12-18-ui-fit.md).
func _fit_box() -> void:
	if _panel == null:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vs := vp.get_visible_rect().size
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	if _sell_only:
		var w := minf(520.0, maxf(240.0, vs.x - 24.0))
		var left := maxf(_box_full.position.x, -vs.x * 0.5 + 12.0)
		var top := maxf(_box_full.position.y, -vs.y * 0.5 + 12.0)
		_panel.offset_left = left
		_panel.offset_top = top
		_panel.offset_right = left + w
		_panel.offset_bottom = top + _sell_height()
		return
	var pref := _box_full.size if _box_full.size != Vector2.ZERO else Vector2(1080.0, 600.0)
	var w := minf(pref.x, maxf(320.0, vs.x - 24.0))
	var h := minf(pref.y, maxf(160.0, vs.y - 24.0))
	# Narrow windows give the catalog column back its room, but the preview slab
	# never drops below the 2x icon (256 px) + the DialoguePanel's 2x14 px
	# margins: below that the icon clips and a horizontal scrollbar appears
	# (ui_shop reviewer pass, 800x600).
	if _preview_panel != null:
		_preview_panel.custom_minimum_size.x = minf(360.0, maxf(320.0, vs.x * 0.32))
	_panel.offset_left = -w * 0.5
	_panel.offset_top = -h * 0.5
	_panel.offset_right = w * 0.5
	_panel.offset_bottom = h * 0.5


## A catalog icon scaled to at most 48 px tall (cached per texture), so the
## row's 72 px custom minimum is not overridden by a 128 px icon (the 800x600
## review fix: rows were ~140 px tall and the VBox overflowed the panel).
func _compact_icon(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var cached: Texture2D = _row_icons.get(tex.get_rid())
	if cached != null:
		return cached
	var sz := tex.get_size()
	if sz.y <= 48.0:
		_row_icons[tex.get_rid()] = tex
		return tex
	var img := tex.get_image()
	if img == null:
		_row_icons[tex.get_rid()] = tex
		return tex
	var s := 48.0 / sz.y
	img.resize(int(round(sz.x * s)), 48)
	var scaled := ImageTexture.create_from_image(img)
	_row_icons[tex.get_rid()] = scaled
	return scaled


## Sell-only height: the compact slab, taller while the creel icons row is
## visible (they add ~80 px of fish sprites).
func _sell_height() -> float:
	var icons := get_node_or_null("ShopBox/VBox/Body/LeftCol/CreelIcons") as CanvasItem
	return 224.0 if icons != null and icons.visible else 128.0


## Sell-only mode: keep the panel compact and expand it only while the creel
## icons row is visible (they add ~80 px of fish sprites).
func _apply_sell_height() -> void:
	if _sell_only:
		_fit_box()


func _refresh_creel_icons(cr: Node, g: Node) -> void:
	var col := get_node_or_null("ShopBox/VBox/Body/LeftCol") as VBoxContainer
	if col == null:
		return
	var row := col.get_node_or_null("CreelIcons") as HBoxContainer
	if row == null:
		row = HBoxContainer.new()
		row.name = "CreelIcons"
		row.add_theme_constant_override("separation", 6)
		col.add_child(row)
		var sell_row := col.get_node_or_null("SellRow")
		if sell_row != null:
			col.move_child(row, sell_row.get_index() + 1)
	for ch in row.get_children():
		ch.queue_free()
	if cr == null or g == null:
		row.visible = false
		return
	var items: Array = cr.items()
	row.visible = not items.is_empty()
	var shown := 0
	for raw in items:
		if shown >= 3:
			break
		var f := raw as Dictionary
		var tex: Texture2D = g.get_species_texture(str(f.get("species_id", "")))
		if tex == null:
			continue
		var icon := TextureRect.new()
		icon.texture = tex
		icon.custom_minimum_size = Vector2(160, 80)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row.add_child(icon)
		shown += 1

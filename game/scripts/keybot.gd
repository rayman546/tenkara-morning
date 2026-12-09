extends Node
## Keys-only play helper for gshot scenarios and playtests.
## Plays the game by sending Input only (parse_input_event for keys, Input.action_press
## for polled actions). It reads game state to decide WHEN to press keys, but never
## calls Fishing/Economy/Creel mutators directly.

const SHOP_ROD_TEXT := "Keiryu Master"
const SHOP_TIPPET_TEXT := "2X Heavy"
const MONEY_TARGET := 290 # rod_master_t3 (200) + tippet_2x_t3 (90)

var _running: bool = false
var _outdir: String = ""


func start() -> void:
	if _running:
		return
	_running = true
	_run_campaign.call_deferred()


func _log(msg: String) -> void:
	var line := "%s %s" % [Time.get_datetime_string_from_unix_time(Time.get_unix_time_from_system(), false), msg]
	print("EVAL ", JSON.stringify({"keybot": msg}))
	var f := FileAccess.open(OS.get_user_data_dir() + "/keybot_debug.log", FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(OS.get_user_data_dir() + "/keybot_debug.log", FileAccess.WRITE)
	if f != null:
		f.seek_end()
		f.store_line(line)


func _node(n: String) -> Node:
	var r := get_tree().root
	return r.get_node(n) if r.has_node(n) else null


func _game() -> Node:
	return _node("Game")


func _fishing() -> Node:
	return _node("Fishing")


func _state() -> String:
	var f := _fishing()
	return str(f.get_state()) if f != null else ""


func _scene() -> Node:
	return get_tree().current_scene


func _angler() -> Node3D:
	var s := _scene()
	if s == null or not s.has_node("Angler"):
		return null
	return s.get_node("Angler") as Node3D


func _shop_open() -> bool:
	var s := _scene()
	if s == null or not s.has_node("ShopPanel"):
		return false
	var box := s.get_node_or_null("ShopPanel/ShopBox") as Control
	return box != null and box.visible


func _key(code: String, hold: float = 0.06) -> void:
	var ev := InputEventKey.new()
	ev.keycode = OS.find_keycode_from_string(code)
	ev.physical_keycode = ev.keycode
	ev.pressed = true
	Input.parse_input_event(ev)
	await get_tree().create_timer(hold).timeout
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame


func _hold_move(act: String, on: bool) -> void:
	if on:
		Input.action_press(act)
	else:
		Input.action_release(act)


func _walk_to(tx: float, tz: float, tol: float = 0.35, max_s: float = 8.0) -> void:
	var t0: float = Time.get_ticks_msec() / 1000.0
	while _running:
		var a := _angler()
		if a == null:
			break
		var dx: float = tx - a.global_position.x
		var dz: float = tz - a.global_position.z
		if absf(dx) < tol and absf(dz) < tol:
			break
		if Time.get_ticks_msec() / 1000.0 - t0 > max_s:
			break
		_hold_move("move_left", dx < -0.15)
		_hold_move("move_right", dx > 0.15)
		_hold_move("move_up", dz < -0.15)
		_hold_move("move_down", dz > 0.15)
		await get_tree().process_frame
	for act in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(act)


func _wait_area(area_id: String, max_s: float = 20.0) -> void:
	var g := _game()
	var t0: float = Time.get_ticks_msec() / 1000.0
	while _running and g != null:
		if str(g.get("current_area_id")) == area_id and not bool(g.get("is_traveling")):
			break
		if Time.get_ticks_msec() / 1000.0 - t0 > max_s:
			break
		await get_tree().process_frame


var _shot_counts: Dictionary = {}

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		return
	if _outdir == "":
		var d := _node("GshotDriver")
		if d != null:
			_outdir = str(d.get("outdir"))
	if _outdir == "":
		return
	DirAccess.make_dir_recursive_absolute(_outdir)
	var n: int = int(_shot_counts.get(name, 0)) + 1
	_shot_counts[name] = n
	var p := _outdir.path_join(name + ("" if n == 1 else "_%d" % n) + ".png")   # repeats inside loops keep every frame
	img.save_png(p)
	print("SHOT ", p)


## One full cast -> rise -> strike -> fight -> net -> keep/release cycle.
## Returns "caught", "missed" or "timeout". Reads state; mutates nothing.
func _cast_cycle(fight_shot: bool = false) -> String:
	var f := _fishing()
	if f == null or not _running:
		return "timeout"
	var t0: float = Time.get_ticks_msec()
	# wait for IDLE (a previous cycle may still be resolving)
	while _state() != "IDLE":
		if _state() == "CAUGHT":
			await _keep_or_release()
		if Time.get_ticks_msec() - t0 > 10000.0:
			return "timeout"
		await get_tree().process_frame
	await _key("Space", 0.5) # charge + release cast
	_log("cast released, state=%s" % _state())
	while _state() == "CASTING":
		await get_tree().process_frame
	var shot_fight := false
	while _running:
		var st := _state()
		if st == "RISING":
			_log("rising detected")
			await _key("Space", 0.05) # strike
			await get_tree().process_frame
			_log("struck, state=%s" % _state())
			if _state() != "FIGHTING":
				return "missed"
			continue
		elif st == "FIGHTING":
			if fight_shot and not shot_fight:
				shot_fight = true
				await _shot("05_fight")
			_log("fight begin")
			var holding := false
			var last_log := 0.0
			while _state() == "FIGHTING":
				var ten: float = float(f.get_tension())
				var now: float = Time.get_ticks_msec() / 1000.0
				if now - last_log > 1.0:
					last_log = now
					_log("fight ten=%.2f stam=%.2f hold=%s elapsed=%.1f fps=%.0f" % [ten, float(f.get_stamina()), str(holding), float(f.fight.elapsed), Engine.get_frames_per_second()])
				if ten < 0.6 and not holding:
					Input.action_press("cast")
					holding = true
				elif ten > 0.8 and holding:
					Input.action_release("cast")
					holding = false
				await get_tree().process_frame
			Input.action_release("cast")
			_log("fight end state=%s" % _state())
			while _state() == "NETTING":
				await get_tree().process_frame
			return "caught" if _state() == "CAUGHT" else "missed"
		elif st == "IDLE":
			return "missed"
		if Time.get_ticks_msec() - t0 > 50000.0:
			_log("cycle timeout, state=%s" % _state())
			return "timeout"
		await get_tree().process_frame
	return "timeout"


func _keep_or_release() -> void:
	var cr := _node("Creel")
	if cr != null and int(cr.call("count")) >= int(cr.call("capacity")):
		await _key("R", 0.06)
	else:
		await _key("K", 0.06)


func _fish_until(predicate: Callable, max_rounds: int, area_shot: String) -> int:
	var rounds := 0
	var xs: Array = [-4.0, -0.5, 3.0]
	while _running and rounds < max_rounds:
		if predicate.call():
			break
		await _walk_to(xs[rounds % 3], 1.3, 0.7, 4.0)
		_log("round %d start, state=%s" % [rounds, _state()])
		var res := await _cast_cycle(rounds == 0)
		_log("round %d result %s" % [rounds, res])
		if res == "caught":
			if area_shot != "" and rounds == 0:
				await _shot(area_shot)
			await _keep_or_release()
		rounds += 1
	return rounds


func _open_shop() -> Node:
	if not _shop_open():
		await _key("B", 0.06)
		await get_tree().process_frame
	return _scene().get_node_or_null("ShopPanel")


func _sell_at_hub() -> void:
	await _open_shop()
	await _shot("08_shop_open")
	await _key("Enter", 0.06) # selection 0 = Sell All
	await get_tree().process_frame
	await _shot("09_shop_sold")
	await _key("Escape", 0.06)
	await get_tree().process_frame


func _buy_by_text(panel: Node, text: String) -> void:
	var btns: Array = panel.call("all_buttons")
	for i in btns.size():
		var b := btns[i] as Button
		if b != null and str(b.text).contains(text):
			var moves: int = i - int(panel.get("_sel"))
			var key := "S" if moves >= 0 else "W"
			for k in absi(moves):
				await _key(key, 0.05)
			await _key("Enter", 0.06)
			await get_tree().process_frame
			return
	_log("shop: no button containing '%s'" % text)


func _buy_upgrade_at_hub() -> void:
	var panel: Node = await _open_shop()
	if panel == null:
		_log("shop panel missing"); return
	await _buy_by_text(panel, SHOP_ROD_TEXT)
	await _shot("10_bought_rod")
	await _buy_by_text(panel, SHOP_TIPPET_TEXT)
	await _shot("11_bought_tippet")
	_log("after buying, money=%d" % int(_game().get("money")))
	await _key("Escape", 0.06)
	await get_tree().process_frame


func _run_campaign() -> void:
	var g := _game()
	if g == null:
		return
	_log("start title")
	await _shot("01_title")
	await _key("Space", 0.1)
	await _wait_area("hub")
	await _shot("02_hub")
	# hub -> stream
	await _walk_to(4.6, 2.1, 0.5, 8.0)
	await _key("E", 0.06)
	await _wait_area("stream")
	await _shot("03_stream_arrive")
	_log("stream fishing until gear money is earned")
	var guard := 0
	while int(g.get("money")) < MONEY_TARGET and guard < 15:
		_log("shop trip %d, money=%d" % [guard, int(g.get("money"))])
		guard += 1
		await _fish_until(func() -> bool: return int(_node("Creel").call("count")) >= int(_node("Creel").call("capacity")), 60, "04_first_caught")
		# stream -> hub, sell
		await _walk_to(-5.5, 1.9, 0.5, 8.0)
		await _key("E", 0.06)
		await _wait_area("hub")
		await _sell_at_hub()
		_log("sold, money=%d" % int(g.get("money")))
		# hub -> stream again if still short
		if int(g.get("money")) < MONEY_TARGET:
			await _walk_to(4.6, 2.1, 0.5, 8.0)
			await _key("E", 0.06)
			await _wait_area("stream")
	await _buy_upgrade_at_hub()
	_log("hub->pond")
	await _walk_to(-4.6, 2.1, 0.5, 8.0)
	await _key("E", 0.06)
	await _wait_area("pond")
	await _shot("12_pond_arrive")
	_log("pond fishing until trophy")
	await _fish_until(func() -> bool: return bool(g.get("end_screen_reached")), 80, "13_pond_caught")
	await get_tree().process_frame
	await _shot("14_end_screen")
	var summary := {
		"done": bool(g.get("end_screen_reached")),
		"money": int(g.get("money")),
		"mode": "keys-only",
	}
	print("EVAL ", JSON.stringify(summary))
	_running = false
	get_tree().quit(0 if bool(g.get("end_screen_reached")) else 1)
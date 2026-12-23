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


func hold_action(act: String, on: bool) -> void:
	if on:
		Input.action_press(act)
	else:
		Input.action_release(act)


func _pick_aim_target(f: Node, angler: Node3D) -> Vector3:
	var g := _game()
	if g == null or angler == null:
		return Vector3(0.0, -0.04, -2.5)
	var area: Dictionary = g.get("current_area_data")
	var lanes: Array = area.get("lanes", [])
	var reach: float = float(f.call("get_reach")) - 0.25
	# Fish shadows active (docs/design/2026-12-22-two-view-camera-fish-shadows.md):
	# aim at the nearest visible shadow within reach; lanes stay the fallback.
	var sm := f.get("shadows") as FishShadows
	if sm != null:
		var near: Dictionary = sm.nearest(angler.global_position, reach)
		if not near.is_empty():
			var sp: Vector3 = near["pos"] as Vector3
			return Vector3(sp.x, -0.04, sp.z)
	var best_pos := Vector3(angler.global_position.x, -0.04, -2.5)
	var best_d := 9999.0
	for raw in lanes:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var l := raw as Dictionary
		var lp_arr: Array = l.get("pos", [0.0, -0.04, -2.5])
		var lp := Vector3(float(lp_arr[0]), -0.04, float(lp_arr[2]))
		var d := Vector2(lp.x - angler.global_position.x, lp.z - angler.global_position.z).length()
		if d <= reach and d < best_d:
			best_d = d
			best_pos = lp
	if best_d < 9999.0:
		return best_pos
	for raw in lanes:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var l := raw as Dictionary
		var lp_arr: Array = l.get("pos", [0.0, -0.04, -2.5])
		var lp := Vector3(float(lp_arr[0]), -0.04, float(lp_arr[2]))
		var d := Vector2(lp.x - angler.global_position.x, lp.z - angler.global_position.z).length()
		if d < best_d:
			best_d = d
			best_pos = lp
	return best_pos


func _tap_action(act: String, hold: float = 0.04) -> void:
	Input.action_press(act)
	await get_tree().create_timer(hold).timeout
	Input.action_release(act)
	await get_tree().process_frame


func _aim_and_cast(f: Node) -> void:
	if _state() == "IDLE":
		var target := _pick_aim_target(f, _angler())
		var steer_t := 0.0
		while _running and _state() == "IDLE" and steer_t < 3.0:
			var cur: Vector3 = f.call("get_aim_pos")
			var dx := target.x - cur.x
			var dz := target.z - cur.z
			var in_lane := str(f.call("lane_at", cur)) != ""
			if in_lane and absf(dx) < 0.35 and absf(dz) < 0.35:
				break
			_hold_move("aim_left", dx < -0.15)
			_hold_move("aim_right", dx > 0.15)
			_hold_move("aim_up", dz < -0.15)
			_hold_move("aim_down", dz > 0.15)
			await get_tree().process_frame
			steer_t += get_process_delta_time()
		for act in ["aim_left", "aim_right", "aim_up", "aim_down"]:
			Input.action_release(act)
		await _tap_action("cast", 0.05) # lock aim
		await get_tree().process_frame
	var wait_aim := 0.0
	while _running and _state() != "AIMING" and wait_aim < 1.5:
		await get_tree().process_frame
		wait_aim += get_process_delta_time()
	if _state() == "AIMING":
		Input.action_press("cast") # hold to swing
		if not bool(f.call("is_relaxed_cast")):
			var beat_wait := 0.0
			while _running and _state() == "AIMING" and beat_wait < 3.0:
				var ph: Dictionary = f.call("get_cast_phase")
				if bool(ph.get("in_green", false)):
					break
				await get_tree().process_frame
				beat_wait += get_process_delta_time()
		else:
			await get_tree().process_frame
		Input.action_release("cast")
	await get_tree().process_frame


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
		elif _state() == "AIMING" or _state() == "DRIFTING":
			await _key("X", 0.06)
		if Time.get_ticks_msec() - t0 > 10000.0:
			return "timeout"
		await get_tree().process_frame
	await _aim_and_cast(f)
	_log("cast released, state=%s" % _state())
	while _state() == "CASTING":
		await get_tree().process_frame
	var shot_fight := false
	var drift_start_ms: float = Time.get_ticks_msec()
	var aim_up_on := false
	var aim_down_on := false
	var sasoi_done := false
	var tun: Dictionary = Game.tuning
	var band_mid: float = (float(tun.get("drag_tip_band_low", 0.55)) + float(tun.get("drag_tip_band_high", 0.85))) * 0.5
	while _running:
		var st := _state()
		if st != "DRIFTING":
			if aim_up_on:
				Input.action_release("aim_up")
				aim_up_on = false
			if aim_down_on:
				Input.action_release("aim_down")
				aim_down_on = false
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
			var last_log := 0.0
			while _state() == "FIGHTING":
				var ten: float = float(f.get_tension())
				var surging := bool(f.call("is_fish_surging"))
				var rdir := int(f.call("get_fish_run_dir"))
				var now: float = Time.get_ticks_msec() / 1000.0
				if now - last_log > 1.0:
					last_log = now
					_log("fight ten=%.2f stam=%.2f surge=%s dir=%d elapsed=%.1f fps=%.0f" % [ten, float(f.get_stamina()), str(surging), rdir, float(f.fight.elapsed), Engine.get_frames_per_second()])
				if surging:
					Input.action_release("aim_left")
					Input.action_release("aim_right")
				elif rdir > 0:
					Input.action_press("aim_left")
					Input.action_release("aim_right")
				else:
					Input.action_press("aim_right")
					Input.action_release("aim_left")
				await get_tree().process_frame
			Input.action_release("aim_left")
			Input.action_release("aim_right")
			_log("fight end state=%s" % _state())
			while _state() == "NETTING":
				await get_tree().process_frame
			return "caught" if _state() == "CAUGHT" else "missed"
		elif st == "IDLE":
			return "missed"
		elif st == "DRIFTING":
			if Time.get_ticks_msec() - drift_start_ms > 35000.0:
				if aim_up_on:
					Input.action_release("aim_up")
					aim_up_on = false
				if aim_down_on:
					Input.action_release("aim_down")
					aim_down_on = false
				await _key("X", 0.06)
				return "missed"
			# Keep the rod tip near the drag band midpoint (drag = clean drift).
			var tip_h: float = float(f.call("get_rod_tip_height"))
			if tip_h < band_mid - 0.04:
				if not aim_up_on:
					Input.action_press("aim_up")
					aim_up_on = true
				if aim_down_on:
					Input.action_release("aim_down")
					aim_down_on = false
			elif tip_h > band_mid + 0.04:
				if not aim_down_on:
					Input.action_press("aim_down")
					aim_down_on = true
				if aim_up_on:
					Input.action_release("aim_up")
					aim_up_on = false
			else:
				if aim_up_on:
					Input.action_release("aim_up")
					aim_up_on = false
				if aim_down_on:
					Input.action_release("aim_down")
					aim_down_on = false
			# One sasoi twitch in slow water to help the take. Real key event:
			# Input.action_press never emits the event that sasoi_pulse listens for.
			if not sasoi_done:
				var d: Object = f.get("drift")
				if d != null and float(d.get("current_speed")) <= 0.85 and float(d.get("elapsed")) >= 0.8:
					await _key("Q", 0.04)
					sasoi_done = true
		if Time.get_ticks_msec() - t0 > 50000.0:
			_log("cycle timeout, state=%s" % _state())
			if aim_up_on:
				Input.action_release("aim_up")
			if aim_down_on:
				Input.action_release("aim_down")
			return "timeout"
		await get_tree().process_frame
	if aim_up_on:
		Input.action_release("aim_up")
	if aim_down_on:
		Input.action_release("aim_down")
	return "timeout"


func _keep_or_release() -> void:
	var cr := _node("Creel")
	if cr != null and int(cr.call("count")) >= int(cr.call("capacity")):
		await _key("R", 0.06)
	else:
		await _key("K", 0.06)


func _fish_until(predicate: Callable, max_rounds: int, area_shot: String) -> int:
	var rounds := 0
	var g := _game()
	var is_pond := g != null and str(g.get("current_area_id")) == "pond"
	var xs: Array = [-2.5, 0.0, 2.2] if is_pond else [-4.0, -0.5, 3.0]
	var tz := -0.1 if is_pond else 0.1
	while _running and rounds < max_rounds:
		if predicate.call():
			break
		await _walk_to(xs[rounds % 3], tz, 0.7, 4.0)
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


## Hana's counter has hours (data in data/npc/fishmonger.json). When a run
## reaches the market while it is shut, take the real bed path — the same
## Clock.apply_sleep the 2 AM auto-sleep calls — instead of waiting out the
## night on the wall clock: an overnight wait would cross the 2 AM band and
## trip the auto-sleep, which teleports the angler to player_house (no way
## back to the town shop) mid-wait. Sleeping covers the night; a short
## real-clock wait (bounded by the data: at most the stretch from the wake
## hour to the opening hour) covers whatever is left before opening.
func _wait_market_open() -> void:
	var r := get_tree().root
	if r == null or not r.has_node("Economy") or not r.has_node("Clock"):
		return
	var econ := r.get_node("Economy")
	var clk := r.get_node("Clock")
	var mh: Dictionary = econ.market_hours()
	var open_hour := float(mh["open"])
	var hour := float(clk.hour)
	if bool(econ.is_market_open(hour)):
		return
	_log("market shut at hour %.1f" % hour)
	# Evening closure, or the pre-dawn hours inside the [sleep, wake) band:
	# sleep through the real bed path first so the auto-sleep can never fire
	# mid-wait and move the angler home.
	var tune: Dictionary = _game().get("tuning") if _game() != null else {}
	var wake_hour := float(tune.get("wake_hour", 5.0))
	if hour >= float(mh["close"]) or hour < wake_hour:
		clk.call("apply_sleep", hour)
		hour = float(clk.hour)
		if bool(econ.is_market_open(hour)):
			return
	# Woke before the opening hour: wait the real clock the short stretch
	# left (bounded, and never crossing the sleep band any more).
	var day_len := float(tune.get("day_length_seconds", 1008.0))
	var wait_s: float = maxf(2.0, (open_hour - hour) * day_len / 24.0 + 2.0)
	var t0: float = Time.get_ticks_msec() / 1000.0
	while _running and not bool(econ.is_market_open(float(clk.hour))):
		if Time.get_ticks_msec() / 1000.0 - t0 > wait_s:
			_log("market still shut at hour %.1f after sleeping in" % float(clk.hour))
			return
		await get_tree().process_frame


func _sell_at_town() -> void:
	await _wait_market_open()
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


func _buy_upgrade_at_town() -> void:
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
	await _wait_area("town")
	await _shot("02_town")
	# town -> stream2 (Cedar Brook upper) via exit_W
	await _walk_to(-50.0, 0.0, 0.5, 25.0)
	await _key("E", 0.06)
	await _wait_area("stream2")
	await _shot("03_stream2_arrive")
	_log("stream2 fishing until gear money is earned")
	var guard := 0
	while int(g.get("money")) < MONEY_TARGET and guard < 15:
		_log("shop trip %d, money=%d" % [guard, int(g.get("money"))])
		guard += 1
		await _fish_until(func() -> bool: return int(_node("Creel").call("count")) >= int(_node("Creel").call("capacity")), 60, "04_first_caught")
		# stream2 -> town, sell
		await _walk_to(14.2, 8.5, 0.5, 25.0)
		await _key("E", 0.06)
		await _wait_area("town")
		await _sell_at_town()
		_log("sold, money=%d" % int(g.get("money")))
		# town -> stream2 again if still short
		if int(g.get("money")) < MONEY_TARGET:
			await _walk_to(-50.0, 0.0, 0.5, 25.0)
			await _key("E", 0.06)
			await _wait_area("stream2")
	await _buy_upgrade_at_town()
	_log("town->pond")
	# town -> Mirror Pond via exit_E (~86 m on foot at 3.2 m/s)
	await _walk_to(50.0, 0.0, 0.5, 60.0)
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
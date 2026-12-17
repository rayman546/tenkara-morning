extends RefCounted

# Fish-loss RED tests (docs/design/2026-12-16-fight-cues-fish-loss.md "Fish loss"):
# hook slip on slack (tier-scaled fight_slip_s, 0.8 s grace, slack decay above the
# tension threshold, weak_hookset limit x0.6), tier-scaled snap_sustain_s, tuning
# keys with spec values, outer-25% weak hookset, and the Fishing-level slip escape
# (escaped("slipped"), spec message, fly/tippet kept, hooked lane spooked). The
# APIs do not exist yet, so everything new is touched with dynamic access
# (.get / has_method / guarded set) so the script loads and fails as FAIL
# assertions, never as parse/SCRIPT ERROR.

const DT: float = 0.05
const SLACK_TENSION: float = 0.05
const HIGH_TENSION: float = 0.9
const SLIP_S: Array[float] = [2.6, 2.0, 1.4, 1.2, 1.0]
const SNAP_S: Array[float] = [0.95, 0.75, 0.55, 0.55, 0.55]


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _new_fight(tier: int, tuning: Dictionary = {}, weak: bool = false) -> FishingFight:
	var f := FishingFight.new()
	f.start("fish_iwana_t%d" % tier, tier, 5, tuning, 0.8, 1)
	f.run_timer = 999.0
	f.surge_cooldown = 999.0
	f.is_surging = false
	f.surge_timer = 0.0
	if weak and f.get("weak_hook") != null:
		f.set("weak_hook", true)
	return f


# Drive the fight with tension forced below fight_slip_tension every step (a
# centered rod alone only settles tension near 0.16, above the 0.12 slack line).
func _step_slack(f: FishingFight, seconds: float, tension: float = SLACK_TENSION) -> void:
	var n: int = int(round(seconds / DT))
	for _i in n:
		f.tension = tension
		f.step(DT, 0.0)


func _weak_hook_of(f: FishingFight) -> Variant:
	return f.get("weak_hook")


# --- fight.gd: slack slip, tier-scaled ---

func test_slip_tier1_not_before_limit(t) -> void:
	var f := _new_fight(1)
	_step_slack(f, 2.5)
	t.assert_eq(f.outcome, "", "tier 1 slack for 2.5 s must still be hooked (fight_slip_s[0]=2.6, outcome=%s)" % f.outcome)
	_step_slack(f, 0.3)
	t.assert_eq(f.outcome, "slipped", "tier 1 slack past 2.6 s must end the fight as slipped (outcome=%s)" % f.outcome)
	t.assert_eq(f.get("fail_reason"), "slack", "plain slack slip must set fail_reason 'slack'")


func test_slip_tier3_timing(t) -> void:
	var f := _new_fight(3)
	_step_slack(f, 1.3)
	t.assert_eq(f.outcome, "", "tier 3 slack for 1.3 s must still be hooked (fight_slip_s[2]=1.4, outcome=%s)" % f.outcome)
	_step_slack(f, 0.3)
	t.assert_eq(f.outcome, "slipped", "tier 3 slack for 1.6 s must have slipped (fight_slip_s[2]=1.4, outcome=%s)" % f.outcome)
	t.assert_eq(f.get("fail_reason"), "slack", "tier 3 slip fail_reason must be 'slack'")


func test_no_slip_inside_grace(t) -> void:
	# Tier 5 weak hookset: limit 1.0*0.6 = 0.6 s, shorter than the 0.8 s grace.
	var f := _new_fight(5, {}, true)
	if _weak_hook_of(f) == null:
		t.assert_true(false, "FishingFight.weak_hook must exist (bool) for the grace test")
	_step_slack(f, 0.7)
	t.assert_eq(f.outcome, "", "no slip inside the 0.8 s hookset grace even when the limit is shorter (tier 5 weak, outcome=%s)" % f.outcome)
	t.assert_eq(f.get("fail_reason"), "", "no fail_reason may be set inside the grace window")


func test_slack_time_decays_above_threshold(t) -> void:
	var f := _new_fight(1)
	_step_slack(f, 2.0)
	t.assert_eq(f.outcome, "", "sanity: tier 1 at 2.0 s slack is still hooked")
	_step_slack(f, 1.0, HIGH_TENSION)  # above fight_slip_tension: slack_time decays at 2x rate
	t.assert_eq(f.outcome, "", "high tension must not slip or end the fight")
	_step_slack(f, 0.8)  # fresh slack after the decay is only 0.8 s, well under 2.6 s
	t.assert_eq(f.outcome, "", "tension above the threshold must decay slack_time (2x rate) so cumulative 2.8 s of slack does not slip a tier 1 (limit 2.6 s); outcome=%s" % f.outcome)
	_step_slack(f, 1.0)  # fresh slack 1.8 s: still under 2.6 s
	t.assert_eq(f.outcome, "", "after decayed slack the fight needs the full 2.6 s of fresh slack again; 1.8 s must not slip (outcome=%s)" % f.outcome)
	_step_slack(f, 1.0)  # fresh slack 2.8 s > 2.6 s: over the limit -> slipped
	t.assert_eq(f.outcome, "slipped", "slack must still be able to slip a tier 1 after decay (limit 2.6 s; outcome=%s)" % f.outcome)
	t.assert_eq(f.get("fail_reason"), "slack", "post-decay slip fail_reason must be 'slack'")


func test_weak_hook_shorter_limit(t) -> void:
	var f := _new_fight(3, {}, true)
	if _weak_hook_of(f) == null:
		t.assert_true(false, "FishingFight.weak_hook must exist (bool); weak hookset limit x0.6 cannot be tested without it")
		return
	t.assert_true(f.get("weak_hook") == true, "guard: weak_hook must be settable true")
	_step_slack(f, 0.8)
	t.assert_eq(f.outcome, "", "tier 3 weak hookset limit is 1.4*0.6=0.84 s: still hooked at 0.8 s (outcome=%s)" % f.outcome)
	_step_slack(f, 0.2)
	t.assert_eq(f.outcome, "slipped", "tier 3 weak hookset must slip by 1.0 s (limit 0.84 s; outcome=%s)" % f.outcome)
	t.assert_eq(f.get("fail_reason"), "weak_hookset", "weak hookset slip must set fail_reason 'weak_hookset'")


# --- fight.gd / tuning: tier-scaled snap sustain + tuning keys ---

func test_snap_sustain_scales_by_tier(t) -> void:
	var tuning: Dictionary = DataLoader.load_tuning()
	for tier in range(1, 6):
		var f := FishingFight.new()
		f.start("fish_x", tier, tier, tuning, 0.8, 1)
		t.assert_near(f.snap_sustain_s, SNAP_S[tier - 1], 0.001,
			"tier %d snap_sustain_s must be %.2f (tier-scaled overload), got %s" % [tier, SNAP_S[tier - 1], f.snap_sustain_s])


func test_tuning_keys_exist(t) -> void:
	var tuning: Dictionary = DataLoader.load_tuning()
	t.assert_near(float(tuning.get("fight_slip_tension", NAN)), 0.12, 0.0001, "tuning fight_slip_tension must exist and be 0.12")
	var slip_arr: Variant = tuning.get("fight_slip_s")
	t.assert_true(slip_arr is Array and (slip_arr as Array).size() == 5, "tuning fight_slip_s must be a 5-entry array by tier")
	if slip_arr is Array and (slip_arr as Array).size() == 5:
		for tier in range(5):
			t.assert_near(float((slip_arr as Array)[tier]), SLIP_S[tier], 0.001,
				"tuning fight_slip_s[%d] must be %.1f, got %s" % [tier, SLIP_S[tier], str((slip_arr as Array)[tier])])
	var snap_arr: Variant = tuning.get("snap_sustain_s")
	t.assert_true(snap_arr is Array and (snap_arr as Array).size() == 5, "tuning snap_sustain_s must be a 5-entry array by tier")
	if snap_arr is Array and (snap_arr as Array).size() == 5:
		for tier in range(5):
			t.assert_near(float((snap_arr as Array)[tier]), SNAP_S[tier], 0.001,
				"tuning snap_sustain_s[%d] must be %.2f, got %s" % [tier, SNAP_S[tier], str((snap_arr as Array)[tier])])
	t.assert_near(float(tuning.get("slip_spook_s", NAN)), 90.0, 0.001, "tuning slip_spook_s must exist and be 90 (lane spook after a slip)")


# --- fishing.gd: weak hookset from strike timing ---

func _hook_risen(f) -> float:
	# Cast, rise, return the bite window so callers can time the strike.
	f.cast_to(Vector3(-1.2, -0.04, -2.1))
	f.advance_time(0.4)
	f.trigger_rise("fish_iwana_t1", true)
	return float(f.bite.window_seconds)


func test_strike_outer_25pct_is_weak(t) -> void:
	var g := _autoload("Game")
	var fl := _autoload("Fishing")
	t.assert_true(g != null and fl != null, "Game/Fishing autoload missing")
	if g == null or fl == null:
		return
	g.load_area("stream2")
	fl.set_seed(1)
	fl.reset()
	var win := _hook_risen(fl)
	t.assert_true(win > 0.0, "bite window must be positive (got %s)" % str(win))
	fl.advance_time(win * 0.08)  # early outer 25 % of the window
	t.assert_true(fl.strike(), "strike at 8% of the window must hook")
	t.assert_eq(fl.get_state(), "FIGHTING", "state must be FIGHTING after a hooking strike")
	var wh: Variant = fl.fight.get("weak_hook")
	t.assert_true(wh != null, "FishingFight.weak_hook must exist")
	t.assert_true(wh == true, "a strike in the outer 25% of the bite window must hook weakly (weak_hook=true)")
	fl.rod_angle_input = 0.0
	fl.reset()
	# Late outer edge: strike at 95% of the window is weak too.
	fl.set_seed(1)
	fl.reset()
	var win2 := _hook_risen(fl)
	fl.advance_time(win2 * 0.95)
	t.assert_true(fl.strike(), "strike at 95% of the window must still hook")
	var wh2: Variant = fl.fight.get("weak_hook")
	t.assert_true(wh2 != null and wh2 == true, "a strike at the late outer edge of the window must also hook weakly (weak_hook=true, got %s)" % str(wh2))
	fl.rod_angle_input = 0.0
	fl.reset()


func test_strike_middle_is_not_weak(t) -> void:
	var g := _autoload("Game")
	var fl := _autoload("Fishing")
	t.assert_true(g != null and fl != null, "Game/Fishing autoload missing")
	if g == null or fl == null:
		return
	g.load_area("stream2")
	fl.set_seed(1)
	fl.reset()
	var win := _hook_risen(fl)
	fl.advance_time(win * 0.5)  # middle of the window
	t.assert_true(fl.strike(), "strike at the middle of the window must hook")
	var wh: Variant = fl.fight.get("weak_hook")
	t.assert_true(wh != null, "FishingFight.weak_hook must exist")
	t.assert_true(wh == false, "a strike in the middle of the bite window hooks normally (weak_hook=false, got %s)" % str(wh))
	fl.rod_angle_input = 0.0
	fl.reset()


# --- fishing.gd: slipped escape, message, gear kept, lane spook ---

func test_slipped_fight_escape(t) -> void:
	var g := _autoload("Game")
	var fl := _autoload("Fishing")
	t.assert_true(g != null and fl != null, "Game/Fishing autoload missing")
	if g == null or fl == null:
		return
	var events: Array[String] = []
	var on_escaped := func(reason: String) -> void:
		events.append(reason)
	if not fl.escaped.is_connected(on_escaped):
		fl.escaped.connect(on_escaped)
	g.load_area("stream2")
	fl.set_seed(1)
	fl.reset()
	var win := _hook_risen(fl)
	fl.advance_time(win * 0.5)  # good timing: normal hook
	t.assert_true(fl.strike(), "strike must hook the risen fish")
	t.assert_eq(fl.get_state(), "FIGHTING", "state must be FIGHTING after strike")
	var lane: String = str(fl.active_lane_id)
	t.assert_true(lane != "", "the hooked cast must be in a lane for the spook check (active_lane_id was empty)")
	var fly_before: String = str(g.active_loadout.fly_or_bait_id)
	var tippet_before: String = str(g.active_loadout.tippet_id)
	var fight_f: Variant = fl.fight
	if fight_f != null and fight_f.get("surge_cooldown") != null:
		fight_f.set("surge_cooldown", 999.0)
	var guard := 0
	while fl.get_state() == "FIGHTING" and guard < 120:
		fl.fight.tension = SLACK_TENSION
		fl.advance_time(DT)
		guard += 1
	t.assert_true(events.has("slipped"), "a fully slack tier 1 fight must emit escaped(\"slipped\") (events=%s)" % str(events))
	t.assert_eq(fl.last_escape_message, "The hook pulled free — keep the line tight.",
		"slipped escape must set the spec message on last_escape_message")
	t.assert_eq(str(g.active_loadout.fly_or_bait_id), fly_before, "a hook slip must keep the fly")
	t.assert_eq(str(g.active_loadout.tippet_id), tippet_before, "a hook slip must keep the tippet")
	if lane != "":
		var now_s: float = float(fl.get("_clock_s"))
		var spook: float = float(fl.cast_tracker.spook_multiplier(lane, now_s))
		t.assert_true(spook < 1.0, "the hooked lane must be spooked right after a slip (spook_multiplier must be < 1, got %s)" % str(spook))
	fl.rod_angle_input = 0.0
	fl.reset()
	if fl.escaped.is_connected(on_escaped):
		fl.escaped.disconnect(on_escaped)


func test_slipped_weak_hookset_message(t) -> void:
	var g := _autoload("Game")
	var fl := _autoload("Fishing")
	t.assert_true(g != null and fl != null, "Game/Fishing autoload missing")
	if g == null or fl == null:
		return
	var events: Array[String] = []
	var on_escaped := func(reason: String) -> void:
		events.append(reason)
	if not fl.escaped.is_connected(on_escaped):
		fl.escaped.connect(on_escaped)
	g.load_area("stream2")
	fl.set_seed(1)
	fl.reset()
	var win := _hook_risen(fl)
	fl.advance_time(win * 0.08)  # outer edge: weak hookset
	t.assert_true(fl.strike(), "outer-edge strike must hook")
	var wh: Variant = fl.fight.get("weak_hook")
	t.assert_true(wh == true, "the outer-edge strike must set fight.weak_hook (got %s)" % str(wh))
	var fight_f: Variant = fl.fight
	if fight_f != null and fight_f.get("surge_cooldown") != null:
		fight_f.set("surge_cooldown", 999.0)
	var guard := 0
	while fl.get_state() == "FIGHTING" and guard < 120:
		fl.fight.tension = SLACK_TENSION
		fl.advance_time(DT)
		guard += 1
	t.assert_true(events.has("slipped"), "a slack weak-hookset fight must emit escaped(\"slipped\") (events=%s)" % str(events))
	t.assert_eq(fl.last_escape_message, "Light hookset — it shook loose.",
		"a weak-hookset slip must set the spec weak message on last_escape_message")
	fl.rod_angle_input = 0.0
	fl.reset()
	if fl.escaped.is_connected(on_escaped):
		fl.escaped.disconnect(on_escaped)
extends RefCounted

# RED tests — round 2 item 1 "Slack is unreachable (bug)"
# (docs/design/2026-12-16-fight-cues-fish-loss.md "Topher's play (2026-12-16 night) → round 2").
#
# The rule under test: FOLLOWING THE FISH GIVES SLACK. Opposition < 0 (rod pointed the
# way the fish runs) must lower the target load: base = 0.16 * (1 + opposition) for
# opposition in [-1, 0), full follow -> 0; centred stays 0.16; tier-scaled slip timers
# decide when the hook pulls free.
#
# The fight is driven ONLY through start() and step(dt, rod_input). tension and
# slack_time are never assigned (today fight.gd floors load at 0.16 > fight_slip_tension
# 0.12, so every follow-driven assertion below fails while the bug exists).
# The RNG is seeded via start(); run_dir is set explicitly after start() and the rod
# re-follows f.run_dir every step so lateral-bound flips stay covered.

const DT: float = 0.05
const SLIP_TENSION: float = 0.12  # tuning fight_slip_tension
const CENTRED_LOAD: float = 0.16
const HALF_FOLLOW_LOAD: float = 0.08  # 0.16 * (1 + (-0.5)) under the new rule
const OPPOSED_LOAD: float = 0.66  # 0.50 * 1 + 0.16, tier 1 vs tier 5 gear


func _tuning() -> Dictionary:
	return DataLoader.load_tuning()


func _fight(tier: int, seed: int) -> FishingFight:
	var f := FishingFight.new()
	f.start("fish_iwana_t%d" % tier, tier, 5, _tuning(), 0.8, seed)
	f.run_dir = 1  # explicit; the seeded run timer may still flip run_dir mid-test
	return f


# Follow the fish: rod_input = run_dir (full follow, opposition -1) until the fight
# ends or limit_s elapses. Returns elapsed seconds at outcome "slipped", or -1.0.
func _follow_until_end(f: FishingFight, limit_s: float) -> float:
	var t: float = 0.0
	while f.outcome == "" and t < limit_s - 0.001:
		f.step(DT, float(f.run_dir))
		t += DT
	return t if f.outcome == "slipped" else -1.0


# --- centred rod: the 0.16 floor holds, no slip ---

func test_centred_rod_holds_floor_no_slip(t) -> void:
	var f := _fight(1, 7)
	var n: int = int(round(10.0 / DT))
	for _i in n:
		f.step(DT, 0.0)
	t.assert_near(f.tension, CENTRED_LOAD, 0.005,
		"a centred rod must settle at the 0.16 floor (tension=%.4f)" % f.tension)
	t.assert_eq(f.outcome, "", "a centred rod at 0.16 must never slip in 10 s (outcome=%s)" % f.outcome)
	t.assert_eq(f.get("fail_reason"), "", "no centred fight may set a fail_reason (got %s)" % str(f.get("fail_reason")))


# --- full follow drops tension below the slip threshold within 1 s ---

func test_full_follow_drops_tension_below_slip(t) -> void:
	var f := _fight(3, 11)
	var t_below: float = -1.0
	var elapsed: float = 0.0
	for _i in int(round(1.0 / DT)):
		f.step(DT, float(f.run_dir))
		elapsed += DT
		if t_below < 0.0 and f.tension < SLIP_TENSION:
			t_below = elapsed
	t.assert_true(t_below >= 0.0,
		"full follow (opposition -1) must drop tension below fight_slip_tension 0.12 within 1 s (tension=%.4f)" % f.tension)


# --- tier 3 full follow slips within grace + fight_slip_s[2] + 1 s ---

func test_full_follow_tier3_slips(t) -> void:
	var f := _fight(3, 11)
	var t_end := _follow_until_end(f, 0.8 + 1.4 + 1.0)  # grace 0.8 + limit 1.4 + 1 s
	t.assert_eq(f.outcome, "slipped",
		"a tier 3 fish followed full-time must slip within grace+1.4+1 s (outcome=%s, fail_reason=%s)"
		 % [f.outcome, str(f.get("fail_reason"))])
	t.assert_eq(f.get("fail_reason"), "slack",
		"a plain full-follow slip must set fail_reason 'slack'")
	t.assert_true(t_end > 0.0 and t_end <= 3.2,
		"tier 3 slip must land inside 3.2 s (elapsed=%s)" % str(t_end))


# --- tier 1 slip takes longer than tier 3 ---

func test_tier1_slip_takes_longer_than_tier3(t) -> void:
	var f3 := _fight(3, 11)
	var t3 := _follow_until_end(f3, 0.8 + 1.4 + 1.0)
	var f1 := _fight(1, 11)
	var t1 := _follow_until_end(f1, 0.8 + 2.6 + 1.0)  # grace 0.8 + limit 2.6 + 1 s
	t.assert_eq(f3.outcome, "slipped", "guard: tier 3 full follow must slip (outcome=%s)" % f3.outcome)
	t.assert_eq(f1.outcome, "slipped",
		"a tier 1 fish followed full-time must still slip within grace+2.6+1 s (outcome=%s)" % f1.outcome)
	t.assert_true(t1 > t3,
		"tier 1 (limit 2.6 s) must take longer to slip than tier 3 (limit 1.4 s): t1=%s t3=%s" % [str(t1), str(t3)])


# --- opposing again before the limit resets the slack and avoids the slip ---
# Follow 1.5 s (~1.4 s of slack, under the 2.6 s tier 1 limit), oppose 1 s (tension
# back to ~0.66, slack decays at 2x and clears fully), then follow 1.5 s again. Left
# alone the two cycles accrue ~2.7 s of slack (> the 2.6 s limit) and slip, so this
# only survives if opposing clears the accrued slack; total line_out stays ~3.2 m,
# below the 4.5 m limit, and the guard below proves slack really accrued.

func test_opposing_before_limit_resets_no_slip(t) -> void:
	var f := _fight(1, 11)
	var min_tension := 1.0
	for _i in int(round(1.5 / DT)):  # follow cycle 1: ~1.4 s of accrued slack (limit 2.6)
		f.step(DT, float(f.run_dir))
		min_tension = minf(min_tension, f.tension)
	t.assert_true(min_tension < SLIP_TENSION,
		"follow cycle 1 must drive tension below fight_slip_tension 0.12 so slack accrues before opposing (min tension=%.4f)" % min_tension)
	for _i in int(round(1.0 / DT)):  # oppose fully: tension back to 0.66, slack decays 2x and clears
		f.step(DT, -float(f.run_dir))
	t.assert_near(f.tension, OPPOSED_LOAD, 0.02,
		"full opposition must pull the load back to ~0.66 (tension=%.4f)" % f.tension)
	for _i in int(round(1.5 / DT)):  # follow cycle 2: without the opposing reset ~2.7 s total would slip
		f.step(DT, float(f.run_dir))
	t.assert_eq(f.outcome, "",
		"opposing mid-fight must reset the slack timer: the fight must still be running after 1.5 s + 1.5 s of follow (outcome=%s, fail_reason=%s)"
			% [f.outcome, str(f.get("fail_reason"))])
	t.assert_eq(f.get("fail_reason"), "",
		"a fight cleared by opposition must carry no fail_reason (got %s)" % str(f.get("fail_reason")))
	t.assert_true(f.line_out < f.max_line_out,
		"the schedule must keep line_out under the %.1f m limit (line_out=%.3f)" % [f.max_line_out, f.line_out])


# --- partial follow (0.5) gives load ~0.08 ---

func test_partial_follow_half_load(t) -> void:
	var f := _fight(1, 11)
	for _i in int(round(1.0 / DT)):
		f.step(DT, 0.5 * float(f.run_dir))
	t.assert_near(f.tension, HALF_FOLLOW_LOAD, 0.005,
		"partial follow at 0.5 must settle load ~0.08 = 0.16*(1+(-0.5)) (tension=%.4f)" % f.tension)
	t.assert_eq(f.outcome, "", "1 s of partial follow must not end the fight (outcome=%s)" % f.outcome)

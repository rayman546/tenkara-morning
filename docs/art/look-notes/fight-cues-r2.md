# Fight cues round 2 — look notes (2026-12-16)

Scenario `tests/scenarios/fight_cues_r2.json`, gshot fast run into
`~/Games/vibes/tenkara-reference/review/2026-12-16-fight-cues-r2/`.
Fish: fish_yamame_t2 (tier 2, gear tier 2), stream2, cast (-5, -0.5); fish runs left
(run_dir −1): oppose = aim_right, follow = aim_left. Staging starts the fish offset
right (fish_x 3.5) so 04→05→06 is one continuous left run that slips from following —
no mid-fight teleport. Evals: 01 tension 0.161; 02 tension 0.570; 03 tension 0.953
(over_tension_time 0.0); 04 fish_x +1.42 / tension 0.160; 05 fish_x −0.21 / tension
0.000; 06 state IDLE, slip message shown, fish_x −2.12 (no bound flip); weak_hook false.

One line per frame, only what is visible:

- **01_rod_low_centered** — Rod runs from the angler's hands up-left at near-full
  extension with only a slight kink near the tip; the line hangs in a long shallow sag to
  the fish mid-water; no tension arc drawn; HUD "Fighting ·· Sakasa Kebori", banner
  "Pull opposite with Left/Right Arrows (ease on surge)".
- **02_rod_mid_oppose** — The rod bends down-left toward the fish, its tip dropped a
  visible step below the 01 position; a green arc segment is drawn above the tip; the line
  runs taut and nearly straight from tip to fish.
- **03_rod_high_oppose_surge** — The rod bends down-left hardest of the set, the tip
  dropping well below both earlier frames; a large yellow/olive arc spans above the tip
  (much bigger and warmer than the green mark in 02); a pale crescent boil sits left of the
  fish; line taut; "SURGE! Ease rod to center!" banner mid-screen and at the bottom.
- **04_fight_run_left_unsteered** — Rod back to near-full extension with a faint tip kink,
  reading like 01; long shallow line sag; a small green sliver by the tip; the fish sits
  right of centre; banner back to the pull-opposite hint.
- **05_rod_following_run** — The rod tip bows toward the fish side with a wide slack loop
  hanging in the line above the water (tension 0.000); a faint pale arc-gauge sliver is
  still visible above/right of the tip.
- **06_hook_slip_message** — State "Idle ·· Sakasa Kebori"; message box reads "The hook
  pulled free — keep the line tight."; angler idle inside the aim circle, no line or arc in
  the water, the fish silhouette close by.

Final line: does the rod alone (ignore the arc) tell low / mid / high load apart at a
glance? Yes — the tip drops by roughly 60 px from 01 to 02 and roughly 95 px from 01 to
03, so the straight / dropped / deeply dropped rod reads low, mid and high at a glance;
the 05 slack loop is the one cue that reads instantly.

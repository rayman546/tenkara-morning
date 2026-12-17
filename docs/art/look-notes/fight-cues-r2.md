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
  extension, nearly straight with a slight kink near the tip; a small green sliver is
  drawn at the rod tip; the line hangs in a long shallow sag to the fish mid-water;
  HUD "Fighting ·· Sakasa Kebori", banner "Pull opposite with Left/Right Arrows
  (ease on surge)".
- **02_rod_mid_oppose** — The rod bends down-left toward the fish, its tip dropped a
  visible step below the 01 position; a green arc curves above the tip; the line runs
  taut and nearly straight from tip to fish.
- **03_rod_high_oppose_surge** — The rod bends down-left hardest of the set, the tip
  dropping well below both earlier frames toward the fish; a large yellow/olive arc
  spans above the tip (much bigger and warmer than the green mark in 02); a pale
  crescent boil sits left of the fish; line taut; "SURGE! Ease rod to center!" banner
  mid-screen and at the bottom.
- **04_fight_run_left_unsteered** — Rod back to near-full extension with a faint tip
  kink, reading like 01; long shallow line sag; a small green sliver by the tip; the
  fish sits right of centre; banner back to the pull-opposite hint.
- **05_rod_following_run** — Rod stands nearly upright from the angler's hands, only
  slightly tilted, while the line hangs in a wide slack belly low over the water toward
  the fish (tension 0.000); a faint pale sliver is visible to the right of the tip and
  slightly below it.
- **06_hook_slip_message** — State "Idle ·· Sakasa Kebori"; message box reads "The hook
  pulled free — keep the line tight."; angler idle inside the aim circle, fish silhouette
  close by; no line in the water, but a small pale crescent/boil is still visible near
  the fish inside the aim circle.

Final line: does the rod alone (ignore the arc) tell low / mid / high load apart at a
glance? Yes — 01 is near-straight and reads low, 02 visibly drops the tip and reads
mid, 03 bends deepest with the tip dropped toward the fish and reads high; the three
rod silhouettes are clearly distinct at a glance. No pixel measurements were taken in
this rewrite, so the drop is described qualitatively.

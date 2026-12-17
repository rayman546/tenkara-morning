# Rod + line v2 — review frames (2026-12-16)

Scenario `tests/scenarios/rod_line_v2.json`, one `GSHOT_FAST=1 tools/gshot` run, exit 0, no WARN/TIMEOUT
(gshot prints renderer "leaked at exit" ERROR lines when the scenario switches scenes mid-run; harmless
cleanup noise, not script errors). Clock paused; natural bites off. Drive knobs actually used:
`Fishing.fight.tension` IS overwritten every frame by `fight.step()` (lerp toward `target_load`), so each
load state was pinned by setting `fight.tension` via eval immediately before the shot AND holding the rod
opposite the run (`fight.run_dir = -1` + `KeyBot.hold_action('aim_right')`, which converges tension to
~0.66); 0.95 is a direct `fight.tension` set captured 1–2 frames later (drifts to ~0.85–0.95); 0.15/0.25
is the neutral-rod steady state (~0.16–0.24). Surge forced with `fight.surge_cooldown = 0.4` + 0.6 s wait
(`is_fish_surging()` verified true before both 07 shots). 02 drag is `drift.drag_amount`/`drag_tension`
set to 0.9 one frame before the shot (not a natural drag build-up). Tension at shots (`Fishing.get_tension()` evals) — pond: 03 = 0.238, 04 = 0.657, 05 = 0.95;
stream2: 03 = 0.238, 04 = 0.657, 05 = 0.95.

Frames in `/home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-rod-line-v2/`:

- **pond_01_drift_slack** — Rod nearly straight, leaning upright; line leaves the tip in one wide lazy
  slack loop down to the orange fly mid-water left: clear positive sag, no clipping.
- **pond_02_drift_drag** — Same drift with drag 0.9: the slack loop is gone, line is a single near-straight
  segment tip→fly; tip sits a touch lower. Taut-vs-slack reads instantly against 01.
- **pond_03_fight_unloaded** — Rod almost straight with only a slight top curve; line visibly slack but
  rendered as an angular zigzag (chain nodes show as straight segments, not a smooth catenary).
- **pond_04_fight_sweetspot** — Fight close-up camera: rod is mostly hidden behind the angler's body; the
  line runs to the fish near-straight with a slight sag. Rod bend itself is barely visible at this framing.
- **pond_05_fight_overloaded** — Same close-up: line straighter and at a steeper angle than 04; rod still
  occluded, only a marginally deeper lean. Difference from 04 is carried by the line and the HUD bar, not
  the rod silhouette.
- **pond_06_hookset_whip** — Rod clearly bent with a kink near the tip (whip); line still loose and wavy
  behind the kick. Bend is obvious in this frame.
- **pond_07_surge_kick** — Rod arcs clearly camera-right over the angler; white ripple ring on the water
  (surge marker) and SURGE banner. Bend + ring read as an event.
- **pond_08_steer_left** — Line sags in a broad soft arc; rod offset to the angler's right (lateral
  steering bend); tension marker at far left (low). The Line Tension panel occludes the middle of the rod.
- **stream_01_drift_slack** — Rod near-straight leaning right; line hangs in a clean parabola from tip to
  the orange fly right of the angler: textbook slack sag, nothing clipped.
- **stream_02_drift_drag** — Drag 0.9: sag collapses to an almost-straight line, tip slightly lower/
  forward. Unmistakable change from 01.
- **stream_03_fight_unloaded** — Rod nearly straight with a shallow arc in the top half; line slack with a
  small zigzag near the fly.
- **stream_04_fight_sweetspot** — Rod in a clean parabolic arc, tip up-forward; line near-straight to the
  fish right. HUD bar orange ~65 %.
- **stream_05_fight_overloaded** — Rod bent deeper than 04 with the tip pulled further forward/down; line
  perfectly straight; HUD bar red ~95 %. Deeper, but 04 and 05 are closer than 01-vs-02.
- **stream_06_hookset_whip** — Rod clearly bent in a curve from the butt up to the tip, kink near the
  tip; line loose and wavy to the right mid-kick. The tip whip reads as clearly as `pond_06` (arguably
  more so — the rod is a little larger in this framing).
- **stream_07_surge_kick** — Rod bent hard with a strong arc, white ripple ring beside the angler (surge
  splash), SURGE banner; tension marker low mid-bar (rod released before the kick).
- **stream_08_steer_left** — Rod canted camera-left, line a slack drooping arc to the left; ripple ring
  still visible; lower rod partially behind the HUD panel.
- **stream/state check** — Final state FIGHTING in both areas; `Game.state_summary()` evals clean.

Notes/glitches: the pond fight close-up hides the rod behind the angler and the Line Tension panel sits
over the rod/line at both areas — for load-state review the stream framing is the readable one. Low-load
slack line shows visible polyline zigzag (pond_03, stream_03). No rod-through-terrain clipping seen in
any frame. The white ripple ring appears only with surge frames (likely intended feedback).

**Can the three load states be told apart at a glance?** Yes on the stream framing — straight rod + sagging
line (unloaded), clean mid-rod arc + straight line (sweet spot), deepest bend + rock-steady line (over-
loaded) — but sweet-vs-over is subtler than the others at this rod size, and on the pond close-up camera
(rod behind the body, HUD over it) sweet vs overloaded collapses to line straightness + HUD bar, so at a
glance the three states are only fully legible from the stream-style side view.

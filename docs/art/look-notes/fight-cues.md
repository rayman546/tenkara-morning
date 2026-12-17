# Fight-cues review frames (2026-12-16, crew tomato, re-shoot after review; all 5 frames opened)

Frames: `tenkara-reference/review/2026-12-16-fight-cues/` (stream2, 05:00, clock paused).
Scenario: `tests/scenarios/fight_cues.json` — 01–03 cast `Vector3(-5.0, 0.0, -0.5)` so the fish runs
genuinely LEFT of the angler; 04 RE-CASTS to `Vector3(5.0, 0.0, -0.5)`, hooks again, then runs 1.2 s
unsteered, so 04 is a genuine hard-RIGHT run. 03/04 have NO tension overrides.
Run readings: 01 tension 0.657; 02 tension 1.025 with `over_tension_time` 0.317; 03 fish_x −1.967,
tension 0.161; 04 fish_x +1.122 (right of the angler), tension 0.160; 05 slipped with `weak_hook` false.
Unpinned, the fight tension decays from ~0.9 to ~0.16 within ~0.3 s of a free run, so at the drawn
frame the arc is a sliver and the pull-side rod bend is small — that is the real unsteered state, not
a pinned-tension artifact (the old pinned-vs-decayed contradiction is gone: nothing is pinned now).

**Arc position (re-checked against the current frames and `game/ui/fishing_hud.tscn`):** the tension arc
is a screen-space Control anchored top-centre (anchor 0.5, offset_top −252 px) — in every fight frame it
draws at the TOP-CENTRE of the screen above the tree line, NOT next to the angler and NOT world-anchored
to the fish/line. The earlier note that it "moved next to the angler" does not match these frames.

- **01 fight sweet spot (tension 0.66):** a GREEN partial arc (roughly a quarter of the semicircle) at
  top-centre; the line runs from the rod tip (angler bottom-right) out to the LEFT across the water; the
  bottom hint banner reads "Pull opposite with Left/Right Arrows (ease on surge)". No old FightPanel
  bars. Fish not visible (underwater).
- **02 over-tension (tension 1.02, accruing):** a RED full semicircle arc at top-centre; two "SURGE! Ease
  rod to center!" banners (one mid-water near the line entry, one at the bottom edge); the line still runs
  left from the rod tip. No old bars.
- **03 fish running hard left (unsteered, 1.2 s, fish_x −1.97):** the tension arc is a small GREEN sliver
  at top-centre (tension 0.161). The line bows LEFT of the angler — the fish is genuinely left — but the
  sweep sags, not taut, because tension has decayed; the rod tip leans left with the line, bend shallow.
  Bottom hint banner still shows. No old bars.
- **04 fish running hard right (re-cast right, hookset, unsteered 1.2 s, fish_x +1.12):** the camera and
  angler are now centre-left in the water (HUD "Fighting · Deep Pool"); the line sweeps clearly to the
  RIGHT of the angler — the rod tip leans right of upright and the line bows right into the water on the
  right side of the frame — a true mirror of 03. The arc is again a small green sliver at top-centre
  (tension 0.160). No old bars.
- **05 hook slip (normal timing, `weak_hook` false):** back to Idle; the upper banner reads "The hook
  pulled free — keep the line tight." (confirmed via `Fishing.last_escape_message`). No arc, no bars; the
  aim ring is on the ground.

**Gone:** the old debug fight bars are absent from every fight frame (default gauge = Arc).
**Rod toward the fish, honest read:** with tension left to itself the fight decays to ~0.16 within ~0.3 s,
and `pull_side ∝ tension`, so an unsteered 1.2 s run shows only a shallow lean toward the fish, never the
full bend. The bend only reads clearly while the line is loaded (as in 01).

# Fish-feel review — directional fight bar on the real HUD (gshot look frames)

Job: `fight-review-frames`. Scenario `tests/scenarios/fish_feel_review.json`, stream2,
`GSHOT_FAST=1 tools/gshot ... shots`. Frames `shots/fish_feel_0*.png` — all 5 opened with vision.

## What was built (per DESIGN.md "Fight" + `game/ui/fishing_hud.tscn`)
- `FightPanel/VBox/StruggleTrack` is the directional struggle track: `TrackBg` (dark bed),
  `CenterTick` (rod-neutral centre), `FishMarker` and `RodMarker`. Both markers are placed by
  `_place_track_marker()` in `game/ui/fishing_hud.gd`: `RodMarker` ← `get_rod_angle()` (1:1
  across the track), `FishMarker` ← `get_fish_pull()` — the fish's NORMALISED velocity
  (`fish_velocity / nominal`, clamped ±1), so the fish marker sits where the fish is *pulling*,
  not where it has drifted to. `FishMarker` turns red-dominant while surging. `TensionBar` /
  `StaminaBar` remain below the track. The rise banner doubles as the surge banner
  ("SURGE! Ease rod!" above the panel, "SURGE! Ease rod to center!" in the bottom bar) while
  `FIGHTING and is_fish_surging()`; otherwise the bottom bar shows the control hint.

## How the run was made (deviations from the brief, all forced)
- gshot `eval` runs a GDScript `Expression`: **assignment is not supported**
  (`Fishing.fight.run_dir = -1` → `EVAL {"error":"Expected '="}`), so the brief's forced
  fight-state evals are impossible from a scenario. Instead: `KeyBot.hold_action('aim_right'/
  'aim_left')` drives `rod_angle_input` through `area_base`'s normal input path, and the fight
  state is taken from the seeded sim: `Fishing.set_seed(4)` + `fish_yamame_t2` (tier 2, so the
  natural surge fires ~1.6 s after the strike; the brief's `fish_iwana_t1` is tier 1 and can
  never surge). Seed 4 was probed headless (`.crew-scratch/probe_fight.gd`): `run_dir=-1`,
  longest `run_timer` of the dir=-1 seeds (no direction flip inside the shot window).
- Shot times (engine seconds after the strike): 01@0.40, 02@0.75, 03@1.15, 04@1.35, 05@1.70 —
  tuned so 04 lands **before** the natural surge (~1.6 s) and 05 inside it. Verified: no surge
  banner in 04, surge banner + red marker in 05.

## Evaluated values (verbatim from the run)
- 01: `run_dir=-1`, `get_fish_pull()=-0.689`
- 02: `get_rod_angle()=1.0`, `get_fish_pull()=-0.436`
- 03: `get_fish_pull()=-0.366`
- 04: `get_rod_angle()=-1.0`, `get_fish_pull()=-0.880`
- 05: `is_fish_surging()=true`, `get_fish_pull()=-0.578`, final `Game.state_summary()`
  `tension=0.93`, `fishing_state="FIGHTING"`, frame 174.

## Per frame (what I SEE)
- **fish_feel_01_centered_fish_left** — I SEE the FightPanel bottom-centre over the angler's
  legs: the struggle-track row with a small blue square (fish marker) left of centre and the
  pale-yellow rod knob AT the centre — the knob covers the `CenterTick`, so no tick is visible
  under a centred rod; "Line Tension" green bar low; "Fish Stamina" red bar full-width; hint bar
  reads "Pull opposite with Left/Right Arrows (ease on surge)". Rod centred, fish pulling left —
  matches `run_dir=-1`, pull −0.69.
- **fish_feel_02_opposing_rod_right_fish_left** — I SEE the yellow rod knob hard at the RIGHT
  end of the track while the blue fish marker sits left of the (now visible) white centre tick,
  a step TOWARD centre vs 01; "Line Tension" green fill ~50–55%; "Fish Stamina" red with a
  reduced lighter tip at the right end. Rod right / fish left = opposing; pull already dropped
  0.69 → 0.44.
- **fish_feel_03_opposed_fish_slowed** — I SEE rod knob still at the far right, the blue marker
  left of the centre tick and marginally closer to it than in 02 (pull 0.44 → 0.37 — opposing
  keeps bleeding the fish's pull), "Line Tension" now ORANGE at ~55% from sustained opposing
  load; stamina red with the lighter tip still showing.
- **fish_feel_04_same_direction_running** — clean pre-surge frame (hint bar back, no SURGE
  banner, no surge ripple on the water): I SEE the yellow rod knob hard at the LEFT end
  (rod −1.0, same direction as the left-running fish) with a full-size blue `FishMarker` right
  next to it at the far left, the white `CenterTick` visible mid-track, "Line Tension" green at
  ~20% (load released), stamina red with the lighter tip. Pull jumped 0.37 → 0.88: the
  same-direction rod lets the fish run.
- **fish_feel_05_surge_red_marker** — I SEE the fish marker now RED, left of the white centre
  tick, with the yellow rod knob at the far right (full opposing during the surge), "Line
  Tension" RED at ~80–85% (eval 0.93 — close to the snap threshold by design), stamina red with
  the lighter tip, both SURGE banners up, and the white surge ripple ring on the water left of
  the angler. Red surge marker confirmed; `is_fish_surging()=true`, pull −0.58.

## Direction check (opposing vs centred vs same-side)
- Centred (01): rod knob covers the centre tick, blue marker at −0.69 left.
- Opposing (01→02→03, rod right vs fish left): pull magnitude falls 0.69 → 0.44 → 0.37 and the
  blue marker visibly walks RIGHT toward the centre tick across the three frames — opposing the
  run pulls the fish marker back toward centre while tension climbs green → orange.
- Same-direction (04, rod left): the red/blue marker is thrown back to the far-left edge next to
  the rod knob (pull −0.88), opposite side from where opposing had been dragging it.
- Surge (05): red marker left of the tick, banners up, tension red ~0.93.
- The brief's core claim holds: opposing shrinks the fish offset toward centre; letting go
  restores it.

## Rough edges (not blockers)
- The struggle track row is dark and thin; the markers and centre tick are tiny (~6–10 px at
  1280×720) and hard to read at a glance — a slightly taller/brighter track would read better.
- A centred rod knob completely hides the `CenterTick` (frame 01): with a 1:1 rod mapping the
  knob parks exactly on the tick. Consider drawing the tick over the knob or notching it.
- At rod ±1.0 the knob sits flush against the track ends; in 04 the rod knob and fish marker
  crowd the same left edge (readable here, but tight).
- The surge banner replaces the control hint entirely, so the "Pull opposite…" reminder
  disappears exactly when easing matters most.
- Shot 05 sits at tension 0.93, one sustained frame from a surge snap — the review scene is at
  the edge of the fail envelope by design, not a bug.

---

# Refresh (job `fish-fix-review-frames`) — Line Out bar + "center" surge banner

Scenario re-timed (shots 01–03 compressed to 0.25/0.45/0.60 s after the strike so the same-direction
hold of 0.90 s fits before the natural tier-2 surge at ~1.6 s): 01@0.25, 02@0.45, 03@0.60, 04@1.50
(after a 0.90 s same-direction hold), 05@1.95 (mid-surge), 06@~2.35 (opposing rod for ~0.85 s after
the hold released — deliberately <0.4 s after 05 because the over-tension snap lands ~2.5 s; at the
first attempt 06@2.75 caught only the "broke on a surge!" notice panel, no FightPanel). Added evals
`Fishing.get_line_out_ratio()` after 01/02/03/04/06. Check: `GSHOT_FIX_REVIEW_PASS`.

## Line Out numbers (verbatim)
- 01/02/03: `get_line_out_ratio()=0.0` (centred/opposing; opposing decays it at 0.6 m/s from 0).
- 04: ratio **0.286** after 0.90 s same-direction hold (limit 4.5 m ⇒ ~1.3 m out; no line_out).
- 05: ratio still mid-fill (opposing during surge decays it slowly); 06: ratio **0.177** — visibly
  lower than 04. Final `Game.state_summary()`: `fishing_state="FIGHTING"`, `tension=1.02`, frame 213.
- Surge window checks: `is_fish_surging()=false` at 04, `true` at 05 and 06 (surge runs 1.6→~2.7 s).

## Per frame (what I SEE, all 6 opened from the passing run)
- **01** — I SEE the FightPanel with the struggle track (blue fish marker left of centre, yellow rod
  knob centred over the tick), "Line Tension" olive fill ~15%, "Fish Stamina" red full, and the NEW
  "Line Out" row present but EMPTY (dark bamboo bed, no bright fill — ratio 0.0); hint bar
  "Pull opposite with Left/Right Arrows (ease on surge)".
- **02** — I SEE rod knob hard right, blue marker left of the visible white centre tick, tension fill
  grown to ~45%, Line Out still empty.
- **03** — I SEE rod right, marker a step closer to the tick (pull −0.45 → −0.40), tension ~50%,
  Line Out still empty (opposing keeps reeling).
- **04** — I SEE rod knob at the far left with the blue fish marker clamped at the far left (pull
  −1.0), tension low ~10%, and the **Line Out bar visibly filling: bright olive fill ~28% of the
  bed from the left** (ratio 0.286). No surge banner — clean pre-surge frame; hint bar back.
- **05** — I SEE BOTH surge banners reading **"SURGE! Ease rod to center!"** (top banner over the
  panel and the bottom hint bar), the fish marker now **RED** left of the centre tick, rod knob hard
  right, tension RED ~90%, and the Line Out fill shorter than in 04 (opposing reeling during surge).
- **06** — I SEE the fight still live (no notice panel this time): both "SURGE! Ease rod to center!"
  banners still up (the shot lands ~0.15–0.35 s before the surge ends), red marker left of the tick,
  rod hard right, tension RED ~90%, and the **Line Out fill clearly LOWER than 04 (~18% vs ~28%)**
  — opposing reeling the line back in.

## Verdicts
- Line Out bar: WORKS as a feedback loop — empty when centred/opposing (01–03), fills to ~28% on a
  0.9 s same-direction run (04), drops back to ~18% under opposing (06); colour stays in the green
  band (ratio ≤ 0.5) in every frame, so the amber/red threshold colours were not exercised.
- Surge banner now says "center" in both places; red fish marker confirmed (05, 06).
- Direction claim re-verified: pull −0.56 (01) → −0.45 → −0.40 (opposing) → −1.0 (same-direction) →
  −0.64 (surge, opposing); the marker walks toward the tick under opposing and is thrown to the far
  left edge when the rod follows the fish.

## Rough edges (still open, not blockers)
- The Line Out fill renders OLIVE/dark-yellow (green modulate over the bamboo fill texture) against
  an already-green bamboo bed — at 0–5% the bar is easy to mistake for "full"; an empty Line Out bar
  reads almost like a filled one until the fill passes ~25%. A distinct fill tint or an empty-bed
  colour would help.
- 06 lands inside the surge window (banners still up) because the snap ends the fight ~2.5 s; showing
  "opposed after the surge" would need either a shorter surge or a scenario change outside this job.
- Existing typo in the escape message (seen on the failed first 06 attempt): "broke on a **Tippet**!"
  — in `game/scripts/fishing/fishing.gd`, not touched here.
- The panel grew a row: FightPanel now reaches higher over the angler; the struggle-track markers are
  unchanged (still tiny, ~6–10 px) — the earlier rough edges above still stand.
- Frame 06 sits at tension 1.02 with the snap ~0.2 s behind it — the review scene is again at the
  edge of the fail envelope by design.
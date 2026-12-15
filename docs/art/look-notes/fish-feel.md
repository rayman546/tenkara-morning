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
# Angler v2 tone_match + hands — rebuild and re-review (2026-12-18)

Section 3 of `docs/design/2026-12-18-angler-tone-hands.md`. Config-only change: `tone_match` and
`hands` keys added to `art/characters/angler_v2/build.json`, then the generic pipeline re-run
(`normalize -> palette -> manifest`, `hands --write`, `manifest`). No frame was hand-edited and no
pipeline code was touched (`tools/char_build/build.py` already implements both stages).

## What went into the config
- `tone_match`: `{"ref_anims": ["idle","walk","run","wade"], "anims": ["cast","hookset","net"]}`.
- `hands.skin_rgb` measured from the **built** `idle_front_*` / `idle_side_*` frames at the drawn-hand
  rows (y 60–85 px): the hand base colour is **(247, 180, 133)** (1142 px over the 8 idle front/side
  frames) and its shaded second tone **(216, 136, 89)** (362 px). The nearby tan **(184, 152, 105)** is
  trousers and **(246, 231, 199)** is shirt/hat highlight — neither was used (adding the cream lowered
  the off-count only from 164 to 161 while pulling hat/shirt pixels into the mask, so it was rejected).
  `tol 18`, `max_gap_px 6`, `head_frac 0.30` (the config defaults named in the design doc).
  Sanity check on `idle_front_0`: the skin mask covers the face block (y 21–31), the neck (y 37–41)
  and both hands (y 64–81); the head-frac cut lands at y 48.6, so face and neck are dropped and the
  two hand blobs survive.

## Run log (commands, tails)
- `tools/char-build normalize art/characters/angler_v2/build.json` → `normalize: 250 frame(s) written`.
- `tools/char-build palette ...` → `palette: art/characters/angler_v2/palette.gpl written; 40 colours in frames (cap 40)`.
- `tools/char-build manifest ...` → `manifest: game/assets/characters/angler/manifest.json written (8 anims x 5 views)`.
- `tools/char-build hands ...` (dry) → `HANDS {"off": 164, "checked": 250}`; the same run with `--write`
  printed the same line and rewrote `hand_r.json` (**128 of 250 entries moved**; 36 frames reported
  `unchanged (no hand blob)` — mostly back views, plus any frame with no skin below the head cut).
- `tools/char-build manifest ...` again → manifest rewritten with the new `hand_r` embedded.
- `GSHOT_FAST=1 tools/gshot tests/scenarios/angler_v2_review.json .crew-scratch/angler-fix` →
  `EVAL {"frames":17,"review_ready":true,"rod_attached":true,"rod_base_gap_m":0.0}`, 17 shots. The
  harness printed no `WARN`/`TIMEOUT`; Godot itself printed `WARN: 2 godot process(es) still running`
  after the shots (the exit trap kills them). Frames live only in `.crew-scratch/angler-fix/`.
- Suite: `godot --headless --path . -s tests/run_tests.gd` → **537 passed, 2 failed**, no `SCRIPT ERROR`.
  The 2 failures are `test_shoji_night.gd::test_01_window_glow_keyframes` and
  `::test_02_house_shoji_follows_clock` (`SceneLook.window_glow_at` does not exist yet, and the house
  glb carries no `hm_shoji`). Proven not mine: with every file this job owns restored to `HEAD`
  (254 files), the same 2 failures appear (537 passed, 2 failed).

## Median luma per anim (opaque pixels; mean of the per-frame medians over all 5 views)
Metric: `luma = 0.299R + 0.587G + 0.114B` on alpha > 0. `hand_r` does not touch pixels, so this table
is the same before and after the `hand_r` corrections below.

| anim | before | after |
|---|---|---|
| idle | 109.7 | 107.8 |
| walk | 107.3 | 105.7 |
| run | 105.5 | 103.3 |
| wade | 106.5 | 104.4 |
| cast | 99.2 | 107.2 |
| hookset | 98.4 | 106.4 |
| fight | 105.4 | 105.7 |
| net | 99.2 | 105.3 |

Spread across the 8 anims: 98.4–109.7 before (11.3) → 103.3–107.8 after (4.5). Everything dropped ~2
because the palette re-snap runs over all frames, not only the tone-matched ones.

`HANDS {"off": 164, "checked": 250}`.

## What `hands --write` did, and the 85 entries I put back
The stage moved 128 entries. Reading the blobs it snapped to (skin mask, head cut applied, area in px):

- **43 corrections kept** — every one landed on a blob of 20–113 px, i.e. a real drawn hand:
  idle 4, walk 5, run 6, wade 3, cast 12, hookset 4, net 9.
- **85 entries reverted to their previous values** (hand_r.json is data I own):
  - 73 snapped to fragments of **3–9 px**. In the cast/hookset/fight **side and front** poses the drawn
    hands are raised to head height, which is *above* the 30 % head cut, so the stage drops them as
    "face" and picks a hip/waist sliver instead.
  - 12 more were `fight` frames snapped to 20+ px torso blobs. Those broke
    `tests/test_fight_cues.gd::test_rod_bends_toward_running_fish` (it drives a live area in
    FIGHTING and measures the drawn rod tip against `hand_position()`): the full suite went
    536 passed / 3 failed with them in and 537 / 2 with the whole `fight` view set back at `HEAD`.
    The boxing-guard hands the review liked are exactly the ones the head cut hides, so `fight` keeps
    its previous `hand_r` wholesale.
- Net effect on the file: **43 entries differ from `HEAD`, `fight` is byte-identical to `HEAD`.**
- Known limit, reported not fixed: `hands` has no way to tell a raised hand from a face, and no
  blob-size floor. `tools/char_build/build.py` and `tests/test_char_build_hands.py` are outside this
  job's `owns`.

## What the 17 frames show (all 17 opened on the final build; 05/06/08/11/15/17 re-opened at 2–3x zoom)
- **01 idle_front34**: light warm art, hat, olive vest, tan trousers, brown boots, landing net on the
  back. The rod ribbon runs up-right and its lower end disappears behind the head/torso, so the grip is
  not visible on a drawn hand in this pose.
- **02 idle_side** (`hand_r` corrected here, onto an 83 px hand blob): side view, net on the back,
  ribbon rising from behind the shoulder; base hidden by the body, no visible float.
- **03 / 04 walk_front34 f4 / f5 (mirrored)**: mid-stride, near boot forward then the opposite beat;
  light art, rod grip at his screen-right hand, tip inside the frame in both.
- **05 walk_side** (`hand_r` corrected here): deep stride, light art; the ribbon passes behind the
  shoulder and its visible lower end sits just behind the torso at chest height. Rod reads behind the
  body, not clipped.
- **06 run_side** (zoom): forward lean, net swinging, art a shade darker/olive than 05 but no longer a
  separate dark set. The rod butt terminates immediately above and slightly behind the drawn rear hand
  (measured gap 4.9 px ≈ 8 cm onto a 74 px blob) — close to the hand, not centred on it. This frame's
  `hand_r` was already inside tolerance and was not moved.
- **07 wade_side**: upright wading stance, light art, ribbon fully in frame behind the torso.
- **08 cast_side f0** (zoom): the figure is still **olive** (cast anim mean RGB of opaque art pixels
  (115, 115, 84) vs idle's warm (148, 113, 81)) — the tone stage equalised brightness, not hue. The
  rod butt now sits at the extended arm's hand up at hat-brim height (`hand_r` back at its previous
  [-0.2825, 1.4851]; the stage's hip-snap was reverted) and the whole diagonal stays in frame.
- **09 cast_side f4** and **10 cast_side f8**: same olive art, arm extended forward, butt on the
  extended hand, tip inside the frame in both.
- **11 hookset_side f1** (zoom): raised arm, butt at the raised hand, ribbon up-right, in frame.
- **12 fight_front34 f0**: boxing guard, both hands up at chin height, light art, rod base at the
  raised rod hand, diagonal up-right, tip in frame.
- **13 fight_front34 f2**: guard holds, weight shifted; same placement, tip in frame.
- **14 fight_side f2**: guard in profile, both arms raised, knees bent; rod base at the front hand.
- **15 net_side f2** (zoom): net held forward in both hands; **the rod butt now lands exactly on the
  drawn hands** (`hand_r` moved [-0.5478, 1.2079] → [-0.2441, 1.0996], measured gap 0.0 px onto a 24 px
  skin blob) — the detach flagged on 2026-12-14 is gone. Art still reads olive.
- **16 idle_back**: back view, net hanging between the shoulder blades, ribbon rising from behind the
  right shoulder, fully in frame.
- **17 cast_front f4** (zoom): front view, olive art, both drawn hands hang at his sides; the ribbon
  crosses behind the head, so the grip is hidden. The stage did **not** move this frame's `hand_r`
  ([-0.1496, 1.1917]): its nearest skin blob below the head cut is only **3 px** at (60, 51), a sliver
  just under the cut, 5.6 px away — inside the 6 px tolerance but not a hand, while the actual 13 px
  hand blob at (72, 74) is 18 px away. **The cast_front f4 mismatch flagged on 2026-12-14 is still
  there**; fixing it needs a blob-size floor in the `hands` stage (outside my `owns`).

## Honest read of the result
- **Tone**: the three dark anims are no longer a separate dark set on the luma scale (cast/hookset/net
  105.3–107.2 vs idle 107.8). What remains is **hue**: cast/hookset/net average olive (R≈G, B low),
  idle/walk/run/wade average warm brown. The design doc's tone stage is a per-anim+view RGB multiply, so
  it cannot fix that; the source paint does.
- **Hands**: 43 rod hands moved onto measured hands. The one the review named that is now provably
  fixed is `net_side f2` (gap 0.0 px). `run_side f2` was already within tolerance (4.9 px) and
  unchanged; `cast_front f4` is unchanged and still wrong.
- `rod_attached:true` / `rod_base_gap_m:0.0` from `verdict()` is tautological with respect to hand
  placement: the review ribbon is drawn *from* `hand_position()`, so it can only ever report 0.0. The
  placement judgements above come from the opened frames plus the measured blob gaps.

## Pipeline side-effect noticed
`normalize`/`all` call `clear_out()`, which deletes **every** entry in `game/assets/characters/angler/`,
including the committed `*.png.import` sidecars — this run removed all 250 of them. They were restored
byte-for-byte from `HEAD` afterwards (`git status` shows no deletions); the AGENTS rule "change import
settings ONLY in the main checkout" means a rebuild inside a crew worktree must not drop them. Either
the job re-adds them by hand after every rebuild (what I did) or `clear_out()` learns to keep `*.import`.

Labels: config + rebuild + `hands --write` **TESTED** (pipeline output counts, the `HANDS` line, the
gshot verdict, and all 17 frames opened and described above); "source art is olive, not just dark"
**TESTED** from measured mean RGB per anim; the 85 reverted entries and the reason (fragment sizes,
`test_fight_cues` regression, HEAD-restored suite comparison) **TESTED** by running the checks; the
claim that the head-frac cut is what mis-selects the raised hands is **CHANGED**-grade reasoning backed
by the printed blob lists, not a pipeline change. Look change stays on integration until Topher plays.
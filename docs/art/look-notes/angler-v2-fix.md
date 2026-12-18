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

## Round 2
Config + rebuild against the R2 pipeline (`mode: "rgb"` tone, `min_blob_px: 12`, face-only cut, `.import`-safe
`clear_out` — all in `tools/char_build/build.py` already; this job touched only `build.json`, `hand_r.json`,
`palette.gpl`, the built frames and this note). `build.json`: `tone_match.mode = "rgb"` added, dead
`hands.head_frac` removed, `hands.min_blob_px = 12` added. Re-run: `normalize -> palette -> manifest`,
`hands` (dry), `hands --write`, `manifest` again. All 250 `*.png.import` sidecars survived the rebuild (R2d works).

### Config
- `tone_match`: ref idle/walk/run/wade vs cast/hookset/net, `mode: "rgb"` (one clamped 0.85..1.30 ratio per channel).
- `hands`: `tol 18`, `max_gap_px 6`, `min_blob_px 12` (design default); `head_frac` gone (R2c replaced it in
  code with the head-column/face-only cut). `skin_rgb` **re-measured after the palette re-snap** (reviewer
  catch): the round-1 base (247,180,133) is no longer in `palette.gpl` — the mask only matched the new
  entries by tolerance luck. The hand strip (y 60-85) of the 8 built idle front/side frames now measures
  base **(255, 175, 134)** (749 px) and shade **(216, 136, 89)** (239 px), both real `palette.gpl` entries;
  `skin_rgb` set to those two. With the re-measured mask the `hands` run produces **byte-identical moves**
  to the tolerance-luck run (`diff` of all `to [...]` lines is empty, same `HANDS {"off": 175, "checked":
  250}`), so no other entry depends on the change.

### Mean RGB per anim (mean of opaque-pixel RGB over all frames x 5 views; before = round-1 build)
| anim | before mean RGB | after mean RGB | before luma | after luma |
|---|---|---|---|---|
| idle | (148.2, 113.0, 80.7) | (148.8, 112.5, 82.0) | 119.8 | 119.9 |
| walk | (148.7, 111.6, 79.6) | (149.3, 111.7, 81.5) | 119.1 | 119.5 |
| run | (146.6, 109.3, 78.0) | (146.2, 109.1, 80.2) | 116.9 | 116.9 |
| wade | (148.1, 111.8, 79.8) | (148.5, 111.4, 81.6) | 119.0 | 119.1 |
| cast | (115.2, 115.5, 84.3) | (132.3, 104.5, 76.0) | 111.8 | 109.5 |
| hookset | (114.4, 115.0, 83.8) | (131.1, 103.6, 75.2) | 111.3 | 108.6 |
| fight | (146.8, 108.9, 77.7) | (146.0, 108.6, 79.7) | 116.7 | 116.5 |
| net | (122.3, 113.1, 82.9) | (136.8, 105.2, 76.6) | 112.5 | 111.4 |

The olive signature (R≈G, low B) is broken: cast went (115.2, 115.5, 84.3) -> (132.3, 104.5, 76.0), net
(122.3, 113.1, 82.9) -> (136.8, 105.2, 76.6); idle/walk/run/wade/fight are untouched within palette noise.
Cast/hookset/net still sit ~15 R below idle — the 0.85..1.30 clamp and the source paint, as the design doc
predicted; the green overalls/shirt tint in frames is source art and stays a Topher call. Luma dips ~1-3
everywhere because the palette re-snap runs over all frames.

### HANDS line and the moves
`HANDS {"off": 175, "checked": 250}` (dry and `--write` identical); 134 entries moved onto a blob (41 off
frames had no candidate blob at all and were left unchanged), every landing measured at gap 0.0 px onto a
blob >= 12 px — **corrected by the fix-up below**: gap 0.0 to the stage's chosen blob is not the same as
landing on a hand, and several kept moves landed on chin/neck blobs the stage's face-only cut missed. After
review of the built frames, **112 moves kept, 21 reverted, 1 re-aimed** (`hand_r.json` is data I own):
- Kept: all of idle/walk/run/wade/cast/hookset/net plus `fight` front/front34/side. **Corrected by the
  fix-up below** — two keeps in this list were wrong and were re-aimed there: `net back34` (kept, but 1-4 on
  chin/neck blobs and 0/5 on transparent pixels outside the sprite — none on the extended net hand) and
  `hookset front` 1-3 (kept, but on the neck/collar blob).
  Cast front moved onto the **13 px hand blob at (72, 73)** for frames 1-4 and 6-11 only — frames 0 and 5
  never moved this round (the original "frames 1-11 all moved" claim was false; see the fix-up). The blob is
  the exact one round 1 identified as the real drawn hand it could not reach past the 3 px sliver; the R2b
  floor + R2c face-only cut did the job for the frames it moved. Cast side 3/5/7 and hookset side 3 landed
  on 14-18 px raised-hand blobs at 1.5 m that the old head-frac cut used to eat as "face".
- Reverted (11) — `fight back34` 0-5 and `fight back` 0,2,3,4,5. Two reasons: (a) bisect — with the whole
  round-2 fight set in, the full suite went 536/1 failing `test_fight_cues.gd::test_rod_bends_toward_running_fish`;
  restoring only front, then +front34, then +side each stayed 537/0, so the back views are the culprits;
  with back34/back back at round-1 values the full suite is green again. (b) Their blobs sit at 1.46-1.62 m
  (y 23-39 px) in BACK views — head height seen from behind, where the drawn guard fists are hidden by the
  body, so those blobs are face/neck/hat-brim skin peeking through, not hands. Same test, same verdict shape
  as round 1's wholesale fight revert; this time only the two back views go back.
- Reverted (10) — **reviewer-flagged neck/collar landings** (second pass): `cast back34` 0/5 (16 px blob at
  (65,36) is the neck below the face; the opened `cast_back34_0` frame shows a standing back view with the
  arm hanging at the side — there is no raised hand and no >= 12 px hand blob anywhere in the frame, so
  revert, not re-aim), `net side` 0/4/5, `net back34` 0/5, `net back` 0/4 and `net front34` 4 (blobs at
  y 27-33, i.e. 1.45-1.67 m: the opened `net_side_0` frame shows the arm/hand forward at about chest height
  while the landed blob sits at head height; in `net front34 4` the face-cut even labelled the real chest-height
  hand blob at (59,56) as "face" — the round-1 values ARE those hand centroids). Net effect: the first-pass
  claim that cast back34 0/5 and the net back views landed on "raised-hand blobs at 1.4-1.6 m" was **wrong**
  — they are face/neck blobs; corrected here. **The fix-up below re-aims the rest of these neck landings**
  (`cast back34` 1-3/6-10 and `net back34` 1-4), so this revert list no longer describes the final file.
- Re-aimed (1): `run back34` 5 — the first pass landed on the 32 px head/neck blob at (64,34); the drawn hand
  is extended left, and the 34 px blob at (42,72) is it: `hand_r` set to **[-0.3433, 0.8653]** (gap 0.0 px).
- Net file effect: 113 entries differ from round 1; `fight` front/front34/side carry round-2 values.
- `run side 2` and `net side 2` were NOT off this round (within the 6 px tolerance already), so their
  round-1 corrections stand untouched.

### What the 17 frames show (all 17 opened on the final build)
- **01 idle_front34**: light warm art — hat, olive vest, tan trousers, brown boots; ribbon up-right from
  behind the shoulder, tip in frame; grip hidden behind torso in this pose.
- **02 idle_side**: net on the back, ribbon rising from behind the shoulder, base hidden by the body.
- **03 / 04 walk_front34 f4 / f5 (mirrored)**: mid-stride beats, warm art, grip at the screen-right hand,
  tip in frame both.
- **05 walk_side**: deep stride, warm art; ribbon passes behind the shoulder, lower end just behind the
  torso at chest height — reads behind the body, not clipped.
- **06 run_side**: forward lean, net swinging; art now matches the warm idle family (was the odd dark set
  in round 1); the ribbon's visible lower end sits just above and behind the drawn rear hand — `run side 2`
  was within tolerance and unchanged, so this frame's butt-to-hand reading is the round-1 one (~5 px gap).
- **07 wade_side**: upright wade, warm art, ribbon fully in frame behind the torso.
- **08 cast_side f0**: **hue fixed, still not idle-warm** — mean RGB (132.3, 104.5, 76.0) vs idle
  (148.8, 112.5, 82.0): the R≈G olive balance is gone but the shirt/trousers still read green-tan. The rod
  butt sits at the extended arm's hand at hat-brim height, diagonal fully in frame.
- **09 cast_side f4 / 10 cast_side f8**: arm extended forward, ribbon from the extended hand up-right, tip
  in frame both; same warmer-but-still-olive art.
- **11 hookset_side f1**: raised arm, ribbon from the raised hand up-right, in frame; warmer than round 1.
- **12 fight_front34 f0**: boxing guard, both fists at chin height, warm light art, rod base at the raised
  rod hand, diagonal up-right, tip in frame — the round-2 front34 blob move reads correctly here.
- **13 fight_front34 f2**: guard holds with weight shifted, same placement, tip in frame.
- **14 fight_side f2**: guard in profile, both arms raised; rod base at the front hand.
- **15 net_side f2**: net held forward in both hands; **the rod butt still lands on the drawn hands** —
  `net side 2` was not off, so round 1's [-0.2441, 1.0996] stands and the ribbon base overlaps the
  forward-extended hands. Art still reads olive-green (net mean (136.8, 105.2, 76.6)).
- **16 idle_back**: net hanging between the shoulder blades, ribbon rising from behind the right shoulder,
  fully in frame, warm art.
- **17 cast_front f4 (the round-1 flag, now fixed)**: front view, both drawn hands hang at the sides;
  `hand_r` moved [-0.1496, 1.1917] -> [0.1310, 0.8365], gap 0.0 px onto the 13 px hand blob at (72, 73) —
  the frame shows the ribbon's lower end anchored at the side hand at hip height instead of floating at
  mid-torso. The 2026-12-14 mismatch on this frame is gone.

### Suite
`TEST_SKIP=test_shoji_night.gd godot --headless --path . -s tests/run_tests.gd` -> **537 passed, 0 failed**,
no `SCRIPT ERROR` (the fight back-view revert above is what got it there; `test_shoji_night` is the
pre-existing skip named by the job).

The second-pass revert set touches no staged review frame (idle/walk/run/wade front-side frames, cast side
0/4/8, cast front 4, hookset side 1, fight front34 0/2 + side 2, net side 2, idle back 0 are all unchanged
by it), so the 17 shots above remain the final-build frames; no re-shoot needed.

Labels: config + rebuild + `hands --write` + both revert passes + the `run back34 5` re-aim **TESTED** (HANDS
line, per-move blob tables, suite runs for every bisect step — final **537 passed, 0 failed**, no `SCRIPT
ERROR` — gshot verdict `{"frames":17,"review_ready":true}` with all 17 frames opened, and `cast_back34_0` /
`net_side_0` opened on the built frames for the neck-blob verdicts); "the y 27-39 blobs in the remaining back
views are face/neck, not hands" is reasoning from blob height + the test bisect (the bisect is TESTED, the
pixel identity is not); the remaining olive-vs-warm source tint is **TESTED** from the mean-RGB table. Look
change stays on integration until Topher plays.

### Fix-up after review (round 3): 23 more entries re-aimed onto the drawn hands

The reviewer found surviving neck/chin landings the two revert passes above missed, and the claims they
exposed as false are corrected inline above: "cast front frames 1-11 all moved" (0 and 5 never moved), "every
landing onto a hand" (several stage picks were face/neck), and the implication that **all** net moves were
kept "except the neck-blob frames" (`net back34` 1-4 were kept and sat on chin/neck; 0/5 sat on transparent
pixels outside the sprite). Fixed by editing `hand_r.json` directly (data I own); `tools/char_build/build.py`
untouched. Counts/values below are the final state after a second review pass (see "Fix-up 2" at the end):
23 entries re-aimed.

- `cast back34` 0/1/2/3/5/6/7 — arm-down windup frames. The drawn hanging hand is drawn in the shaded tone
  **(130, 71, 73)**, far outside the skin mask, which is why the `hands` stage saw no blob and left the
  round-1 face/neck values in place. Measured hand centroid per frame **(49.5-50.6, 73.0)** (opened
  `cast_back34_0`/`_1` x4 crops + marker overlay confirm the hand sits there); `hand_r` set to
  x **-0.2094..-0.2266**, y **0.8438** (the reviewer's ~(49, 73) ≈ [-0.23, 0.86]).
- `cast back34` 4/8/9/10/11 — the first pass of this fix-up aimed 8/9/10 at the raised-elbow light blob at
  (54.1-55.2, 42.6-47.2) and claimed 4/11 "already sit" on it; the second review pass showed the hanging
  hand is the correct anchor and that 4/11 sat 3-4 px above it on transparent pixels (11 is pixel-identical
  to 8/9). All five now use the measured hanging-hand blob **(53.1, 72.4)** (4/8/9/11) and **(52.4, 72.7)**
  (10): `hand_r` [-0.1703, 0.8531] / [-0.1813, 0.8484], matching frames 0-3/5-7 at y ~0.85 m.
- `net back34` 0/1/2/3/4/5 — the whole set re-aimed onto the extended net hand (the round-1 values for 0/5
  anchored at (50.8, 40.4), on transparent pixels outside the sprite; 1-4 on chin/neck). Measured hand
  centroids, confirmed on opened arm crops with green marker overlays: **(64.5, 61.5)** / **(54.0, 56.0)** /
  **(50.6, 53.1)** / **(50.6, 53.1)** / **(61.0, 51.5)** / **(62.5, 51.0)**; `hand_r` [0.0078, 1.0234] /
  [-0.1562, 1.1094] / [-0.2094, 1.1547] / [-0.2094, 1.1547] / [-0.0469, 1.1797] / [-0.0234, 1.1875].
- `cast front` 0/5 — the two frames the round-2 note wrongly claimed had moved: set to **[0.131, 0.8365]**,
  the same 13 px hand blob at (72.4, 73.5) frames 1-4/6-11 use (re-measured in 0/5: identical blob).
- `hookset front` 1/2/3 — the audit finding: these sat at y 1.41-1.48 m on the neck/collar blob. The first
  pass of this fix-up aimed them at (57, 50); the second review pass showed that is cream shirt/forearm
  shading, not skin, and the visible left hand is the skin patch at **(57.8-58.0, 39.0-39.4)** (measured on
  the opened 24x crops of frames 1/3 with a marker overlay on 1; frame 2 paints the hand in shirt tone at
  the same spot). `hand_r` set to **[-0.0938, 1.375]** for all three.

Why the stage cannot do this: the hanging/back-view hands are painted in shaded tones outside `skin_rgb`
±tol and below `min_blob_px`, so `hands` never proposes them; the neck blobs it does propose pass the
face-only cut when they are not the topmost blob in the head column. Both are `build.py` limits, outside
this job's `owns`.

Re-ran `tools/char-build manifest` (manifest `hand_r` now matches the file; all 250 `*.png.import` sidecars
untouched) and `GSHOT_FAST=1 tools/gshot tests/scenarios/angler_v2_review.json .crew-scratch/angler-fix2`:
exit 0, **no WARN/TIMEOUT**, `EVAL {"frames":17,"review_ready":true,"rod_attached":true,"rod_base_gap_m":
0.0}`, all 17 shots re-opened. **Honest limit, per the reviewer:** none of the 23 re-aimed entries is staged
in the 17-frame scenario, so the shots do not validate the fix — `16_idle_back` and `17_cast_front_f4` look
the same as before and exercise unchanged entries. The fix is validated by the measured blob centroids and
the opened built frames, not by the gshot run. Re-descriptions come from the built PNGs opened directly
(cast_back34 0-11 at 1-4x with marker overlays on 0/4/8/10, net_back34 0-5 arm crops with markers on
0/1/2/4/5, hookset_front 1-3 24x hand crops with a marker on 1, cast_front_0/5 hand region).

### Fix-up 2 after the second review

The reviewer caught three wrong claims from fix-up pass 1 and one omission; all are corrected inline above:
(1) `hookset front` 1-3 were re-aimed from the shirt-shading point (57, 50) onto the visible skin hand at
(58, 39); (2) `cast back34` 8/9/10 were re-aimed from the raised-elbow blob onto the hanging hand (53.1,
72.4)/(52.4, 72.7) to match frames 0-3/5-7; (3) `cast back34` 4/11 — which pass 1 claimed already sat on the
raised-hand blob — sat 3-4 px above it on transparent pixels and were re-aimed to the same hanging hand;
(4) `net back34` 0/5 were included (their round-1 anchors were outside the sprite). Final file: every
`cast back34` frame anchors on a drawn hanging hand at y 0.844-0.853 m, every `net back34` frame on the
extended net hand, `hookset front` 1-3 on the (58, 39) hand, `cast front` 0-11 all on the (72.4, 73.5) side
hand. Manifest re-run; suite re-run (`TEST_SKIP=test_shoji_night.gd`, see job report).

Fix-up labels: the 23 re-aimed values **TESTED** (measured blob centroids printed per frame, hand positions
confirmed on opened x4/24x crops with marker overlays, manifest re-run, gshot exit 0 with verdict and all 17
frames re-opened — while noting the gshot frames do not stage any re-aimed entry); "the shaded tones are why
`hands` missed these" is **CHANGED**-grade reasoning from the measured palette colours vs the configured
`skin_rgb`; nothing in this fix-up changes any pixel.
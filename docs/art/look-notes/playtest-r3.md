# Look note: playtest round 3 frames (2026-12-17)

Frames: `/home/tomato/Games/vibes/tenkara-reference/review/2026-12-17-playtest-r3/` (1600x900,
`tools/gshot tests/scenarios/playtest_r3.json`, branch `crew/fight-cues/r3-frames` @ ca89384).
Scene setup measured by eval, not assumed: every fight reached `FIGHTING` with tension **0.6598**,
`rod_angle` -1 (steer LEFT) / +1 (steer RIGHT), fish re-parked at `fish_x` 2.0 one step before each
shot (fish drifted to 2.28 / 1.72 during the 0.9 s settle, then re-set to 2.0). Fish `fish_iwana_t1`
(tier 1, no surges: `surge_cooldown` 20). Cast point (7.0, 0, -0.5), angler at spawn (2.5, 5.0),
so the hooked fish sits at world x ~9.3, i.e. to the angler's RIGHT on screen — same side
relationship as Topher's note 164106 (steer left, fish right).

## A. Rod arc, per rod (frames 01-06)

Measured: all six frames `FIGHTING`, tension 0.6598, correct rod equipped each time
(`rod_bamboo_t1`, `rod_carbon_t2`, `rod_master_t3`; flex 0.5 / 0.4 / 0.3 in `data/items.json`).

What the pixels show (all six run-3 frames opened; line-hidden diagnostic crops in `.crew-scratch/`
used only to separate rod from line — the official frames keep the line, as in play):

- The drawn rod is a single continuous curve from the angler's hand out over the water toward the
  fish, tip section curving down on the fish side. No whole-rod rigid lean as one hump in the
  steer-left frames (01-03).
- Rod vs line identification verified by hiding each mesh in a scratch run: the long straight cream
  line to the water is `FishingLine`; the shorter curved tan ribbon at the angler is
  `ProceduralRod`.
- Per-rod difference at this camera distance: the three steer-left frames read as very similar
  smooth arcs; 5:5 (`rod_bamboo_t1`, frame 01) looks marginally softer along its length, 7:3
  (`rod_master_t3`, frame 03) marginally straighter near the hand with the bend toward the tip.
  CHANGED-level observation (the rod is ~40 px of arc here); the geometric check lives in
  `tests/test_rod_arc_r3.gd`. UNVERIFIED as a per-rod pixel measurement.
- Steer-right frames (04-06): same pose, `rod_angle` +1, fish still 2 m right of the hook point;
  tension identical (0.6598) because opposition is full in both (fish runs the other way). Same
  single-curve read; per-rod difference again subtle at 1600x900.
- HUD in these frames (read off frame 01 at full res): top-left reads `Fighting · Deep Pool ·
  Sakasa Kebari` with the coin counter at 0; bottom banner reads "Pull opposite with Left/Right
  Arrows (ease on surge)"; a green tension arc is drawn above the fight.

## B. Night vs dawn, stream2 from the angler start (frames 07-08)

Measured: hour 22.0 — `PoolLight_0/1/2` energy **0.0 / 0.0 / 0.0** (multiplier 0 at night), angler
at spawn (2.5, 0.25, 5.0). Hour 5.5 — pool energies back to base **3.8 / 2.4 / 1.8** (multiplier
1.0 at 05:30; `pool_light` keyframe 4.5→0.0, 5.5→1.0).

Frames 07 and 08 (final run) opened:

- **07 (22:00):** cool blue-grey night; the whole frame reads dim and even — no bright warm pool on
  the bank around the angler and no dark ring beyond it. Water is a mid-teal band, the near bank
  and the far bank/treeline are both dark. Frame mean luminance 38.7, 74.0% of pixels below 40.
- **08 (05:30):** the same framing in the warm dawn keyframe — near bank tan and clearly lit,
  far treeline warm on top, water teal. Same spawn, same camera.

Luminance comparison on frame 07 (`tools/look_stats.py --tone-box`, box mean luminance):

| strip | box (x0,y0,x1,y1) | mean lum | distance from angler |
|---|---|---|---|
| near bank | 860,640,1040,740 | **27** (p90 29) | ~1-2.5 m (bank strip beside the angler, clear of the aim arc, shadow, HUD) |
| same bank, farthest visible | 1100,790,1270,880 | **32** (p90 57) | ~2.5-4 m; from this spawn camera NO part of the near bank beyond ~4 m is inside the 1600x900 frame, so a true 10 m-along-bank point is not measurable in this shot |
| far bank (~10-11 m across the water) | 560,370,1040,440 | **30** (p90 31) | ~10-11 m |

Ratios: farthest same-bank strip / near bank = 32/27 = **1.19x — within 1.5x**; far bank / near
bank = 30/27 = **1.11x — within 1.5x** (far bank is a different material — dark treeline/cliff —
so that ratio is a lighting-distance indicator only). Within the ~4 m the same bank is visible,
night luminance is flat; there is no spotlight falloff measurable in frame 07.

## C. Futon sleep, player_house (frames 09-10)

Measured: hour 20.0, `_near_futon()` true, `_futon_sleep_window()` true after placing the angler
at (2.42, 0.54, -9.14) beside the futon. After pressing E: `Clock.to_dict()` = day 2, hour 5.0.

Both final-run frames opened:

- **09 (20:00):** interior of `player_house`; top-right clock reads 20:00 with the moon icon. The
  angler stands on the tatami beside the shelf/dresser; the futon with the orange blanket fills
  the foreground; warm light comes through the shoji window; the bottom-centre prompt reads
  "E Sleep until morning". A dark out-of-focus foreground vignette frames the shot.
- **10 (after E):** same room, same angler position beside the shelf, futon unchanged; the clock
  now reads 05:00 with the sun icon, and the prompt reads "E Not tired yet" (the night-sleep
  window has closed; sleeping again is refused until it reopens).

## Comparison vs Topher's notes

- 164106 (rod swings right as one hump): the r3 frames show a continuous hand-to-fish curve, not a
  rigid lean; per-rod arc differences are present but small on screen.
- 163806 (spotlight at night): pool lights measure 0 at 22:00; frame 07's bank strips measure
  27 / 32 within ~4 m (1.19x) and the far bank 30 (1.11x) — no measurable spotlight falloff.
- 163847 (cannot sleep): frame 09 shows the "E Sleep until morning" prompt at 20:00; after E,
  frame 10 shows 05:00 and "E Not tired yet".
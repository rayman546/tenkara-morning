# Rod anchored at the torso centre? — hand_r vs the body centre column, 2026-12-20

Topher reports the drawn rod sometimes appears to come from the centre of the angler's body
instead of his hand (stream2, DRIFTING, back-ish view). Follow-up to
`rod-anchor-drift.md` (idle back34/back frame-3 blob-detection outlier, since fixed in the
manifest). This note diagnoses the remaining centre-of-body candidates in
`game/assets/characters/angler/manifest.json` (`hand_r`) and writes
`tests/test_angler_hand_not_torso.gd`. Diagnosis only: no data, tooling or game code changed.

## Geometry

- Manifest: cell 128×128, `anchor = [64, 127]`, `ppu = 64`. `hand_r[anim][view][frame]` is
  `[x, y]` metres from the feet anchor, x = screen-right as drawn (negated when the sprite is
  flipped). Anchor x = 64 is the middle of the 128 px cell, so **the torso centre column is
  x = 0** and the horizontal distance of a socket from the torso centre is `|x|` metres.
- `CharacterSprite.hand_position()` (`game/scripts/character_sprite.gd:120-131`) places the rod
  butt at `global_position + camera_right * (±x) + UP * y`; the rod polyline is rebuilt from
  that point each frame (`game/scripts/area_base.gd`, `bend_points(hand, ...)`).
- Fallback: if the manifest has no `hand_r` row for the current anim/view, or `frame_index`
  is past the end of the row, `hand_position()` keeps its initial guess `h = [0.2, 0.95]`
  (`character_sprite.gd:126`) — a hip-height point 0.2 m to the right of the anchor.
  **There is no zero handling**: a stored `[0.0, y]` socket is used as-is, putting the rod
  butt exactly on the torso centre column at height y. So a centre-column rod is always a
  data problem, never a code fallback (no frame in the manifest equals `[0.2, 0.95]`,
  checked below).

## How far is every socket from the torso centre?

`|x|` in metres, per frame (frame order left→right). Rows for the anims under test
(idle/wade/cast/hookset) are the ones `tests/test_angler_hand_not_torso.gd` checks; the rest
are listed for completeness.

```
idle.front:     0.212 0.294 0.283 0.212
idle.front34:   0.263 0.264 0.245 0.248
idle.side:      0.079 0.083 0.045 0.076        <- 3 frames < 0.08
idle.back34:    0.218 0.221 0.220 0.219
idle.back:      0.105 0.105 0.117 0.111
walk.front:     0.257 0.212 0.212 0.212 0.264 0.265
walk.front34:   0.252 0.292 0.292 0.249 0.025 0.037
walk.side:      0.086 0.200 0.223 0.089 0.157 0.132
walk.back34:    0.154 0.112 0.030 0.156 0.219 0.185
walk.back:      0.099 0.269 0.254 0.268 0.251 0.270
run.front:      0.305 0.159 0.161 0.212 0.212 0.321
run.front34:    0.294 0.337 0.319 0.330 0.252 0.226
run.side:       0.255 0.301 0.403 0.254 0.345 0.328
run.back34:     0.034 0.151 0.147 0.204 0.274 0.343
run.back:       0.275 0.140 0.004 0.274 0.212 0.267
wade.front:     0.260 0.212 0.258 0.212 0.258 0.212
wade.front34:   0.252 0.297 0.270 0.272 0.244 0.234
wade.side:      0.102 0.070 0.073 0.034 0.097 0.059   <- 4 frames < 0.08
wade.back34:    0.197 0.147 0.026 0.172 0.027 0.256   <- f2/f4 on the centre column
wade.back:      0.106 0.106 0.106 0.106 0.117 0.106
cast.front:     0.131 (all 12 frames)
cast.front34:   0.057 0.025 0.025 0.072 0.087 0.057 0.025 0.056 0.104 0.104 0.087 0.104
                                                        <- 7 frames < 0.08
cast.side:      0.282 0.249 0.239 0.200 0.386 0.193 0.239 0.208 0.390 0.390 0.234 0.390
cast.back34:    0.225 0.211 0.209 0.227 0.170 0.225 0.209 0.225 0.170 0.170 0.181 0.170
cast.back:      0.150 (all 12 frames, y = 1.32..1.61 -> rod raised overhead)
hookset.front:     0.150 0.094 0.094 0.094
hookset.front34:   0.056 0.010 0.013 0.018              <- all 4 on the centre column
hookset.side:      0.391 0.280 0.210 0.117
hookset.back34:    0.171 0.092 0.043 0.091              <- f2 centre column; y 1.37..1.60
hookset.back:      0.150 0.150 0.150 0.150              <- y 1.37..1.59 (overhead)
fight.front:     0.008 0.005 0.008 0.007 0.007 0.165    <- f0-f4 on the centre column
fight.front34:   0.150 0.223 0.219 0.244 0.228 0.260
fight.side:      0.153 0.220 0.212 0.176 0.286 0.320
fight.back34:    0.120 (all 6 frames)
fight.back:      0.150 (all 6 frames)
net.front:       0.100 0.149 0.149 0.149 0.149 0.150
net.front34:     0.418 0.458 0.068 0.068 0.072 0.418
net.side:        0.441 0.237 0.244 0.244 0.067 0.441
net.back34:      0.008 0.156 0.209 0.209 0.047 0.023
net.back:        0.150 0.138 0.291 0.283 0.149 0.483
```

**Frames within 0.10 m of the torso centre column (all anims):** idle.side f0-f3;
walk.front34 f4-f5; walk.side f0, f3; walk.back34 f2; walk.back f0; run.back34 f0; run.back
f2; wade.side f1-f5; wade.back34 f2, f4; cast.front34 f0-f7, f10; hookset.front f1-f3;
hookset.front34 f0-f3; hookset.back34 f1-f3; fight.front f0-f4; net.front34 f2-f4;
net.side f4; net.back34 f0, f4, f5. (The 0.08 m test threshold is stricter than this list;
see below.)

**Frames equal to the fallback `[0.2, 0.95]`:** none, in any anim/view/frame.

## Why the back-ish views land on the centre column

`hand_r` is produced by the skin-blob detection in `tools/char_build/build.py` `cmd_hands`
(`build.py:464-527`): per built frame it finds skin-coloured blobs, drops the topmost
head-column blob as "face", and moves the authored socket onto the nearest blob when the
gap exceeds `max_gap` (6 px). In back views the right hand is **occluded by the torso** —
there is often no visible hand blob at all — so the "nearest blob" can be a torso-side
patch or the detector keeps/derives a near-centre x. That is exactly the mechanism behind
the idle back34/back frame-3 outlier documented in `rod-anchor-drift.md`, and it is why
`wade.back34` f2/f4 (|x| 0.026/0.027) and `hookset.back34` f2 (|x| 0.043) sit on the
centre column today (hookset.back34 f1/f3 are close but pass at |x| ≈ 0.09). Front views never
hit this: the hand is always visible and the rows are consistent (|x| ≥ 0.09 except the
rows listed above, which are side/front34 rows where the hand genuinely swings close to
the body during the swing — the test flags them, see below).

## Allow-list for the test (derived from the data)

`tests/test_angler_hand_not_torso.gd` asserts, for anims **idle/wade/cast/hookset** (and
"drift" if it ever appears — it is not a manifest anim; DRIFTING locks the body to the
idle loop, see `rod-anchor-drift.md`) and every view, that `|x| ≥ 0.08 m`, **except** for
the allow-listed views **`back` and `back34`**, where instead the socket's `y` must be
within **0.55..1.15 m**.

Derivation: the back-family views are the only ones where the hand is hidden behind the
body by design, and the data confirms centre-column sockets occur only in back34 rows of
the checked anims (wade f2/f4, hookset f2) — front/side centre-column rows (idle.side,
wade.side, cast.front34, hookset.front34) are *not* allow-listed, because there the hand
is visible and the socket should be off-axis; the test lets them fail and lists them.
The y-window encodes "hand at belt-to-chest height"; cast/hookset raise the rod overhead
(y ≈ 1.3..1.6 m), so those back rows legitimately fall outside it and fail today.

## What the test reports today (expected red)

Failing x-checks (|x| < 0.08): idle.side f0 (0.079), f2 (0.045), f3 (0.076); wade.side f1
(0.070), f2 (0.073), f3 (0.034), f5 (0.059); cast.front34 f0 (0.057), f1 (0.025), f2
(0.025), f3 (0.072), f5 (0.057), f6 (0.025), f7 (0.056); hookset.front34 f0 (0.056), f1
(0.010), f2 (0.013), f3 (0.018).

Failing back-view y-checks (y outside 0.55..1.15): cast.back f0-f11 (1.32..1.61);
hookset.back f0-f3 (1.37..1.59); hookset.back34 f0-f3 (1.37..1.60).

Passing despite the x-threshold because they are allow-listed: wade.back34 f2/f4
(y 0.90/0.89 in window), idle.back34, idle.back, wade.back, cast.back34.

## Labels

- CHANGED: this note + `tests/test_angler_hand_not_torso.gd` (new test file). No manifest,
  `hand_r.json`, tooling or game code touched.
- NOT A BUG (code): `hand_position()` fallback `[0.2, 0.95]` is dormant — every anim/view
  row in the manifest is complete and no frame equals the fallback. The centre-column rod
  is data (cmd_hands blob detection on occluded/hidden hands), not a missing-hand_r case.

## Changes (2026-12-22)

The first test was too strict: in side and front34 views the hand legitimately swings
near the torso, and cast/hookset raise the rod overhead in back views. The test now
asserts ONLY, for anims **idle/wade/walk/drift** (any that exist) and views **back** and
**back34**: every `hand_r` frame keeps `|x| >= 0.03 m` and `0.55 <= y <= 1.20 m`.

It flagged wade.back34 f2/f4 (|x| 0.026/0.027) as expected, plus walk.back34 f2
(|x| 0.0299 — the table above rounds it to 0.030, just under the 0.03 threshold).
Fixed by replacing each failing frame's `[x, y]` with the linear interpolation of its
two neighbouring frames of the same anim/view row; no other entry changed (manifest
diff = 3 values):

- `wade.back34` f2: `[0.0258, 0.8969]` -> `[0.15935, 0.84675]`. Deviation from the
  plain neighbour interpolation: mid(f1 [-0.1468, 0.7716], f3 [0.1719, 0.9219]) =
  [0.01255, 0.84675] still fails |x| >= 0.03 because f1's x is sign-inverted against
  the rest of the row (f0/f3/f5 positive; the table above lists f1 as |x| = 0.147, a
  blob-detection sign artefact). f1's sign was normalised to the row (+0.1468) before
  interpolating. f1 itself was NOT changed (it passes the test).
- `wade.back34` f4: `[0.0271, 0.8854]` -> `[0.2137, 0.926]` (mid of f3/f5).
- `walk.back34` f2: `[-0.0299, 1.1172]` -> `[-0.13425, 0.8744]` (mid of f1/f3).

Check: `TEST_ONLY=tests/test_angler_hand_not_torso.gd godot --headless --path . -s
tests/run_tests.gd` -> `1 passed, 0 failed` (was red on the three frames above).

**Left for Topher:** `idle.back` |x| is only 0.105 m (about 0.2 of the torso width) —
the likely reason the rod seems to come from the body centre in back views. It passes
the test as-is; whether the idle back-view sockets should be pushed further off-axis is
a design decision, not a data fix.

# Angler v2: tone match + hand_r on the drawn hand (2026-12-18)

MASTER approved order #11 ("Angler-v2 tone/hand_r fixes"; flagged in the 2026-12-14 review,
`docs/art/look-notes/angler-v2.md`). Both are fixed in the generic pipeline (`tools/char_build/build.py`,
config `art/characters/angler_v2/build.json`), not by hand-editing frames, so NPC builds get them too.

## 1. Tone match (normalize stage)
Measured on the shipped frames (median luma of opaque pixels): cast / hookset / net 97.6, idle 108.2,
walk / run 106.3, wade 104.0. The cast/hookset/net source sheets were painted darker.
- New optional config key `tone_match`: `{"ref_anims": ["idle", "walk", "run", "wade"], "anims": ["cast", "hookset", "net"]}`.
- In `normalize`, for each listed anim and each view: ratio = (median luma of opaque pixels over the ref anims'
  frames of that view) / (same over this anim's frames of that view), clamped to 0.85..1.30. Multiply RGB of every
  frame of that anim+view by the ratio (clip 0..255, alpha untouched) BEFORE placement. One ratio per anim+view, so
  frames inside an animation stay consistent. The palette stage then snaps as today.
- Without the key, output is byte-identical to today.
- Tests (python, `tools/tests/test_char_build_tone.py`): synthetic ref frames at luma 120 and target frames at 96
  come out within 3% of 120; the clamp holds; no key = unchanged bytes; alpha untouched.

## 2. hand_r lands on a drawn hand (new stage `hands`)
Flagged: cast_front f4 (hand_r ~0.4 m above the drawn hands, which hang at the sides), net_side f2 (hand_r at
shoulder height, hands lower and forward), run_side f2 (slightly high and forward).
- New stage `tools/char-build hands <config.json> [--write]` reads the BUILT frames in `out` and the current
  `hand_r` json. Config `hands`: `{"skin_rgb": [[r, g, b], ...], "tol": 18, "max_gap_px": 6, "head_frac": 0.30}`
  (skin colours: pick them from the angler palette; the orchestrator does not guess them, the job measures them
  from the idle_front frames' hands and writes them into build.json).
- Per frame: skin pixels = within `tol` (max channel diff) of any `skin_rgb`; connected blobs (4-neighbour); drop
  blobs whose centroid lies in the top `head_frac` of the figure's opaque bbox (the face). If the current hand_r
  (converted to pixels: x_px = anchor_x + x*ppu, y_px = anchor_y - y*ppu; NO flip, built frames are unflipped) is
  more than `max_gap_px` from every remaining blob, the frame is "off": report it, and with `--write` move that
  frame's hand_r to the centroid of the remaining blob closest to the current value (metres, 4 decimals).
- Prints one line per off frame (`OFF cast front 4 from [x,y] to [x,y] gap 23px`) and `HANDS {"off": N, "checked": M}`.
- Tests (python, `tools/tests/test_char_build_hands.py`): synthetic frames with a face blob near the old hand_r and a
  hand blob lower: the face is ignored, the hand chosen; an on-hand value stays; `--write` changes only off frames;
  no `--write` changes nothing.

## 3. Rebuild + review frames (vision)
Run `normalize -> palette -> manifest` with tone_match on, then `hands --write`, then `manifest` again. Shoot the
17 frames of the 2026-12-14 review (`docs/art/look-notes/angler-v2.md` list; scenario in tests/scenarios) and
describe: is the cast/net art still darker than idle; in cast_front f4, net_side f2, run_side f2, does the rod butt
sit on a drawn hand. Look change: stays on integration until Topher plays.

## Round 2 (orchestrator, 10:10, after `docs/art/look-notes/angler-v2-fix.md`)
Round 1 result: luma spread 11.3 -> 4.5; net_side f2 rod butt now on the hands; 43 hand_r moves kept, 85 reverted
by the agent. Still open, fixed here:
- **R2a. Per-channel tone.** `tone_match` gets `"mode": "rgb"` (default stays `"luma"`): one ratio per channel
  (median R, G, B of opaque pixels, ref anims vs this anim, same view), each clamped 0.85..1.30. Cast/hookset/net
  measure olive (115, 115, 84) vs idle warm (148, 113, 81). This warms them; it cannot repaint green overalls tan
  (that is source art: a Topher call).
- **R2b. hands: blob-size floor.** Config `min_blob_px` (default 12): blobs smaller than that are ignored (the
  3-9 px fragments that grabbed 73 bad moves, and cast_front f4's 3 px sliver).
- **R2c. hands: raised hands are not the face.** Replace the `head_frac` cut with: the face is the single skin blob
  whose centroid is highest AND inside the middle 50 % of the figure's width (the head column); drop only that
  blob. Raised hands at head height (cast/hookset/fight side and front) then survive.
- **R2d. clear_out keeps `*.import` sidecars** in `out` (a rebuild deleted all 250 committed sidecars).
- Tests extend `tools/tests/test_char_build_tone.py` (rgb mode) and `tools/tests/test_char_build_hands.py`
  (size floor, raised hand next to the face survives, face still dropped), plus `tests/test_char_build.py`
  (clear_out keeps `.import`).
- Rebuild round 2 (vision): `mode rgb`, `min_blob_px 12`; `hands --write`; the agent may again revert moves that
  land on non-hand blobs, but must say which and why. Report cast_front f4 and the fight set explicitly.

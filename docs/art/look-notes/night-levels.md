# Night levels: 00:00 no longer outshines 21:00

Job: night-levels. 00:00 frames read noticeably brighter than 21:00 ones
(atmosphere-falls.md flagged it: "the night ambient curve is not monotonic
between 21:00 and 00:00"). Two numbers changed in `data/daylight.json`, both
night keyframe sun energies; nothing else touched (no shader/scene/look.json,
daytime keys 5.0-18 untouched, sun_path untouched — it is pinned verbatim by
`tests/test_moon_glow.gd` test_06).

## What changed in data/daylight.json

- keyframes `"21.5"` sun energy 0.12 -> 0.06 (now matches 20.5/20.75; the 21:00
  blend sat between 0.06 and 0.12, i.e. 0.08, while midnight sat at 0.12).
- keyframes `"0"` sun energy 0.12 -> 0.036. Equalising 21.5 alone left the
  ratio at 1.066: the rest of the gap is sun_path — the moon sits higher near
  2.0 ([35, 180]) than at 20.75 ([15, 110]), so midnight light lands more
  directly. sun_path cannot move (test_06 pins all 8 keys), and the ambient
  lever is near-useless in reed_marsh (its `ambient_energy_night: 0.06` makes
  the keyframe ambient multiplier multiply an already-crushed base), so the
  remaining excess is absorbed by dropping the midnight sun key to 0.036.

## Measured (walk view, mean luminance, PIL `convert('L')`)

| build | reed_marsh h21 | reed_marsh h00 | ratio | verdict |
|---|---|---|---|---|
| before (keys 0/21.5 = 0.12) | 31.6704 | 36.6958 | 1.1587 | out of [0.75, 1.03] |
| keys 0/21.5 = 0.06 | 31.2892 | 33.3667 | 1.0664 | still high (sun_path elevation) |
| final ("0" = 0.036, "21.5" = 0.06) | 31.2891 | 32.0977 | 1.0258 | in range |

circumference_pond walk (final build): h21 48.7462, h00 48.7433, ratio 0.9999
— in range without any pond-specific change.

## What I saw (frames opened, shots/night-levels/, 12 frames: walk/mid/fishing
x 21:00/00:00 x both areas)

- reed_marsh 21:00 walk: dark bank, angler a black silhouette on the dock,
  lantern halo left, white water-edge ring across the pond, background nearly
  black. 00:00 walk: same read; the far-bank stonework and reed islets show a
  touch more than at 21:00 (the residual 2.6%), foreground unchanged — no
  blowout, no wash.
- reed_marsh mid/fishing 21:00 vs 00:00: dock planks and grass read the same
  dark green-gold; 00:00 mid shows the deck slightly more lit than 21:00, in
  step with the 1.026 ratio; angler, water ring and moon sparkle all legible
  in both.
- circumference_pond walk/mid/fishing 21:00 vs 00:00: near-identical frames —
  angler (vest, hat) centre, white shore ring, lantern post, bridge and the
  pale sky band all read the same at both hours; 00:00 is not brighter to the
  eye.
- Readability holds at 00:00 in both areas: angler silhouette/body and the
  water edge are visible in every 00:00 frame.

## Test assertion updated

`tests/test_night_lighting.gd` test_03 pinned the old midnight moonlight band
[0.25, 0.38] (stream2 look sun_energy 2.55 x keyframe 0.12 = 0.306). With the
key at 0.036 the live value is ~0.092, so the band is now [0.07, 0.12].
`tests/test_night_ambient.gd` and `tests/test_moon_glow.gd` read the keyframes
dynamically / pin sun_path only — unchanged, and both pass (13 passed, 0
failed).

Labels: TESTED — the ratio gate ran and passed (reed_marsh 1.0258, pond
0.9999), the three test files pass, and all 12 frames above were opened.
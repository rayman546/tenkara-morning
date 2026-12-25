# gshot shot sizing (job gshot-size-fix, 2026-12-25)

## What changed

`tools/gshot`, `tools/gshot_driver.gd` and `tools/tests/test_gshot_size.py` now default
every gshot shot to **1600x900** (the first attempt defaulted to 1280x720 — wrong:
every consumer of gshot PNGs expects 1600x900, and gshot itself was 1600x900 before the
hidden window started being resized). `GSHOT_SIZE=WxH` still overrides the default.

The mechanism from the first attempt is kept unchanged: `gshot_driver.gd` forces the
root content scale (`content_scale_mode` VIEWPORT, `content_scale_aspect` IGNORE,
`content_scale_size` = target, initial `_shot_size` 1600x900) in `_ready()` BEFORE any
scene loads, so frames are exactly the target whatever size the hidden Hyprland window is
given; every `{"shot": ...}` step validates the image size and fails with
`GSHOT ERROR: ... (GSHOT_SIZE)` + exit 3 instead of saving a wrong-sized frame;
`tools/gshot` passes the same size as the `--resolution` window hint and rejects an
invalid `GSHOT_SIZE` itself with an `ERROR` line + exit 3. The hidden-window rule still
floats the window at 1280x720 on its special workspace — irrelevant to shots, because the
content scale forces the render target.

## The earlier 1280x720 attempt (superseded)

Everything below labelled *1280x720 attempt* is about the first job only: its
1280x720 default size row, its frames, and its asks of consumers outside that job. Those asks are withdrawn — at the 1600x900 default no consumer needs any change
(see below). The first note's text is not restated here except where it explains
history.

## Sizes (measured)

| run | size |
|---|---|
| before (936x501 trap, December) | reed_marsh_0800.png 936x501, cascade_steps_0800.png 936x501 |
| 1280x720 attempt default (superseded) | 1280x720 |
| this job, default | reed_marsh_0800.png 1600x900, cascade_steps_0800.png 1600x900 |
| this job, `GSHOT_SIZE=1280x720` | reed_marsh_0800.png 1280x720 (override still works end-to-end) |
| golden render | golden_pond_idle.png 1600x900 |

## What I saw (all new frames opened)

- **reed_marsh_0800 @ 1600x900 (new default):** wooden bridge with the angler on it
  centred, signpost + lantern on the left bank, pond with reed islets centre-right,
  stone bank and dense canopy top-right; the top status bar spans the full width and the
  bottom hint bar is a centered fixed-width panel — UI laid out sensibly at 1600x900.
  Framing matches the earlier 1600x900 frame (`shots/marsh-edge-void/reed_marsh_0800.png`):
  same composition and camera; the insect label reads "Pond Mayfly" there and "Stream
  Midge" here — content drift since December, not framing.
- **cascade_steps_0800 @ 1600x900:** tiered waterfall centred, angler at the pool's
  centre-bottom, curved stone walls left/right, grass foreground; the top status bar spans
  the full width and the bottom hint bar is a centered fixed-width panel, no overlap. Same composition as the earlier 936x501 frame
  (`shots/water-all-zones/cascade_steps_0800.png`) at the new aspect.
- **reed_marsh_0800 @ 1280x720 (override):** identical composition and bars at the
  smaller size; the override path still works.

Conclusion: only resolution changes; camera framing and UI layout match the earlier
frames at both sizes.

## Consumers: no change needed at the default

- `tools/look_compare.py` — `GAME = (1600, 900)`; gshot frames now equal the game size,
  so `--crop`/`--stats` and game-frame detection apply.
- `tools/model-shot` — documents 1600x900 output; matches the new default.
- `tests/golden/look/*.png` — 1600x900 goldens; same size as new frames.
- `tools/terraced_pool/zone_gates.py`, `proof_checks.py`, `water_hue_check.py`,
  `night_check.py` — assert 1600x900; match.
- `tools/frame-diff` — no fixed size of its own; compares same-named, same-size pairs.

(The 1280x720 attempt's asks against these files are withdrawn.)

## Golden check

Rendered with `GSHOT_FAST=1` per `tests/golden/look/README.md` into a scratch folder,
then `tools/frame-diff tests/golden/look <scratch>`:

- **No size line for any golden — the size error is gone.**
- `golden_pond_idle.png`: mean 41.063 (tolerance max 0.25), changed px 1057200 (max
  1500). Orchestrator, after opening both frames: this is more than the water and light
  rework. The new frame's clock reads 05:00 against the golden's 06:30, and its water
  draws as a checkerboard. The scene is `pond.tscn`, the shelved Mirror Pond, which no
  exit leads to, so it says nothing about the zones in play. Goldens NOT updated: all
  four are obsolete and need replacing with frames of live zones.
- `golden_stream_idle/drift`, `golden_hub_idle`: reported `missing` — their scenarios
  reference retired scenes (`game/scenes/stream.tscn`, `hub.tscn` no longer exist), so
  they could not be rendered at any size. Pre-existing staleness of the README/scenarios,
  unrelated to shot size.

## Tests

`python3 tools/tests/test_gshot_size.py` → 6 tests OK (default now asserted 1600x900,
override/invalid-size/driver checks unchanged). `python3 tools/tests/test_gshot_isolation.py`
→ 5 tests OK. `project.godot` untouched.
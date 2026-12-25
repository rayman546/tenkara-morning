# gshot shot sizing (job gshot-size, 2026-12-24)

## What changed

`tools/gshot_driver.gd` now forces the root viewport content scale
(`content_scale_mode` VIEWPORT, `content_scale_aspect` IGNORE, `content_scale_size`
= target) in `_ready()`, BEFORE any scene loads — the same pattern `tools/perf_probe.gd`
uses — so the saved frames are exactly the requested size whatever size the hidden
Hyprland window is given (it used to follow the WM's 936x501). Default target is
1280x720; `GSHOT_SIZE=WxH` overrides it. Every `{"shot": ...}` step validates the
viewport image size first: a mismatch prints `GSHOT ERROR: ... (GSHOT_SIZE)` and exits
3 without saving. `tools/gshot` passes the same size as the `--resolution` window hint
(`SIZE="${GSHOT_SIZE:-1280x720}"`) and rejects an invalid `GSHOT_SIZE` (not `WxH`,
non-positive) itself with an `ERROR` line + exit 3, so a bad value never reaches
Godot's `--resolution` (which would exit 1 with no ERROR line). Only gshot runs are
affected: the driver does nothing when no scenario is passed (normal play), save
isolation / `--autoplay` / the hidden-window rule are untouched, and `project.godot`
is not modified.

## Sizes

| run | size |
|---|---|
| before (936x501 trap) | reed_marsh_0800.png 936x501, cascade_steps_0800.png 936x501 |
| after, default | reed_marsh_0800.png 1280x720, cascade_steps_0800.png 1280x720 |
| after, `GSHOT_SIZE=640x360` | 640x360 (override verified end-to-end) |

## What I saw (all four frames opened)

- **reed_marsh_0800 before (936x501):** wooden bridge with the angler standing on it,
  signpost left, pond centre-right with reed islets, stone bank top-right, top status
  bar and bottom hint bar spanning the frame.
- **reed_marsh_0800 after (1280x720):** same composition — bridge and angler centred,
  signpost left, pond and islets right, same UI bars laid out full-width for 1280x720
  (slightly crisper sprites, same framing). Framing matches the before frame.
- **cascade_steps_0800 before (936x501):** tiered waterfall centre, angler standing at
  the pool's centre-bottom, curved stone walls left/right, top/bottom UI bars.
- **cascade_steps_0800 after (1280x720):** identical composition — waterfall centred,
  angler pool-centre, same walls and UI bars, sharper pixels. Framing matches.

Conclusion: only resolution/sharpness differ; camera framing and UI layout match.

## Consumers of gshot PNGs that assume a size or fixed pixel positions (step 4)

Fixed-size / fixed-pixel consumers (none are in this job's owns list; NEEDS lines below):

- `tools/look_compare.py` — hardcodes `GAME = (1600, 900)`; `--crop`, `--stats` and the
  game-frame detection apply only when the frame size equals `GAME`, so 1280x720 gshot
  frames are silently treated as reference images (shown whole, crop/stats ignored).
  NEEDS: parameterise the game size.
- `tools/model-shot` — documents its output as 1600x900 "same framing as the golden look
  frames" and points close inspection at `look_compare.py --crop`; its frames now come
  out at the gshot default (1280x720, `GSHOT_SIZE`-overridable).
  NEEDS: update its docs/crop guidance.
- `tests/golden/look/*.png` — 1600x900 golden frames; `tools/frame-diff` requires the
  new same-named PNG to be the same size, so 1280x720 gshot frames size-fail against
  them (they already failed against 936x501).
  NEEDS: regenerate the goldens at the new default (or re-capture with `GSHOT_SIZE=1600x900`).
- `tools/terraced_pool/zone_gates.py` — asserts 1600x900 and samples a fixed angler box
  (752,540,850,760); corner-lum boxes are size-relative. Re-capturable unchanged with
  `GSHOT_SIZE=1600x900`, so no code change is required.
- `tools/terraced_pool/proof_checks.py`, `water_hue_check.py`, `night_check.py` — assert
  1600x900 (fixed boxes in proof/water_hue); same `GSHOT_SIZE=1600x900` escape hatch.
- `tools/frame-diff` — no fixed size of its own; compares same-named pairs at exact size
  (see the goldens above).

Size-agnostic (relative crops / resize / existence-only — no change needed):

- `tools/look_stats.py`, `tools/weather-frame-check.py` (fractions of w/h),
  `tools/edge-frames` and `tools/two-view` (check the file exists only),
  `tools/zone-play` (launches Godot directly at 1600x900, does not go through gshot).

NEEDS lines (out-of-owns consumers that should be updated):

NEEDS: tools/look_compare.py: GAME=(1600,900) is hardcoded; 1280x720 gshot frames are treated as non-game frames so --crop/--stats are silently ignored — parameterise the game size (e.g. --game-size or read the gshot default).
NEEDS: tools/model-shot: docstring claims 1600x900 output and points users at look_compare.py --crop; update the docs to the new default size (1280x720, GSHOT_SIZE-overridable).
NEEDS: tests/golden/look/: regenerate the 1600x900 golden frames at the new default size (or document GSHOT_SIZE=1600x900 re-capture) so frame-diff stops size-failing on new gshot frames.
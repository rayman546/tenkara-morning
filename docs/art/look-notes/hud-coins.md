# HUD coins stay visible with long hatch names (hud-coins)

## Cause

`game/ui/fishing_hud.tscn` laid the two top strips out with fixed pixel
offsets: `TopLeftPanel` ended at `offset_right = -532` and `TopRightPanel`
started at `offset_left = -520`. When `TopRightPanel/HBox/WorldLabel` (the
hatch names) held a long string — e.g. "Blue-Winged Olive, Golden Stonefly
Nymph" at Heron Reach / Stairstep Falls 08:00 — the HBox minimum width
(~650 px with the long hatch) exceeded the panel's 508 px anchor width, and
the engine grew `TopRightPanel` LEFT to its minimum (a synchronous probe at
1600x900 measured the panel at P(920) S(668) instead of the anchored
P(1080) S(508)). The grown panel covered `CoinIcon`/`CoinLabel` at the right
edge of `TopLeftPanel`. `tests/test_hud_topbar_scale.gd` missed it because it
only made `StatusLabel` long, and `StatusLabel` already ellipsises
(`clip_text` + `TRIM_ELLIPSIS`), so the left panel never grew.

## Fix

- `game/ui/fishing_hud.tscn`: `WorldLabel` now carries
  `clip_text = true`, `text_overrun_behavior = 3` (trim-ellipsis) and
  `size_flags_horizontal = 3` (fill + expand), so it can give up width like
  `StatusLabel` instead of forcing the panel to grow. (Review 2: the first
  attempt used `6` = expand + shrink-centre without fill, which laid the
  label out at 1 px and drew no hatch text at all; `3` fills the allocated
  width.) Node names and paths are unchanged; theme and other panels
  untouched.
- `game/ui/fishing_hud.gd`: new `relayout_topbar()` (plus private
  `_relayout_topbar(win_w)`, `_panel_h_margin()`, `_label_text_width()`,
  `_cache_topbar_inputs()`). It measures the fixed content minimums of both
  HBoxes and the full text widths of `StatusLabel`/`WorldLabel`, then sizes
  `TopRightPanel` with `min(r_full, avail - l_floor)` — only the width its
  content needs while room exists, never an over-allocated strip (review 2:
  the first attempt used `avail - l_floor` unconditionally, which gave the
  right panel 1075 px at 1280 and 819 px at 1024, collapsing StatusLabel to
  1 px and leaving an empty tail) — and ends `TopLeftPanel` 12 px before it.
  When even that does not fit, `StatusLabel` is already at its ellipsised
  minimum and `WorldLabel` gives up width too, so the coins always win;
  season/time/weather/clock/creel keep their minimums and never shrink or
  disappear. `refresh()` calls it only when a cached input changed (window
  width, status/world/coin/time/creel label texts), following the same
  caching pattern as the rest of `refresh()` — no per-frame layout work.
- **hud-width:** `relayout_topbar()` and `refresh()`'s width cache now measure the HUD's
  viewport (`get_viewport().get_visible_rect().size.x`), not the root window width: with
  content scaling on (gshot forces 1600x900 content in a smaller window) the window is
  wider than the viewport, and measuring the window made the code think it had room it did
  not — the coins were covered again. New case in `tests/test_hud_topbar_scale.gd`
  (1600x900 window, 800x600 content scale) was red before the fix, green after.
- `tests/test_hud_topbar_scale.gd`: new case at 1600x900, 1280x720,
  1024x576 and 800x600 with the real Stairstep Falls hatch string, the long
  status and a 5-digit coin count: panels must not overlap, `CoinIcon` and
  `CoinLabel` must stay fully inside `TopLeftPanel`, `TopRightPanel` must
  stay inside the window, `WorldLabel` must get its full text width where
  the hatch fits (1600/1280) and `StatusLabel` must not be collapsed where
  there is room (1024 and up). A second case drives `refresh()` with the
  real autoloads (Game area `cascade_steps`, Clock hour 8.0) and asserts the
  layout follows hatch-text, coin-text and window-width changes without a
  manual `relayout_topbar()` call. Existing cases kept. The cases were red
  before the fix (no `relayout_topbar()` entry point; fixed offsets left the
  long WorldLabel unclipped) and green after; the WorldLabel-width assertion
  was red again with the review-2 `size_flags_horizontal = 6` regression
  (measured 1.0 px of 333.0 px).

## What I saw in the frames

Re-rendered after the review-2 layout fix (the first pass had no hatch text
after the feather icon and a wide empty tail on the right strip, because of
the `size_flags_horizontal = 6` regression); opened all four again.

- `reed_marsh_0800.png` (1600x900): left strip "Idle · - · Sakasa Kebari"
  with the coin icon and "0" fully inside it at its right edge; right strip
  shows season, sun, 08:00, creel 0/8 and the hatch text "Blue Damselfly,
  Stream Midge" after the feather icon, ending flush at the window edge —
  no empty tail, nothing overlaps.
- `cascade_steps_0800.png` (1600x900): coin icon + "0" readable at the left
  strip's right edge; right strip shows the full "Blue-Winged Olive, Golden
  Stonefly Nymph" after the feather icon, compact and inside the window.
- `reed_marsh_0800.png` (1280x720): status text full, coin icon and "0"
  readable; right strip with hatch text "Blue Damselfly, Stream Midge" inside
  the window; no overlap.
- `cascade_steps_0800.png` (1280x720): coin icon and "0" readable at the
  left strip's right edge; right strip shows the full hatch name after the
  feather icon, fully inside the window; no overlap.

Both areas at 08:00 now draw their hatch names in-frame (Cascade Steps with
the exact long string from the bug report), so the frames prove the coins win
with the full hatch beside them; the 1024/800 geometry is covered by the
unit test above.
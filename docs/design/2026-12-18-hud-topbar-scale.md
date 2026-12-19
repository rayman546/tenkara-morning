# HUD Top Bar Scaling (2026-12-18)

From Topher playtest note `2026-12-18_133240` (`circumference_pond`): in `game/ui/fishing_hud.tscn`, long text in `TopLeftPanel/HBox/StatusLabel` pushes `CoinIcon` / `CoinLabel` rightward into `TopRightPanel`. Both panels use fixed pixel offsets (`offset_right = 460`, `offset_left = -520`), which overlap on smaller windows or with longer status strings.

## Rules
- `TopLeftPanel` and `TopRightPanel` must never overlap at any supported window width (test at 1280x720, 1024x576, 800x600).
- Put both top strips under a single top-edge `HBoxContainer` (or anchored split layout) spanning the full viewport width with a small margin (`12 px` left/right, `10 px` top, `8 px` gap between left and right panels).
- Keep the existing node paths or preserve `TopLeftPanel/HBox/...` and `TopRightPanel/HBox/...` lookups (if reparented, update `fishing_hud.gd` and any tests that reference them — prefer keeping `fishing_hud.gd` lookups working via `find_child` or matching paths).
- `StatusLabel` must truncate/ellipsize (`text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS`, `clip_text = true`, `size_flags_horizontal = Control.SIZE_EXPAND_FILL`) or shrink gracefully so `CoinIcon` and `CoinLabel` are never pushed out of `TopLeftPanel` or into `TopRightPanel`.

## Tests (failing first: `tests/test_hud_topbar_scale.gd`)
- At viewport widths `1280x720`, `1024x576`, and `800x600` with a very long `StatusLabel` string (60+ chars):
  - `TopLeftPanel` global rect right edge <= `TopRightPanel` global rect left edge (no overlap).
  - `CoinIcon` global rect stays fully inside `TopLeftPanel` global rect.
  - `CoinLabel` global rect stays fully inside `TopLeftPanel` global rect.

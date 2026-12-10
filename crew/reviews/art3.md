# ART-3 review (commit aca35b8) — code only, no images opened

**Verdict: sound to keep; two small regressions and some per-frame/fragile spots worth a follow-up, nothing blocking.**

## Bugs
- `game/ui/fishing_hud.gd:151` — `lane_display = str(ld.get("name", lane_display))` falls back to `"-"` (the initial value of `lane_display`) when a lane record has no `name` key, whereas the previous code path `Game.lane_display_name()` (game.gd:226-231) fell back to a capitalized id (`"Riffle West"`). A nameless lane now shows `-` in the HUD instead of a readable id.
- `game/ui/fishing_hud.gd:148-151` — the lane loop re-implements `Game.lane_display_name()` inline with diverging fallbacks; the HUD and any other consumer of `lane_display_name()` can now disagree. Not a crash, but two sources of truth for one string.

## Risks
- `game/ui/fishing_hud.gd:149` — `var ld := raw_lane as Dictionary` with no `typeof` guard, unlike the equivalent loop in `game.gd:229` which checks `typeof(raw) == TYPE_DICTIONARY`. `refresh()` runs from `_process` every frame, so one non-dict entry in a hand-edited area JSON would error-cascade every frame. Data is JSON-driven per project rules; keep the guard.
- `game/ui/fishing_hud.gd:165` — season icon is a binary `autumn ? icon_autumn : icon_spring`; adding a third season to `data/seasons.json` (data-driven per rules) would silently mislabel it. Same pattern at :167 with the hardcoded day boundary `18.5` (and 5.0) — arguably belongs in `data/tuning.json` per the "everything tunable" rule.
- `game/scripts/angler.gd:106-111` — `_hat`/`_vest` blindly inherit `_body.pixel_size`/`offset`. Correct while hat/vest art uses the same 64x64 cell as the body, but a future character spec with differently-sized overlay cells would misalign them (cannot check PNGs here — unverified).
- `game/scripts/character_sprite.gd:56-61` — `get_feet_world_y()` treats `offset` as pixels (`(offset.y + anchor_from_center_px) * pixel_size`). This is self-consistent with how the rest of the class sets `offset`, and the new test passes, but if Godot ever interprets `Sprite3D.offset` in world meters the feet math breaks silently. Worth a comment or a unit test at a nonzero global_position.y.
- `game/ui/title_screen.gd:72-76` — `_process` calls `_line_overlay.queue_redraw()` every frame forever on the title screen (sway animation). Fine for a title, but it is unthrottled redraw work and would need pausing if the title ever becomes an in-game overlay.

## Nits
- `game/scripts/game.gd:121` — `make_opaque_panel_style()` is now dead code: its only callers (fishing_hud.gd, notebook_panel.gd, shop_panel.gd) were removed in this commit. Remove it or leave a note.
- `game/ui/title_screen.gd:63` — logo scale uses the magic number `520.0` instead of deriving from `LOGO_SIZE` (e.g. `vp.x / (LOGO_SIZE.x * 1.2)`); on very short windows the 2x/3x logo can crowd the buttons since only width is considered.
- `game/ui/title_screen.gd:_continue_game` — if `Save.read(0)` returns an empty dict the title silently starts a new game with no notice; a small "corrupt save" notice would be kinder.
- `game/ui/fishing_hud.gd:134-158` — `refresh()` runs every frame and does per-frame Dictionary casts, `str()`, and array iteration for lanes; the project rules ask for no per-frame allocations in hot paths, and this loop now allocates per frame.
- `game/ui/title_screen.gd:_unhandled_input` — `focused.pressed.emit()` fires the signal directly (works, but skips the button's real press animation); also gamepad stick motion events can auto-repeat `move_up`/`move_down` while held, cycling focus quickly.
- `game/scripts/area_base.gd:764,836-837` — reach-ring and arc widths (`half_w = 0.055`, `arc_r = 0.82`, `arc_hw = 0.055`) are hardcoded; they were just retuned for the new camera distance, so the next camera change will need the same manual re-tune — candidate for `data/tuning.json`.

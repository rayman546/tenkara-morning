# Dev Time Skip (2026-12-18)

Approved by Topher (`MASTER.md`, 2026-12-18 afternoon): testing weather and day/night transitions is blocked when the bed requires tiredness. Add a dev-only time-skip section to the pause menu that advances time regardless of tiredness.

## Rules
- **Dev-only seam:** gated by `DevNotes.enabled(OS.is_debug_build())`, the same seam as `DevGrantGearButton` and `NotesLabel` in `game/ui/pause_menu.gd`. Release builds do not create or show the controls.
- **Pause menu controls** (added under `PauseBox/VBox`):
  - `DevSkip1hButton` ("Dev: +1 h") -> calls `advance_time(1.0)`.
  - `DevSkip4hButton` ("Dev: +4 h") -> calls `advance_time(4.0)`.
  - `DevNextMorningButton` ("Dev: Next Morning") -> sleeps to the next morning wake hour (`Clock.wake_hour` or `Clock.apply_sleep(...)`), advancing the day by 1 if already past sleep or rolling cleanly via `Clock`, regardless of tiredness.
- **Clock contract:**
  - `Clock` advances `hour` (wrapping midnight and rolling `day` / `season` normally) and notifies weather/daylight via the existing clock update path (e.g., `Clock.advance_hours(hours: float)` or `Game` helper using `Clock.tick`/`Clock.apply_sleep`).
  - Does not require tiredness or player-house location.
  - Updates `StatusLabel` in `PauseMenu` briefly (e.g. "Time -> Day N HH:MM").

## Tests (failing first: `tests/test_dev_time_skip.gd`)
- Dev-enabled pause menu creates `DevSkip1hButton`, `DevSkip4hButton`, `DevNextMorningButton`; disabled build does not.
- Pressing `+1 h` advances `Clock.hour` by 1.0 (and wraps 23.5 -> 0.5 with `day + 1`).
- Pressing `+4 h` advances `Clock.hour` by 4.0.
- Pressing `Next Morning` sets `Clock.hour` to morning wake hour (`5.0`–`7.0` per tuning) and advances the day, even at 10:00 AM with no tiredness.
- Existing `test_living_world_clock.gd` stays green.

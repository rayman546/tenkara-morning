# Crew report: m13-t1-town-terrain

Run 2026-12-12T20:08:21.095 to 2026-12-12T20:30:24.268 (22m). merged 2, superseded 1.
Tokens (in/out) by worker: tomato 344,050/69,622.

## Jobs

- **town-terrain-test** merged | tomato | attempts 1 | 5m | review APPROVE | tests/test_area_town.gd
- **town-terrain** superseded | tomato | attempts 1 | 7m | files -
  - NEEDS: tests/golden/look/tolerance.json (or the golden PNGs): the stream/pond golden frames fail frame-diff on this worker (stream mean ~0.66 / ~14.5k px vs limit 0.6 / 13k; pond 0.37 / 7.3k vs 0.25 / 1.5k) with identical numbers when project.godot is reverted to the old import defaults and with two fresh runs differing from each other by only 0.15 mean / 1.9k px — the deltas are water-shimmer speckle only (hub diffs 0 px), so the goldens were captured in a different render environment. The golden frames need regenerating on this worker (or tolerances re-measured) by the dispatcher; I may not touch tests/.
  ```
  superseded by town-terrain-fix
  ```
  - frames: /home/tomato/Games/vibes/tm-crew/tomato/shots/t1_town/01_town_spawn.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/t1_town/02_town_square.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/t1_town/03_town_pond_wade.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/01_town_spawn.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/02_town_square.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/03_town_pond_wade.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m13-t1-town-terrain/town-terrain/tomato-1797128011
- **town-terrain-fix** merged | tomato | attempts 1 | 6m | review APPROVE | docs/art/look-notes/town-t1-terrain.md

## Needs orchestrator

- nothing

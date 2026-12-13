# Crew report: m18-t3-town-exits

Run 2026-12-13T16:23:35.138 to 2026-12-13T16:52:04.026 (28m). merged 2, blocked 1.
Tokens (in/out) by worker: tomato 217,166/94,440.

## Jobs

- **town-exits-test** merged | tomato | attempts 1 | 8m | review APPROVE | tests/test_town_exits.gd
- **town-exits** blocked | tomato | attempts 1 | 17m | files -
  - NEEDS: tests/test_town_exits.gd: lines 240/246 build the probe points as `Vector3(probe.x, 0.0, probe.y)`, but `_inward_point` returns the horizontal offset in `.z` (`.y` is always 0.0), so all probes collapse onto the z=0 line; for exit_N/exit_S the 0.9 m and 1.6 m probes become the identical point (0,0,0) with contradictory requirements (>0.02 m push and ≤0.02 m), which no implementation can satisfy — use `probe.z`/`inward.z`.
  ```
  agent asked for changes outside its files
  ```
  - frames: /home/tomato/Games/vibes/tm-crew/tomato/shots/01_exit_west_stream2.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/02_exit_east_pond.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/03_barrier_north_closed.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/04_barrier_ne_reserved.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m18_exits/01_exit_west_stream2.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m18_exits/02_exit_east_pond.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m18-t3-town-exits/town-exits/tomato-1797201143
- **town-exits-test-fix** merged | tomato | attempts 1 | 1m | review APPROVE | tests/test_town_exits.gd

## Needs orchestrator

- town-exits: blocked

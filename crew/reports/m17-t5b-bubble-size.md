# Crew report: m17-t5b-bubble-size

Run 2026-12-13T15:56:11.197 to 2026-12-13T16:14:20.452 (18m). merged 1, blocked 1, superseded 1.
Tokens (in/out) by worker: tomato 222,363/72,284.

## Jobs

- **bubble-size-test** superseded | tomato | attempts 1 | 7m | files tests/test_occlusion_bubble.gd
  - review: CHANGES by cloud
  ```
  superseded by bubble-size-test-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m17-t5b-bubble-size/bubble-size-test/tomato-1797198971
- **bubble-size** blocked | tomato | attempts 1 | 5m | files -
  - NEEDS: tools/gshot (or the GshotDriver teardown): `crew-check gshot tests/scenarios/stream2_t5_occlusion_tree.json` fails on engine shutdown leaks ("Pages in use exist at exit", "3 shaders ... never freed", RID leaks) — reproduced byte-for-byte with the ORIGINAL shaders/area_base restored, so it is pre-existing and unfixable from my file list.
  ```
  agent asked for changes outside its files
  ```
  - frames: /home/tomato/Games/vibes/tm-crew/tomato/shots/01_behind_fish_market.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/02_behind_museum.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/03_in_front_solid.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/04_corner_edge.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/01_behind_cedar_tree.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/s2_old/01_behind_cedar_tree.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m17-t5b-bubble-size/bubble-size/tomato-1797199700
- **bubble-size-test-fix** merged | tomato | attempts 1 | 3m | review APPROVE | tests/test_occlusion_bubble.gd

## Needs orchestrator

- bubble-size: blocked

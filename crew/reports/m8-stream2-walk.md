# Crew report: m8-stream2-walk

Run 2026-12-11T18:44:36.985 to 2026-12-11T19:58:53.932 (1h14). merged 8, superseded 1.
Tokens (in/out) by worker: tomato 529,295/244,506.

## Jobs

- **geo-test** merged | tomato | attempts 1 | 13m | review APPROVE | tests/fixtures/geo/cliff_height.json, tests/fixtures/geo/tiny_height.json, tests/test_area_geo.gd
- **geo** merged | tomato | attempts 1 | 4m | review APPROVE | data/tuning.json, game/scripts/world/area_geo.gd, game/scripts/world/area_geo.gd.uid
- **area-test** merged | tomato | attempts 1 | 4m | review APPROVE | tests/test_area_stream2.gd
- **area** superseded | tomato | attempts 1 | 6m | files -
  - NEEDS: tests/golden/look/golden_hub_idle.png (and/or its tolerance.json entry): the mandated hub signpost at [0.0, 0.0, 3.6] is inside the hub golden camera's view, so the baseline must be regenerated (or the signpost repositioned by the dispatcher) before the golden check can pass.
  ```
  superseded by area-fix
  ```
  - frames: /home/tomato/Games/vibes/tm-crew/tomato/shots/m8/golden/golden_stream_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m8/golden/golden_stream_drift.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m8/golden/golden_pond_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m8/golden/golden_hub_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m8/area/stream2_idle.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m8-stream2-walk/area/tomato-1797037628
- **walk-test** merged | tomato | attempts 1 | 19m | review APPROVE | tests/test_stream2_walk.gd, tests/test_stream2_walk.gd.uid
- **walk** merged | tomato | attempts 1 | 6m | review APPROVE | game/scripts/angler.gd, game/scripts/area_base.gd
- **camera-test** merged | tomato | attempts 1 | 3m | review APPROVE | tests/test_stream2_camera.gd
- **camera** merged | tomato | attempts 1 | 10m | review APPROVE | data/areas/stream2.json, docs/art/look-notes/stream2-camera.md, game/scripts/area_base.gd, tests/scenarios/look_stream2.json
- **area-fix** merged | tomato | attempts 1 | 3m | review APPROVE | tests/golden/look/golden_hub_idle.png

## Needs orchestrator

- nothing

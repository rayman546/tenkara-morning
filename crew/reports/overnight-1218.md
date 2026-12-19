# Crew report: overnight-1218

Run 2026-12-18T07:02:22.022 to 2026-12-18T08:22:11.119 (1h19). merged 7, superseded 1.
Tokens (in/out) by worker: msi 42,755/3,764, tomato 305,514/73,221.

## Jobs

- **pond-rim** merged | tomato | attempts 1 | 3m | review APPROVE | data/areas/circumference_pond_height.json, game/assets/models/circumference_pond_terrain.glb, game/assets/models/circumference_pond_terrain.kit.json, game/assets/models/circumference_pond_terrain.source.json
- **pond-rim-frames** merged | tomato | attempts 1 | 10m | review skipped | docs/art/look-notes/pond-rim.md
- **hana-voice-tests** merged | msi | attempts 1 | 2m | review APPROVE | tests/test_npc_voices.gd
- **hana-voice** merged | msi | attempts 1 | 2m | review APPROVE | data/npc/fishmonger.json
- **pond-loop-scenario** merged | tomato | attempts 1 | 25m | review CHANGES | tests/scenarios/m26_new_game_pond_loop.json
- **gshot-isolate-tests** superseded | tomato | attempts 1 | 6m | files tools/tests/test_gshot_isolation.py
  - review: CHANGES by cloud
  ```
  superseded by gshot-isolate-tests-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/overnight-1218/gshot-isolate-tests/tomato-1797602679
- **gshot-isolate** merged | tomato | attempts 1 | 5m | review APPROVE | .gitignore, tools/gshot
- **gshot-isolate-tests-fix** merged | tomato | attempts 1 | 2m | review APPROVE | tools/tests/test_gshot_isolation.py

## Needs orchestrator

- nothing

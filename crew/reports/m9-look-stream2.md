# Crew report: m9-look-stream2

Run 2026-12-11T21:06:10.375 to 2026-12-11T22:01:43.735 (55m). merged 6.
Tokens (in/out) by worker: msi 65,460/25,420, tomato 346,035/159,508.

## Jobs

- **look-area-test** merged | tomato | attempts 1 | 1m | review APPROVE | tests/test_look_area.gd
- **look-area** merged | tomato | attempts 1 | 2m | review APPROVE | game/scripts/game.gd, game/scripts/world/scene_look.gd
- **terrain-mats-test** merged | msi | attempts 1 | 10m | review CHANGES | tests/test_terrain_materials.gd, tests/test_terrain_materials.gd.uid
- **terrain-mats** merged | tomato | attempts 1 | 8m | review APPROVE | data/look.json, docs/art/look-notes/stream2-materials.md, game/scripts/area_base.gd, game/scripts/world/scene_look.gd, tests/scenarios/look_stream2_mats.json
- **water** merged | tomato | attempts 1 | 24m | review APPROVE | data/look.json, docs/art/look-notes/water-retune.md, tests/golden/look/golden_pond_idle.png, tests/golden/look/golden_stream_drift.png, tests/golden/look/golden_stream_idle.png, tests/scenarios/look_water_all.json
- **dof** merged | tomato | attempts 1 | 5m | review APPROVE | data/areas/stream2.json, docs/art/look-notes/stream2-dof.md, tests/scenarios/look_stream2_dof.json

## Needs orchestrator

- nothing

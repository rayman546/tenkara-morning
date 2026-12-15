# Crew report: m26-circumference-pond

Run 2026-12-14T16:36:22.282 to 2026-12-14T17:38:05.670 (1h01). merged 5, superseded 1.
Tokens (in/out) by worker: msi 34,633/7,152, tomato 681,584/146,990.

## Jobs

- **install-pond-terrain-and-chair** merged | tomato | attempts 1 | 2m | review APPROVE | data/areas/circumference_pond_height.json, game/assets/models/circumference_pond_terrain.glb, game/assets/models/circumference_pond_terrain.glb.import, game/assets/models/circumference_pond_terrain.kit.json, game/assets/models/circumference_pond_terrain.source.json, game/assets/models/p_camp_chair.glb, game/assets/models/p_camp_chair.glb.import, game/assets/models/p_camp_chair.source.json, game/assets/models/p_camp_chair_pixel_tex.png, game/assets/models/p_camp_chair_pixel_tex.png.import
- **save-sfx-and-town-budget** merged | msi | attempts 1 | 4m | review CHANGES | data/tuning.json, game/scripts/audio/sfx.gd
- **area-base-camp-chair-and-spawn** merged | tomato | attempts 1 | 8m | review APPROVE | game/scripts/area_base.gd, game/scripts/game.gd
- **wire-circumference-pond** superseded | tomato | attempts 1 | 12m | files -
  - NEEDS: tests/test_b8_playable.gd: test_all_areas_have_travel_signposts asserts town_targets.has("pond"); with exit_E now targeting circumference_pond it must expect "circumference_pond" (file not in my job's list).
  ```
  superseded by wire-circumference-pond-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m26-circumference-pond/wire-circumference-pond/tomato-1797289201
- **m26-scenarios-and-look-note** merged | tomato | attempts 1 | 20m | review APPROVE | docs/art/look-notes/m26-circumference-pond.md, tests/scenarios/m26_new_game_pond_loop.json, tests/scenarios/m26_pond_ring_and_views.json
- **wire-circumference-pond-fix** merged | tomato | attempts 1 | 3m | review APPROVE | tests/test_b8_playable.gd

## Needs orchestrator

- nothing

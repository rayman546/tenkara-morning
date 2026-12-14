# Crew report: m21-t3b-barrier-visuals

Run 2026-12-13T18:29:11.009 to 2026-12-13T19:36:31.045 (1h07). merged 4, superseded 2.
Tokens (in/out) by worker: msi 219,067/62,558, tomato 651,958/186,341.

## Jobs

- **barrier-props-test** superseded | msi | attempts 1 | 16m | files tests/test_town_barriers.gd
  - review: CHANGES by cloud
  ```
  superseded by barrier-props-test-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m21-t3b-barrier-visuals/barrier-props-test/msi-1797208151
- **install-barrier-glbs** merged | tomato | attempts 1 | 8m | review CHANGES | docs/art/look-notes/town-t3b-barrier-orientations.md, game/assets/models/h_notice_a.glb, game/assets/models/h_notice_a.glb.import, game/assets/models/h_notice_a.source.json, game/assets/models/h_notice_a_pixel_tex.png, game/assets/models/h_notice_a_pixel_tex.png.import, game/assets/models/p_barrier_cart_crates.glb, game/assets/models/p_barrier_cart_crates.glb.import, game/assets/models/p_barrier_cart_crates.source.json, game/assets/models/p_barrier_cart_crates_pixel_tex.png, game/assets/models/p_barrier_cart_crates_pixel_tex.png.import, game/assets/models/p_road_barricade_fence.glb, game/assets/models/p_road_barricade_fence.glb.import, game/assets/models/p_road_barricade_fence.source.json, game/assets/models/p_road_barricade_fence_pixel_tex.png, game/assets/models/p_road_barricade_fence_pixel_tex.png.import, game/assets/models/p_road_barricade_sawhorse.glb, game/assets/models/p_road_barricade_sawhorse.glb.import, game/assets/models/p_road_barricade_sawhorse.source.json, game/assets/models/p_road_barricade_sawhorse_pixel_tex.png, game/assets/models/p_road_barricade_sawhorse_pixel_tex.png.import
- **props-target-height** merged | msi | attempts 1 | 8m | review APPROVE | game/scripts/area_base.gd
- **place-town-barriers** superseded | tomato | attempts 1 | 21m | files data/areas/town.json, docs/art/look-notes/town-t3b-barriers.md, tests/scenarios/town_t3b_barriers.json
  - review: CHANGES by cloud
  ```
  superseded by place-town-barriers-fix
  ```
  - frames: /home/tomato/Games/vibes/tm-crew/tomato/shots/01_barrier_north_fence.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/02_barrier_south_fence.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/03_barrier_ne_diagonal.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/04_barrier_se_sawhorses.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m21_barriers/02_barrier_south_fence.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m21_barriers/03_barrier_ne_diagonal.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m21-t3b-barrier-visuals/place-town-barriers/tomato-1797209982
- **barrier-props-test-fix** merged | msi | attempts 1 | 3m | review APPROVE | tests/test_town_barriers.gd
- **place-town-barriers-fix** merged | tomato | attempts 1 | 12m | review APPROVE | data/areas/town.json, docs/art/look-notes/town-t3b-barriers.md, tests/scenarios/town_t3b_barriers.json

## Needs orchestrator

- nothing

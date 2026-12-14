# Crew report: m24-softlock-and-town-light

Run 2026-12-13T22:10:01.552 to 2026-12-13T23:03:01.546 (52m). merged 6, superseded 1.
Tokens (in/out) by worker: msi 62,302/15,395, tomato 451,166/153,431.

## Jobs

- **stream2-walk-test** merged | tomato | attempts 2 | 2m | review skipped | tests/scenarios/walk_pond_return.json, tests/scenarios/walk_stream2_return.json, tests/test_stream2_return_walk.gd, tests/test_stream2_return_walk.gd.uid
- **town-light-trees-test** merged | msi | attempts 2 | 9m | review skipped | tests/test_town_light_trees.gd, tests/test_town_light_trees.gd.uid
- **fix-stream2-softlock** merged | tomato | attempts 1 | 1m | review APPROVE | data/areas/stream2.json
- **shaders-and-tuning** merged | msi | attempts 1 | 4m | review APPROVE | data/tuning.json, game/shaders/occlusion_cutout.gdshader, game/shaders/occlusion_cutout_double.gdshader, game/shaders/tree_shade_blob.gdshader
- **area-base-tree-light** merged | tomato | attempts 1 | 4m | review APPROVE | game/scripts/area_base.gd
- **town-light-data-and-verify** superseded | tomato | attempts 1 | 13m | files data/areas/town.json, docs/art/look-notes/town-m24-light-trees.md, tests/test_town_barriers.gd
  - review: CHANGES by cloud
  ```
  superseded by town-light-data-and-verify-fix
  ```
  - frames: /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/m24/04_plaza_street_dressing.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/m24/04b_plaza_busstop_lampposts.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/m24/04c_plaza_bins_lamp_bicycle.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/m24/04d_market_sack_cart.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/m24/04e_resident_lane_laundry.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/m24/05_shrine_hill.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m24-softlock-and-town-light/town-light-data-and-verify/tomato-1797223006
- **town-light-data-and-verify-fix** merged | tomato | attempts 1 | 11m | review APPROVE | data/areas/town.json, docs/art/look-notes/town-m24-light-trees.md, tests/test_town_light_trees.gd

## Needs orchestrator

- nothing

# Crew report: fish-market

Run 2026-12-18T16:30:55.046 to 2026-12-18T18:15:40.297 (1h44). merged 7, needs-orchestrator 1, superseded 3.
Tokens (in/out) by worker: msi 58,167/19,512, tomato 887,897/251,882.

## Jobs

- **fm-assets** merged | tomato | attempts 1 | 1m | review APPROVE | game/assets/models/fish_market_interior.glb, game/assets/models/fish_market_interior.glb.import, game/assets/models/fish_market_interior.source.json, game/assets/models/fish_market_interior_plaster.png, game/assets/models/fish_market_interior_plaster.png.import, game/assets/models/fish_market_interior_roof.png, game/assets/models/fish_market_interior_roof.png.import, game/assets/models/fish_market_interior_stone.png, game/assets/models/fish_market_interior_stone.png.import, game/assets/models/fish_market_interior_wood_dark.png, game/assets/models/fish_market_interior_wood_dark.png.import, game/assets/models/fish_market_interior_wood_deck.png, game/assets/models/fish_market_interior_wood_deck.png.import, game/assets/models/fish_market_interior_wood_light.png, game/assets/models/fish_market_interior_wood_light.png.import, game/assets/models/fish_market_interior_wood_post.png, game/assets/models/fish_market_interior_wood_post.png.import, game/assets/models/fm_barrel_a.glb, game/assets/models/fm_barrel_a.glb.import, game/assets/models/fm_barrel_a.source.json, game/assets/models/fm_barrel_a_pixel_tex.png, game/assets/models/fm_barrel_a_pixel_tex.png.import, game/assets/models/fm_barrel_b.glb, game/assets/models/fm_barrel_b.glb.import, game/assets/models/fm_barrel_b.source.json, game/assets/models/fm_barrel_b_pixel_tex.png, game/assets/models/fm_barrel_b_pixel_tex.png.import, game/assets/models/fm_chopping_block.glb, game/assets/models/fm_chopping_block.glb.import, game/assets/models/fm_chopping_block.source.json, game/assets/models/fm_chopping_block_pixel_tex.png, game/assets/models/fm_chopping_block_pixel_tex.png.import, game/assets/models/fm_crates.glb, game/assets/models/fm_crates.glb.import, game/assets/models/fm_crates.source.json, game/assets/models/fm_crates_pixel_tex.png, game/assets/models/fm_crates_pixel_tex.png.import, game/assets/models/fm_display_tray.glb, game/assets/models/fm_display_tray.glb.import, game/assets/models/fm_display_tray.source.json, game/assets/models/fm_display_tray_pixel_tex.png, game/assets/models/fm_display_tray_pixel_tex.png.import, game/assets/models/fm_drying_rack.glb, game/assets/models/fm_drying_rack.glb.import, game/assets/models/fm_drying_rack.source.json, game/assets/models/fm_drying_rack_pixel_tex.png, game/assets/models/fm_drying_rack_pixel_tex.png.import, game/assets/models/fm_fish_bucket_back.glb, game/assets/models/fm_fish_bucket_back.glb.import, game/assets/models/fm_fish_bucket_back.source.json, game/assets/models/fm_fish_bucket_back_pixel_tex.png, game/assets/models/fm_fish_bucket_back_pixel_tex.png.import, game/assets/models/fm_fish_bucket_floor.glb, game/assets/models/fm_fish_bucket_floor.glb.import, game/assets/models/fm_fish_bucket_floor.source.json, game/assets/models/fm_fish_bucket_floor_pixel_tex.png, game/assets/models/fm_fish_bucket_floor_pixel_tex.png.import, game/assets/models/fm_gyotaku_board.glb, game/assets/models/fm_gyotaku_board.glb.import, game/assets/models/fm_gyotaku_board.source.json, game/assets/models/fm_gyotaku_board_pixel_tex.png, game/assets/models/fm_gyotaku_board_pixel_tex.png.import, game/assets/models/fm_ice_chest.glb, game/assets/models/fm_ice_chest.glb.import, game/assets/models/fm_ice_chest.source.json, game/assets/models/fm_ice_chest_pixel_tex.png, game/assets/models/fm_ice_chest_pixel_tex.png.import, game/assets/models/fm_live_tank.glb, game/assets/models/fm_live_tank.glb.import, game/assets/models/fm_live_tank.source.json, game/assets/models/fm_live_tank_pixel_tex.png, game/assets/models/fm_live_tank_pixel_tex.png.import, game/assets/models/fm_price_board.glb, game/assets/models/fm_price_board.glb.import, game/assets/models/fm_price_board.source.json, game/assets/models/fm_price_board_pixel_tex.png, game/assets/models/fm_price_board_pixel_tex.png.import, game/assets/models/fm_scale_stand.glb, game/assets/models/fm_scale_stand.glb.import, game/assets/models/fm_scale_stand.source.json, game/assets/models/fm_scale_stand_pixel_tex.png, game/assets/models/fm_scale_stand_pixel_tex.png.import
- **fm-economy-tests** superseded | msi | attempts 3 | 11m | files tests/test_fish_market_economy.gd
  - NEEDS: game/scripts/world/economy.gd: fm-economy-impl must implement `sold_today`/`yesterday_sold`, `on_day_changed(day)`, `to_dict()`/`from_dict()`, the `Clock.day_changed` connection, and the `economy` blob in `game/scripts/game.gd` serialize/apply — the check stays red on exactly these missing APIs until that job runs (this test job is `expect_red: true`).
  ```
  superseded by fm-economy-tests-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fish-market/fm-economy-tests/msi-1797633055
- **fm-area-tests** superseded | tomato | attempts 3 | 10m | files tests/test_fish_market.gd
  ```
  superseded by fm-area-tests-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fish-market/fm-area-tests/tomato-1797633127
- **fm-economy-impl** merged | tomato | attempts 1 | 1m | review APPROVE | game/scripts/game.gd, game/scripts/world/economy.gd
- **fm-area-impl** merged | tomato | attempts 1 | 16m | review APPROVE | data/areas/fish_market.json, data/areas/town.json, game/scenes/fish_market.tscn, game/scripts/area_base.gd, tests/test_area_reachability.gd, tests/test_main_flow_town.gd, tests/test_town_fish_market.gd
- **fm-frames** superseded | tomato | attempts 1 | 16m | files docs/art/look-notes/fish-market.md, tests/scenarios/fish_market_walk.json
  - review: CHANGES by cloud
  ```
  superseded by fm-frames-fix
  ```
  - frames: /home/tomato/Games/vibes/tenkara-reference/review/2026-12-18-fish-market-game/01_spawn_bare_ice.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-18-fish-market-game/02_sell_spot_hana.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-18-fish-market-game/03_ice_bed_stocked.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-18-fish-market-game/04_east_aisle_tank.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-18-fish-market-game/05_exit_door.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fish-market/fm-frames/tomato-1797635418
- **fm-economy-tests-fix** merged | msi | attempts 1 | 4m | review APPROVE | tests/test_fish_market_economy.gd
- **fm-area-tests-fix** merged | tomato | attempts 1 | 1m | review APPROVE | tests/test_fish_market.gd
- **fm-cutaway-tests** merged | tomato | attempts 1 | 7m | review CHANGES | tests/test_interior_cutaway.gd, tests/test_interior_cutaway.gd.uid
- **fm-cutaway-impl** merged | tomato | attempts 1 | 5m | review APPROVE | data/areas/fish_market.json, data/areas/player_house.json, game/scripts/area_base.gd, game/shaders/occlusion_cutout.gdshader, game/shaders/occlusion_cutout_double.gdshader
- **fm-frames-fix** needs-orchestrator | tomato | attempts 1 | 16m | files docs/art/look-notes/fish-market.md, docs/art/look-notes/m28-player-house-cutaway.md, tests/scenarios/fish_market_walk.json
  - review: CHANGES by cloud
  ```
  reviewer still wants changes:
  - `tests/scenarios/fish_market_walk.json` / `fish-market.md` movement note: the east aisle is walkable via the corridor around `fm_crates`/`fm_price_board` to a valid stand such as `(7.2, 0, -3.5)`; `(6.8, -3.5)` itself is inside the 0.4 m clearance of `counter_and_hana_side` (wall x ≤ 6.5). Walk into the aisle and back out to the exit with actions instead of eval-teleporting, and remove the false "aisle unreachable / flood-fill cannot reach" justification; re-shoot 04/05 if the stand changes.
  - `docs/art/look-notes/fish-market.md`: frame 01's left dark band is the unlit/cutaway exterior void, not the west wall; correct that line.
  - `docs/art/look-notes/m28-player-house-cutaway.md`: fix claims not visible in the frames: 01 has no blue/orange floor rug; 04 has no chest (only the red-box shelf at right); 02's foreground beam spans the whole frame and cuts across the angler/hearth rather than merely clipping the hearth rim; 05 shows a solid left foreground post plus the dither-faded right post/wall, not dither-faded posts at both edges only.
  ```
  - frames: /home/tomato/Games/vibes/tenkara-reference/review/2026-12-18-fish-market-game/01_spawn_bare_ice.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-18-fish-market-game/02_sell_spot_hana.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-18-fish-market-game/03_ice_bed_stocked.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-18-fish-market-game/04_east_aisle_tank.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-18-fish-market-game/05_exit_door.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-18-player-house-cutaway/01_room1_front.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fish-market/fm-frames-fix/tomato-1797638327

## Needs orchestrator

- fm-frames-fix: needs-orchestrator

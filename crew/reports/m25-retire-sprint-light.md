# Crew report: m25-retire-sprint-light

Run 2026-12-13T23:52:00.081 to 2026-12-14T12:28:38.288 (12h36). merged 5, needs-orchestrator 1, superseded 3.
Tokens (in/out) by worker: msi 72,178/25,499, tomato 1,166,010/350,838.

## Jobs

- **p2-asset-fixes** merged | tomato | attempts 1 | 3m | review APPROVE | game/assets/models/b_shrine_hall.glb, game/assets/models/b_shrine_hall.source.json, game/assets/models/b_shrine_hall_pixel_tex.png, game/assets/models/b_shrine_hall_pixel_tex.png.import, game/assets/models/p_cart_sacks_a.glb, game/assets/models/p_cart_sacks_a.source.json
- **sprint-and-tuning** merged | msi | attempts 1 | 13m | review APPROVE | data/tuning.json, game/scripts/angler.gd, project.godot, tests/test_sprint.gd
- **npcs-and-scripts-migrate** superseded | tomato | attempts 1 | 10m | files data/npc/old_ranger.json, data/npc/shopkeeper.json, game/scripts/audio/sfx.gd, game/scripts/autoplay.gd, game/scripts/fishing/fishing.gd, game/scripts/npc/factsheet.gd, game/scripts/save.gd, game/scripts/world/idle.gd, game/scripts/world/journal.gd, game/ui/ask_panel.gd, game/ui/shop_panel.gd, tests/npc/truth_suite.json, tests/test_fact_sheet_full.gd, tests/test_old_ranger_town_dirs.gd
  - review: CHANGES by cloud
  ```
  superseded by npcs-and-scripts-migrate-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m25-retire-sprint-light/npcs-and-scripts-migrate/tomato-1797228144
- **area-base-and-areas** merged | tomato | attempts 1 | 6m | review skipped | data/areas/stream2.json, data/areas/town.json, game/scripts/area_base.gd
- **retire-stream-and-hub** superseded | tomato | attempts 1 | 37m | files -
  - NEEDS: tests/test_area_geo.gd: `test_old_area_without_terrain` (line ~180) does `load_area("stream")` for the no-terrain old-area shape; stream.json is deleted — re-point it at an in-memory fixture dict (like its `_tiny_area()`), not at stream2 (stream2 has terrain).
  - NEEDS: tests/test_area_town.gd: `_restore_stream` (line ~36) loads `"stream"` and `test_town_scene_and_old_hub_intact` (line ~230) does `_load_area(t, "hub")` asserting hub's bank/props/shopkeeper/signposts; both retired files are deleted — change the restore to `"stream2"` and delete/retarget the hub block.
  - NEEDS: tests/test_art3_fixups.gd: line ~220 loads `"stream"` and reads `lanes` from the result; stream.json is deleted — retarget to `"stream2"` (its lane ids differ, so any lane-name assertion inside must use a stream2 lane id).
  ```
  superseded by retire-stream-and-hub-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m25-retire-sprint-light/retire-stream-and-hub/tomato-1797230998
- **m25-scenarios-and-docs** superseded | tomato | attempts 1 | 13m | files docs/art/look-notes/town-m25-retire-sprint-light.md, tests/scenarios/m25_blur_and_shops.json, tests/scenarios/m25_new_game_loop.json, tests/scenarios/m25_sprint_timing.json
  - review: CHANGES by cloud
  ```
  superseded by m25-scenarios-and-docs-fix
  ```
  - frames: /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/review/02_hana_sell.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/review/01_dot_tackle_shop.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/review/04d_market_sack_cart.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/review/05_shrine_hill.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/review/05b_shrine_hill_west.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/review/06_tree_crown_a.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m25-retire-sprint-light/m25-scenarios-and-docs/tomato-1797233877
- **npcs-and-scripts-migrate-fix** merged | tomato | attempts 1 | 5m | review APPROVE | data/npc/old_ranger.json, game/scripts/autoplay.gd, game/scripts/world/idle.gd, game/ui/fishing_hud.gd, game/ui/notebook_panel.gd, game/ui/shop_panel.tscn, tests/npc/build_truth_suite.gd, tests/npc/game_gauntlet.json, tests/npc/truth_suite.json
- **retire-stream-and-hub-fix** merged | tomato | attempts 1 | 8m | review APPROVE | tests/test_area_geo.gd, tests/test_area_town.gd, tests/test_art3_fixups.gd, tests/test_world_systems.gd
- **m25-scenarios-and-docs-fix** needs-orchestrator | tomato | attempts 1 | 11m | files docs/art/look-notes/town-m25-retire-sprint-light.md, game/scripts/world/ecology.gd
  - review: CHANGES by cloud
  ```
  reviewer still wants changes:
  ...
  - Optional (not blocking): the brief said `_ensure_area` should call `DataLoader.load_area(area_id)` when the file exists; it reads the JSON itself instead. Either follow the brief or say explicitly in the note that the duplicate read avoids `DataLoader`'s `push_error` path — the current "no `DataLoader` call at all" is accurate but diverges silently.
  Verified by me: `test_eco_bite_area.gd` (3 passed, 0 notes), `test_m25_retire_and_budget.gd` (5 passed; notes are journal/notebook, not ecology), `test_ecology_alias.gd` (5 passed). Probe: `capacity("stream2"/"stream", iwana)=16.0`, `pond=20.0`, unknown species 20, unknown area 30 — stream2.json caps now win. gshot: sprint scenario walks 12.85 m vs 23.14 m sprinted (matches the note), blur/shops run 856,116 primitives < 900k, new-game loop reaches stream2, catches, keeps, sells (Creel 1→0).
  Summary:
  - Changed: nothing (review only); ecology resolver, three scenarios and look note inspected and exercised headless/gshot.
  - Checks: all cited tests pass; the only defect is the look note citing a nonexistent "stream2 population checks" test, so the `TESTED` label overstates coverage.
  - Left: scenario frames not opened (no vision); `game/assets/models/b_shrine_hall_pixel_tex.png.import` is dirty in the worktree (stale md5, not a model change) — dispatcher's call.
  ```
  - frames: /home/tomato/Games/vibes/tm-crew/tomato/shots/01_dot_tackle_shop.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/04d_market_sack_cart.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/05_shrine_hill.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/05b_shrine_hill_west.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/06_tree_crown_a.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/07_tree_crown_b.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m25-retire-sprint-light/m25-scenarios-and-docs-fix/tomato-1797272247

## Needs orchestrator

- m25-scenarios-and-docs-fix: needs-orchestrator

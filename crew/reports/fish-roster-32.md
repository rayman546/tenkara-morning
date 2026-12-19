# Crew report: fish-roster-32

Run 2026-12-16T00:29:47.458 to 2026-12-16T01:04:32.510 (34m). merged 3, superseded 2.
Tokens (in/out) by worker: tomato 470,498/102,769.

## Jobs

- **roster-tests** superseded | tomato | attempts 1 | 11m | files tests/test_fish_roster_32.gd
  - review: CHANGES by cloud
  ```
  superseded by roster-tests-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fish-roster-32/roster-tests/tomato-1797402587
- **roster-data** superseded | tomato | attempts 1 | 5m | files -
  - NEEDS: tests/test_living_world_stock.gd: `_check_stock_dict`/`STREAM_STOCK`/`POND_STOCK` assert `species_stock.size()` equals the old 6/4 lists; with the 32-species roster they now fail (`expected <6>, got <16>` / `expected <4>, got <14>`) — the expected stock maps need the 10 new stream + 10 new pond entries added (values already in data/areas, matching the roster doc).
  ```
  superseded by roster-data-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/fish-roster-32/roster-data/tomato-1797403515
- **roster-factsheet** merged | tomato | attempts 1 | 7m | review APPROVE | game/scripts/npc/factsheet.gd, tests/test_npc_facts_v2.gd
- **roster-tests-fix** merged | tomato | attempts 1 | 2m | review APPROVE | tests/test_fish_roster_32.gd
- **roster-data-fix** merged | tomato | attempts 1 | 4m | review APPROVE | tests/test_living_world_stock.gd

## Needs orchestrator

- nothing

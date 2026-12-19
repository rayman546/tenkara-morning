# Crew report: overnight-1216

Run 2026-12-18T00:17:24.536 to 2026-12-18T05:56:11.479 (5h38). merged 12, superseded 9.
Tokens (in/out) by worker: msi 622,349/128,758, tomato 1,605,119/675,352.

## Jobs

- **polish-tests** merged | msi | attempts 2 | 36m | review APPROVE | tests/test_npc_polish.gd
- **polish** superseded | msi | attempts 3 | 43m | files -
  - NEEDS: data/npc/fishmonger.json: replace the two "Mirror Pond" strings (hot_spots[1] "Mirror Pond (east exit for big carp and koi)" and the personal_fact "…Golden Pond Koi from Mirror Pond…") with "Circumference Pond" — the polish test scans every data/npc/*.json and Hana's sheet facts are built from these strings; the file is not in my owns list.
  - NEEDS: tests/npc/game_gauntlet.json: the Dot entries (lines 6-7) still carry "Mirror Pond" in facts/question/keywords and stale Dot hot-spots; regenerate or hand-rename after fishmonger.json/shopkeeper.json settle (not in owns list; not checked by run_tests.gd but is player-facing gauntlet data).
  ```
  superseded by polish-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/overnight-1216/polish/msi-1797576814
- **weather-tests** superseded | tomato | attempts 1 | 10m | files tests/test_weather_core.gd
  - review: CHANGES by cloud
  ```
  superseded by weather-tests-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/overnight-1216/weather-tests/tomato-1797574644
- **weather** superseded | tomato | attempts 1 | 24m | files data/tuning.json, data/weather.json, game/scripts/fishing/fishing.gd, game/scripts/game.gd, game/scripts/npc/factsheet.gd, game/scripts/save.gd, game/scripts/world/weather.gd, project.godot
  - review: CHANGES by cloud
  ```
  superseded by weather-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/overnight-1216/weather/tomato-1797579691
- **ui-fit-tests** superseded | msi | attempts 2 | 52m | files tests/test_ui_fit.gd
  - review: CHANGES by cloud
  ```
  superseded by ui-fit-tests-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/overnight-1216/ui-fit-tests/msi-1797579691
- **ui-fit** superseded | tomato | attempts 1 | 26m | files game/ui/ask_panel.gd, game/ui/dev_notes.gd, game/ui/notebook_panel.gd, game/ui/shop_panel.gd
  - review: CHANGES by cloud
  ```
  superseded by ui-fit-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/overnight-1216/ui-fit/tomato-1797588145
- **r3-note-fix** merged | msi | attempts 1 | 3m | review APPROVE | docs/art/look-notes/playtest-r3.md
- **equip-tests** superseded | tomato | attempts 1 | 9m | files tests/test_gear_equip.gd
  - review: CHANGES by cloud
  ```
  superseded by equip-tests-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/overnight-1216/equip-tests/tomato-1797590537
- **equip** superseded | tomato | attempts 1 | 36m | files game/scripts/game.gd, game/scripts/world/economy.gd, game/ui/notebook_panel.gd, game/ui/notebook_panel.tscn, game/ui/pause_menu.gd
  - review: CHANGES by cloud
  ```
  superseded by equip-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/overnight-1216/equip/tomato-1797591460
- **equip-frames** merged | tomato | attempts 1 | 7m | review CHANGES | docs/art/look-notes/gear-equip.md, tests/scenarios/gear_equip.json
- **weather-tests-fix** merged | tomato | attempts 1 | 1m | review APPROVE | tests/test_weather_core.gd
- **polish-fix** merged | tomato | attempts 1 | 4m | review APPROVE | data/npc/fishmonger.json, tests/npc/game_gauntlet.json
- **weather-fix** superseded | tomato | attempts 1 | 15m | files data/weather.json, game/scripts/world/weather.gd
  - review: CHANGES by cloud
  ```
  superseded by weather-fix-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/overnight-1216/weather-fix/tomato-1797581161
- **weather-fix-fix** merged | tomato | attempts 1 | 4m | review APPROVE | game/scripts/world/weather.gd, tests/test_weather_core.gd
- **ui-fit-tests-fix** merged | tomato | attempts 1 | 1h26 | review CHANGES | tests/test_ui_fit.gd, tests/test_ui_fit.gd.uid
- **ui-fit-fix** superseded | tomato | attempts 1 | 3m | files -
  - NEEDS: tests/test_ui_fit.gd: add an assertion that each new HFlowContainer's `h_separation` equals the original row's separation (notebook GearIcons/HatchIcons = 18, ask Chips = 6) — the fix job only owns the six game/ui scripts.
  ```
  superseded by ui-fit-fix-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/overnight-1216/ui-fit-fix/tomato-1797589771
- **ui-fit-fix-fix** merged | tomato | attempts 1 | 7m | review APPROVE | tests/test_ui_fit.gd
- **equip-tests-fix** merged | tomato | attempts 1 | 5m | review APPROVE | tests/test_gear_equip.gd
- **equip-fix** merged | tomato | attempts 2 | 8m | review CHANGES | game/scripts/game.gd, game/scripts/world/economy.gd, game/ui/notebook_panel.gd, game/ui/notebook_panel.tscn, game/ui/pause_menu.gd
- **equip-fix-fix** merged | tomato | attempts 1 | 1m | review APPROVE | game/scripts/game.gd
- **equip-frames-fix** merged | tomato | attempts 1 | 0m | review APPROVE | docs/art/look-notes/gear-equip.md

## Needs orchestrator

- nothing

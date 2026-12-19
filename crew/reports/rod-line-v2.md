# Crew report: rod-line-v2

Run 2026-12-16T18:13:06.138 to 2026-12-16T19:24:56.954 (1h11). merged 4, needs-orchestrator 1, superseded 1.
Tokens (in/out) by worker: msi 266,613/41,682, tomato 349,798/166,794.

## Jobs

- **rodline-tests** merged | tomato | attempts 1 | 13m | review APPROVE | tests/test_rod_line_v2.gd
- **rodline-impl** superseded | tomato | attempts 1 | 16m | files data/rod_line.json, game/scripts/area_base.gd, game/scripts/fishing/line_chain.gd, game/scripts/fishing/rod_visual.gd
  - review: CHANGES by cloud
  ```
  superseded by rodline-impl-fix
  ```
  - frames: /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/shots/01_stand.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/shots/02_drift.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/shots/03_rise.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/shots/04_fight.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/rod-line-v2/rodline-impl/tomato-1797467938
- **rodline-frames** needs-orchestrator | tomato | attempts 1 | 15m | files docs/art/look-notes/rod-line-v2.md, tests/scenarios/rod_line_v2.json
  - review: CHANGES by cloud
  ```
  reviewer still wants changes:
  ...
    - `pond_07_surge_kick`: the rod is a short line up-left of the angler, not "arcs clearly camera-right".
    - `pond_04_fight_sweetspot` / `pond_05_fight_overloaded`: the rod is not visible at all in these frames (covered by the HUD/edge of frame), so don't say it is "mostly hidden behind the angler's body" and then describe "only a marginally deeper lean"; note the load difference is line angle/straightness + HUD only.
    - `pond_06_hookset_whip` and `stream_06_hookset_whip`: the rod reads as near-straight/upright; the sharp kink/zigzag is the line, not a clearly curved rod with a tip kink. Either describe this honestly or reshoot the whip closer to the strike/with a tighter framing.
    - `stream_01_drift_slack`: line has a sharp V-shaped dip/loop near the tip, not a "clean parabola".
    - `stream_02_drift_drag`: the rod itself is visibly arched, not just the "tip slightly lower/forward".
  - Keep the scenario otherwise: drive knobs and tension disclosures are honest; minor note that 03 landed at 0.238 rather than the requested 0.15 is already disclosed.
  ```
  - frames: /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-rod-line-v2/pond_01_drift_slack.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-rod-line-v2/pond_02_drift_drag.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-rod-line-v2/pond_06_hookset_whip.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-rod-line-v2/pond_03_fight_unloaded.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-rod-line-v2/pond_04_fight_sweetspot.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-rod-line-v2/pond_05_fight_overloaded.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/rod-line-v2/rodline-frames/tomato-1797469785
- **stock-tests** merged | msi | attempts 1 | 23m | review APPROVE | tests/test_stock_labels.gd
- **stock-impl** merged | msi | attempts 1 | 12m | review APPROVE | data/tuning.json, game/scripts/npc/factsheet.gd, game/scripts/world/ecology.gd, game/ui/notebook_panel.gd
- **rodline-impl-fix** merged | tomato | attempts 1 | 5m | review APPROVE | data/rod_line.json, game/scripts/area_base.gd, game/scripts/fishing/line_chain.gd, game/scripts/fishing/rod_visual.gd

## Needs orchestrator

- rodline-frames: needs-orchestrator

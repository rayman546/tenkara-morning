# Crew report: m11-frame-the-shot

Run 2026-12-12T16:28:45.567 to 2026-12-12T17:05:36.828 (36m). merged 3, needs-orchestrator 1.
Tokens (in/out) by worker: msi 40,353/12,826, tomato 302,832/102,794.

## Jobs

- **framing-hooks-test** merged | msi | attempts 1 | 6m | review APPROVE | tests/test_stream2_framing.gd
- **tree-variety-test** merged | tomato | attempts 1 | 3m | review APPROVE | tests/test_stream2_tree_variety.gd
- **stream2-scene-hooks** merged | tomato | attempts 1 | 4m | review APPROVE | data/areas/stream2.json, game/scripts/area_base.gd
- **stream2-look-grade** needs-orchestrator | tomato | attempts 1 | 25m | files data/areas/stream2.json, docs/art/look-notes/stream2-m11.md, tests/scenarios/look_stream2_m11.json
  - review: CHANGES by cloud
  ```
  after review fixes: author needs files it does not own: game/scripts/world/scene_look.gd: allow a per-area "sun_color" (and "ambient_color"/"fog_color") override from the area look dict in build_environment() so stream2 can cool the warm season sun without touching shared data/seasons.json.
  ```
  - frames: /home/tomato/Games/vibes/tm-crew/tomato/shots/m11/r-1/m11_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m11/r-1/m11_drift.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m11/r-2/m11_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m11/r-2/m11_drift.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m11/r-3/m11_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m11/r-3/m11_drift.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m11-frame-the-shot/stream2-look-grade/tomato-1797115179

## Needs orchestrator

- stream2-look-grade: needs-orchestrator

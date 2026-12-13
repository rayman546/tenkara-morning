# Crew report: m6-look-ground

Run 2026-12-11T11:34:42.362 to 2026-12-11T16:50:05.667 (5h15). merged 7, blocked 1, superseded 2.
Tokens (in/out) by worker: msi 90,875/22,893, tomato 1,201,564/682,583.

## Jobs

- **look-ground-test** merged | msi | attempts 1 | 10m | review APPROVE | tests/test_look_ground.gd
- **look-ground-hooks** merged | tomato | attempts 1 | 28m | review APPROVE | data/look.json, game/scripts/area_base.gd, game/scripts/world/scene_look.gd, game/shaders/ground.gdshader, game/shaders/rock.gdshader
- **look-ground** superseded | tomato | attempts 2 | 13m | files data/look.json, docs/art/look-notes/look-ground.md, game/scripts/world/scene_look.gd, game/shaders/ground.gdshader
  - review: CHANGES by cloud
  ```
  superseded by look-ground-fix
  ```
  - frames: /home/tomato/Games/vibes/tm-crew/tomato/shots/m6/ground/golden_stream_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m6/ground/golden_stream_drift.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m6/ground/golden_pond_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m6/ground/golden_hub_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/probe1/golden_stream_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/probe1/golden_stream_drift.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m6-look-ground/look-ground/tomato-1797012823
- **look-rocks** merged | tomato | attempts 1 | 38m | review APPROVE | data/areas/pond.json, data/areas/stream.json, data/look.json, docs/art/look-notes/look-rocks.md, game/scripts/area_base.gd, game/scripts/world/scene_look.gd, game/shaders/rock.gdshader
- **look-foreground-test** merged | tomato | attempts 1 | 6m | review APPROVE | tests/test_look_foreground.gd
- **look-foreground** merged | tomato | attempts 1 | 20m | review APPROVE | data/areas/hub.json, data/areas/pond.json, data/areas/stream.json, data/look.json, docs/art/look-notes/look-foreground.md, game/scripts/area_base.gd, game/scripts/world/foreground_props.gd, game/scripts/world/foreground_props.gd.uid, game/scripts/world/scene_look.gd
- **look-tone-2** merged | tomato | attempts 1 | 9m | review APPROVE | data/look.json, data/seasons.json, docs/art/look-notes/look-tone-2.md
- **look-ground-fix** merged | tomato | attempts 1 | 13m | review APPROVE | data/look.json, docs/art/look-notes/look-ground.md, game/scripts/world/scene_look.gd, game/shaders/ground.gdshader
- **look-polish** superseded | tomato | attempts 1 | 31m | files data/look.json, docs/art/look-notes/look-polish.md, game/scripts/world/scene_look.gd, game/shaders/ground.gdshader, game/shaders/rock.gdshader
  - review: CHANGES by cloud
  ```
  superseded by look-polish-fix
  ```
  - frames: /home/tomato/Games/vibes/tm-crew/tomato/shots/m6/polish/golden_stream_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m6/polish/golden_stream_drift.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m6/polish/golden_pond_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m6/polish/golden_hub_idle.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m6-look-ground/look-polish/tomato-1797022784
- **look-polish-fix** blocked | tomato | attempts 2 | 12m | files data/look.json, docs/art/look-notes/look-polish.md, game/scripts/world/scene_look.gd, game/shaders/ground.gdshader
  - review: CHANGES by cloud
  - NEEDS: job "look-polish-fix" check commands: `--min-strip 9` (stream 8.03, hub 8.37) and hub `--min-bright 1.5` (1.1) are not simultaneously reachable inside the STEP 2 ranges — hub bright only hits its floor at near-neutral lush 0.75 (strip then 6.4), and dry_lighten is already at its 1.20 ceiling with no dry phase in the hub camera window; passing needs a forbidden knob (light_tone/albedo/saturation, patch_offset or noise phases) or a floor revision, so the orchestrator must decide.
  ```
  agent asked for changes outside its files
  ```
  - frames: /home/tomato/Games/vibes/tm-crew/tomato/shots/m6/polish/golden_stream_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m6/polish/golden_stream_drift.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m6/polish/golden_pond_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m6/polish/golden_hub_idle.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m6-look-ground/look-polish-fix/tomato-1797028664

## Needs orchestrator

- look-polish-fix: blocked

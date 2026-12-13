# Crew report: m5-look-water

Run 2026-12-10T22:34:56.850 to 2026-12-11T10:58:09.816 (12h23). merged 19, needs-orchestrator 1, superseded 2.
Tokens (in/out) by worker: msi 340,882/152,903, tomato 1,584,710/923,968.

## Jobs

- **look-water-test** merged | msi | attempts 1 | 3m | review APPROVE | tests/test_look_water.gd
- **look-grade-test** merged | tomato | attempts 1 | 2m | review APPROVE | tests/test_look_grade.gd
- **look-dof-test** merged | tomato | attempts 1 | 3m | review APPROVE | tests/test_look_dof.gd
- **look-mist-test** merged | msi | attempts 1 | 29m | review CHANGES | tests/test_look_mist.gd
- **look-water** merged | tomato | attempts 1 | 20m | review CHANGES | data/look.json, docs/art/look-notes/look-water.md, game/scripts/world/scene_look.gd, game/shaders/water.gdshader
- **look-grade** merged | tomato | attempts 1 | 5m | review APPROVE | data/look.json, data/seasons.json, docs/art/look-notes/look-grade.md, game/scripts/world/scene_look.gd, game/shaders/vignette.gdshader
- **look-dof** superseded | tomato | attempts 1 | 24m | files data/look.json, docs/art/look-notes/look-dof.md, game/scripts/area_base.gd, game/scripts/world/scene_look.gd
  - review: CHANGES by cloud
  ```
  superseded by look-dof-fix
  ```
  - frames: /home/tomato/Games/vibes/tm-crew/tomato/shots/m5/look-dof/golden_stream_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m5/look-dof/golden_stream_drift.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m5/look-dof/golden_pond_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/ab_off.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/ab_on.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/probe_out/dof_on.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m5-look-water/look-dof/tomato-1796969949
- **look-mist** merged | tomato | attempts 1 | 23m | review APPROVE | data/look.json, docs/art/look-notes/look-mist.md, game/scripts/area_base.gd, game/scripts/world/scene_look.gd
- **look-mist-test-fix** merged | msi | attempts 1 | 2m | review APPROVE | tests/test_look_mist.gd
- **look-water-fix** merged | tomato | attempts 1 | 15m | review CHANGES | data/look.json, docs/art/look-notes/look-water.md, game/scripts/world/scene_look.gd, game/shaders/water.gdshader
- **look-water-notes** merged | msi | attempts 1 | 1m | review APPROVE | docs/art/look-notes/look-water.md
- **look-grade-test-fix** merged | msi | attempts 1 | 1m | review APPROVE | tests/test_look_grade.gd, tests/test_look_grade.gd.uid
- **look-dof-test-fix** merged | msi | attempts 1 | 5m | review APPROVE | tests/test_look_dof.gd
- **look-dof-fix** merged | tomato | attempts 1 | 37m | review CHANGES | data/look.json, docs/art/look-notes/look-dof.md, game/scripts/area_base.gd, game/scripts/world/scene_look.gd, tests/scenarios/look_dof_compare.json
- **look-dof-fix-fix** merged | tomato | attempts 1 | 34m | review CHANGES | data/look.json, docs/art/look-notes/look-dof.md, game/scripts/area_base.gd, tests/scenarios/look_dof_compare.json
- **look-dof-notes** merged | msi | attempts 2 | 25m | review CHANGES | docs/art/look-notes/look-dof.md
- **look-dof-notes-fix** merged | msi | attempts 1 | 2m | review APPROVE | docs/art/look-notes/look-dof.md
- **look-idle-dof-test** merged | msi | attempts 1 | 6m | review APPROVE | tests/test_look_dof_idle.gd
- **look-idle-dof** merged | tomato | attempts 1 | 7m | review APPROVE | data/look.json, game/scripts/area_base.gd, game/scripts/world/scene_look.gd
- **look-tone** merged | tomato | attempts 2 | 11m | review skipped | data/look.json, data/seasons.json, docs/art/look-notes/look-tone.md
- **look-sprite-glow** superseded | tomato | attempts 2 | 33m | files data/look.json, docs/art/look-notes/look-tone.md, game/scripts/character_sprite.gd, game/scripts/world/scene_look.gd
  ```
  superseded by look-sprite-glow-fix
  ```
  - frames: /home/tomato/Games/vibes/tm-crew/tomato/shots/m5/glow/golden_stream_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m5/glow/golden_stream_drift.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m5/glow/golden_pond_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/probe.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/big/probe.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/sz1/probe.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m5-look-water/look-sprite-glow/tomato-1797004799
- **look-sprite-glow-fix** needs-orchestrator | tomato | attempts 2 | 23m | files data/look.json, docs/art/look-notes/look-tone.md
  - review: CHANGES by cloud
  ```
  after review fixes: author needs files it does not own: tools/look_stats.py: the fixed halo box 767,330,833,543 measures the bank's sun-shading ramp (near strips (141,120,55)/(142,121,56) vs far-left (113,95,43), one olive albedo), not sprite bloom — with sprite px>220 = 0 (matched 1600x900 pair) it still reads 13.8 > 10; it needs a sprite-isolating method (diff vs a sprite-hidden render, or a silhouette-tight box) or a re-derived threshold.
  ```
  - frames: /home/tomato/Games/vibes/tm-crew/tomato/shots/m5/glow/golden_stream_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m5/glow/golden_stream_drift.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/m5/glow/golden_pond_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/rerun/golden_stream_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/rerun/golden_stream_drift.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/r1600/golden_stream_idle.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m5-look-water/look-sprite-glow-fix/tomato-1797006850

## Needs orchestrator

- look-sprite-glow-fix: needs-orchestrator

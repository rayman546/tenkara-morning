# Crew report: m16-t5-occlusion-bubble

Run 2026-12-13T13:04:10.012 to 2026-12-13T14:17:11.588 (1h13). merged 2, blocked 1, superseded 1.
Tokens (in/out) by worker: tomato 276,257/152,261.

## Jobs

- **occlusion-bubble-test** merged | tomato | attempts 1 | 5m | review APPROVE | tests/test_occlusion_bubble.gd
- **occlusion-bubble** superseded | tomato | attempts 2 | 46m | files -
  - NEEDS: tests/test_occlusion_bubble.gd: the global-uniform assertion can never pass under `--headless` (dummy renderer's `global_shader_parameter_get` returns `Variant()`); gate it on a real renderer or assert via a real-renderer probe instead.
  - NEEDS: tests/golden/look/tolerance.json: raise `golden_hub_idle.png` to max_mean 0.3 / max_px 600 (or fix engine-side) — wrapped props render sun-lit faces ~8% darker than StandardMaterial3D, an engine parity gap not fixable from the shader's uniforms.
  ```
  superseded by occlusion-bubble-fix
  ```
  - frames: /home/tomato/Games/vibes/tm-crew/tomato/shots/01_behind_fish_market.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/02_behind_museum.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/03_in_front_solid.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/base/trees_idle.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/base/trees_drift.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/probe1/01_behind_cedar_tree.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m16-t5-occlusion-bubble/occlusion-bubble/tomato-1797188958
- **occlusion-bubble-test-fix** merged | tomato | attempts 1 | 1m | review APPROVE | tests/test_occlusion_bubble.gd
- **occlusion-bubble-fix** blocked | tomato | attempts 2 | 15m | files docs/art/look-notes/town-t5-occlusion.md, game/scripts/area_base.gd, game/shaders/occlusion_cutout.gdshader, game/shaders/occlusion_cutout_double.gdshader, tests/scenarios/stream2_t5_occlusion_tree.json
  - NEEDS: tests/test_occlusion_bubble.gd: replace the snapshot's pre-fix version with integration commit 6110736's fix-up version (headless-safe getters); the old version asserts RenderingServer global values that the 4.7.2 headless dummy renderer always returns null for, so no production-code change in my file list can make it pass.
  ```
  agent asked for changes outside its files
  ```
  - frames: /home/tomato/Games/vibes/tm-crew/tomato/shots/01_behind_fish_market.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/02_behind_museum.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/03_in_front_solid.png, /home/tomato/Games/vibes/tm-crew/tomato/shots/01_behind_cedar_tree.png, /home/tomato/Games/vibes/tm-crew/tomato/.crew-scratch/out_plain2/plain.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m16-t5-occlusion-bubble/occlusion-bubble-fix/tomato-1797192090

## Needs orchestrator

- occlusion-bubble-fix: blocked

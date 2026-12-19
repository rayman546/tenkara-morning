# Crew report: sun-path

Run 2026-12-16T17:00:20.431 to 2026-12-16T17:24:18.784 (23m). merged 2, needs-orchestrator 1, superseded 1.
Tokens (in/out) by worker: tomato 254,683/71,541.

## Jobs

- **sun-tests** merged | tomato | attempts 1 | 6m | review APPROVE | tests/test_sun_path.gd
- **sun-impl** superseded | tomato | attempts 1 | 4m | files -
  - NEEDS: tests/test_scene_look.gd: `test_stream_scene_uses_look_json` asserts Sun.rotation_degrees == look.json `sun_rotation_deg` on a live area with Clock.hour 6.5, which the sun-path spec re-aims to ~(-12, 61); update it to compare against `SceneLook.sun_rotation_at(Clock.hour, look.json sun_rotation_deg)` (or set Clock.hour to 8.0 before instantiating).
  ```
  superseded by sun-impl-fix
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/sun-path/sun-impl/tomato-1797462438
- **sun-frames** needs-orchestrator | tomato | attempts 1 | 5m | files docs/art/look-notes/sun-path.md, tests/scenarios/sun_path.json
  - review: CHANGES by cloud
  ```
  reviewer still wants changes:
  - `docs/art/look-notes/sun-path.md` line for `09_town_0800` contradicts the frame: there is a clear, long angler shadow running up-screen-left from his feet across the plaza toward the porch/roses (roughly 2× his height), not a "short patch down-screen-left". Re-read that frame and describe what is actually there.
  - Fix the directional wording throughout (01/02/03/05/06/09/11 and the summary): at 06–08h the shadow points up-screen-left (away/left), and at 15–18h up-screen-right — not "down-screen (toward viewer)". Verify against the frames and the compass rule before re-describing.
  - Fix the summary claims that "low-sun frames never show a full-length angler shadow" and that noon/dusk are the only recurring traits; 09 at 08h visibly has a long full shadow (the pond frames hide theirs partly over water/dark grass).
  - Tone down/verify subjective lighting claims that don't match the pixels (e.g. 01_pond_0600 is bright green morning light, not a "dim foggy blue dawn").
  ```
  - frames: /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-sun-path/01_pond_0600.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-sun-path/02_pond_0800.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-sun-path/03_pond_1000.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-sun-path/04_pond_1200.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-sun-path/05_pond_1500.png, /home/tomato/Games/vibes/tenkara-reference/review/2026-12-16-sun-path/06_pond_1800.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/sun-path/sun-frames/tomato-1797463123
- **sun-impl-fix** merged | tomato | attempts 1 | 4m | review APPROVE | tests/test_scene_look.gd

## Needs orchestrator

- sun-frames: needs-orchestrator

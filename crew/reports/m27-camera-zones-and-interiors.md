# Crew report: m27-camera-zones-and-interiors

Run 2026-12-14T18:10:39.275 to 2026-12-14T20:15:37.358 (2h04). merged 7, blocked 1, needs-orchestrator 4.
Tokens (in/out) by worker: msi 266,475/57,928, tomato 745,744/194,869.

## Jobs

- **camera-zone-math-and-tests** needs-orchestrator | tomato | attempts 1 | 8m | files game/scripts/world/camera_zones.gd, game/scripts/world/camera_zones.gd.uid, tests/test_camera_zones.gd, tests/test_camera_zones.gd.uid
  - review: CHANGES by cloud
  ```
  reviewer still wants changes:
  - `tests/test_camera_zones.gd::test_input_remapping_four_cardinal_yaws` only asserts screen up and right; the brief requires verifying up/right/down/left at yaw 0, 90, 180, 270. Add explicit expected vectors for down `(0, 1)` and left `(-1, 0)` at each yaw (and include them in the round-trip checks).
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m27-camera-zones-and-interiors/camera-zone-math-and-tests/tomato-1797293439
- **area-geo-interior-decks** merged | msi | attempts 1 | 4m | review APPROVE | game/scripts/world/area_geo.gd
- **angler-cam-relative-and-save** merged | tomato | attempts 1 | 3m | review APPROVE | game/scripts/angler.gd, game/scripts/game.gd, game/scripts/save.gd, game/ui/title_screen.gd
- **area-base-zones-doors-interiors** needs-orchestrator | tomato | attempts 1 | 13m | files game/scripts/area_base.gd
  - review: CHANGES by cloud
  ```
  after review fixes: author needs files it does not own: game/scripts/world/scene_look.gd: add a `build_interior_environment(parent: Node, data: Dictionary)` helper that builds the interior `WorldEnvironment` + `Environment` (BG_COLOR, `bg_color`, `ambient_color`, `ambient_energy`, no sky/fog/weather/sun) and returns the node — `AreaBase._build_interior_environment()` would then call it and drop the `ClassDB.instantiate()` workaround entirely. scene_look.gd is outside this job's file list, so per the job rules I stopped here instead of bending the test further or leaving a non-compiling half-state; `game/scripts/area_base.gd` is unchanged since the last run.
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m27-camera-zones-and-interiors/area-base-zones-doors-interiors/tomato-1797294512
- **test-interior-fixture-and-tests** needs-orchestrator | tomato | attempts 1 | 15m | files data/areas/test_interior.json, data/areas/town.json, game/scenes/test_interior.tscn, tests/test_area_reachability.gd, tests/test_interiors.gd
  - review: CHANGES by cloud
  ```
  reviewer still wants changes:
  - The deck-climb test bypasses the real movement path: `Angler.walk_step` and `_update_wading` only call `geo.move`/`ground_y` when `geo.has_terrain()`, so in `test_interior` (no terrain) the actual angler never rises onto `corner_deck`; the test calls `geo.move` directly and leaves a `# NEEDS:` note. Request/implement the `game/scripts/angler.gd` fix (use geo for deck-bearing/no-terrain areas) and test the climb through `Angler.walk_step`, not a side path.
  - `test_door_round_trip_town_and_test_interior` does not exercise doors at all: it manually assigns `pending_spawn` and instantiates scenes, so broken door proximity/trigger logic would still pass. Exercise the registered door via the real interaction path (`_nearest_door`/interact or `Game.travel_to`) for both the HOUSE door and `exit_to_town`.
  - Data shape diverges from the brief and duplicates fields: `town.json` nests `interior` as an object instead of `interior: "test_interior"` plus sibling `interior_scene`/`interior_spawn`/`interior_label`, and `test_interior.json`'s door carries both `target_*` and `interior_*` keys because `area_base._build_doors` only reads `interior_*`. Align the fixture with the brief/area_base shape (or raise NEEDS for `area_base.gd` if its contract needs changing).
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m27-camera-zones-and-interiors/test-interior-fixture-and-tests/tomato-1797295612
- **m27-gshot-and-contract** needs-orchestrator | msi | attempts 2 | 42m | files docs/art/look-notes/m27-camera-zones-interiors.md, tests/scenarios/m27_interior_camera_walk.json
  - review: CHANGES by cloud
  ```
  reviewer still wants changes:
  - `tests/scenarios/m27_interior_camera_walk.json`: the mid-blend yaw assertion evaluates to `{"error":"Invalid named index 'TestInterior'..."}` because gshot `_eval` resolves one base prefix and leaves the second `TestInterior.` unqualified. Make it single-base, e.g. `"TestInterior.get_camera_yaw_deg() >= 10.0 and get_camera_yaw_deg() <= 80.0"` (verified it returns `true`), or split into separate evals.
  - `tests/scenarios/m27_interior_camera_walk.json`: the blocked-box assertion also evaluates to an error (`Invalid named index 'TestInterior'`/`'Angler'` after the first prefix is stripped). Use one base per expression, e.g. `"TestInterior/Angler.get(\"position\").z <= 0.02 and get(\"position\").x >= 1.8 and get(\"position\").x <= 3.0 and get(\"position\").z >= -0.05"`, or separate eval steps.
  - `tests/scenarios/m27_interior_camera_walk.json`: strengthen the blocked-box assertion with a lower z bound near the box's `-z` face (`z` is `0.0` at the stop, face at `z = 0.4` minus `0.4` radius). As written, `z <= 0.02` would also pass at the previous deck position (`z ≈ -0.84`) without walking into the box.
  ```
  - frames: /home/tomato/Games/vibes/tm-crew/msi/.crew-scratch/m27/01_room1_yaw0.png, /home/tomato/Games/vibes/tm-crew/msi/.crew-scratch/m27/02_threshold_mid_blend.png, /home/tomato/Games/vibes/tm-crew/msi/.crew-scratch/m27/03_room2_yaw90.png, /home/tomato/Games/vibes/tm-crew/msi/.crew-scratch/m27/04_room2_deck_climb.png, /home/tomato/Games/vibes/tm-crew/msi/.crew-scratch/m27/05_room2_blocked_box.png
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m27-camera-zones-and-interiors/m27-gshot-and-contract/msi-1797298220
- **camera-zone-math-and-tests-fix** merged | tomato | attempts 1 | 2m | review APPROVE | tests/test_camera_zones.gd
- **area-base-zones-doors-interiors-fix** merged | tomato | attempts 1 | 2m | review APPROVE | game/scripts/area_base.gd, game/scripts/world/scene_look.gd
- **fix-deck-walk-and-doors** merged | tomato | attempts 1 | 2m | review APPROVE | game/scripts/angler.gd, game/scripts/area_base.gd, game/scripts/world/area_geo.gd
- **test-interior-fixture-and-tests-fix** blocked | tomato | attempts 1 | 6m | files -
  - NEEDS: game/scripts/angler.gd, game/scripts/area_base.gd, game/scripts/world/area_geo.gd: merge commit 190a445 (branch crew/m27-camera-zones-and-interiors/fix-deck-walk-and-doors, already in integration) into this branch — walk_step must use geo.has_walkable_surfaces() and _build_doors must accept the flat canonical schema; without it the two aligned tests cannot pass and these files are outside my list.
  ```
  agent asked for changes outside its files
  ```
  - logs: /home/tomato/Games/vibes/tenkara-morning/crew/runs/m27-camera-zones-and-interiors/test-interior-fixture-and-tests-fix/tomato-1797296954
- **test-interior-fixture-and-tests-v2** merged | tomato | attempts 1 | 12m | review APPROVE | data/areas/test_interior.json, data/areas/town.json, game/scenes/test_interior.tscn, tests/test_area_reachability.gd, tests/test_interiors.gd
- **m27-gshot-and-contract-fix** merged | tomato | attempts 1 | 1m | review APPROVE | tests/scenarios/m27_interior_camera_walk.json

## Needs orchestrator

- camera-zone-math-and-tests: needs-orchestrator
- area-base-zones-doors-interiors: needs-orchestrator
- test-interior-fixture-and-tests: needs-orchestrator
- m27-gshot-and-contract: needs-orchestrator
- test-interior-fixture-and-tests-fix: blocked

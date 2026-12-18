# Pond rim review — Circumference Pond v2 shore + rim (2026-12-18)

Frames: `tests/scenarios/m26_pond_ring_and_views.json` (8 shots, tiles ON via area data)
and `tests/scenarios/m26_new_game_pond_loop.json` (new-game path; stock file never reaches the
pond — see note below — pond frames taken from a scratch variant with a teleport to the town
exit signpost, otherwise identical steps). Copies in
`/home/tomato/Games/vibes/tenkara-reference/review/2026-12-18-pond-rim/{ring,loop}/`.
All 12 pond frames opened and described below. Only what the pixels show.

## Shore mud band: smooth line or stair steps?

**Smooth.** In every frame that shows the water's edge (`01_spawn_pier`, `02_pier_spit`,
`07_marsh_edge`, `08_to_town_sign`, `loop/01_pond_lane1`, `loop/02_pond_lane2`) the dark
reddish-brown shore band follows the pond outline as a continuous curve with no visible
quads/step aliasing, even at the closest approach (`07`: the band is ~3 m wide in screen space
and its grass-side and water-side edges are both clean curves). The only faint jaggedness is the
cattail silhouettes overlapping the band in `07`/`08`, which is foliage, not tiling.

## Horizons (west / east / north)

- **West** (`02_pier_spit`, `08_to_town_sign`): grass-covered hills rising in soft mounds,
  olive-green with light speckle; hill silhouettes against pale grey-blue sky are smooth curves.
  No cut terrain edge, no visible world boundary.
- **East** (`01_spawn_pier`, `loop/01_pond_lane1`): dark hillside in shadow plus the willow canopy
  at frame right; beyond it a hazy grey-green slope. No cut edge.
- **North** (`05_footbridge_crossing`, `06_camp_chair_idle`): the hill fills most of the frame;
  ridge line against the flat grey sky is smooth, with mist softening the top of the slope.
  No terrain cut, no cliff face, no seam.
- Sky everywhere is a plain gradient (grey to pale blue); no horizon break in any frame.

## Holes, floating props, sunk props

None found in any of the 12 frames.

- Angler island stones sit on the bed in `01`–`03` and `loop/02` (waterline laps at their base,
  not a gap); stepping-stone chain in `01` is fully supported.
- Footbridge (`02`–`05`, `loop/01`–`02`): deck, rails and posts meet the water/bank; no floating
  span, no deck sunk into terrain.
- Camp chair (`03`, `06` background, `07`, `08`): rests on the grass at the bank; legs touch
  ground.
- Willow (`04`): trunk and root flare meet the bank; the trunk reads as an almost-black flat
  silhouette against the water (dark side unlit) — a lighting read, not a geometry defect.
- Sign (`08`): post enters the mud band; "E travel to Cedar Town" hint present.
- No sky holes, no missing-tile gaps, no z-fighting visible at 1280×720.

## Primitive count

Scenario `perf_summary()` prints: 361,663 / 364,630 / 358,513 / 364,084 across the four probes.
**Worst view: 364,630 prims** (`03_island_stones` probe) vs the ~270k budget — about 35% over.

## Notes / caveats

- The stock `m26_new_game_pond_loop.json` cannot enter the pond as written: after `move_right`
  26.5 s the angler stops at x≈35.5 in town while the pond signpost is at x=50 (travel radius
  2 m), so its "pond" shots are town frames and its `CircumferencePond/...` evals error.
  The pond loop frames above come from a scratch copy with a teleport to the signpost before the
  first E press; the scenario file itself was not modified.
- `loop/01` and `loop/02` have the catch card covering mid-frame (expected in a catch-loop
  scenario); shore/horizon pixels around it are described above.
- Grass hillside texture reads slightly blurry/camo at close range in `06`–`08` (mip/tiling read
  at ~2 m from the slope); noted, not a defect claim.
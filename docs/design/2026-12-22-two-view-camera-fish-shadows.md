# Two-view camera and fish shadows (2026-12-22)

**Status: APPROVED by Topher 2026-12-22** (average income unchanged; wading scatters shadows; failed hidden
roll restarts the bite timer).
Source: Topher's decisions via the design session
(`tenkara-reference/handoff/2026-12-22-two-view-camera-fish-shadows.md`), checked against `main` @ `1839112`.

## Intent
Walking should show the place; fishing should let you read the water. Dark shapes are real fish you can hunt.
Every water you can fish has to look good from both.

## Topher's decisions (fixed)
1. Walking: camera low, lots of background, fixed per area.
2. Rod out: camera swings overhead onto the water.
3. Shadows are real fish; shadow size matches the fish landed.
4. A fish you cannot see can still bite now and then.
5. Every fishable water looks good from the low walking camera, the overhead fishing camera and the swing
   between. Each asset job and zone job saves frames from both views for Topher to judge.

## Scope
Camera and shadows are built and proven on Heron Reach (`reed_marsh`) only, then rolled out to Cedar Brook
(`stream2`), Circumference Pond, Cloudstep Pool and Stairstep Falls. Town and interiors are exempt (town has
no fishing view). The camera switch is area data; **each rollout also needs its own scenery pass**, not data
alone.
Not in scope: water shader, NPC talk about shadows, per-fish memory, R7 distance-falloff and running sources,
the cascade water rebuild, the Cloudstep bridge fix.

## Camera
- Area data gains `camera.fishing = {pitch_deg, distance_m, fov}`. Absent = today's behaviour everywhere else.
- Walking view: unchanged (offset y 5, z 11, look 2.4 = 13 deg, 11.3 m).
- Fishing view: start 50 deg, 12 m, looking between angler and aim point. About 9 m of water visible in depth;
  casting reach is about 3.6 m.
- Swing starts on lock-aim, holds through cast, drift, rise, fight, net, catch card and while standing still;
  eases back on walking away or cancel. Blend about 0.7 s, smoothstep. No bounce between casts.
- **Sprite:** upright billboards lose height when seen from above (82% at 35 deg, 64% at 50, 57% at 55).
  Plan: stretch the sprite vertically by 1/cos(pitch) as the camera swings, feet fixed, hand/rod anchor scaled
  by the same factor. Alternative: tilt the sprite toward the camera (leans into scenery). The prototype renders
  both; the wading waterline must be checked for either.
- Foreground strip and near-camera fade: fade out in the fishing view.
- **Gate:** 35 / 45 / 55 deg renders (walking view and mid-swing too) go to Topher; he picks before lock.

## Art rules: both views (all fishable waters)
These apply to every asset and zone job from now on, including ones outside this feature.
- Seen in-game from both cameras and mid-swing, or it is not done.
- Real volume: rocks, banks, ledges, piers and bridges have modelled, textured tops as well as fronts; check
  silhouettes from above. The flat orange bridge slab is what failing looks like.
- No see-through: ground, water edges and ledges run past the frame in both views; no open backs, floating
  slabs, gaps or grey void.
- Flat cards (grass, reeds, foliage, forest backdrop, light shafts) are checked from above; use crossed or
  tilted cards or real clumps where an upright card turns into a line.
- Fishing view keeps water and angler clear: no tree, signpost, lantern or foreground strip over them. Tall
  framing belongs to the low view and fades or moves during the swing.
- Depth per view: backdrop, skyline and tree layers for walking; bank detail, rocks, weed beds, pads and
  streambed shapes for fishing. No water prop may read as a fish shadow.
- 64 px per metre in both views.

### The gate
- A small tool, `tools/two-view <scene> <spot>`, saves a walking frame and a fishing frame from the same spot
  (and a mid-swing frame for zones) into `tenkara-reference/review/`, with a private save dir.
- Every asset job and zone job runs it and names the frames in its report; Topher judges them.
- `frame_guard` and `zone_gates` run on both views. Today's numbers were calibrated at 13 deg, so the fishing
  view gets its own thresholds once the pitch is picked. Numbers are a floor; the frames decide.
- Render jobs run on Tomato (MSI timed out on frame rendering).

### Already failing these rules
Cascade water (floating rectangles), the flat orange bridge, the repeating cliff tile, Cloudstep's water
stopping short of the map edge. Each is fixed when its water is rolled out, or sooner if Topher says.

## Fish shadows
- A visible draw from the existing ecology, not a second population. Species use today's `bite_weight`
  (stock x season x time x weather), preferred-lane boost and trophy window. Size is rolled when the fish
  appears: `length = min + (max - min) * r^2.5`, so big ones are rare.
- Stock changes which species, never how many shadows. 1-3 per lane (count in lane data), never zero:
  keeping a lane's last fish brings a new one after the 11 s scare instead of the 2 h refill. Scattered
  fish are only hidden for a moment.
- Shadow length: `0.10 m + 1.15 x real length` (8 cm fish 0.19 m, 95 cm fish 1.19 m), tuned by eye.
  Drawn just above the lane's water height (`water_y_at`), wandering slowly inside the lane.
- **Bite:** on the existing timer (hatch match and lane spook included). If a shadow is within 0.6 m of the fly,
  that fish takes, with its species and size. If not, a hidden fish takes with probability 1/3 (tunable),
  same odds and size roll. **If that roll fails, the bite timer restarts, so a drift never goes dead**
  (tested). Outside lanes: no bite.
- Release: that shadow darts off, back in about 11 s. Hook slip: the lane's 90 s spook. Keep: the spot refills
  after about 2 game hours from current odds. Wading within 1.2 m scatters a shadow for 11 s (design call:
  all of Heron Reach is wadeable, 0.45 m at most, so without this you stand in the fish).
- Not saved; rolled on area entry; one is re-rolled now and then so the mix follows time of day.
- Night: shadows fade; occasional rise rings.

## Size and money
Today every fish of a species is the same length (`complete_net` passes 0.55). Price scales with length, so a
skewed roll alone would cut sale income 12-22% per species. **Decided:** average income stays what it is today.
Rolled fish are priced `today's size factor x (this length / average rolled length)`: small fish pay less, big
fish clearly more. Fish on waters without shadows are priced exactly as before.
Idle fishing stays abstract and keeps its cap; it must still never out-earn active play.

## Heron Reach data (required first)
Its lanes are copied from the pond. Several points are on dry ground (most of `riffle_run`, parts of
`marsh_edge` and `willow_deep`). It needs its own lanes, all in water and castable from a bank or the pier.
The pier has the same side-wall problem as the Cloudstep bridge (deck 0.28 m, step limit 0.12 m): check it in
the scenery pass.

## Approaches
| | Shadows | Trade |
|---|---|---|
| A (chosen) | Real fish drawn from ecology, plus a 1/3 hidden bite | Honest and readable; needs a small fish model and bite changes |
| B | Decorative shadows, bites unchanged | Cheapest; shadows lie, breaks decision 3 |
| C | Full resident population saved per water | Richest; a second economy that fights "Living world" |

Camera: two views with a blend (chosen) over one compromise pitch (reads neither well) or a free camera
(every scene would need to hold from all angles).

## Build order (jobs written after approval; test-first)
1. `tools/two-view` and the frame checks on both views (everything after this uses it).
2. Camera fishing view + blend + sprite stretch/tilt, renders for the pitch pick. **Topher gate.**
3. Heron lanes (test: every point in water and within reach of walkable ground).
4. Shadow model, pure logic with seeded tests (counts, never empty, size skew, monotonic shadow length,
   stock independence, refill, spook).
5. Bite integration, rolled sizes, price normalisation (simulation tests; koi finish still reachable).
6. Shadow visuals and darting.
7. `keybot.gd` and natural autoplay aim at shadows; both stay green.
8. Heron scenery pass to the art rules: frames from both views and mid-swing, map-edge frames, walk sweep.
   **Topher judges and plays.**
9. Only then: roll out water by water, each with its own scenery pass and frames.

3 and 4 can run alongside 1-2; 5-7 depend on 4; 8 needs all of them.

## DESIGN.md edits after approval
Look canon item 8 and camera numbers (two views); the two-view art rules under art conventions; R7 spooking
(shadow release/wade only); fish shadows.

## Open
Sprite stretch vs tilt: decided from the pitch-pick frames.

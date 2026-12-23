# Two-view camera and fish shadows (2026-12-22)

**Status: DRAFT, awaiting Topher's OK. Nothing built, nothing queued.**
Source: Topher's decisions via the design session
(`tenkara-reference/handoff/2026-12-22-two-view-camera-fish-shadows.md`), checked against `main` @ `1839112`.

## Intent
Walking should show the place; fishing should let you read the water. Dark shapes are real fish you can hunt.

## Topher's decisions (fixed)
1. Walking: camera low, lots of background, fixed per area.
2. Rod out: camera swings overhead onto the water.
3. Shadows are real fish; shadow size matches the fish landed.
4. A fish you cannot see can still bite now and then.

## Scope
Heron Reach (`reed_marsh`) only. Everything is switched on by area data, so rollout later is data plus scenery.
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

## Fish shadows
- A visible draw from the existing ecology, not a second population. Species use today's `bite_weight`
  (stock x season x time x weather), preferred-lane boost and trophy window. Size is rolled when the fish
  appears: `length = min + (max - min) * r^2.5`, so big ones are rare.
- Stock changes which species, never how many shadows. 1-3 per lane (count in lane data), never zero.
- Shadow length: `0.10 m + 1.15 x real length` (8 cm fish 0.19 m, 95 cm fish 1.19 m), tuned by eye.
  Drawn just above the lane's water height (`water_y_at`), wandering slowly inside the lane.
- **Bite:** on the existing timer (hatch match and lane spook included). If a shadow is within 0.6 m of the fly,
  that fish takes, with its species and size. If not, a hidden fish takes with probability 1/3 (tunable),
  same odds and size roll. Outside lanes: no bite.
- Release: that shadow darts off, back in about 11 s. Hook slip: the lane's 90 s spook. Keep: the spot refills
  after about 2 game hours from current odds. Wading within 1.2 m scatters a shadow for 11 s (design call:
  all of Heron Reach is wadeable, 0.45 m at most, so without this you stand in the fish).
- Not saved; rolled on area entry; one is re-rolled now and then so the mix follows time of day.
- Night: shadows fade; occasional rise rings.

## Size and money (needs Topher)
Today every fish of a species is the same length (`complete_net` passes 0.55). Price scales with length, so the
skewed roll cuts average sale income 12-22% per species on this water.
**Proposed:** keep today's average. Price each fish by `length / that species' average rolled length`, scaled
so the mean equals today's price: small fish pay less, big fish clearly more.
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
1. Camera fishing view + blend + sprite stretch/tilt, renders for the pitch pick. **Topher gate.**
2. Heron lanes (test: every point in water and within reach of walkable ground).
3. Shadow model, pure logic with seeded tests (counts, never empty, size skew, monotonic shadow length,
   stock independence, refill, spook).
4. Bite integration, rolled sizes, price normalisation (simulation tests; koi finish still reachable).
5. Shadow visuals and darting.
6. `keybot.gd` and natural autoplay aim at shadows; both stay green.
7. Scenery pass: both views and mid-swing, frames from map edges, walk sweep. **Topher judges and plays.**

3 and 2 can run alongside 1; 4-6 depend on 3; 7 is last.

## DESIGN.md edits after approval
Look canon item 8 and camera numbers (two views); R7 spooking (shadow release/wade only); fish shadows.

## Open for Topher
1. Average-income-unchanged pricing, or let income drop/rise with size?
2. Wading scatters shadows: yes or no?
3. Sprite stretch vs tilt: decide from the frames (no answer needed now).

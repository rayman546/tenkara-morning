# stream_area_01_terrain — build notes (job 1/3: blockout, reviews 1-2)

## Runs

| Run | tris | terrain-check FAIL | what changed |
|---|---|---|---|
| 1 | 248 | 0 (54/54 PASS) | Initial blockout exactly per the recipe: trail rock+cap, lip prism, spit rock+cap, spit edge bevel, ramp, upper run / 3 riffle shelves / lower pool beds, cliff, tier 1 + tier 2 rock+cap slabs, 7 sockets, `collider(False)`. VERIFY PASS first try: 36.000 x 28.000 x 6.000 m, 4 mats, 17 parts, 0 detached. |
| 2 | 344 | 0 (54/54 PASS) | After review 1: `bevel=0.03` on the ramp prism only. VERIFY PASS, all heights and sockets unchanged. |

`tools/terrain-check` measured every point/slope/socket in `checks.json` PASS on both runs (trail shelf 1.100,
spit 0.250, ramp middle 0.675 and 15.8 deg <= 20, thalweg -0.950, cliff 2.100, tier 1 2.400, tier 2 4.500,
ramp slope starts exactly at the trail edge y -8.5 so there is no lip step).

## Reviews

- **Review 1** flagged: fully rectilinear blockout — the trail step at x 11 / y -5.6, channel banks, tier fronts
  and the cliff face are ruler-straight right angles; the ramp read as a plain wedge box pressed into the spit
  with flat vertical side walls at x 4 and x 7 dropping to z 0 (half-buried look); tier 2 is one flat 4.5 slab
  instead of stepping along X. No gaps, floating or detached parts; caps sit flush on the rock risers.
  Fix applied: 0.03 m bevel on the ramp prism so its edges read worn instead of a buried box.
- **Review 2** flagged: same rectilinearity remains as expected (the spit step, banks, tier fronts are still
  straight; tier 2 still flat), which is correct for a blockout — job 2 owns the irregular/faceted look and the
  tier-2 stepping, and job 1 must not move any measured area. No further change made; bk-status: `have 2`.

## In-game frame (`model-shot --terrain`)

`shots/models/stream_area_01_terrain_stream_terrain.png`: the `spawn_angler_spit` socket placed the angler on the
gravel spit; he stands ON the surface with whole legs visible, not sunk into a box, with the trail riser edge
shading the strip behind him and the dark pool bed below the spit's water edge. Reads as a flat gravel bar
under the game light — as a blockout should.

## Left for job 2/3

Faceted/irregular risers and banks, tier-2 stepping along X, rock exposure tuning, any of the 4 remaining
reviews (needs 4 total; 2 done), then `bk-final`.